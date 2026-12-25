# 开场下车（2026-11-16）：ChatGPT 出的开门小巴（art_work/opening_bus_door_20261116/raw/bus_open_v1.png，和原图同角度同构图）
# 去底、按车身包围盒对齐到原图 bus_bus_right.png，只把车门那一块贴回原图，存成 bus_bus_right_open.png（车身别处和原图一模一样）。
# 用法：uv run --offline --with pillow --with numpy python tools/opening_film/make_bus_door.py
from PIL import Image, ImageFilter
DOOR = (280, 112, 372, 290)  # 车门那块（原图像素）：左、上、右、下
orig = Image.open("assets/opening/layers/bus_bus_right.png").convert("RGBA")
gen = Image.open("art_work/opening_bus_door_20261116/open_cut.png").convert("RGBA")
bo = orig.getchannel("A").point(lambda a: 255 if a > 100 else 0).getbbox()
bg = gen.getchannel("A").point(lambda a: 255 if a > 100 else 0).getbbox()
g = gen.crop(bg).resize((bo[2] - bo[0], bo[3] - bo[1]), Image.LANCZOS)
aligned = Image.new("RGBA", orig.size, (0, 0, 0, 0))
aligned.alpha_composite(g, (bo[0], bo[1]))
mask = Image.new("L", orig.size, 0)
mask.paste(255, DOOR)
mask = mask.filter(ImageFilter.GaussianBlur(1.5))
out = Image.composite(aligned, orig, mask)
out.save("assets/opening/layers/bus_bus_right_open.png")
print("门框", DOOR, out.size)
