"""把试玩录像（Godot --write-movie 的 AVI）转成带字幕条的 MP4（2026-11-11，玩家体验会话）。

字幕是驱动脚本写的 steps.srt（每一步写什么），画在画面下方加出来的黑条里，不挡游戏画面。
用法：python -X utf8 tools/qa/play_experience/make_video.py <play.avi> <steps.srt> <输出.mp4> [--start 秒] [--length 秒] [--zoom 倍数]
（--zoom：以画面中心（镜头跟着主角）放大，2026-11-15 打击感录像用 1.6）
ffmpeg：环境变量 FFMPEG，没有就找 uv 缓存里 imageio-ffmpeg 带的（uv run --offline --with imageio-ffmpeg 装过一次就有）。
"""
import glob
import os
import shutil
import subprocess
import sys
import tempfile


def ffmpeg() -> str:
    if os.environ.get("FFMPEG"):
        return os.environ["FFMPEG"]
    found = glob.glob(os.path.expanduser("~/AppData/Local/uv/cache/archive-v0/*/Lib/site-packages/imageio_ffmpeg/binaries/ffmpeg-*.exe"))
    if found:
        return found[0]
    return shutil.which("ffmpeg") or "ffmpeg"


def main() -> None:
    args = sys.argv[1:]
    start = length = None
    if "--start" in args:
        i = args.index("--start"); start = args[i + 1]; del args[i:i + 2]
    if "--length" in args:
        i = args.index("--length"); length = args[i + 1]; del args[i:i + 2]
    zoom = None
    if "--zoom" in args:
        i = args.index("--zoom"); zoom = float(args[i + 1]); del args[i:i + 2]
    avi, srt, out = (os.path.abspath(a) for a in args[:3])
    work = tempfile.mkdtemp(prefix="px_video_")
    shutil.copy(srt, os.path.join(work, "s.srt"))  # 字幕滤镜的路径在 Windows 上要转义，拷到工作目录用相对名字
    style = "Fontname=Microsoft YaHei,Fontsize=20,PrimaryColour=&H00F0F0F0,BorderStyle=1,Outline=0,Shadow=0,Alignment=2,MarginV=1"
    cmd = [ffmpeg(), "-y", "-hide_banner", "-loglevel", "error"]
    if start:
        cmd += ["-ss", start]
    cmd += ["-i", avi]
    if length:
        cmd += ["-t", length]
    # 先垫出底部字幕条再画字幕；剪片段时字幕时间跟着平移（setpts 前先按原时间画）
    vf = "pad=iw:ih+56:0:0:color=0x1b2a2c,subtitles=s.srt:force_style='%s'" % style
    if zoom:
        vf = "crop=trunc(iw/%s/2)*2:trunc(ih/%s/2)*2,scale=1280:720:flags=neighbor,%s" % (zoom, zoom, vf)
    if start:
        vf = "setpts=PTS+%s/TB,%s,setpts=PTS-STARTPTS" % (start, vf)
    cmd += ["-vf", vf, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "28", "-preset", "veryfast", "-c:a", "aac", "-b:a", "128k", out]
    subprocess.run(cmd, cwd=work, check=True)
    shutil.rmtree(work, ignore_errors=True)
    print("视频：", out)


if __name__ == "__main__":
    main()
