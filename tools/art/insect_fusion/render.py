"""Render a frozen fusion plan on transparent pixels and inspect the actual masks."""

import itertools
import math
from assemble import SCALES
from dorsal import body_palette, depths, forelimb_collision, neck_material, neck_tile, piece_order, role, section

from fusion_data import local, minus, plus, render_part, slot_order, texture, times
from PIL import Image, ImageChops, ImageDraw


def solid(img):
    return img.getchannel("A").point(lambda a: 255 if a >= 48 else 0)


def nearest(mask, point):
    x, y = map(round, point)
    radius = 1
    # A folded or vestigial wing can be smaller than its distance from the
    # shoulder. Include its furthest corner even when the query is outside it.
    limit = 2 * (abs(x) + abs(y) + mask.width + mask.height + 1)
    while radius <= limit:
        box = (
            max(0, x - radius),
            max(0, y - radius),
            min(mask.width, x + radius + 1),
            min(mask.height, y + radius + 1),
        )
        if box[2] > box[0] and box[3] > box[1]:
            crop = mask.crop(box)
            bounds = crop.getbbox()
            if bounds:
                hits = crop.crop(bounds)
                left, top = box[0] + bounds[0], box[1] + bounds[1]
                points = (
                    (left + i % hits.width, top + i // hits.width) for i, b in enumerate(hits.tobytes()) if b
                )
                result = min(points, key=lambda p: math.dist(p, point))
                if math.dist(result, point) <= radius:
                    return result
        radius *= 2
    raise ValueError("empty receiving surface")


def render(plan, catalog, rules, rig_parts=None, bake=None, audit_area=False, layer_stack=None):
    donors = [catalog[p["id"]] for p in plan["parents"]]
    host = donors[plan["body"]]
    length = plan["body_px"]
    # Work in body-pixel units, then crop to content. Allow the widest legal native pose.
    radius = math.ceil(length * 2)
    if plan["version"] == 3:
        # The harvestman's native legs extend nearly four body lengths to either side.
        radius = length * (5 if plan["parents"][plan["body"]]["id"].endswith("_084") else 3)
    for entry in (() if plan["version"] == 3 else plan["parts"].values()):
        if not entry["source"]:
            continue
        species = donors[entry["donor"]]
        plug = species["plugs"][entry["source"]]
        for key in plug["pieces"]:
            spec = species["pieces"][key]
            x0, y0, x1, y1 = texture(spec).getbbox()
            for x in (x0, x1):
                for y in (y0, y1):
                    delta = plus(minus(spec["at"], plug["at"]), local(spec, (x, y)))
                    extent = plus(entry["at"], times(delta, entry["factor"]))
                    radius = max(radius, math.ceil(max(map(abs, extent)) + length * 0.6))
    origin = (radius, radius)
    size = (2 * radius, 2 * radius)
    layers = []
    owners = {}
    masks = {}
    points = {}
    checks = []
    collar_count = 0
    body_skin = Image.new("L", size)
    body_color = Image.new("RGBA", size)
    head_skin = Image.new("L", size)
    head_offset = [0, 0]
    modern = plan["version"] == 3
    fit = rules["neck_fit"]
    ranks = depths(rules)
    claw_skin = None
    for slot_index, slot in enumerate(sorted(plan["parts"], key=slot_order)):
        entry = plan["parts"][slot]
        if entry["source"] is None:
            continue
        if bake is not None:
            saved = bake.begin(slot, plan)
            if saved is not None:
                if slot == "body":
                    body_skin, body_color, claw_skin = saved
                elif slot == "head":
                    head_skin, head_offset = saved
                continue
            layers.clear()
            rig_parts.clear()
            checks.clear()
        gaps = []
        uncovered_sq = 0
        extent = 0.0
        species = donors[entry["donor"]]
        plug = species["plugs"][entry["source"]]
        anchor = plus(origin, entry["at"])
        hidden = plug["hidden_rest"] and not entry.get("exposed")
        factor = entry["factor"]
        foreign = entry["donor"] != plan["body"]
        if slot in ("A", "H"):
            anchor = plus(anchor, head_offset)
            foreign = entry["donor"] != plan["parts"]["head"]["donor"]
        surface = head_skin if slot in ("A", "H") else body_skin
        if slot.startswith("L") and host["pieces"]["head"]["file"] == host["pieces"]["thorax"]["file"]:
            surface = ImageChops.lighter(body_skin, head_skin)
        primary = species["pieces"][plug["pieces"][0]]
        if "rotation" in entry:
            primary = dict(primary, rot=primary.get("rot", 0) + entry["rotation"])
        offset = times(local(primary, primary["contact"]), factor)
        seat_head = slot == "head" and (modern or foreign)
        if seat_head:
            # Use a section through the body's centre; a lateral spine is not a neck.
            strip = body_skin.crop((radius - 2, 0, radius + 3, size[1])).getbbox()
            target_y = (strip or body_skin.getbbox())[1] + max(2, length * 0.018)
            if modern:
                front_y = radius + host["slots"]["head"]["front_y"] * length/host["body"]
                target_y = front_y - max(3, round(length*fit["length_per_body"]))
            tile, pos = render_part(primary, (0, 0), factor)
            face = solid(tile)
            centre = max(0, min(face.width - 1, -pos[0]))
            bottom = (face.crop((centre, 0, centre + 1, face.height)).getbbox() or face.getbbox())[3] + pos[1]
            anchor = [radius, target_y - bottom]
        elif modern and slot in ("H","C","A","T","D"):
            # Seat the painted base on the actual owner. Preserve paired native
            # antennae cut from the same face at their original relative pose.
            if slot == "H":
                l,t,r,b = head_skin.getbbox()
                anchor = [(l+r-1)/2, t+(b-t)*rules["horn_root_depth"]]
            if slot != "A" or plug["paired"]:
                pin = nearest(surface, anchor)
                anchor = minus(pin, offset)
        elif slot != "body" and (foreign or slot.startswith(("L", "W"))):
            # A rest pivot may lie in transparent padding. Seat its opaque contact at the joint.
            pin = nearest(surface, anchor)
            if math.dist(pin, anchor) > length * 0.25:
                checks.append(
                    {"kind": "socket_displacement", "slot": slot, "px": round(math.dist(pin, anchor), 1)}
                )
            anchor = minus(pin, offset)
        wing = modern and slot in ("W1", "W2")
        flared = wing and (plug["pose"] == "spread" or host["slots"][slot].get("borrowed"))
        if flared:
            # Test the painted edge after rotation/scale, including the asymmetric root padding.
            wing_tile, wing_at = render_part(primary, anchor, factor)
            inner = wing_at[0] + solid(wing_tile).getbbox()[0]
            clear = math.ceil(length * rules["wing_root"]["clear_per_side"])
            anchor[0] += max(0, radius + clear - inner)
        if slot == "head":
            head_offset = minus(anchor, plus(origin, entry["at"]))
        points[slot] = [round(v, 2) for v in plus(anchor, offset)]
        if seat_head:
            points[slot] = [radius, target_y]
        wing_pin = None
        if wing:
            # A cover may close along the midline. Hinge the painted cover at its
            # lateral contact without opening a gap between the two elytra at rest.
            tile, (tx, ty) = render_part(primary, anchor, factor)
            mask = solid(tile)
            shoulder = plus(origin, times(host["slots"][slot]["shoulder"], length/host["body"]))
            overlap = ImageChops.multiply(mask, surface.crop((tx, ty, tx+tile.width, ty+tile.height)))
            local_pin = nearest(overlap if overlap.getbbox() else mask, minus(shoulder, (tx, ty)))
            wing_pin = plus(local_pin, (tx, ty))
            points[slot] = wing_pin

        side_masks = {}
        roots = {}
        torso_tiles = []
        for piece_index, key in enumerate(plug["pieces"]):
            spec = species["pieces"][key]
            if "rotation" in entry:
                spec = dict(spec, rot=spec.get("rot", 0) + entry["rotation"])
            if key in entry.get("piece_scale", {}):
                spec = dict(spec,scale=spec["scale"]*entry["piece_scale"][key])
            is_claw = key.startswith("foreclaw")
            group_paired = plug["paired"] or is_claw or (slot == "head" and key.startswith("mandible"))
            off = times(minus(spec["at"], plug["at"]), factor)
            if "rotation" in entry:
                angle = math.radians(entry["rotation"])
                x, y = off
                off = [x * math.cos(angle) - y * math.sin(angle), x * math.sin(angle) + y * math.cos(angle)]
            right = plus(anchor, off)
            if modern:
                socket = host["slots"][slot]
                layer = role(socket, key, plug, rules) if socket.get("borrowed") else spec["layer_role"]
                z = piece_order(ranks[layer], slot_index, piece_index)
                spec = dict(spec, dorsal_z=z)
            elif key == "thorax":
                z = 45
            elif slot == "body":
                z = 19
            elif slot == "head":
                z = 35 if key == "head" else 34
            elif slot == "H":
                z = 39
            elif slot == "C":
                z = 46
            elif slot == "D":
                z = 47
            elif slot == "A":
                z = 32
            elif slot == "T":
                z = 17
            elif slot == "W1":
                z = 31
            elif slot == "W2":
                z = 16
            else:
                z = 37 if plug["type"] == "捕捉足" else 10
            if rig_parts is not None:
                joint, skin = right, spec
                if wing_pin is not None:
                    # Invert the source-to-canvas transform so rest pixels are unchanged.
                    dx, dy = times(minus(wing_pin, right), 1/(spec["scale"]*factor))
                    a = math.radians(spec.get("rot", 0))
                    u, v = dx*math.cos(a)+dy*math.sin(a), dy*math.cos(a)-dx*math.sin(a)
                    pivot = plus(spec["pivot"], [-u if spec.get("flip") else u, -v if spec.get("flip_y") else v])
                    joint, skin = wing_pin, dict(spec, pivot=pivot)
                rig_parts.append((slot, key, skin, minus(joint, origin), factor, group_paired))
            if hidden:
                continue
            for side in [1, -1] if group_paired else [1]:
                target = (origin[0] + side * (right[0] - origin[0]), right[1])
                tile, at = render_part(spec, target, factor, side)
                mask = solid(tile)
                visible = mask.getbbox()
                if visible and (
                    at[0] + visible[0] < 0
                    or at[1] + visible[1] < 0
                    or at[0] + visible[2] > size[0]
                    or at[1] + visible[3] > size[1]
                ):
                    raise ValueError(f"canvas clipped {slot}/{key}")
                order = z + int(modern and side == -1)
                layers.append((order, tile, at))
                if layer_stack is not None:
                    layer_stack.append((layer, order, tile, at))
                if audit_area:
                    owners[id(tile)] = entry["donor"] + 1
                combined = side_masks.setdefault(side, Image.new("L", size))
                combined.paste(255, at, mask)
                if key == plug["pieces"][0]:
                    roots[side] = combined.copy()
                if slot == "head" and key == "head":
                    head_skin.paste(255, at, mask)
                if is_claw:
                    if claw_skin is None:
                        claw_skin = Image.new("L", size)
                    claw_skin.paste(255, at, mask)
                elif slot == "body":
                    if modern:
                        torso_tiles.append((z,tile,at))
                    else:
                        body_color.alpha_composite(tile, at)
                    body_skin.paste(255, at, mask)
        if slot == "body" or hidden:
            for _,tile,at in sorted(torso_tiles,key=lambda row:row[0]):
                body_color.alpha_composite(tile,at)
            if bake is not None:
                bake.finish(layers, rig_parts, checks, gaps, extent, None, uncovered_sq,
                            (body_skin, body_color, claw_skin) if slot == "body" else ())
            continue
        for side, mask in roots.items():
            at = (origin[0] + side * (points[slot][0] - origin[0]), points[slot][1])
            collar = None
            # A seam near a joint must connect both visible surfaces; never bridge long voids.
            first = nearest(mask, at)
            next_pin = nearest(surface, first)
            gap = math.dist(first, next_pin)
            gaps.append(round(gap, 3))
            wing_base = wing
            neck = modern and slot == "head"
            if neck or wing_base or (not modern and (entry["collar"] or rules["review"]["gap_px"] < gap <= length * 0.05)):
                span = max(4, min(length * 0.11, max(entry["plug_width"], entry["socket_width"])))
                center = times(plus(first, next_pin), 0.5) if gap <= length * 0.05 else first
                w = max(4, round(span))
                h = max(3, round(w * (0.48 if slot in ("C", "H", "T", "head") else 0.72)))
                if gap <= length * 0.05:
                    w = max(w, round(abs(first[0] - next_pin[0]) * 1.6) + 2)
                    h = max(h, round(abs(first[1] - next_pin[1]) * 1.6) + 2)
                collar = Image.new("RGBA", (w + 2, h + 2))
                draw = ImageDraw.Draw(collar)
                # Pick opaque local body pixels; the head/horn receiver can sit outside the torso.
                cx, cy = nearest(body_skin, next_pin)
                tint, edge, glint = body_palette(body_color, (cx,cy))
                if plan["version"] == 1:  # Frozen first-round receipts retain their old colours.
                    tint = "#89704d" if slot.startswith("L") else "#726655" if slot.startswith("W") else "#78583d"
                    edge, glint = "#44372c", "#c6a97b"
                draw.ellipse((0, 0, w, h), fill=tint, outline=edge)
                draw.arc((1, 1, w - 1, h - 1), 195, 300, fill=glint, width=1)
                pos = (round(center[0] - w / 2), round(center[1] - h / 2))
                if neck:
                    l,face_top,r,face_bottom = head_skin.getbbox()
                    width = r-l
                    receiver = entry["socket_width"]
                    face_crop = head_skin.crop((l,face_top,r,face_bottom))
                    top = max(face_top,min(face_bottom-1,round(target_y)-2))
                    a,b = section(face_crop,top-face_top)
                    local_width = max(2,min(width,2*max(1,min(radius-l-a,l+b-radius))))
                    lip = max(2,round(local_width*fit["neck_to_face"]))
                    expected_face = species["plugs"]["head"]["face_width"]*factor
                    if (abs(width-expected_face) > max(2, expected_face*0.04)
                            or (not foreign and abs(factor-length/host["body"]) > 1e-5)
                            or not fit["face_to_neck"][0]*lip-1 <= local_width <= fit["face_to_neck"][1]*lip+1):
                        checks.append({"kind":"neck_width","slot":slot,"face":width,"socket":receiver,"lip":lip})
                    height = max(4,round(front_y+length*fit["socket_depth"])-top+1)
                    span = max(2,round(receiver))
                    material = neck_material(body_color,radius,round(front_y+length*fit["socket_depth"]),
                                             span,max(3,round(length*fit["socket_depth"])),tint)
                    collar = neck_tile(lip,span,height,(tint,edge,glint),material)
                    pos = (round(radius-collar.width/2),top)
                    layer = "neck"
                elif wing_base:
                    w = max(3,round(length*fit["wing_base_per_body"]))
                    h = max(3,round(w*0.72))
                    collar = Image.new("RGBA",(w+1,h+1))
                    draw = ImageDraw.Draw(collar)
                    draw.ellipse((0,0,w,h),fill=tint,outline=edge)
                    draw.arc((1,1,w-1,h-1),195,300,fill=glint)
                    pos = (round(center[0]-w/2),round(center[1]-h/2))
                    layer = "wing_base"
                # Ordinary seams sit just below their own piece (never on top of a distant leg).
                if modern:
                    if not neck and not wing_base:
                        layer = primary["layer_role"]
                    seam_z = piece_order(ranks[layer], slot_index, -1) + int(side == -1)
                else:
                    seam_z = 33 if slot == "head" else 28
                layers.append((seam_z, collar, pos))
                if layer_stack is not None:
                    layer_stack.append((layer,seam_z,collar,pos))
                if rig_parts is not None:
                    rig_parts.append((slot, "collar", collar, minus(pos, origin), 1, False))
                collar_count += 1
            # Local contact check excludes unrelated intersections along a long limb.
            window = max(5, round(min(length * 0.09, max(6, entry["socket_width"] * 0.8))))
            roi = (
                round(first[0] - window),
                round(first[1] - window),
                round(first[0] + window + 1),
                round(first[1] + window + 1),
            )
            m, s = mask.crop(roi), surface.crop(roi)
            contact = ImageChops.multiply(m, s).getbbox()
            if not contact and collar is not None:
                cm = Image.new("L", size)
                cm.paste(solid(collar), pos)
                c = cm.crop(roi)
                contact = ImageChops.multiply(c, m).getbbox() and ImageChops.multiply(c, s).getbbox()
            if not contact:
                uncovered_sq = max(uncovered_sq, sum((a-b)**2 for a,b in zip(first,next_pin)))
                display_gap = gap * SCALES[plan["grade"]-1] if plan["version"] == 3 else gap
                if display_gap > rules["review"]["gap_px"] and bake is None:
                    checks.append({"kind": "gap", "slot": slot, "side": side, "px": round(display_gap, 1)})
        if slot.startswith("L"):
            masks[slot] = side_masks[1]
        if slot == "head" and (foreign or plan["version"] == 3):
            area = head_skin.histogram()[255]
            hidden = ImageChops.multiply(head_skin, body_skin).histogram()[255]
            if area and hidden / area > (fit["max_body_overlap"] if modern else rules["review"]["overlap_fraction"]):
                checks.append({"kind": "head_overlap", "slot": slot, "ratio": round(hidden / area, 2)})
            if claw_skin is not None and forelimb_collision(head_skin, claw_skin, fit):
                checks.append({"kind":"forelimb_head","slot":"head"})
        if modern and slot == "L1":
            if any(forelimb_collision(head_skin, limb, fit) for limb in side_masks.values()):
                checks.append({"kind":"forelimb_head","slot":slot})
        if flared:
            if any((mask.getbbox()[0]-radius if side == 1 else radius-mask.getbbox()[2]) < clear
                   for side, mask in side_masks.items()):
                checks.append({"kind": "wing_midline", "slot": slot})
        if slot in ("W1", "W2") and foreign:
            bounds = side_masks[1].getbbox()
            reach = max(abs(bounds[0] - origin[0]), abs(bounds[2] - origin[0]))
            cap = "borrowed_wing_span_max" if modern and host["slots"][slot].get("borrowed") else "wing_span_max"
            if reach * 2 > length * rules[cap] + 2:
                checks.append({"kind": "span", "slot": slot, "ratio": round(reach * 2 / length, 2)})
        if foreign or plan["version"] == 3:
            kind = host["slots"][slot]["type"]
            limits = rules["length_limits"].get("head" if slot == "head" else kind)
            bounds = (roots if slot == "head" else side_masks)[1].getbbox()
            extent = max(bounds[2] - bounds[0], bounds[3] - bounds[1]) / length
            if plan["version"] == 3:
                if entry["donor"] != plan["body"] and limits and not (
                    limits[0] * rules["harmony"]["extreme_lower"] <= extent <= limits[1] * rules["harmony"]["extreme_upper"]
                ):
                    checks.append({"kind": "extreme", "slot": slot, "ratio": round(extent, 3)})
            elif limits and not (limits[0] * 0.75 <= extent <= limits[1] * 1.30):
                checks.append({"kind": "proportion", "slot": slot, "ratio": round(extent, 2)})
        if bake is not None:
            bake.finish(layers, rig_parts, checks, gaps, extent, masks.get(slot), uncovered_sq,
                        (head_skin, head_offset) if slot == "head" else ())
    if bake is not None:
        return
    leg_bounds = {s:mask.getbbox() for s,mask in masks.items()}
    leg_areas = {s:mask.crop(leg_bounds[s]).histogram()[255] for s,mask in masks.items()}
    for a, b in itertools.combinations(masks, 2):
        aa, bb = leg_bounds[a], leg_bounds[b]
        box = (max(aa[0],bb[0]), max(aa[1],bb[1]), min(aa[2],bb[2]), min(aa[3],bb[3]))
        if box[0] >= box[2] or box[1] >= box[3]:
            continue
        overlap = ImageChops.multiply(masks[a].crop(box), masks[b].crop(box)).histogram()[255]
        area = min(leg_areas[a],leg_areas[b])
        if area and overlap / area > rules["review"]["overlap_fraction"]:
            checks.append({"kind": "leg_overlap", "slots": [a, b], "ratio": round(overlap / area, 2)})
    result = Image.new("RGBA", size)
    for z, tile, at in sorted(layers, key=lambda layer: layer[0]):
        result.alpha_composite(tile, at)
    box = result.getbbox()
    cropped = {slot: minus(at, box[:2]) for slot, at in points.items()}
    audit = {
        "joints": cropped,
        "issues": checks,
        "collars": collar_count,
        "origin": minus(origin, box[:2]),
    }
    if audit_area:
        # Independent back-to-front pixel ownership. Collars have no owner or score.
        painted = Image.new("L", size)
        for _, tile, at in sorted(layers, key=lambda layer: layer[0]):
            if id(tile) in owners:
                painted.paste(owners[id(tile)], at, solid(tile))
        audit["area"] = painted.histogram()[1:3]
    return result.crop(box), audit
