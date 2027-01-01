"""Reuse the release's scalar and width-eight CUDA graphs across prompts."""

import sys

import torch
from tokenizers import Tokenizer


class Dory:
    def __init__(self, root, capacity=768):
        sys.path.insert(0, str(root))
        from v4_turbo import decode, native

        self.decode = decode
        self.tokenizer = Tokenizer.from_file(str(root / "tokenizer.json"))
        runtime = decode.load_runtime(root)
        native.library()
        model = runtime.load_packed(root, "cuda")
        native.prepare(model, runtime)
        ids = decode.encode(
            self.tokenizer, "Explain why the sky is blue to a curious student."
        )
        session = self.session = decode.Session(model, ids, capacity - len(ids) + 1)
        self.cache_type = type(session.cache)
        session.full = session.capture(session.scalar)
        reference = session.trace(8)
        original_hash = decode.fingerprint(session.cache)
        del session.full
        native.install(model, runtime)
        session.full = session.capture(session.scalar)
        session.capture_verifier()
        self.capacity = capacity

        # Replay holds pointers to the reordered bytes. Prefill needs the original
        # ordering for one projection at a time. Never keep a second weight set.
        def prefill(layer, x):
            q = layer.data
            try:
                if layer.signs is not None:
                    layer.data = (
                        q.permute(0, 4, 1, 3, 2)
                        .contiguous()
                        .view(layer.out_features, -1)
                    )
                return runtime.PackedLinear.forward(layer, x)
            finally:
                layer.data = q

        for layer in model.modules():
            if type(layer) is runtime.PackedLinear:
                layer.forward = prefill.__get__(layer)

        self.prepare(ids, 8)
        observed = session.trace(8)
        actual_hash = decode.fingerprint(session.cache)
        self.parity = {
            "logits": observed.numel(),
            "max_difference": (reference.float() - observed.float()).abs().max().item(),
            "reference_cache": original_hash,
            "generated_cache": actual_hash,
        }
        print(self.parity, flush=True)
        native.check(
            original_hash == actual_hash
            and torch.equal(reference.view(torch.uint8), observed.view(torch.uint8)),
            "fresh prefill differs from reference",
        )

    def prepare(self, ids, count):
        s = self.session
        if len(ids) + count - 1 > self.capacity:
            raise ValueError(f"context overflow {len(ids)} + {count}")
        fresh = self.cache_type(kv_cache_mode="per_loop")
        prefix = torch.tensor([ids[:-1]], device="cuda")
        s.model.model(input_ids=prefix, past_key_values=fresh, num_loops=4)
        s.ids, s.limit = ids, count
        s.cache.tokens = len(ids) - 1
        for name in self.decode.STORES:
            for key, dst in getattr(s.cache, name).items():
                src = getattr(fresh, name)[key]
                if name in ("key_cache", "value_cache"):
                    dst.zero_()
                    dst[:, :, : src.size(2)].copy_(src)
                else:
                    dst.copy_(src)
        for dst, orig in s.initial:
            orig.copy_(dst)

    def tokens(self, text):
        return self.tokenizer.encode(text, add_special_tokens=False).ids

    def infer(self, prompt, labels, mode, evidence=None, budget=96):
        ids = self.decode.encode(self.tokenizer, prompt)
        if labels:
            if evidence is not None:
                extra = self.tokens(evidence)
                # Exact token budget, including a neutral whitespace fill.
                space = self.tokens(" ")
                if len(space) != 1 or len(extra) > budget:
                    raise ValueError(f"evidence budget {len(extra)}")
                insert = extra + space * (budget - len(extra))
                end = ids.index(self.tokenizer.token_to_id("<|im_end|>"))
                ids[end:end] = insert
            ids.extend(self.tokens("\nAnswer:"))
        self.prepare(ids, 1 if labels else 48)
        row = self.session.generate(mode)
        if labels:
            choices = [self.tokens(" " + k) for k in labels]
            if any(len(x) != 1 for x in choices):
                raise ValueError(choices)
            scores = self.session.scores[0, [x[0] for x in choices]].float().tolist()
            row["scores"] = scores
            row["choice"] = max(range(len(scores)), key=scores.__getitem__)
            a, b = sorted(scores, reverse=True)[:2]
            row["margin"] = a - b
        row["input_tokens"] = len(ids)
        return row
