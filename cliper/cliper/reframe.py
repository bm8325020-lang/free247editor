"""Reframe: smooth crop path for 9:16 and ffmpeg filter construction for each output aspect."""
from __future__ import annotations

import numpy as np

DEAD_ZONE = 0.06        # if the subject moves less than this (frame widths), hold a static crop
MAX_PAN = 0.35          # max pan speed, frame widths per second
KEY_STEP = 0.25         # keyframe spacing of the piecewise-linear crop expression (s)


def _even(v: float) -> int:
    return max(2, int(v) // 2 * 2)


def crop_path(samples: list[list[float]], clip_start: float, clip_dur: float, crop_frac: float) -> list[tuple[float, float]]:
    """samples: [[t_abs, x_center, motion], ...] → [(t_rel, x_center)] smoothed, velocity-limited, clamped."""
    lo, hi = crop_frac / 2, 1 - crop_frac / 2
    pts = [(s[0] - clip_start, s[1]) for s in samples if clip_start - 0.6 <= s[0] <= clip_start + clip_dur + 0.6]
    if not pts:
        near = min(samples, key=lambda s: abs(s[0] - clip_start), default=None)
        x = near[1] if near else 0.5
        return [(0.0, float(np.clip(x, lo, hi)))]
    t = np.array([p[0] for p in pts])
    x = np.array([p[1] for p in pts])
    grid = np.arange(0.0, clip_dur + KEY_STEP, KEY_STEP)
    # Gaussian-weighted smoothing (sigma 0.5 s) evaluated on the keyframe grid.
    w = np.exp(-((grid[:, None] - t[None, :]) ** 2) / (2 * 0.5 ** 2)) + 1e-9
    xs = (w * x[None, :]).sum(axis=1) / w.sum(axis=1)
    if xs.max() - xs.min() < DEAD_ZONE:
        return [(0.0, float(np.clip(np.median(xs), lo, hi)))]
    max_step = MAX_PAN * KEY_STEP
    for i in range(1, len(xs)):
        xs[i] = xs[i - 1] + np.clip(xs[i] - xs[i - 1], -max_step, max_step)
    xs = np.clip(xs, lo, hi)
    return [(float(a), float(b)) for a, b in zip(grid, xs)]


def _piecewise_expr(keys: list[tuple[float, int]]) -> str:
    if len(keys) == 1:
        return str(keys[0][1])
    expr = str(keys[-1][1])
    for (t0, x0), (t1, x1) in reversed(list(zip(keys[:-1], keys[1:]))):
        seg = f"{x0}+({x1 - x0})*(t-{t0:.3f})/{t1 - t0:.3f}" if x1 != x0 else str(x0)
        expr = f"if(lt(t,{t1:.3f}),{seg},{expr})"
    return expr


def video_filter(aspect: str, out_w: int, out_h: int, src_w: int, src_h: int, sar: float,
                 mode: str, path: list[tuple[float, float]]) -> str:
    """Filter chain (input [0:v] already PTS-reset, pre speed change) → yuv420p out_w x out_h."""
    pre = []
    if abs(sar - 1.0) > 1e-3:
        pre.append(f"scale={_even(src_w * sar)}:{src_h},setsar=1")
        src_w = _even(src_w * sar)
    src_ar, out_ar = src_w / src_h, out_w / out_h
    fit_blur = (
        "split=2[bgsrc][fgsrc];"
        f"[bgsrc]scale={out_w}:{out_h}:force_original_aspect_ratio=increase,crop={out_w}:{out_h},"
        f"boxblur=luma_radius=30:luma_power=2,eq=brightness=-0.10:saturation=1.1[bg];"
        f"[fgsrc]scale={out_w}:{out_h}:force_original_aspect_ratio=decrease:flags=lanczos,setsar=1[fg];"
        "[bg][fg]overlay=(W-w)/2:(H-h)/2"
    )
    if abs(src_ar - out_ar) < 0.01:
        chain = f"scale={out_w}:{out_h}:flags=lanczos"
    elif mode == "blur" or (aspect == "9:16" and src_ar < out_ar) or (aspect == "16:9" and src_ar < out_ar):
        chain = fit_blur
    else:
        # Crop to output aspect (9:16 from wide footage, or 16:9 from ultra-wide).
        cw = _even(src_h * out_ar)
        if mode == "center" or not path:
            x = f"{(src_w - cw) // 2}"
        else:
            keys = [(t, int(round(min(max(xc * src_w - cw / 2, 0), src_w - cw)))) for t, xc in path]
            # drop collinear-ish duplicate values to keep the expression short
            slim = [keys[0]] + [k for i, k in enumerate(keys[1:-1], 1) if not (keys[i - 1][1] == k[1] == keys[i + 1][1])]
            if len(keys) > 1:
                slim.append(keys[-1])
            x = f"'{_piecewise_expr(slim)}'"
        chain = f"crop={cw}:{src_h}:{x}:0,scale={out_w}:{out_h}:flags=lanczos"
    return ",".join(pre + [chain]) if pre else chain


def crop_fraction(src_w: int, src_h: int, sar: float, aspect: str) -> float:
    out_ar = 9 / 16 if aspect == "9:16" else 16 / 9
    return min(1.0, (src_h * out_ar) / (src_w * sar))
