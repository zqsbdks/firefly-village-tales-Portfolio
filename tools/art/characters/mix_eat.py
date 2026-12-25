# -*- coding: utf-8 -*-
"""把 capture_hero_eat.gd 记下的吃喝时间混成音轨（2026-11-13，美术会话）。
和游戏里 farm.gd 一样：bite 那一刻放一次 eat_bite（一个音效里就是嚼三下 / 喝三口），吃的 swallow 放 swallow，
“打中”（done）那一刻放 eat_done。读 .test_runs/hero_eat_video/cues.json 和导出的 wav，写出 eat.wav（和视频一样长）。
用法：uv run --offline --with numpy python -X utf8 tools/art/characters/mix_eat.py
"""
import json
import wave
from pathlib import Path

import numpy as np

D = Path(__file__).resolve().parents[3] / ".test_runs/hero_eat_video"


def read(path):
    with wave.open(str(path)) as w:
        rate, ch, width = w.getframerate(), w.getnchannels(), w.getsampwidth()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype={1: np.int8, 2: np.int16}[width]).astype(np.float32)
    data = data.reshape(-1, ch).mean(1) if ch > 1 else data
    return rate, data / (127.0 if width == 1 else 32767.0)


info = json.loads((D / "cues.json").read_text(encoding="utf-8"))
pick = {("eat", "bite"): "bite_soft_0", ("drink", "bite"): "bite_drink_0", ("eat", "swallow"): "swallow_0",
        ("eat", "done"): "eat_done", ("drink", "done"): "eat_done"}
rate = 44100
total = int(info["frames"] / info["fps"] * rate) + rate
out = np.zeros(total, np.float32)
for c in info["cues"]:
    name = pick.get((c["kind"], c["cue"]))
    if not name:
        continue
    r, data = read(D / (name + ".wav"))
    if r != rate:
        data = np.interp(np.arange(0, len(data), r / rate), np.arange(len(data)), data)
    i = int(c["t"] * rate)
    out[i:i + len(data)] += data[: max(0, total - i)]
out = np.clip(out / max(1.0, np.abs(out).max() / 0.9), -1, 1)
with wave.open(str(D / "eat.wav"), "w") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(rate)
    w.writeframes((out * 32767).astype(np.int16).tobytes())
print("音效", [(c["kind"], c["cue"], round(c["t"], 2)) for c in info["cues"]])
