"""Paid backend for thinkingmachines/Inkling-2-Mini on the Tinker service.

Adapted from the earlier smoke and training scripts (create a LoRA training
client, forward_backward then optim_step, sample for evaluation). Built and
unit-tested against a fake client only, and its calls are compared with the
installed client library by checks/tinker_api_check.py. Only the exploratory
pilot (pilot-2026-11-22-a) has run against the real service; no registered full
run has been started.

It refuses to start unless
  (a) an approvals file names this exact run id with a spend ceiling in dollars,
  (b) the planned token counts name all three price kinds with positive
      counts, and their cost at the published prices below is strictly less
      than that ceiling. driver.start_run computes the counts from cost.py for
      the run's configuration. TinkerRun checks their shape and size only.
It counts tokens as it goes and raises BudgetStop before a call that would
reach the ceiling. At most one checkpoint is saved per arm label. Sampled
tokens are counted as the service returned them, not as capped.

Which sampler an evaluation uses. The run keeps every sampler it issued
(base_sampler, checkpoint_sampler) and binding() tells which one an object is,
by identity, so a sampler the run did not issue is refused. For an adapter it
also gives the label, the training steps taken when the checkpoint was saved,
and an identifier of the sampler. The installed library (tinker 0.39.0) gives a
saved checkpoint no public identifier: save_weights_and_get_sampling_client
returns a SamplingClient, and the nearest public thing is
SamplingClient.get_sampler_handle(), a credential-free string that encodes the
session and sampling session ids and also the base URL, header overrides and
client configuration, including server flags the library refreshes
periodically. The identifier is the SHA-256 of that string,
read once at save time (source "handle"), or empty with source "object" if the
client offers no handle or it raises. Two different sampler objects that give
the same handle, or the same object for two arms, are refused at save time.
What is guaranteed: an evaluation is recorded only for a sampler object this
run issued after training steps of that arm, under the arm's own receipt. What
is not: that the service's weights behind the sampler are those steps, and that
the handle is stable or unique on the real service (not observed: no client was
built). The identifier is read once and compared with itself inside one run; it is
not expected to be reproducible from the same sampler in a later process.

The spend is kept in an append-only ledger file beside the approvals file (its
path plus ".spend.jsonl"; there is no other way to name a ledger). A reservation
is written and fsynced before its call, and any later refund or extra is
written after it. A new process for the same run id reads the ledger first and
counts everything already spent against the ceiling, so the ceiling holds
across crashes and restarts. A run id that has already started is refused
unless the caller passes resume=True, and the plan it was started with must be
the same plan (plan_id). A restart runs the plan again from the start, so the
whole planned cost must fit under what is left of the ceiling.

A TinkerRun holds an exclusive, non-blocking flock on a lock file beside the
ledger (the ledger path plus ".lock") from its construction until close() or
the end of the process, and a second process that finds it held is refused.
Each meter keeps its spend in memory, so two live processes on one ledger
would each spend up to the ceiling. The lock stops that. It covers one ledger
file, so two copies of the approvals file in two places make two ledgers: the
owner keeps one approvals file for a run.

Each approvals row names the plan it approves, by name and by fingerprint, and
a run for any other plan is refused: an id approved for the pilot cannot run
the full plan, and the reverse.

Windowed sampling (a proposal, see WindowedResponder): up to `window` calls are in
flight at once. Every call is still reserved before it is sent, so the ledger holds
one open reservation per call in flight, the ceiling check counts them, a failure
settles the calls already sent before it is raised, and a killed process leaves their
reservations for a restart to count as spent.

Known gap: an overrun (the service returns more tokens than the limit asked
for) is written to the ledger after the call. A crash between the call and that
write loses the extra tokens from the ledger. A service that ignores max_tokens
is already a fault, and the loss is the overrun only, so this is accepted.

This module never reads, prints or stores a key. The service library finds its
own credentials when the real client is built. Errors are passed through
redact() before they leave this module. redact first removes any exact values
the caller registered with set_secret_values (the runner registers the key
variable's value), then applies the pattern, then cuts to 400 characters, so a
key with characters outside the pattern is removed whole.

Approvals file (JSON):
    {"approvals": [{"run_id": "RUN-ID", "ceiling_usd": "5.00",
                    "plan": "full", "plan_id": "<plan fingerprint>"}]}
The ceiling is a string so that it is read as an exact fraction, never a float.
"""
import fcntl
import hashlib
import json
import os
import re
import sys
from collections import deque, namedtuple
from fractions import Fraction

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import codec as codec_mod  # noqa: E402

MODEL_ID = "thinkingmachines/Inkling-2-Mini"

# Dollars per million tokens at 64K context, from the published price table
# (fact sheet section H). Exact fractions.
PRICES_PER_MILLION = {
    "train": Fraction(3, 4),
    "prefill": Fraction(3, 20),
    "cached_prefill": Fraction(3, 200),
    "sample": Fraction(1, 2),
}
MILLION = 1000000


class ApprovalError(Exception):
    pass


class BudgetError(Exception):
    pass


class BudgetStop(Exception):
    pass


class BackendError(Exception):
    pass


_SECRETISH = re.compile(r"tml-[A-Za-z0-9_\-\.]+|[A-Za-z0-9_\-]{32,}|(?i:api[_-]?key)\s*[=:]\s*\S+")


_SECRET_VALUES = ()


def set_secret_values(values):
    """Registers exact strings (the service key) that redact removes by value
    before the pattern and the length cut, longest first. The caller reads the
    key, this module only holds what it is told to hide. An empty list clears it."""
    global _SECRET_VALUES
    _SECRET_VALUES = tuple(sorted({v for v in values if isinstance(v, str) and v}, key=len, reverse=True))


def redact(text):
    text = str(text)
    for value in _SECRET_VALUES:
        text = text.replace(value, "[REDACTED]")
    return _SECRETISH.sub("[REDACTED]", text)[:400]


def cost_usd(kind, tokens):
    if kind not in PRICES_PER_MILLION:
        raise BudgetError("unknown price kind %r" % (kind,))
    if not isinstance(tokens, int) or isinstance(tokens, bool) or tokens < 0:
        raise BudgetError("token count must be a non-negative integer")
    return PRICES_PER_MILLION[kind] * tokens / MILLION


def planned_cost(plan_tokens):
    """plan_tokens maps price kinds to token counts. Returns exact dollars."""
    return sum((cost_usd(k, n) for k, n in plan_tokens.items()), Fraction(0))


PLAN_KINDS = ("train", "prefill", "sample")


def require_plan(plan_tokens):
    """A run plan names training, prefill and sampling, each above zero."""
    if not isinstance(plan_tokens, dict) or set(plan_tokens) != set(PLAN_KINDS):
        raise BudgetError("the plan must give token counts for exactly: %s" % ", ".join(PLAN_KINDS))
    for kind in PLAN_KINDS:
        n = plan_tokens[kind]
        if not isinstance(n, int) or isinstance(n, bool) or n < 1:
            raise BudgetError("the %s count must be a positive integer" % kind)


def _refuse_float(text):
    raise ApprovalError("a float (%s) appears in the approvals file" % text)


Approval = namedtuple("Approval", "ceiling plan plan_id")


def load_approval(approvals_path, run_id):
    """The owner's approval for this run id: exact ceiling in dollars, plan
    name and plan fingerprint, or ApprovalError."""
    try:
        with open(approvals_path, "r", encoding="utf-8") as fh:
            data = json.load(fh, parse_float=_refuse_float, parse_constant=_refuse_float)
    except (OSError, ValueError):
        raise ApprovalError("the approvals file cannot be read")
    rows = data.get("approvals") if isinstance(data, dict) else None
    if not isinstance(rows, list):
        raise ApprovalError("the approvals file has no approvals list")
    matches = []
    for row in rows:
        if isinstance(row, dict) and row.get("run_id") == run_id:
            matches.append(row)
    if len(matches) > 1:
        raise ApprovalError("duplicate approval rows for run id %r" % (run_id,))
    if matches:
        row = matches[0]
        raw = row.get("ceiling_usd")
        if not isinstance(raw, str):
            raise ApprovalError("ceiling_usd must be a string such as \"5.00\"")
        try:
            ceiling = Fraction(raw)
        except (ValueError, ZeroDivisionError):
            raise ApprovalError("ceiling_usd is not a number")
        if ceiling <= 0:
            raise ApprovalError("ceiling_usd must be above zero")
        plan, plan_id = row.get("plan"), row.get("plan_id")
        if not isinstance(plan, str) or not plan or not isinstance(plan_id, str) or not plan_id:
            raise ApprovalError("the approval must name its plan and plan_id as non-empty strings")
        return Approval(ceiling, plan, plan_id)
    raise ApprovalError("run id %r is not approved" % (run_id,))


def acquire_lock(path):
    """An exclusive, non-blocking flock on the lock file. Returns the open
    descriptor, to be closed with release_lock. A second holder is refused."""
    try:
        fd = os.open(path, os.O_RDWR | os.O_CREAT, 0o600)
    except OSError:
        raise BudgetStop("the run lock cannot be opened, so no call is made")
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        os.close(fd)
        raise ApprovalError("another process holds this run: only one paid process may use a ledger at a time")
    return fd


def release_lock(fd):
    os.close(fd)               # closing the descriptor drops the flock


def _entry_cost(kind, tokens):
    """Dollars for a ledger entry, which may be negative (a refund)."""
    return PRICES_PER_MILLION[kind] * tokens / MILLION


class Ledger:
    """Append-only spend ledger for one run id, one JSON object per line.
    Lines of other run ids in the same file are skipped. Entries:
      start   a process began this run id under plan_id
      reserve tokens reserved before a call (written and fsynced first)
      adjust  signed token change after a call (a refund, or tokens over the reservation)"""

    def __init__(self, path, run_id):
        self.path, self.run_id = path, run_id

    def replay(self):
        """(spent, tokens by kind, number of starts, plan id of the first start)."""
        spent, tokens, starts, plan_id = Fraction(0), {k: 0 for k in PRICES_PER_MILLION}, 0, None
        if not os.path.exists(self.path):
            return spent, tokens, starts, plan_id
        with open(self.path, "rb") as fh:
            raw = fh.read()
        if raw and not raw.endswith(b"\n"):
            raise BudgetError("the spend ledger ends in a partial line: the owner must inspect it")
        for ln in raw.split(b"\n")[:-1]:
            try:
                row = json.loads(ln.decode("utf-8"), parse_float=_refuse_float, parse_constant=_refuse_float)
            except (ValueError, ApprovalError):
                raise BudgetError("the spend ledger holds a line that is not valid JSON without floats")
            if not isinstance(row, dict) or not isinstance(row.get("run_id"), str) or not isinstance(row.get("ev"), str):
                raise BudgetError("the spend ledger holds a malformed line")
            if row["run_id"] != self.run_id:
                continue
            if row["ev"] == "start":
                if starts == 0:
                    plan_id = row.get("plan_id")
                starts += 1
                continue
            n = row.get("tokens")
            if row["ev"] not in ("reserve", "adjust") or row.get("kind") not in PRICES_PER_MILLION \
                    or not isinstance(n, int) or isinstance(n, bool) or (row["ev"] == "reserve" and n < 0):
                raise BudgetError("the spend ledger holds a malformed entry")
            tokens[row["kind"]] += n
            spent += _entry_cost(row["kind"], n)
            if tokens[row["kind"]] < 0:
                raise BudgetError("the spend ledger refunds more tokens than it reserved")
        return spent, tokens, starts, plan_id

    def append(self, row):
        row = dict(row, run_id=self.run_id)
        line = (json.dumps(row, sort_keys=True, separators=(",", ":")) + "\n").encode("utf-8")
        try:
            with open(self.path, "ab") as fh:
                fh.write(line)
                fh.flush()
                os.fsync(fh.fileno())
        except OSError:
            raise BudgetStop("the spend ledger cannot be written, so no call is made")


class Meter:
    def __init__(self, ceiling, ledger=None, spent=Fraction(0), tokens=None):
        self.ceiling = Fraction(ceiling)
        self.spent = Fraction(spent)
        self.tokens = dict(tokens) if tokens is not None else {k: 0 for k in PRICES_PER_MILLION}
        self.ledger = ledger

    def _log(self, ev, kind, tokens):
        if self.ledger is not None:
            self.ledger.append({"ev": ev, "kind": kind, "tokens": tokens})

    def reserve(self, kind, tokens):
        """Counts the tokens, or raises BudgetStop before reaching the ceiling.
        With a ledger the reservation is on disk before this returns."""
        cost = cost_usd(kind, tokens)
        if self.spent + cost >= self.ceiling:
            raise BudgetStop("a call of %d %s tokens would reach the ceiling" % (tokens, kind))
        self._log("reserve", kind, tokens)
        self.spent += cost
        self.tokens[kind] += tokens

    def require_room(self, plan_tokens):
        """BudgetStop unless the whole of plan_tokens (an upper bound for some
        later calls) fits strictly under the ceiling, counting what is spent."""
        if self.spent + planned_cost(plan_tokens) >= self.ceiling:
            raise BudgetStop("the planned calls would reach the ceiling")

    def refund(self, kind, tokens):
        self._log("adjust", kind, -tokens)
        self.spent -= cost_usd(kind, tokens)
        self.tokens[kind] -= tokens

    def settle(self, kind, reserved, actual):
        """Replaces a reservation by what the service really used. More than
        reserved is counted in full, then the run stops at once: a service that
        returns more than it was asked for is faulty, and the next call could
        overrun again without limit."""
        if actual <= reserved:
            self.refund(kind, reserved - actual)
            return
        extra = actual - reserved
        self._log("adjust", kind, extra)
        self.spent += cost_usd(kind, extra)
        self.tokens[kind] += extra
        raise BudgetStop("the service returned %d %s tokens, more than the %d reserved" % (actual, kind, reserved))


def _guard(fn, *a, **kw):
    try:
        return fn(*a, **kw)
    except (BudgetStop, BudgetError, ApprovalError):
        raise
    except Exception as exc:  # the service library raises many types
        raise BackendError("%s: %s" % (type(exc).__name__, redact(exc))) from None


def make_datum(types_mod, prompt_ids, target_ids):
    """Loss on the target tokens only, as in the earlier scripts."""
    t = list(prompt_ids) + list(target_ids)
    w = [0] * len(prompt_ids) + [1] * len(target_ids)
    return types_mod.Datum(model_input=types_mod.ModelInput.from_ints(tokens=t[:-1]),
                           loss_fn_inputs=dict(weights=w[1:], target_tokens=t[1:]))


def no_retry_config(types_mod):
    """The library's RetryConfig with its whole-call retry loop switched off. A retry of a
    sampling call is a new request that the service bills again and the meter cannot see
    (README, "Parallel sampling"). The fakes carry their own RetryConfig on the types object."""
    cls = getattr(types_mod, "RetryConfig", None)
    if cls is None:
        from tinker.lib.retry_handler import RetryConfig as cls
    return cls(enable_retry_logic=False)


class TinkerRun:
    """sample_retries: False builds every sampling client with the library's retry loop
    switched off, so each billed sample is a call the meter reserved and a transient service
    error stops the run (a plan with a window above 1 does this, see PREREG.md). True keeps
    the library's own retries, as the first pilot ran."""

    def __init__(self, run_id, approvals_path, plan_tokens, plan_name, plan_id, service=None, types_mod=None,
                 resume=False, sample_retries=True):
        self.lock_fd = None
        if not isinstance(sample_retries, bool):
            raise BackendError("sample_retries must be a boolean")
        self.sample_retries = sample_retries
        approval = load_approval(approvals_path, run_id)            # (a)
        if approval.plan != plan_name or approval.plan_id != plan_id:
            raise ApprovalError("run id %r is approved for another plan than the one given" % (run_id,))
        require_plan(plan_tokens)                                   # (b)
        budget = planned_cost(plan_tokens)
        approvals_path = os.path.realpath(approvals_path)
        ledger_path = approvals_path + ".spend.jsonl"
        self.lock_fd = acquire_lock(ledger_path + ".lock")
        try:
            ledger = Ledger(ledger_path, run_id)
            spent, tokens, starts, first_plan = ledger.replay()
            if starts and not resume:
                raise ApprovalError("run id %r already started: a restart needs resume=True, and runs the plan "
                                    "again from the start" % (run_id,))
            if starts and first_plan != plan_id:
                raise ApprovalError("run id %r was started under a different plan" % (run_id,))
            if not budget < approval.ceiling - spent:
                raise BudgetError("planned cost %s is not under the ceiling %s less the %s already spent"
                                  % (budget, approval.ceiling, spent))
            self.run_id, self.budget, self.plan_id, self.plan_name = run_id, budget, plan_id, plan_name
            self.meter = Meter(approval.ceiling, ledger, spent, tokens)
            self.service = service if service is not None else _real_service()
            self.types = types_mod if types_mod is not None else _real_types()
            ledger.append({"ev": "start", "plan_id": plan_id})
        except BaseException:
            self.close()
            raise
        self.clients = {}
        self.checkpoints = {}
        self.steps = {}        # label -> training steps taken
        self.issued = []       # every sampler this run handed out

    def close(self):
        """Releases the run lock. A closed run must not be used again."""
        if self.lock_fd is not None:
            release_lock(self.lock_fd)
            self.lock_fd = None

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()

    def _require_open(self):
        if self.lock_fd is None:
            raise BackendError("run is closed")

    def start_arm(self, label, rank=8, seed=0, train_mlp=True, train_attn=True, train_unembed=True):
        self._require_open()
        if label in self.clients:
            raise BackendError("arm %r already has a training client" % (label,))
        # the library returns a future of the client, and the client is its result
        self.clients[label] = _guard(lambda: self.service.create_lora_training_client(
            base_model=MODEL_ID, rank=rank, seed=seed, train_mlp=train_mlp, train_attn=train_attn,
            train_unembed=train_unembed).result())

    def train_step(self, label, datums, learning_rate):
        self._require_open()
        # a datum drops the last token of the sequence from its input, but the
        # service bills the whole sequence
        tokens = sum(d.model_input.length + 1 for d in datums)
        self.meter.reserve("train", tokens)
        client = self.clients[label]
        fb = _guard(client.forward_backward, datums, "cross_entropy")
        op = _guard(client.optim_step, self.types.AdamParams(learning_rate=learning_rate))
        _guard(fb.result)
        _guard(op.result)
        self.steps[label] = self.steps.get(label, 0) + 1

    def checkpoint_sampler(self, label):
        """The one saved checkpoint of this arm, as a sampling client."""
        self._require_open()
        if self.checkpoints.get(label, 0) >= 1:
            raise BackendError("arm %r already saved its one checkpoint" % (label,))
        self.checkpoints[label] = self.checkpoints.get(label, 0) + 1
        sampler = _guard(lambda: self.clients[label].save_weights_and_get_sampling_client(
            retry_config=self._retry_config()).result())
        source, ident = sampler_identifier(sampler)
        self._refuse_reuse(sampler, source, ident)
        self.issued.append({"model": "adapter", "label": label, "steps": self.steps.get(label, 0),
                            "sampler_source": source, "sampler_id": ident, "sampler": sampler})
        return sampler

    def base_sampler(self):
        self._require_open()
        sampler = _guard(lambda: self.service.create_sampling_client(
            base_model=MODEL_ID, retry_config=self._retry_config()).result())
        for e in self.issued:
            if e["sampler"] is sampler and e["model"] == "untrained":
                return sampler
        source, ident = sampler_identifier(sampler)
        self._refuse_reuse(sampler, source, ident)
        self.issued.append({"model": "untrained", "sampler": sampler, "sampler_source": source,
                            "sampler_id": ident})
        return sampler

    def _retry_config(self):
        """The retry_config of the two client calls that make a sampling client. None is the
        library's default (its own retries on), the same as leaving the argument out."""
        return None if self.sample_retries else no_retry_config(self.types)

    def _refuse_reuse(self, sampler, source, ident):
        for e in self.issued:
            if e["sampler"] is sampler or (source == "handle" and e["sampler_source"] == "handle"
                                           and e["sampler_id"] == ident):
                raise BackendError("the service gave the same sampler for two models")

    def binding(self, sampler):
        """What this run knows about a sampler object: {"model": "untrained"}, or
        for an adapter its label, the steps taken when the checkpoint was
        saved, and the sampler source and id. Refuses a sampler this run did
        not issue."""
        for e in self.issued:
            if e["sampler"] is sampler:
                if e["model"] == "untrained":
                    return {"model": "untrained"}
                return {k: e[k] for k in ("model", "label", "steps", "sampler_source", "sampler_id")}
        raise BackendError("the sampler was not issued by this run")


def sampler_identifier(sampler):
    """(source, id) of a sampling client: ("handle", SHA-256 of get_sampler_handle()),
    or ("object", "") when the client has no handle or it fails."""
    try:
        handle = sampler.get_sampler_handle()
    except Exception:  # an identifier is a convenience, never a reason to lose a paid run
        return "object", ""
    if not isinstance(handle, str) or not handle:
        return "object", ""
    return "handle", hashlib.sha256(handle.encode("utf-8")).hexdigest()


class TinkerResponder:
    """Evaluation responder: samples one reply with at most `cap` answer tokens
    (plus the end marker), and counts prompt and returned tokens against the
    meter. codec is a codec.Codec: prompts carry real special tokens and end
    with the forced opening of the model's turn, so the sample is the answer
    block's content, and sampling stops on the end marker.
    last_returned: the ids of every sequence the service returned for the latest
    call (None before the service answers), set before the meter settles so a
    call that raises afterwards still has its ids; reached: True once the
    request was handed to the service. Both are reset at the start of each call.
    stats: calls; accepted (the service answered the forced-opening prompt with
    one sequence of ids); new_block (replies that hold a marker id, such as a
    new thinking block); cut."""

    def __init__(self, run, sampler, codec, cap):
        self.run, self.sampler, self.codec, self.cap = run, sampler, codec, cap
        self.stats = {"calls": 0, "accepted": 0, "new_block": 0, "cut": 0}
        self.last_returned, self.reached = None, False

    def __call__(self, view):
        self.last_returned, self.reached = None, False
        self.run._require_open()
        ids = self.codec.prompt_ids(view.messages)
        limit = self.cap + codec_mod.REPLY_OVERHEAD    # the reply and the end marker
        meter = self.run.meter
        meter.require_room({"train": 0, "prefill": len(ids), "sample": limit})
        meter.reserve("prefill", len(ids))
        meter.reserve("sample", limit)                 # upper bound, settled below
        types = self.run.types
        self.reached = True
        resp = _guard(lambda: self.sampler.sample(
            prompt=types.ModelInput.from_ints(tokens=ids), num_samples=1,
            sampling_params=types.SamplingParams(max_tokens=limit, temperature=0.0,
                                                 stop=self.codec.stop_ids())).result())
        seqs = resp.sequences
        self.last_returned = [list(sq.tokens) for sq in seqs]
        # every returned token is billed, so the reservation is settled against all sequences
        # before a wrong sequence count is refused
        used = sum(len(q) for q in self.last_returned)
        if len(seqs) != 1:
            meter.settle("sample", limit, used)
            raise BackendError("the service returned %d sequences for one sample" % len(seqs))
        out = self.last_returned[0]
        meter.settle("sample", limit, used)            # counted as returned, even over the limit
        text, count, was_cut = self.codec.reply(out, self.cap)
        self.stats["calls"] += 1
        self.stats["accepted"] += 1
        self.stats["new_block"] += 1 if self.codec.opens_new_block(out) else 0
        self.stats["cut"] += 1 if was_cut else 0
        return text, count, was_cut                    # a cut reply is a format break (evaluate.py)


MAX_WINDOW = 64        # choice: the largest window a plan may name


def check_window(window):
    """The window of a plan: how many sampling calls may be in flight at once."""
    if not isinstance(window, int) or isinstance(window, bool) or not 1 <= window <= MAX_WINDOW:
        raise BackendError("the window must be an integer from 1 to %d" % MAX_WINDOW)
    return window


class _Flight:
    """One sampling call that was sent: its position among the planned views,
    the sample limit it reserved, and the pending future the library returned."""

    def __init__(self, index, limit, future):
        self.index, self.limit, self.future = index, limit, future
        self.settled = False


class WindowedResponder(TinkerResponder):
    """Evaluation responder that keeps up to `window` sampling calls in flight.

    It is made for one evaluation: `views` are the views of its episodes, in
    the order the evaluation will ask for them (the locked evaluation asks for
    one reply at a time, in order, and cannot be changed). When the evaluation
    asks for reply i, the responder first sends calls until `window` are in
    flight or every view is sent, then waits for call i only, settles it and
    hands it back. Replies leave in episode order whatever order the service
    answers in, and each is read from its own future, so the replies do not
    depend on the window or on the service's timing (sampling is greedy and
    every prompt is independent).

    The library starts a request when sample() is called and returns a pending
    future (see README, "Parallel sampling"), so a window of pending futures is
    enough and no thread is used.

    Spend safety, in this order:
      - a call is reserved (prefill, then the sample limit) in the ledger,
        fsynced, before it is sent. The meter counts every reservation until it
        is settled, so the ceiling check before a send already counts every call
        in flight.
      - on any error (a send that fails, a service failure, a reply over its
        limit, the budget stop) the calls already sent are awaited and settled
        before the error is raised, so the ledger holds what they used. Calls
        that are not delivered to the evaluation are listed in `orphans`.
      - a reply with more tokens than reserved is counted in full by the meter,
        the calls in flight are settled, and then the run stops.
      - a process killed with calls in flight leaves their reservations in the
        ledger, and a restart counts them as spent (the full limit each).
      - KeyboardInterrupt (which the runner also raises for SIGTERM and SIGHUP) is not caught
        here, and the driver's finally block calls finish(), so an interrupt waits for every
        call in flight and settles it. That can take as long as the slowest call, with no
        timeout of its own when the library's retries are off. A second interrupt during the
        wait leaves the calls not yet settled at their full reservation (an upper bound). An
        oversize reply found while the calls are drained raises BudgetStop in place of the
        interrupt.
    `finish()` settles whatever is still in flight and is called by the driver
    when an evaluation ends for any reason.
    With every reply oversize, up to `window` replies can be in flight when the first
    one is read, so the spend past the ceiling is the sum of the excess of up to `window`
    replies, each without an upper limit.

    A window of 1 sends, waits and settles one call at a time, so its ledger
    rows, replies and stats are those of TinkerResponder (a test compares them).
    max_in_flight is the largest number of calls sent and not yet handed back.
    """

    def __init__(self, run, sampler, codec, cap, views, window):
        super().__init__(run, sampler, codec, cap)
        self.window = check_window(window)
        self.views = list(views)
        self.sent = self.delivered = 0
        self.pending = deque()
        self.attempted = set()
        self.returned_ids = {}
        self.collect_failed = set()
        self.failed_send = None    # index of a look-ahead call whose send failed (it has no reply to log)
        self.orphans = []
        self.max_in_flight = 0
        self.stopped = False

    def _send(self, index):
        self.run._require_open()
        ids = self.codec.prompt_ids(self.views[index].messages)
        limit = codec_mod.REPLY_OVERHEAD + self.cap    # the reply and the end marker
        self.run.meter.require_room({"train": 0, "prefill": len(ids), "sample": limit})
        self.run.meter.reserve("prefill", len(ids))    # both reservations are on disk before the call is made
        self.run.meter.reserve("sample", limit)        # upper bound, settled when the reply is read
        types = self.run.types
        self.attempted.add(index)
        try:
            future = _guard(lambda: self.sampler.sample(
                prompt=types.ModelInput.from_ints(tokens=ids), num_samples=1,
                sampling_params=types.SamplingParams(max_tokens=limit, temperature=0.0,
                                                     stop=self.codec.stop_ids())))
        except BaseException:
            self.failed_send = index
            raise
        self.pending.append(_Flight(index, limit, future))
        self.sent += 1
        self.max_in_flight = max(self.max_in_flight, len(self.pending))

    def _top_up(self):
        while self.sent < len(self.views) and len(self.pending) < self.window:
            self._send(self.sent)

    def _collect(self, flight):
        """Waits for one call and settles it. Returns the ids of its one sequence."""
        resp = _guard(flight.future.result)
        self.returned_ids[flight.index] = [list(sq.tokens) for sq in resp.sequences]
        got = self.returned_ids[flight.index]
        used = sum(len(q) for q in got)                # every returned token is billed
        self.run.meter.settle("sample", flight.limit, used)       # counted as returned, even over the limit
        flight.settled = True
        if len(got) != 1:
            raise BackendError("the service returned %d sequences for one sample" % len(got))
        return got[0]

    def _settle_all(self, first=None):
        """Waits for and settles every call in flight. Returns the first error,
        the one given or the first found here. Calls that cannot be delivered are listed as orphans."""
        while self.pending:
            flight = self.pending.popleft()
            try:
                self._collect(flight)
            except Exception as exc:
                self.collect_failed.add(flight.index)
                first = first or exc
            self.orphans.append({"index": flight.index, "returned": self.returned_ids.get(flight.index)})
        return first

    def _fail(self, exc, index):
        """Settles the calls in flight and raises the first error. The head call (the reply
        asked for) is logged as raised when its own call failed or was already read. When it
        was still waiting in the window and came back whole, because something else failed
        (a look-ahead send, the check of the view), it is listed as an orphan, paid for and
        not handed back."""
        self.stopped = True
        head_waiting = any(f.index == index for f in self.pending)
        err = self._settle_all(exc)
        if index == self.failed_send:
            self.failed_send = None                    # the head's own send: logged as raised below
        if head_waiting and index in self.returned_ids and index not in self.collect_failed:
            self.last_returned, self.reached = None, False
        else:
            self.last_returned = self.returned_ids.get(index)
            self.reached = index in self.attempted
            self.orphans = [o for o in self.orphans if o["index"] != index]
        raise err

    def finish(self):
        """Settles every call still in flight. Raises the first error found, so
        an oversize reply is not lost. Does nothing when no call is in flight."""
        self.stopped = True
        err = self._settle_all()
        if err is not None:
            raise err

    def __call__(self, view):
        self.last_returned, self.reached, self.orphans = None, False, []
        if self.stopped:
            raise BackendError("this responder stopped after an error or at the end of its evaluation")
        i = self.delivered
        flight = None
        try:
            if i >= len(self.views):
                raise BackendError("more replies were asked for than the evaluation has episodes")
            want = self.views[i]
            if view.arm != want.arm or view.messages != want.messages:
                raise BackendError("the reply asked for is not the next planned episode")
            self._top_up()
            flight = self.pending.popleft()                # the call of episode i: calls are sent in episode order
            out = self._collect(flight)
            self.last_returned, self.reached = self.returned_ids[i], True
            reply = self.codec.reply(out, self.cap)
        except KeyboardInterrupt:
            if flight is not None:
                if not flight.settled:
                    self.pending.appendleft(flight)
                else:
                    self.last_returned, self.reached = self.returned_ids.get(i), True
            raise
        except Exception as exc:
            self._fail(exc, i)
        self.delivered += 1
        for key, add in (("calls", 1), ("accepted", 1), ("new_block", int(self.codec.opens_new_block(out))),
                         ("cut", int(reply[2]))):
            self.stats[key] += add
        return reply                                   # (text, count, cut): a cut reply is a format break


def _real_service():
    import tinker  # only here; the library finds its own credentials
    return _guard(tinker.ServiceClient)


def _real_types():
    from tinker import types
    return types


def real_tokenizer():
    """The tokenizer carried by tml_renderers (unverified for Mini, see README).
    It has encode_ordinary, encode_special and decode, as codec.Codec needs."""
    from tml_renderers import renderers
    tk = renderers.Inkling2().tokenizer
    return tk() if callable(tk) else tk
