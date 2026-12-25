"""斗虫画面录像的后处理（2026-11-09）：Godot --write-movie 录出的 AVI（MJPEG＋PCM 声音）转成 MP4（H.264＋AAC），或抽几帧拼成一张总览图自查。
要 PyAV 和 Pillow（本机 ComfyUI 自带的 Python 里有：F:/AI-Tools/ComfyUI/python_embeded/python.exe -I 本脚本 ...）。
用法：
  python battle_show_video.py mp4 <输入.avi> <输出.mp4>
  python battle_show_video.py sheet <输入.avi> <输出.png> <秒> [<秒> ...]   每格 480×270，四列
"""
import sys
import av
from PIL import Image, ImageDraw


def to_mp4(src, dst):
    inp = av.open(src)
    out = av.open(dst, "w")
    vin = inp.streams.video[0]
    vout = out.add_stream("libx264", rate=30)
    vout.width, vout.height, vout.pix_fmt = 960, 540, "yuv420p"  # 缩到 540p：震屏、闪白时码率够用，文件也小
    vout.options = {"crf": "26", "maxrate": "1500k", "bufsize": "4500k", "preset": "slow"}  # 帧按序号编时间戳；画面细碎，码率封顶免得文件几百兆
    ain = inp.streams.audio[0] if inp.streams.audio else None
    aout = out.add_stream("aac", rate=ain.codec_context.sample_rate) if ain else None
    if aout:
        aout.bit_rate = 160000
    resampler = av.AudioResampler(format="fltp", layout="stereo", rate=ain.codec_context.sample_rate) if ain else None
    streams = [vin] + ([ain] if ain else [])
    n = 0
    for packet in inp.demux(*streams):
        for frame in packet.decode():
            if packet.stream.type == "video":
                frame = frame.reformat(width=960, height=540, format="yuv420p", interpolation="AREA")
                frame.pts = n
                n += 1
                for p in vout.encode(frame):
                    out.mux(p)
            elif aout:
                for f in resampler.resample(frame):
                    f.pts = None
                    for p in aout.encode(f):
                        out.mux(p)
    for p in vout.encode():
        out.mux(p)
    if aout:
        for p in aout.encode():
            out.mux(p)
    out.close()
    inp.close()


def sheet(src, dst, times):
    inp = av.open(src)
    v = inp.streams.video[0]
    want = sorted(float(t) for t in times)
    grabbed = []
    for frame in inp.decode(v):
        t = float(frame.pts * v.time_base)
        while want and t >= want[0]:
            grabbed.append((want.pop(0), frame.to_image().resize((480, 270))))
        if not want:
            break
    cols = 4
    rows = (len(grabbed) + cols - 1) // cols
    img = Image.new("RGB", (cols * 480, rows * 270), "black")
    d = ImageDraw.Draw(img)
    for i, (t, im) in enumerate(grabbed):
        x, y = (i % cols) * 480, (i // cols) * 270
        img.paste(im, (x, y))
        d.rectangle([x, y, x + 54, y + 16], fill="black")
        d.text((x + 3, y + 2), "%.1fs" % t, fill="white")
    img.save(dst)


if __name__ == "__main__":
    if sys.argv[1] == "mp4":
        to_mp4(sys.argv[2], sys.argv[3])
    else:
        sheet(sys.argv[2], sys.argv[3], sys.argv[4:])
