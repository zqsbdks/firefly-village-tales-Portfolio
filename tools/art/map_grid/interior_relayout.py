"""室内平面搬迁：逐户沿用原家具与性格物件，按确认的平面重排，保留点位名称。"""
import copy
import json


def transplant(api, old, plan):
    """按逐户平面搬家具，不缩放图片；旧房间身份用于保留性格物和点位。"""
    sources = {(i, r.key): (h, r) for i, h in enumerate(old) for r in h.r.values()}
    result = []
    assigned = set()
    carried = set()
    for fl in plan['floors']:
        styles = {}
        for spec in fl['rooms']:
            if 'source' in spec:
                _, r = sources[tuple(spec['source'])]
                spec.setdefault('name', r.name)
                styles[spec['key']] = (spec.get('wall', r.wall), spec.get('floor', r.floor))
            else:
                styles[spec['key']] = (spec['wall'], spec['floor'])
        # 门洞从家具搬入后的空格选；先建房间和外门。
        f = dict(fl, doors=[], spots={})
        h = api.FreeHouse(f, fl['title'], styles, tuple(fl['out']) if 'out' in fl else None)
        for spec in fl['rooms']:
            if 'source' not in spec:
                continue
            src = tuple(spec['source'])
            assert src not in assigned, ('重复搬入房间', src)
            assigned.add(src)
            oh, r = sources[src]
            nr = h.r[spec['key']]
            ox, oy = nr.x-r.x, nr.y-r.y
            for item_index, it in enumerate(oh.furn):
                if it[0] == 'stair':
                    continue
                is_on = it[0] == 'on'
                ix, iy = (3, 4) if is_on else (2, 3)
                x, y = it[ix], it[iy]
                if it[0] in ('w', 'wph'):
                    owner = next((q for q in oh.r.values() if q.x <= x < q.x+q.w and q.beam <= y < q.y), None)
                else:
                    # 小件用脚底定位，恰好贴下沿时仍属于上面的房间。
                    owner = next((q for q in oh.r.values() if q.has(x, y-0.001)), None)
                    if owner is None:
                        owner = next((q for q in oh.r.values() if q.has(x, y)), None)
                if owner is not r:
                    continue
                carried.add((src[0], item_index))
                # 原来画在实墙上的假浴室门，由新浴室的可通行小门替代。
                if it[0] == 'wph' and it[1] == '浴室门':
                    continue
                v = copy.deepcopy(it)
                v[ix] += ox
                v[iy] += oy
                if v[0] == 'p' and len(v) > 4:
                    v[4] += oy
                if v[0] in ('f', 'ph', 'cell'):
                    for yy in range(int(v[3]), int(v[3]+v[5])):
                        for xx in range(int(v[2]), int(v[2]+v[4])):
                            assert nr.has(xx, yy), (h.id, v, '家具越界')
                            assert (xx, yy) not in h.keep, (h.id, v, '外门被挡')
                            assert h.g.g[yy][xx] == '_', (h.id, v, '家具重叠')
                            h.g.cell('L', xx, yy)
                # 搬楼层时仍使用原房间的图，避免同名家具选中另一户的版本。
                if v[0] == 'ph':
                    art = api._base_art(oh, it)
                    if art:
                        v = ['f', art, *v[2:6]]
                elif v[0] == 'wph':
                    idx = json.loads(api._NPC_INDEX.read_text(encoding='utf-8'))
                    hits = [k for k, d in idx.items() if d.get('name') == v[1] and oh.id.removeprefix('room_') in str(d.get('use', ''))]
                    hits = hits or [k for k, d in idx.items() if d.get('name') == v[1]]
                    if hits:
                        v = ['w', 'npc/'+hits[0], v[2], v[3]]
                h.furn.append(v)
            for name, (x, y) in oh.g.spots.items():
                if r.has(x, y):
                    h.g.spots[name] = [x+ox, y+oy]
                    h.keep.add((int(x+ox), int(y+oy)))
        for key, art, dx, dy, w, height in fl.get('add', []):
            r = h.r[key]
            h.f(key, art, r.x+dx, r.y+dy, w, height)
        for key, art, dx, dy in fl.get('rugs', []):
            r = h.r[key]
            h.r_(key, art, r.x+dx, r.y+dy)
        for name, (x, y) in fl.get('move_spots', {}).items():
            assert name in h.g.spots and h.g.g[y][x] == '_', (h.id, name, '改位不在空地')
            h.g.spots[name] = [x+0.5, y+0.5]
            h.keep.add((x, y))
        for key, x, y, to, up in fl.get('stair_links', []):
            h.stairs_at(key, x, y, to, up)
        # 逐户规定相通的房间；只在两个房间的公共边开洞。
        for ak, bk, preferred in fl['links']:
            a, b = h.r[ak], h.r[bk]
            choices = []
            for y in range(h.H):
                for x in range(h.W):
                    if a.has(x-1, y) and b.has(x+1, y) or b.has(x-1, y) and a.has(x+1, y):
                        cells = [(x, y)]
                        ends = [(x-1, y), (x+1, y)]
                        if h.g.g[y][x] == '#' and all(h.g.g[yy][xx] == '_' and (xx, yy) not in h.stair_cells for xx, yy in ends):
                            choices.append((abs(y-preferred), cells, ends))
                    if y+3 < h.H and (a.has(x, y-1) and b.has(x, y+3) or b.has(x, y-1) and a.has(x, y+3)):
                        cells = [(x,y+i) for i in range(3)]
                        ends = [(x,y-1),(x,y+3)]
                        if all(h.g.g[yy][xx] == '#' for xx,yy in cells) and all(h.g.g[yy][xx] == '_' and (xx, yy) not in h.stair_cells for xx,yy in ends):
                            choices.append((abs(x-preferred), cells, ends))
            assert choices, (h.id, ak, bk, '找不到空门洞')
            _, cells, ends = min(choices, key=lambda q:q[0])
            for x,y in cells:
                h.g.cell('_',x,y)
                h.gaps.append([x,y])
            h.keep.update(ends)
        fl['doors'] = h.gaps
        fl['spots'] = {n:[x-0.5,y-0.5] for n,(x,y) in h.g.spots.items()}
        fl['furn'] = []
        for it in h.furn:
            if it[0] in ('f','ph','cell'):
                fl['furn'].append([it[1],*it[2:6],'家具'])
        assert api._reach_ok(h), (h.id, '新平面有不可达地面或点位')
        result.append(h)
    omitted = set(sources)-assigned
    assert not omitted, ('尚未搬入的房间', omitted)
    missing = [(h.id, it) for i,h in enumerate(old) for j,it in enumerate(h.furn) if it[0] != 'stair' and (i,j) not in carried]
    assert not missing, ('漏搬物件', missing)
    old_spots = {n for h in old for n in h.g.spots}
    new_spots = {n for h in result for n in h.g.spots}
    assert old_spots == new_spots, ('作息点名称发生变化', old_spots ^ new_spots)
    return result
