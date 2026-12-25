"""只留 steps.srt 里标出的那几段、每段按给的框放大，拼成带字幕条的 MP4（2026-11-16，村民坐下起身录像）。

录像脚本等人走过来的那些帧也录进了 AVI；steps.srt 的每一条是一段要留的起止和说明。
用法：python -X utf8 tools/qa/play_experience/cut_video.py <play.avi> <steps.srt> <输出.mp4> [框 ...]
框是每段从画面里裁哪一块再放大回 1280×720，写成 宽:高:左:上（ffmpeg crop 的写法）；少给的段沿用最后一个，不给就不裁。
ffmpeg 的找法同 make_video.py。
"""
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_video import ffmpeg  # noqa: E402


def main() -> None:
    avi, srt, out = (os.path.abspath(a) for a in sys.argv[1:4])
    crops = sys.argv[4:]
    text = open(srt, encoding="utf-8").read()
    sec = lambda x: int(x[:2]) * 3600 + int(x[3:5]) * 60 + int(x[6:8]) + int(x[9:]) / 1000
    segs = [(sec(a), sec(b), t.strip()) for a, b, t in re.findall(r"(\d\d:\d\d:\d\d,\d+) --> (\d\d:\d\d:\d\d,\d+)\n([^\n]*)", text)]
    work = tempfile.mkdtemp(prefix="px_cut_")
    fc, cat, lines, t0 = [], "", [], 0.0
    stamp = lambda t: "%02d:%02d:%02d,%03d" % (int(t / 3600), int(t / 60) % 60, int(t) % 60, int((t % 1) * 1000))
    for i, (a, b, said) in enumerate(segs):
        crop = crops[min(i, len(crops) - 1)] if crops else ""
        vf = "trim=%s:%s,setpts=PTS-STARTPTS" % (a, b)
        if crop:
            vf += ",crop=%s,scale=1280:720:flags=neighbor" % crop
        fc.append("[0:v]%s[v%d]" % (vf, i))
        fc.append("[0:a]atrim=%s:%s,asetpts=PTS-STARTPTS[a%d]" % (a, b, i))
        cat += "[v%d][a%d]" % (i, i)
        lines.append("%d\n%s --> %s\n%s\n\n" % (i + 1, stamp(t0), stamp(t0 + b - a), said))
        t0 += b - a
    open(os.path.join(work, "s.srt"), "w", encoding="utf-8").write("".join(lines))
    style = "Fontname=Microsoft YaHei,Fontsize=18,PrimaryColour=&H00F0F0F0,BorderStyle=1,Outline=0,Shadow=0,Alignment=2,MarginV=1"
    fc.append("%sconcat=n=%d:v=1:a=1[vv][aa]" % (cat, len(segs)))
    fc.append("[vv]pad=iw:ih+56:0:0:color=0x1b2a2c,subtitles=s.srt:force_style='%s'[vo]" % style)
    subprocess.run([ffmpeg(), "-y", "-hide_banner", "-loglevel", "error", "-i", avi, "-filter_complex", ";".join(fc), "-map", "[vo]", "-map", "[aa]",
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "26", "-preset", "veryfast", "-c:a", "aac", "-b:a", "128k", out], cwd=work, check=True)
    print("视频：", out, "%.1f 秒" % t0)


if __name__ == "__main__":
    main()
