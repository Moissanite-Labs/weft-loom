#!/usr/bin/env python3
"""ASTRA-3 multi-lane differentiable modules (PyTorch).

  SpinorFlowCore  : compact causal dynamical core with signed-loxodromic positional
                    encoding (rate=0 => RoPE/vanilla; rate=0.12 => SpinorFlow) and an
                    optional damped inertial-spin-wave readout.
  WienerWhitening : explicit diagonal medium-noise inversion / whitening between lanes
                    (PI #56), O(D) cost, zero dense matmuls.
  Router          : learned task-type routing gate that dispatches typed structured
                    inputs to the deterministic graph coprocessor lane.

The deterministic graph coprocessor (exact BFS / group composition / rational DAG /
copy) lives in astra3_tasks.py and is combined at the harness level.
"""
from __future__ import annotations

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F


def rot(x: torch.Tensor, z: torch.Tensor) -> torch.Tensor:
    """Complex rotation of a real D-vector field by a complex factor z[..., D/2]."""
    D = x.shape[-1]
    xc = torch.view_as_complex(x.reshape(*x.shape[:-1], D // 2, 2).contiguous())
    yc = xc * z
    return torch.view_as_real(yc).reshape(*x.shape)


def loxodromic_ops(L: int, D: int, rate: float = 0.0, wave: bool = False, device: str = "cpu"):
    """Return (z_conj, 1/z, w) matching the verified C17 `op()`.

    z = exp(j * (-rate + 1j * 10000^{-2m/D})) ; w = damped inertial-spin-wave readout
    (one-hot at the query position when wave=False).
    """
    j = torch.arange(L, dtype=torch.float32, device=device)
    half = D // 2
    freqs = 10000.0 ** (-torch.arange(half, dtype=torch.float32, device=device) * 2.0 / D)
    z = torch.exp(j[:, None] * (-rate + 1j * freqs[None, :]))
    e = torch.zeros(L, dtype=torch.float32, device=device)
    e[-1] = 1.0
    if not wave:
        return z.conj(), 1.0 / z, e
    u = e.clone()
    v = e.clone()
    B = (torch.eye(L, device=device)[1:] - torch.eye(L, device=device)[:-1])
    lap = B.t() @ B
    for _ in range(L - 1):
        v, u = u, (2.0 * u - 0.64 * (lap @ u) - 0.95 * v) / 1.05
    w = (e + u) / 2.0
    return z.conj(), 1.0 / z, w


class SpinorFlowCore(nn.Module):
    """One causal attention block + residual tanh FFN (compact dynamical core)."""

    def __init__(self, D: int = 64, C: int = 2, rate: float = 0.12, wave: bool = False):
        super().__init__()
        self.D = D
        self.C = C
        self.rate = rate
        self.wave = wave
        self.E = nn.Linear(26, D, bias=False)
        self.U = nn.Linear(D, D, bias=False)
        self.K = nn.Linear(D, D, bias=False)
        self.V = nn.Linear(D, D, bias=False)
        self.F = nn.Linear(D, D, bias=False)
        self.O = nn.Linear(D, C, bias=False)
        self.reset_parameters()

    def reset_parameters(self):
        for m in (self.E, self.U, self.K, self.V, self.F, self.O):
            std = 1.0 / (m.weight.shape[0] ** 0.5)
            nn.init.normal_(m.weight, std=std)

    def hidden(self, x: torch.Tensor, device: str) -> torch.Tensor:
        B, L, _ = x.shape
        a, b, w = loxodromic_ops(L, self.D, self.rate, self.wave, device)
        h = torch.tanh(self.E(x))
        q = rot(h @ self.U.weight.t(), a)
        k = rot(h @ self.K.weight.t(), b)
        v = h @ self.V.weight.t()
        s = q @ k.transpose(-1, -2) / (self.D ** 0.5)
        mask = torch.triu(torch.ones(L, L, device=device), diagonal=1) * 1e8
        A = F.softmax(s - mask, dim=-1)
        r = h + A @ v
        f = torch.tanh(r @ self.F.weight.t())
        g = torch.einsum("l,bld->bd", w, r + f)
        return g

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        device = x.device
        g = self.hidden(x, str(device))
        return g @ self.O.weight.t()


class WienerWhitening(nn.Module):
    """Diagonal Wiener-Schur medium inversion (PI #56): h_i -> h_i * s_i^2/(s_i^2+n_i^2).

    Calibrated once on training features; O(D) per token, no dense matmuls.
    """

    def __init__(self, D: int):
        super().__init__()
        self.D = D
        self.register_buffer("gain", torch.ones(D))
        self.register_buffer("calibrated", torch.tensor(0.0))

    def calibrate(self, feats: torch.Tensor, noise_floor: float = 0.05):
        var = feats.var(dim=0)  # signal variance per channel
        noise = noise_floor * torch.ones_like(var)
        self.gain = (var / (var + noise)).clamp(0.0, 1.0)
        self.calibrated = torch.tensor(1.0)

    def forward(self, h: torch.Tensor) -> torch.Tensor:
        if float(self.calibrated) == 0.0:
            return h
        return h * self.gain


class Router(nn.Module):
    """Learned task-type routing gate on pooled input features -> (n_tasks+1) logits."""

    def __init__(self, n_tasks: int, hid: int = 32):
        super().__init__()
        self.pool = nn.Linear(26, hid, bias=False)
        self.head = nn.Linear(hid, n_tasks + 1, bias=False)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        feat = x.mean(dim=1)
        return self.head(torch.tanh(self.pool(feat)))
