"""录制并拼接第二、三批斗虫复审材料。依赖 Python Pillow 和带 libx264 的 FFmpeg。

录制前会先用 Godot 导入资源。运行本脚本时传 Godot 和 FFmpeg 可执行文件路径。
--only dragonfly 可先试录一段，--assemble-only 可用已有原片重新拼接。
"""

import argparse
from itertools import groupby
import json
import os
from pathlib import Path
import subprocess

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[3]
WORK = ROOT / ".test_runs" / "insect_moves_20261119"
OUT = ROOT / "reports" / "insect_moves_20261119"
SCRIPT = "res://tools/art/insect_motion/record_body_review.gd"
FPS = 30
SIZE = (1280, 720)
IMPORT_TIMEOUT = 1800  # 冷导入整座工程的时限与 Windows 测试工具一致。
RECORD_TIMEOUT = 300
COMPRESSED_LIMIT = 30_000_000
ENTRIES = (
    ("dragonfly", "蜻蜓", "红蜻蜓", "空中扑击", "空中扑击", 24),
    ("ant", "蚂蚁", "蚂蚁", "举重", "举重", 19),
    ("spider", "蜘蛛", "络新妇", "剧毒针", "毒牙咬", 4),
    ("cicada", "蝉", "蝉", "翅击", "振翅撞", 13),
    ("waterbug", "水生虫", "龙虱", "划水冲", "划水冲", 13),
    ("stick", "竹节虫", "竹节虫", "静伏突抓", "静伏突抓", 7),
    ("strider", "水黾", "水黾", "划水冲", "划水冲", 19),
    ("roller", "卷甲", "鼠妇", "卷球滚撞", "卷球滚撞", -7),
)


def import_resources(godot):
    import_log = WORK / "import.log"
    print(f"导入录像资源，日志 {import_log}", flush=True)
    cmd = [str(godot), "--headless", "--path", str(ROOT), "--import"]
    with import_log.open("wb") as log:
        try:
            subprocess.run(cmd, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, timeout=IMPORT_TIMEOUT, check=True)
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as error:
            raise SystemExit(f"Godot 资源导入未完成，录像已停止。请查看 {import_log}\n{error}") from error


def record(godot, entries):
    for key, body, species, *_ in entries:
        print(f"录制 {body} · {species}", flush=True)
        (WORK / f"{key}.json").unlink(missing_ok=True)
        cmd = [str(godot), "--path", str(ROOT), "--rendering-method", "gl_compatibility",
               "--position", "-6000,-6000", "--resolution", "1280x720",
               "--write-movie", str(WORK / f"{key}.avi"), "--fixed-fps", str(FPS),
               "--script", SCRIPT, "--", key, species]
        with (WORK / f"{key}.log").open("wb") as log:
            subprocess.run(cmd, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, timeout=RECORD_TIMEOUT, check=True)


def typeface(size, bold=False):
    fonts = Path(os.environ["WINDIR"]) / "Fonts"
    return ImageFont.truetype(str(fonts / ("msyhbd.ttc" if bold else "msyh.ttc")), size)


def ffmpeg(executable, *options):
    subprocess.run([str(executable), "-hide_banner", "-loglevel", "error", "-y", *options],
                   cwd=WORK, check=True)


def caption(path, body, species):
    img = Image.new("RGBA", SIZE)
    draw = ImageDraw.Draw(img)
    text = body if body == species else f"{body}  ·  {species}"
    font = typeface(30, bold=True)
    width = round(draw.textlength(text, font=font))
    draw.rounded_rectangle((24, 636, 69 + width, 696), radius=13, fill=(25, 32, 25, 230))
    draw.text((46, 664), text, font=font, fill="#fff8e3", anchor="lm")
    img.save(path)


def extract_frame(executable, video, output, index):
    ffmpeg(executable, "-i", video, "-vf", f"select=eq(n\\,{index})", "-frames:v", "1", output)


def check_capture(executable, source, start, end):
    # Windows 离屏录像偶尔会把同一帧填进 AVI 的剩余时长，不能只核对文件时长。
    interval = FPS // 2
    sample = f"trim=start_frame={start}:end_frame={end},select='not(mod(n,{interval}))'"
    output = subprocess.check_output(
        [str(executable), "-hide_banner", "-loglevel", "error", "-i", source,
         "-map", "0:v:0", "-vf", sample, "-f", "framemd5", "-"], cwd=WORK, text=True)
    hashes = [line.rsplit(",", 1)[-1].strip() for line in output.splitlines() if not line.startswith("#")]
    if len(hashes) != len(range(start, end, interval)) or any(len(list(run)) > 2 for _, run in groupby(hashes)):
        raise ValueError(f"{source} 出现缺帧或连续冻结，需要重录")


def render_segment(executable, entry):
    key, body, species, skill, _, offset = entry
    log = json.loads((WORK / f"{key}.json").read_text(encoding="utf-8"))
    start, end = log["start"], log["end"]
    if not 10 * FPS <= end - start <= 20 * FPS:
        raise ValueError(f"{body} 的片段时长超出 10～20 秒")
    check_capture(executable, f"{key}.avi", start, end)
    title = f"{key}_title.png"
    caption(WORK / title, body, species)
    # MovieWriter 在每次 process_frame 后写当帧，记录器用同一帧序号标记裁切点。
    video = (f"[0:v]trim=start_frame={start}:end_frame={end},setpts=PTS-STARTPTS,"
             "scale=out_range=tv,setsar=1[v];"
             "[v][1:v]overlay=0:0:enable='lt(t,1.85)'[out]")
    audio = f"atrim=start={start / FPS:.6f}:end={end / FPS:.6f},asetpts=PTS-STARTPTS"
    ffmpeg(executable, "-i", f"{key}.avi", "-i", title, "-filter_complex", video,
           "-map", "[out]", "-map", "0:a:0", "-af", audio, "-c:v", "libx264",
           "-preset", "medium", "-crf", "21", "-maxrate", "2400k", "-bufsize", "4800k",
           "-pix_fmt", "yuv420p", "-c:a", "aac",
           "-b:a", "128k", f"{key}.mp4")
    move = next(row for row in log["moves"] if row["id"] == skill)
    extract_frame(executable, f"{key}.mp4", f"{key}_key.png", move["frame"] - start + offset)


def overview(entries):
    width, height = 704, 308
    gap, label, margin = 16, 42, 24
    rows = (len(entries) + 1) // 2
    sheet = Image.new("RGB", (2 * width + gap + 2 * margin, rows * (height + label + gap) + 2 * margin - gap),
                      "#f0eee5")
    draw = ImageDraw.Draw(sheet)
    name_font = typeface(23, bold=True)
    skill_font = typeface(21)
    for i, (key, body, species, _, move, _) in enumerate(entries):
        x = margin + (i % 2) * (width + gap)
        y = margin + (i // 2) * (height + label + gap)
        with Image.open(WORK / f"{key}_key.png") as frame:
            arena = frame.crop((208, 245, 1072, 623))
            sheet.paste(arena.resize((width, height), Image.Resampling.LANCZOS), (x, y + label))
        name = body if body == species else f"{body}  ·  {species}"
        draw.text((x, y + 17), name, font=name_font, fill="#263b2b", anchor="lm")
        draw.text((x + width, y + 17), move, font=skill_font, fill="#44413a", anchor="rm")
    sheet.save(OUT / "出招关键帧总览.png", optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--ffmpeg", type=Path, required=True)
    parser.add_argument("--only", choices=[entry[0] for entry in ENTRIES])
    parser.add_argument("--assemble-only", action="store_true")
    args = parser.parse_args()
    if not args.assemble_only and args.godot is None:
        parser.error("录制时需指定 --godot")
    WORK.mkdir(parents=True, exist_ok=True)
    entries = tuple(entry for entry in ENTRIES if args.only is None or args.only == entry[0])
    if not args.assemble_only:
        godot = args.godot.resolve()
        import_resources(godot)
        record(godot, entries)
    executable = args.ffmpeg.resolve()
    for entry in entries:
        render_segment(executable, entry)
    if args.only:
        return
    OUT.mkdir(parents=True, exist_ok=True)
    playlist = WORK / "segments.txt"
    playlist.write_text("".join(f"file '{entry[0]}.mp4'\n" for entry in entries), encoding="ascii")
    master = WORK / "第二三批体形出招.mp4"
    compressed = WORK / "第二三批体形出招_压缩.mp4"
    ffmpeg(executable, "-f", "concat", "-i", playlist.name, "-c", "copy",
           "-movflags", "+faststart", str(master))
    ffmpeg(executable, "-i", str(master), "-map", "0:v:0", "-map", "0:a:0",
           "-vf", "scale=960:540", "-c:v", "libx264", "-preset", "slow", "-crf", "23",
           "-maxrate", "1600k", "-bufsize", "3200k", "-pix_fmt", "yuv420p",
           "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart", str(compressed))
    if compressed.stat().st_size >= COMPRESSED_LIMIT:
        raise ValueError(f"压缩版超过 30 MB：{compressed.stat().st_size:,} 字节")
    overview(entries)
    master.replace(OUT / master.name)
    compressed.replace(OUT / compressed.name)


if __name__ == "__main__":
    main()
