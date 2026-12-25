# -*- coding: utf-8 -*-
"""把 capture_hero_walk_sound.gd 记下的脚步时间混成音轨（2026-11-12，美术会话）。
读 .test_runs/hero_walk_video/steps.json 和导出的 stp_grass_<l|r>_<0～2>.wav，左右脚交替、三个变体轮流，
跑步时音量提高一点（游戏里 audio_manager.foot_step 跑步 +1.5 dB），写出 steps.wav（和视频一样长）。
用法：uv run --offline --with numpy python -X utf8 tools/art/characters/mix_steps.py
"""
import json
import wave
from pathlib import Path

import numpy as np

D = Path(__file__).resolve().parents[3] / ".test_runs/hero_walk_video"


def read(path):
    with wave.open(str(path)) as w:
        rate, ch, width = w.getframerate(), w.getnchannels(), w.getsampwidth()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype={1: np.int8, 2: np.int16}[width]).astype(np.float32)
    data = data.reshape(-1, ch).mean(1) if ch > 1 else data
    return rate, data / (127.0 if width == 1 else 32767.0)


info = json.loads((D / "steps.json").read_text(encoding="utf-8"))
sounds = {}
for side in "lr":
    for k in range(3):
        p = D / ("stp_grass_%s_%d.wav" % (side, k))
        if p.exists():
            sounds.setdefault(side, []).append(read(p))
rate = next(iter(sounds.values()))[0][0]
total = int(info["frames"] / info["fps"] * rate) + rate
out = np.zeros(total, np.float32)
count = {"l": 0, "r": 0}
for s in info["steps"]:
    choices = sounds[s["side"]]
    r, data = choices[count[s["side"]] % len(choices)]
    count[s["side"]] += 1
    if r != rate:
        data = np.interp(np.arange(0, len(data), r / rate), np.arange(len(data)), data)
    gain = 10 ** (1.5 / 20) if s["run"] else 1.0
    i = int(s["t"] * rate)
    out[i:i + len(data)] += data[: max(0, total - i)] * gain
out = np.clip(out / max(1.0, np.abs(out).max() / 0.9), -1, 1)
with wave.open(str(D / "steps.wav"), "w") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(rate)
    w.writeframes((out * 32767).astype(np.int16).tobytes())
print("步数", len(info["steps"]), "采样率", rate)
