"""Dorsal socket measurements and painter order, in the canonical fusion canvas."""
from functools import lru_cache
from statistics import median

from PIL import Image, ImageChops, ImageDraw

from fusion_data import local, render_part, slot_order


def section(mask, y):
    y = max(0, min(mask.height - 1, round(y)))
    box = mask.crop((0, y, mask.width, y + 1)).getbbox()
    return (box[0], box[2]) if box else (0, 0)


def neck_socket(spec, scale, depth):
    tile, (x, y) = render_part(spec, [v * scale for v in spec["at"]], scale)
    mask = tile.getchannel("A").point(lambda a: 255 if a >= 48 else 0)
    mid = max(0, min(mask.width - 1, -x))
    strip = mask.crop((mid, 0, mid + 1, mask.height)).getbbox() or mask.getbbox()
    front = strip[1]
    widths = [b-a for a,b in (section(mask, front+depth+i) for i in (-1,0,1))]
    return (front+y)/scale, max(2, median(widths))/scale


def rests_over_back(spec, threshold):
    """Resting axis of the visible forewing, measured from its painted root."""
    import numpy as np
    tile, (x,y) = render_part(spec, (0,0), 1)
    ys, xs = np.nonzero(np.asarray(tile.getchannel("A")) >= 48)
    root_x, root_y = local(spec, spec["contact"])
    return ys.mean()+y-root_y > threshold*abs(xs.mean()+x-root_x)


def torso_gap(pieces, scale):
    """Signed axial gap between painted thorax and abdomen at the body midline."""
    edges = []
    for key in ("thorax", "abdomen"):
        spec = pieces[key]
        tile, (x,y) = render_part(spec, [v*scale for v in spec["at"]], scale)
        mask = tile.getchannel("A").point(lambda a: 255 if a >= 48 else 0)
        strip = mask.crop((-x-2, 0, -x+3, tile.height)).getbbox()
        if not strip:
            return 0
        edges.append(y+strip[3 if key == "thorax" else 1])
    return edges[1]-edges[0]


def seat_abdomen(pieces, scale):
    """Expose any real segments cropped behind the wing cover, then join the chain."""
    gap = torso_gap(pieces, scale)
    if gap <= 0:
        return False
    abdomen = pieces["abdomen"]
    region = abdomen.get("region")
    if region and region[1] and not any(abdomen.get(k) for k in ("rot","flip_y","cut")):
        x, y, w, h = region
        abdomen["region"] = [x,0,w,h+y]
        for key in ("pivot","tip","width_probe"):
            if key in abdomen:
                px, py = abdomen[key]
                abdomen[key] = [px,py+y]
        gap = torso_gap(pieces, scale)
    if gap > 0:
        for key in ("abdomen","abdomen_2","abdomen_3","tail_cut"):
            if key in pieces:
                x,y = pieces[key]["at"]
                pieces[key]["at"] = [x,y-(gap+1)/scale]
    if torso_gap(pieces, scale) > 0:
        raise ValueError("unseated abdomen")
    return True


def role(socket, key, plug, rules):
    mapping = rules["dorsal_socket_roles"][socket["type"]]
    if socket["type"].startswith("wing_"):
        return mapping["borrowed" if socket.get("borrowed") else plug["pose"]]
    return mapping[key] if isinstance(mapping, dict) else mapping


def piece_order(rank, socket_index, piece_index):
    # Reserve two positions immediately below each socket for left/right seam
    # tiles, and one after each painted right side for its mirror.
    return rank * 512 + socket_index * 12 + piece_index * 2


def catalog_layers(row, rules, *, assign=False):
    """Resolve every native piece and reject missing, inconsistent or ambiguous annotations."""
    groups = rules["dorsal_layers"]
    ranks = depths(rules)
    if len(groups) != 9 or sum(map(len, groups)) != len(ranks):
        raise ValueError("duplicate role or incomplete dorsal layers")
    levels = {name: i for i, group in enumerate(groups, 1) for name in group}
    pieces = row["pieces"]
    seen, orders = set(), set()
    for i, slot in enumerate(sorted(row["slots"], key=slot_order)):
        socket = row["slots"][slot]
        plug = row["plugs"].get(slot)
        if not plug:
            continue
        if plug["type"] not in rules["socket_accepts"][socket["type"]]:
            raise ValueError((row["name"], slot, plug["type"]))
        if slot.startswith("W") and (plug["type"] in rules["folded_wing_types"] or plug["hidden_rest"]):
            if plug.get("pose") != "folded":
                raise ValueError((row["name"], slot, "folded wing marked as spread"))
        for j, key in enumerate(plug["pieces"]):
            name = role(socket, key, plug, rules)
            order = piece_order(ranks[name], i, j)
            expected = {"layer": levels[name], "layer_role": name, "layer_order": order}
            part = pieces[key]
            if assign:
                part.update(expected)
            if any(part.get(k) != v for k, v in expected.items()):
                raise ValueError((row["name"], slot, key, expected))
            if key in seen or order in orders or j >= 5 or i * 12 + 11 >= 512:
                raise ValueError((row["name"], slot, key, "ambiguous layer order"))
            orders.add(order)
            seen.add(key)
    if seen != set(pieces):
        raise ValueError((row["name"], "unassigned pieces", set(pieces) - seen))


@lru_cache(maxsize=8)
def ranks(layers):
    return {name: i for i, name in enumerate(name for group in layers for name in group)}


def depths(rules):
    return ranks(tuple(map(tuple, rules["dorsal_layers"])))


def body_palette(body, anchor):
    x,y = anchor
    patch = body.crop((x-3, y-3, x+4, y+4))
    pixels = [p for p in patch.getdata() if p[3] >= 48]
    tint = tuple(round(median(values)) for values in list(zip(*pixels))[:3])
    return tint, tuple(round(c*0.68) for c in tint), tuple(round(c+(255-c)*0.18) for c in tint)


def neck_material(body, center, y, span, height, tint):
    # Sample across the receiver's shoulders. A median alone turns fur or crystal into a flat band.
    x = center - span//2
    patch = body.crop((x, y, x+span, y+height)).resize((24, 5), Image.Resampling.BILINEAR)
    ground = Image.new("RGBA", patch.size, (*tint,255))
    ground.alpha_composite(patch)
    return ground.convert("RGB").tobytes()


@lru_cache(maxsize=512)
def neck_tile(face_span, socket_span, height, palette, material):
    """Short flared cervical plate. Its lip overlaps the face and its skirt the thorax."""
    tint, edge, glint = palette
    w = max(face_span, socket_span) + 2
    im = Image.new("RGBA", (w, height))
    draw = ImageDraw.Draw(im)
    for y in range(height):
        t = y / (height-1)
        # A narrow nape opens into rounded shoulders. Shade across the plate as on the host.
        span = face_span + (socket_span-face_span)*t*t*(3-2*t)
        left, right = round((w-span)/2), round((w+span)/2)-1
        draw.line((left,y,right,y), fill=edge)
        for x in range(left+1,right):
            u = (x-left)/max(1,right-left)
            sample = (round(t*4)*24 + round(u*23))*3
            surface = material[sample:sample+3]
            # The upper rim sits in shadow beneath the face. Keep the host's grain toward the shoulders.
            light = 0.70 + 0.25*t - 0.22*abs(2*u-1)**2
            color = tuple(round((0.85*c + 0.15*base)*light) for c,base in zip(surface,tint))
            im.putpixel((x,y), (*color,255))
    return im


def forelimb_collision(face, limb, rules):
    """Protect the central face and the corridor immediately ahead of the eyes."""
    l,t,r,b = face.getbbox()
    half = max(1, (r-l)*rules["front_clear_width"]/2)
    mid = (l+r)/2
    box = (round(mid-half), max(0,t-(b-t)), round(mid+half)+1, (t+b)//2)
    area = face.histogram()[255]
    over = ImageChops.multiply(face, limb).histogram()[255]
    return over/max(1,area) > rules["max_front_overlap"] or limb.crop(box).getbbox() is not None
