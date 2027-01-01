"""POSIX workers for trusted evaluators and bounded, opt-in text mutations."""
from __future__ import annotations

import json
import multiprocessing as mp
import os
import signal
import subprocess
import tempfile
import time
from contextlib import suppress
from dataclasses import dataclass
from hashlib import sha256
from selectors import DefaultSelector, EVENT_READ

from .engine import canonical, cascade, _load

LIMIT = 1 << 20


def _worker(domain, genome, out):
    os.setsid()
    try:
        data = canonical(cascade(domain, genome))
        if len(data) > LIMIT:
            raise ValueError("trace exceeds limit")
    except Exception as exc:
        data = canonical([dict(ok=False, kind="worker_error",
                               error=type(exc).__name__, detail=str(exc)[:512])])
    out.write(data)
    out.flush()


def _stop_group(pid):
    with suppress(ProcessLookupError):
        os.killpg(pid, signal.SIGKILL)


def isolated(domain, genome, timeout):
    """One process per evaluation. Use in a single-threaded POSIX host."""
    ctx = mp.get_context("fork")
    with tempfile.TemporaryFile() as out:
        proc = ctx.Process(target=_worker, args=(domain, genome, out))
        proc.start()
        try:
            proc.join(timeout)
            if proc.is_alive():
                _stop_group(proc.pid)
                proc.kill()
                proc.join()
                return [dict(ok=False, kind="timeout", milliseconds=round(1000*timeout))]
            if proc.exitcode:
                return [dict(ok=False, kind="worker_exit", status=proc.exitcode)]
            out.seek(0)
            data = out.read(LIMIT+1)
            if not data or len(data) > LIMIT:
                return [dict(ok=False, kind="worker_exit", status=0)]
            return _load(data)
        finally:
            _stop_group(proc.pid)
            if proc.is_alive():
                proc.kill()
                proc.join()
            proc.close()


def _invoke(argv, request, timeout):
    if len(request) > LIMIT or not argv or timeout <= 0:
        raise ValueError("invalid command, timeout or request size")
    deadline = time.monotonic()+timeout
    with tempfile.TemporaryFile() as inp, DefaultSelector() as poll:
        inp.write(request)
        inp.seek(0)
        with subprocess.Popen(argv, stdin=inp, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                              start_new_session=True) as proc:
            poll.register(proc.stdout, EVENT_READ)
            buf = bytearray()
            try:
                while poll.select(max(0, deadline-time.monotonic())):
                    block = os.read(proc.stdout.fileno(), 65536)
                    if not block:
                        if proc.wait(timeout=max(0, deadline-time.monotonic())) != 0:
                            raise ValueError("mutator failed")
                        return json.loads(buf)
                    buf.extend(block)
                    if len(buf) > LIMIT:
                        raise ValueError("reply exceeds limit")
                raise TimeoutError("mutator deadline")
            except subprocess.TimeoutExpired as exc:
                raise TimeoutError("mutator deadline") from exc
            finally:
                _stop_group(proc.pid)


def apply_edit(text, reply, allow_rewrite=False):
    """Apply one unique, literal, parent-bound edit. Reject ambiguous replies."""
    base = sha256(text.encode()).hexdigest()
    if not isinstance(reply, dict) or reply.get("base") != base:
        raise ValueError("stale base")
    if set(reply) == {"base", "search", "replace"}:
        old, new = reply["search"], reply["replace"]
        if not isinstance(old, str) or not old or not isinstance(new, str):
            raise ValueError("invalid replacement")
        if text.find(old) < 0 or text.find(old) != text.rfind(old):
            raise ValueError("missing or ambiguous target")
        result = text.replace(old, new, 1)
    elif allow_rewrite and set(reply) == {"base", "rewrite"}:
        result = reply["rewrite"]
    else:
        raise ValueError("invalid edit mode")
    if not isinstance(result, str) or result == text or len(result.encode()) > LIMIT:
        raise ValueError("invalid result")
    return result


@dataclass(frozen=True)
class CommandMutator:
    """Contract: one JSON object on standard input and one reply on standard output."""
    argv: tuple[str, ...]
    encoding: str = "integers"
    timeout: float = 10
    allow_rewrite: bool = False

    def __call__(self, parent, feedback, rng):
        if self.encoding == "integers":
            text = canonical(parent).decode()
        elif self.encoding == "utf8":
            text = bytes(parent).decode()
        else:
            raise ValueError("unknown encoding")
        request = dict(text=text, base=sha256(text.encode()).hexdigest(),
                       feedback=feedback, seed=rng.getrandbits(63), rewrite=self.allow_rewrite)
        reply = _invoke(self.argv, canonical(request), self.timeout)
        result = apply_edit(text, reply, self.allow_rewrite)
        if self.encoding == "utf8":
            return tuple(result.encode())
        values = json.loads(result)
        if type(values) is not list or any(type(x) is not int for x in values):
            raise ValueError("integer genome required")
        if tuple(values) == parent:
            raise ValueError("unchanged genome")
        return tuple(values)
