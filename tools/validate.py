import json, glob, os, re, sys

root = sys.argv[1]
L = lambda p: json.load(open(os.path.join(root, p), encoding="utf-8"))
errs = []
def err(m): errs.append(m)

cfg = L("data/config.json"); classes = L("data/classes.json"); skills = L("data/skills.json")
items = L("data/items.json"); mons = L("data/monsters.json"); npcs = L("data/npcs.json"); quests = L("data/quests.json")
qualities = L("data/qualities.json"); mskills = L("data/monster_skills.json")
rules = L("data/stat_rules.json")

# Phải khớp PlayerData.SLOTS trong scripts/systems/player_data.gd
EQUIP_SLOTS = ["weapon", "helmet", "armor", "gloves", "pants", "boots", "necklace", "ring1", "ring2", "disguise", "wings"]
ITEM_SLOTS = ["weapon", "helmet", "armor", "gloves", "pants", "boots", "necklace", "ring", "disguise", "wings"]  # giá trị "slot" của vật phẩm
warns = []
maps = {os.path.basename(f)[:-5]: json.load(open(f, encoding="utf-8")) for f in glob.glob(os.path.join(root, "data/maps/*.json"))}

def is_num(v): return isinstance(v, (int, float)) and not isinstance(v, bool)
def hex_ok(c): return isinstance(c, str) and len(c) in (7, 9) and c.startswith("#")

def need_item(i, where):
    if i not in items: err(f"{where}: vật phẩm '{i}' không tồn tại")

# config
sm = cfg.get("start_map");
if sm not in maps: err(f"config.start_map '{sm}' không có")
rm = cfg.get("respawn_map")
if rm not in maps: err(f"config.respawn_map '{rm}' không có")
elif cfg.get("respawn_spawn") not in maps[rm].get("spawns", {}): err("config.respawn_spawn không có")

# classes
MOVE_KINDS = ("dash", "sprint", "teleport")
for cid, c in classes.items():
    mv = c.get("movement")
    if mv is not None:
        if mv.get("kind") not in MOVE_KINDS: err(f"class {cid}.movement.kind '{mv.get('kind')}' không hợp lệ (dùng {MOVE_KINDS})")
        if float(mv.get("distance", 0)) <= 0: err(f"class {cid}.movement.distance phải > 0")
        if mv.get("kind") in ("dash", "sprint") and float(mv.get("duration", 0)) <= 0: err(f"class {cid}.movement.duration phải > 0 (lướt / nước rút)")
        for k in ("cooldown", "mp", "invuln"):
            if float(mv.get(k, 0)) < 0: err(f"class {cid}.movement.{k} không được âm")
        if not mv.get("name"): err(f"class {cid}.movement thiếu name")
        if mv.get("kind") == "teleport" and float(mv.get("distance", 0)) > 600: warns.append(f"class {cid}.movement: dịch chuyển xa hơn 600 px, camera có thể giật")
    for s in c.get("skills", []):
        if s not in skills: err(f"class {cid}: skill '{s}' không có")
    for e in c.get("start_items", []): need_item(e["id"], f"class {cid}.start_items")
    for slot, i in c.get("start_equip", {}).items():
        need_item(i, f"class {cid}.start_equip")
        if slot not in EQUIP_SLOTS: err(f"class {cid}.start_equip: ô '{slot}' không hợp lệ (dùng {EQUIP_SLOTS})")
        want = "ring" if slot in ("ring1", "ring2") else slot
        if i in items and items[i].get("slot") != want: err(f"class {cid}: {i} không phải loại '{want}'")
        if i in items and items[i].get("classes") and cid not in items[i]["classes"]: err(f"class {cid}: không dùng được {i}")
        if i in items and items[i].get("gender") and items[i]["gender"] != c.get("gender", "male"): err(f"class {cid}: {i} chỉ dành cho giới tính {items[i]['gender']}")

# phẩm chất
ranks = [q.get("rank") for q in qualities.values()]
if sorted(ranks) != list(range(len(ranks))): err("qualities.json: 'rank' phải là 0,1,2... không trùng, không hở")
for qid, q in qualities.items():
    for k in ("name", "color", "rank"):
        if k not in q: err(f"quality {qid}: thiếu '{k}'")

# luật chỉ số trang bị (data/stat_rules.json)
stats = rules.get("stats", {})
for k, d in stats.items():
    if not d.get("name"): err(f"stat_rules.stats.{k}: thiếu 'name'")
    for part in d.get("alias", []):
        if part not in stats: err(f"stat_rules.stats.{k}: alias '{part}' không có trong stats")
caps = rules.get("caps", {})
for k, v in caps.items():
    if k not in stats: err(f"stat_rules.caps: chỉ số '{k}' không có trong stats")
    if not isinstance(v, (int, float)) or v <= 0: err(f"stat_rules.caps.{k}: phải là số dương")
unlock = rules.get("bonus_unlock_rank", [])
scale = rules.get("bonus_scale", {})
if unlock != sorted(unlock) or any(not isinstance(r, int) or not 0 <= r < len(qualities) for r in unlock):
    err(f"stat_rules.bonus_unlock_rank {unlock}: phải tăng dần và mỗi số là hạng phẩm chất hợp lệ (0..{len(qualities) - 1})")
for qid in qualities:
    if qid not in scale: err(f"stat_rules.bonus_scale: thiếu phẩm chất '{qid}'")
for qid in scale:
    if qid not in qualities: err(f"stat_rules.bonus_scale: phẩm chất '{qid}' không có trong qualities.json")
for key in ("skill_level_scale", "passive_level_scale"):
    if not isinstance(rules.get(key), (int, float)) or rules[key] < 0: err(f"stat_rules.{key}: phải là số không âm")
need_range = set()   # chỉ số dùng làm dòng thưởng ngẫu nhiên / cố định -> phải có khoảng 'bonus' hoặc 'fixed'
for slot, rule in rules.get("slots", {}).items():
    if slot not in ITEM_SLOTS: err(f"stat_rules.slots: loại '{slot}' không hợp lệ (dùng {ITEM_SLOTS})")
    specs = rule.get("bonus", [])
    if len(specs) > len(unlock): err(f"stat_rules.slots.{slot}: có {len(specs)} dòng thưởng nhưng bonus_unlock_rank chỉ có {len(unlock)} mục")
    for n, sp in enumerate(specs):
        where = f"stat_rules.slots.{slot}.bonus[{n}]"
        used = []
        if "by_main" in sp:
            used += list(sp["by_main"].values())
            for mk in sp["by_main"]:
                if mk not in stats: err(f"{where}: by_main khoá '{mk}' không có trong stats")
        if "stat" in sp: used.append(sp["stat"])
        used += sp.get("random_pool", [])
        if not used: err(f"{where}: cần 'stat', 'by_main' hoặc 'random_pool'")
        if "random_pool" in sp and not sp["random_pool"]: err(f"{where}: random_pool rỗng")
        if "random_from_rank" in sp and "random_pool" not in sp: err(f"{where}: random_from_rank cần random_pool")
        if "random_from_rank" in sp and not 0 <= sp["random_from_rank"] < len(qualities): warns.append(f"{where}: random_from_rank ngoài khoảng phẩm chất")
        for k in used:
            if k not in stats: err(f"{where}: chỉ số '{k}' không có trong stats")
            else: need_range.add(k)
for k in need_range:
    d = stats.get(k, {})
    if "fixed" in d: continue
    b = d.get("bonus")
    if not (isinstance(b, list) and len(b) == 2 and 0 < b[0] <= b[1]): err(f"stat_rules.stats.{k}: dùng làm dòng thưởng nên cần 'bonus': [nhỏ, lớn] hoặc 'fixed'")
# Auto (tự đánh / tự dùng kỹ năng / tự nhặt): khối config.auto
_auto = cfg.get("auto", {})
if not isinstance(_auto, dict): err("config.auto phải là một khối {...}")
else:
    _num = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)
    for _k in ("aggro_radius", "contact_radius", "pickup_radius", "skill_tick", "loot_stuck_seconds", "potion_interval"):
        if _k in _auto and not (_num(_auto[_k]) and _auto[_k] > 0): err(f"config.auto.{_k} phải là số lớn hơn 0")
    if "heal_below" in _auto and not (_num(_auto["heal_below"]) and 0 < _auto["heal_below"] <= 1): err("config.auto.heal_below phải là số trong (0, 1] (tỉ lệ máu dưới mức này thì tự dùng kỹ năng hồi máu)")
    if "pause_after_input" in _auto and not (_num(_auto["pause_after_input"]) and _auto["pause_after_input"] >= 0): err("config.auto.pause_after_input phải là số giây không âm")
    for _k in _auto:
        if _k not in ("aggro_radius", "contact_radius", "pickup_radius", "skill_tick", "loot_stuck_seconds", "heal_below", "pause_after_input", "potion_interval"): warns.append(f"config.auto.{_k}: khoá không dùng")
    if _auto.get("contact_radius", 160) > _auto.get("aggro_radius", 300): warns.append("config.auto: contact_radius lớn hơn aggro_radius (quái áp sát được ưu tiên hơn nhặt đồ nên nên nhỏ hơn)")
if "gm_enabled" in cfg and not isinstance(cfg["gm_enabled"], bool): err("config.gm_enabled phải là true hoặc false")
if cfg.get("gm_enabled"): warns.append("config.gm_enabled đang BẬT (bảng GM / cheat): đặt false trước khi phát hành")
for _bk in ("click_to_move", "double_click_interact", "auto_attack_when_target"):
    if _bk in cfg and not isinstance(cfg[_bk], bool): err(f"config.{_bk} phải là true hoặc false")
cfg_regen = [cfg.get("hp_regen_pct"), cfg.get("mp_regen_pct")]
if not all(isinstance(v, (int, float)) and v >= 0 for v in cfg_regen): err("config: thiếu hp_regen_pct / mp_regen_pct (số không âm)")
ri = cfg.get("regen_interval", 5.0)
if not (isinstance(ri, (int, float)) and not isinstance(ri, bool) and ri >= 0.5): err("config.regen_interval phải là số giây >= 0.5 (hồi HP / Mana tính theo % mỗi regen_interval giây)")
else:
    ri_txt = f"/{int(ri) if float(ri).is_integer() else ri} giây"
    for sk in ("hp_regen", "mp_regen", "regen_pct"):
        u = str(rules.get("stats", {}).get(sk, {}).get("unit", ""))
        if sk in rules.get("stats", {}) and ri_txt not in u: warns.append(f"stat_rules.stats.{sk}.unit là '{u}' nhưng config.regen_interval = {ri}: sửa đơn vị thành '%{ri_txt}' (và nhãn 'Hồi HP / N giây' trong character_info_tab.gd) cho khớp")

# trang bị
by_line = {}   # (ô, lớp) -> {rank: {chỉ số chính: [nhỏ, lớn]}}
for iid, it in items.items():
    if it.get("type") != "equip": continue
    if it.get("slot") not in ITEM_SLOTS: err(f"item {iid}: slot '{it.get('slot')}' không hợp lệ (dùng {ITEM_SLOTS})")
    qid = it.get("quality")
    if qid not in qualities: err(f"item {iid}: quality '{qid}' không có trong qualities.json")
    if "stats" in it: warns.append(f"item {iid}: 'stats' cũ không còn tác dụng, dùng 'main': {{\"hp\": [20, 30]}}")
    main = it.get("main")
    if not isinstance(main, dict) or not main:
        if it.get("slot") not in ("disguise", "wings"): err(f"item {iid}: thiếu 'main' (khoảng chỉ số chính, ví dụ {{\"hp\": [20, 30]}})")  # Ngụy trang / Cánh không có chỉ số ngẫu nhiên
        main = {}
    for k, r in main.items():
        if k not in stats: err(f"item {iid}: chỉ số chính '{k}' không có trong stat_rules.stats")
        elif not (isinstance(r, list) and len(r) == 2 and all(isinstance(x, (int, float)) for x in r) and 0 < r[0] <= r[1]):
            err(f"item {iid}: main.{k} phải là [nhỏ, lớn] với 0 < nhỏ <= lớn")
    custom_bonus = "bonus" in it
    if custom_bonus:   # dòng thưởng riêng của món (thay luật theo ô trang bị): ItemGen.has_custom_bonus
        bl = it["bonus"]
        if not isinstance(bl, list): err(f"item {iid}: 'bonus' phải là danh sách các dòng thưởng ([] = không có dòng thưởng)"); bl = []
        for n, b in enumerate(bl):
            w = f"item {iid}: bonus[{n}]"
            if not isinstance(b, dict): err(f"{w} phải là khối {{\"stat\": ..., \"range\": [nhỏ, lớn]}}"); continue
            if ("stat" in b) == ("pool" in b): err(f"{w}: cần đúng một trong 'stat' (một chỉ số) hoặc 'pool' (danh sách chỉ số, chọn ngẫu nhiên 1)"); continue
            used = [b["stat"]] if "stat" in b else b["pool"]
            if "pool" in b and not (isinstance(b["pool"], list) and b["pool"]): err(f"{w}: 'pool' phải là danh sách không rỗng"); continue
            for k in used:
                if k not in stats: err(f"{w}: chỉ số '{k}' không có trong stat_rules.stats")
                elif "range" not in b and "fixed" not in stats[k] and "bonus" not in stats[k]: err(f"{w}: chỉ số '{k}' chưa có khoảng mặc định ('bonus' trong stat_rules.stats), hãy ghi 'range': [nhỏ, lớn]")
            if "range" in b:
                r = b["range"]
                if not (isinstance(r, list) and len(r) == 2 and all(is_num(x) for x in r) and 0 <= r[0] <= r[1]): err(f"{w}: 'range' phải là [nhỏ, lớn] với 0 <= nhỏ <= lớn")
            if "min_rank" in b and not (isinstance(b["min_rank"], int) and 0 <= b["min_rank"] < len(qualities)): err(f"{w}: 'min_rank' phải là số nguyên từ 0 tới {len(qualities) - 1} (hạng phẩm chất)")
            if "range" not in b and qid in scale and scale.get(qid, 0) <= 0: warns.append(f"{w}: không có 'range' mà phẩm chất '{qid}' có hệ số thưởng 0 nên dòng này sẽ không xuất hiện")
            for k in b:
                if k not in ("stat", "pool", "range", "min_rank"): warns.append(f"{w}: khoá '{k}' không dùng")
    if it.get("slot") in rules.get("slots", {}) or main:
        sl = rules.get("slots", {}).get(it.get("slot"))
        if sl is None and it.get("slot") in ITEM_SLOTS: err(f"item {iid}: stat_rules.slots chưa có loại '{it.get('slot')}'")
        else:
            for sp in ([] if custom_bonus else (sl or {}).get("bonus", [])):
                if "by_main" in sp:
                    for k in main:
                        if k not in sp["by_main"]: err(f"item {iid}: dòng chính '{k}' không có trong by_main của stat_rules.slots.{it.get('slot')}")
    for c in it.get("classes", []):
        if c not in classes: err(f"item {iid}: lớp '{c}' không có")
    if qid in qualities and main:
        key = (it.get("slot"), tuple(it.get("classes", [])))
        by_line.setdefault(key, {})[qualities[qid]["rank"]] = (main, iid)
for (slot, cls), line in by_line.items():
    label = f"{slot}{'/' + ','.join(cls) if cls else ''}"
    for r in range(len(qualities)):
        if r not in line: warns.append(f"{label}: chưa có phẩm chất hạng {r}")
    ordered = sorted(line.items())
    for (r1, (m1, i1)), (r2, (m2, i2)) in zip(ordered, ordered[1:]):
        for k in m1.keys() & m2.keys():          # cùng một chỉ số chính: cả đầu dưới lẫn đầu trên đều phải tăng theo phẩm chất
            if m2[k][0] <= m1[k][0] or m2[k][1] <= m1[k][1]:
                err(f"{label}: {i2} (hạng {r2}) có {k} {m2[k]} không cao hơn {i1} (hạng {r1}) {m1[k]}")
        if not (m1.keys() & m2.keys()): warns.append(f"{label}: {i1} và {i2} khác chỉ số chính, không so sánh được")
for cid in classes:   # mỗi lớp phải có vũ khí ở mọi bậc
    n = len(by_line.get(("weapon", (cid,)), {}))
    if n == 0: warns.append(f"lớp {cid}: không có vũ khí riêng")

# diện mạo nhân vật: data/appearance.json, classes.gender / classes.look, items.gender / items.look
app = L("data/appearance.json")
HAIR_STYLES = ("short", "long", "ponytail", "none")
GENDERS = list(app.get("genders", {}).keys())
if "male" not in GENDERS: err("appearance.genders: phải có 'male'")
PARTS = [p.get("id") for p in app.get("parts", [])]
if not PARTS or len(set(PARTS)) != len(PARTS): err("appearance.parts: cần ít nhất một bộ phận, id không trùng")
PART_SLOT = {}
for p in app.get("parts", []):
    if p.get("slot") not in ITEM_SLOTS or p.get("slot") == "disguise": err(f"appearance.parts: ô '{p.get('slot')}' không hợp lệ cho bộ phận '{p.get('id')}'")
    PART_SLOT[p.get("slot")] = p.get("id")
DISG = app.get("disguise_slot")
if DISG not in ITEM_SLOTS: err(f"appearance.disguise_slot '{DISG}' không hợp lệ (dùng {ITEM_SLOTS})")
KINDS = app.get("kinds", {})
for pid in PARTS:
    if not KINDS.get(pid): err(f"appearance.kinds: thiếu danh sách loại của bộ phận '{pid}'")
for g in GENDERS:
    for pid in PARTS:
        arr = app.get("auto_kinds", {}).get(g, {}).get(pid)
        if not (isinstance(arr, list) and arr): err(f"appearance.auto_kinds.{g}.{pid}: cần danh sách loại theo bậc phẩm chất"); continue
        for k in arr:
            if k not in KINDS.get(pid, []): err(f"appearance.auto_kinds.{g}.{pid}: loại '{k}' không hợp lệ (dùng {KINDS.get(pid)})")
if len(app.get("tiers", [])) != len(qualities): warns.append("appearance.tiers: số bậc khác số phẩm chất trong qualities.json (bậc dư / thiếu lấy theo hạng gần nhất)")
for pid, d in app.get("default_look", {}).get("default", {}).items():
    if pid not in PARTS or d.get("kind", "none") not in KINDS.get(pid, []) + ["none"]: err(f"appearance.default_look.default.{pid}: không hợp lệ")
def kind_ok(pid, k): return pid in PARTS and (k in KINDS.get(pid, []) or k == "none")
for cid, c in classes.items():
    if c.get("gender", "male") not in GENDERS: err(f"class {cid}.gender '{c.get('gender')}' không hợp lệ (dùng {GENDERS})")
    lk = c.get("look", {})
    for k in ("skin", "hair"):
        if k in lk and not hex_ok(lk[k]): err(f"class {cid}.look.{k} phải là màu #rrggbb")
    if lk.get("hair_style", "short") not in HAIR_STYLES: err(f"class {cid}.look.hair_style không hợp lệ (dùng {HAIR_STYLES})")
    for pid, k in lk.get("kinds", {}).items():
        if not kind_ok(pid, k): err(f"class {cid}.look.kinds.{pid}: '{k}' không hợp lệ (dùng {KINDS.get(pid)})")
    for pid, d in lk.get("default", {}).items():
        if not kind_ok(pid, d.get("kind", "none")): err(f"class {cid}.look.default.{pid}: loại '{d.get('kind')}' không hợp lệ (dùng {KINDS.get(pid)})")
        if "color" in d and not hex_ok(d["color"]): err(f"class {cid}.look.default.{pid}.color phải là màu #rrggbb")
    for pid, pth in lk.get("parts", {}).items():
        if pid not in PARTS or not isinstance(pth, str) or not pth: err(f"class {cid}.look.parts.{pid}: cần id bộ phận hợp lệ và đường dẫn ảnh")
for iid, it in items.items():
    if "gender" in it and it["gender"] not in GENDERS: err(f"item {iid}.gender '{it['gender']}' không hợp lệ (dùng {GENDERS})")
    if it.get("slot") == DISG and it.get("type") == "equip" and "look" not in it: warns.append(f"item {iid}: Ngụy trang chưa có 'look.placeholder' (chưa có ảnh sẽ vẽ Slime xanh)")
    lk = it.get("look")
    if lk is None: continue
    if it.get("type") != "equip": err(f"item {iid}: 'look' chỉ dùng cho trang bị"); continue
    slot = it.get("slot"); pid = PART_SLOT.get(slot)
    if slot != DISG and pid is None: warns.append(f"item {iid}: 'look' không có tác dụng (ô '{slot}' không thay bộ phận nào)")
    if lk.get("mode", "replace") not in ("replace", "overlay"): err(f"item {iid}.look.mode phải là 'replace' hoặc 'overlay'")
    kd = lk.get("kind")
    for k in ([kd] if isinstance(kd, str) else list((kd or {}).values())):
        if pid is not None and not kind_ok(pid, k): err(f"item {iid}.look.kind '{k}' không hợp lệ cho bộ phận '{pid}' (dùng {KINDS.get(pid)})")
    if "color" in lk and not hex_ok(lk["color"]): err(f"item {iid}.look.color phải là màu #rrggbb")
    if "tier" in lk and not (isinstance(lk["tier"], int) and 0 <= lk["tier"] <= 4): err(f"item {iid}.look.tier phải là số nguyên 0-4")
    if "height" in lk and not (is_num(lk["height"]) and lk["height"] > 0): err(f"item {iid}.look.height phải là số dương")
    ph = lk.get("placeholder")
    if ph is not None:
        if slot != DISG: err(f"item {iid}.look.placeholder chỉ dùng cho Ngụy trang")
        if ph.get("kind", "blob") not in app.get("disguise_kinds", []): err(f"item {iid}.look.placeholder.kind '{ph.get('kind')}' không hợp lệ (dùng {app.get('disguise_kinds')})")
        for k in ("color", "skin", "hair"):
            if k in ph and not hex_ok(ph[k]): err(f"item {iid}.look.placeholder.{k} phải là màu #rrggbb")
        if ph.get("hair_style", "none") not in HAIR_STYLES: err(f"item {iid}.look.placeholder.hair_style không hợp lệ (dùng {HAIR_STYLES})")
        for pid2, d in ph.get("parts", {}).items():
            if not kind_ok(pid2, d.get("kind", "none")): err(f"item {iid}.look.placeholder.parts.{pid2}: loại '{d.get('kind')}' không hợp lệ (dùng {KINDS.get(pid2)})")
            if "color" in d and not hex_ok(d["color"]): err(f"item {iid}.look.placeholder.parts.{pid2}.color phải là màu #rrggbb")

# cây kỹ năng
NEW_ATTACK_KINDS = ["spike_line", "lightning_strike", "chain_lightning", "turret", "meteor", "shockwave", "cone", "orbit", "vortex", "boomerang", "leap"]
ATTACK_KINDS = ["target_hit", "aoe_self", "aoe_target", "projectile", "beam", "dash", "chain_dash", "area", "volley"] + NEW_ATTACK_KINDS  # khớp PlayerData.ATTACK_SKILL_KINDS
SKILL_KINDS = ATTACK_KINDS + ["buff", "heal", "passive"]
SKILL_NUM = {  # kind -> các trường số bắt buộc phải là số dương
    "target_hit": ["range"], "aoe_self": ["radius"], "aoe_target": ["range", "radius"], "projectile": ["speed", "range"],
    "beam": ["length", "width"], "dash": ["range", "dash_time"], "chain_dash": ["radius", "max_targets", "dash_time"],
    "area": ["radius", "ticks", "interval"], "volley": ["radius", "max_targets", "interval"],
    "spike_line": ["length", "spikes", "spike_radius"], "lightning_strike": ["radius", "max_targets"], "chain_lightning": ["range", "jumps", "jump_range"],
    "turret": ["duration", "interval", "radius", "max_targets"], "meteor": ["range", "radius"], "shockwave": ["radius", "speed"], "cone": ["range", "angle"],
    "orbit": ["count", "orbit_radius", "duration"], "vortex": ["radius", "duration"], "boomerang": ["range", "speed"], "leap": ["range", "radius"]}
SKILL_INT = ["ticks", "max_targets", "spikes", "bolts", "jumps", "count", "rings", "hits"]  # phải là số nguyên
SKILL_NONNEG = ["delay", "interval", "fall_gap", "spread", "pull", "blast", "distance", "rot_speed", "orb_radius", "hit_radius", "strike_radius", "thickness", "overshoot"]
PLACES = ["self", "front", "target"]
TURRET_SHOTS = ["thorn", "bolt", "fire", "ice", "arrow", "beam"]
TURRET_LOOKS = ["tree", "crystal", "totem", "statue"]
AREA_FX = ["ring", "meteor", "slash_all", "beam", "hail", "circles", "arrows", "vines"]
SPECIAL_CHANCE = ["weaken_chance", "dot_chance", "freeze_chance", "burn_chance", "kill_normal", "kill_elite", "kill_boss", "crit_add", "lifesteal", "manaleech", "weaken_pct"]
SPECIAL_KEYS = set(SPECIAL_CHANCE) | {"desc", "force_crit", "crit_dmg_add", "weaken_dur", "dot_pct", "dot_dur", "freeze_dur", "chill_pct", "chill_dur",
                                      "burn_hp_pct", "burn_dur", "chill_mp_pct", "poison_def_pct", "poison_dur",
                                      "mark_delay", "mark_mult", "mark_force_crit", "mark_crit_dmg_add"}
for sid, s in skills.items():
    if s.get("kind") not in SKILL_KINDS: err(f"skill {sid}: kind '{s.get('kind')}' không hỗ trợ (dùng {SKILL_KINDS})")
    k = s.get("kind")
    if k in ATTACK_KINDS:
        for f in SKILL_NUM[k] + ["damage_mult", "cooldown"]:
            if not isinstance(s.get(f), (int, float)) or s[f] <= 0: err(f"skill {sid}: kind '{k}' cần '{f}' là số dương")
        if not isinstance(s.get("mp"), (int, float)) or s["mp"] < 0: err(f"skill {sid}: thiếu 'mp' (số không âm)")
        if k == "area":
            if s.get("center", "target") not in ("self", "target"): err(f"skill {sid}: area.center phải là 'self' hoặc 'target'")
            if s.get("center", "target") == "target" and not isinstance(s.get("range"), (int, float)): err(f"skill {sid}: area với center 'target' cần 'range'")
            if s.get("fx", "ring") not in AREA_FX: err(f"skill {sid}: area.fx '{s.get('fx')}' không hỗ trợ (dùng {AREA_FX})")
            if isinstance(s.get("ticks"), (int, float)) and s["ticks"] != int(s["ticks"]): err(f"skill {sid}: ticks phải là số nguyên")
        if k == "aoe_target" and "delay" in s and not (isinstance(s["delay"], (int, float)) and s["delay"] >= 0): err(f"skill {sid}: delay phải >= 0")
        for f in SKILL_INT:
            if f in s and not (isinstance(s[f], int) and not isinstance(s[f], bool) and s[f] >= 1): err(f"skill {sid}: {f} phải là số nguyên từ 1 trở lên")
        for f in SKILL_NONNEG:
            if f in s and not (isinstance(s[f], (int, float)) and not isinstance(s[f], bool) and s[f] >= 0): err(f"skill {sid}: {f} phải là số không âm")
        for f in ("tick", "shot_speed", "status_gap"):
            if f in s and not (isinstance(s[f], (int, float)) and not isinstance(s[f], bool) and s[f] > 0): err(f"skill {sid}: {f} phải là số dương")
        for f in ("rehit", "track"):
            if f in s and not isinstance(s[f], bool): err(f"skill {sid}: {f} phải là true hoặc false")
        if k in ("turret", "vortex"):
            if s.get("place", "front") not in PLACES: err(f"skill {sid}: place phải là một trong {PLACES}")
            if s.get("place") == "target" and not isinstance(s.get("range"), (int, float)): err(f"skill {sid}: {k} với place 'target' cần 'range'")
        if k == "turret":
            if s.get("shot", "thorn") not in TURRET_SHOTS: err(f"skill {sid}: shot '{s.get('shot')}' không hỗ trợ (dùng {TURRET_SHOTS})")
            if s.get("look", "tree") not in TURRET_LOOKS: err(f"skill {sid}: look '{s.get('look')}' không hỗ trợ (dùng {TURRET_LOOKS})")
        if k == "chain_lightning" and not (isinstance(s.get("decay", 0.85), (int, float)) and 0 < s.get("decay", 0.85) <= 2): err(f"skill {sid}: decay phải trong khoảng (0, 2]")
        if k == "cone" and isinstance(s.get("angle"), (int, float)) and s["angle"] > 360: err(f"skill {sid}: angle (độ) tối đa 360")
        if k == "orbit" and isinstance(s.get("count"), int) and s["count"] > 12: warns.append(f"skill {sid}: orbit count {s['count']} nhiều quá, vẽ và kiểm tra chạm mỗi khung hình sẽ nặng")
        if k == "spike_line" and isinstance(s.get("spikes"), int) and s["spikes"] > 40: warns.append(f"skill {sid}: spike_line spikes {s['spikes']} nhiều quá")
        if k in ("turret", "orbit", "vortex") and isinstance(s.get("duration"), (int, float)) and s["duration"] > 60: warns.append(f"skill {sid}: duration {s['duration']} giây rất dài")
    sp = s.get("special")
    if sp is not None:
        if k not in ATTACK_KINDS: err(f"skill {sid}: 'special' chỉ dùng cho kỹ năng tấn công")
        if not isinstance(sp, dict) or not sp: err(f"skill {sid}: 'special' phải là khối {{...}} không rỗng"); sp = {}
        if not str(sp.get("desc", "")).strip(): err(f"skill {sid}: special thiếu 'desc' (mô tả hiện trong cây kỹ năng)")
        for f, v in sp.items():
            if f not in SPECIAL_KEYS: err(f"skill {sid}: special.{f} không hỗ trợ (dùng {sorted(SPECIAL_KEYS)})")
            elif f in SPECIAL_CHANCE and (not isinstance(v, (int, float)) or not 0 <= v <= 1): err(f"skill {sid}: special.{f} phải từ 0 tới 1")
        for pair in (("weaken_chance", "weaken_pct"), ("dot_chance", "dot_pct"), ("freeze_chance", "freeze_dur"), ("burn_chance", "burn_hp_pct")):
            if pair[0] in sp and pair[1] not in sp: err(f"skill {sid}: special có {pair[0]} nhưng thiếu {pair[1]}")
        if "mark_delay" in sp and "mark_mult" not in sp: err(f"skill {sid}: special có mark_delay nhưng thiếu mark_mult")
    if "max_level" in s and not (isinstance(s["max_level"], int) and s["max_level"] >= 1): err(f"skill {sid}: max_level phải là số nguyên >= 1")
    if k not in ATTACK_KINDS and any(f in s for f in ("root_dur", "dot_pct", "slow", "stun_dur", "paralyze_dur", "knockback", "poison_def_pct")): warns.append(f"skill {sid}: slow / root_dur / stun_dur / paralyze_dur / dot_pct / poison_def_pct / knockback chỉ có tác dụng với kỹ năng tấn công")
    for f in ("root_dur", "dot_pct", "dot_dur", "slow", "slow_duration", "stun_dur", "paralyze_dur", "knockback", "poison_def_pct", "poison_dur"):
        if f in s and (not isinstance(s[f], (int, float)) or s[f] <= 0): err(f"skill {sid}: {f} phải là số dương")
    if s.get("kind") == "passive":
        pst = s.get("stats")
        if not isinstance(pst, dict) or not pst: err(f"skill {sid}: kỹ năng bị động cần 'stats' ví dụ {{\"hp_pct\": 5}}")
        else:
            for k, v in pst.items():
                if k not in stats: err(f"skill {sid}: stats '{k}' không có trong stat_rules.stats")
                elif not isinstance(v, (int, float)) or v <= 0: err(f"skill {sid}: stats.{k} phải là số dương")
                elif k in ("passive_lv", "attack_skill_lv"): err(f"skill {sid}: bị động không được tự cộng '{k}'")
    p = s.get("parent")
    if p is None: continue
    if p == sid or p not in skills: err(f"skill {sid}: parent '{p}' không hợp lệ"); continue
    if skills[p].get("unlock_level", 1) > s.get("unlock_level", 1):
        err(f"skill {sid}: mở khóa ở cấp {s.get('unlock_level')} nhưng parent '{p}' ở cấp {skills[p].get('unlock_level')}")
    seen, cur = {sid}, p                                   # đi ngược lên gốc, phát hiện vòng lặp
    while cur is not None and cur in skills:
        if cur in seen: err(f"skill {sid}: parent tạo thành vòng lặp"); break
        seen.add(cur); cur = skills[cur].get("parent")
for cid, c in classes.items():
    ids = c.get("skills", [])
    active = [i for i in ids if skills.get(i, {}).get("kind") != "passive"]
    if len(active) > 5: warns.append(f"lớp {cid}: có {len(active)} kỹ năng chủ động, chỉ 5 ô phím 1-5 / nút trên HUD (5 kỹ năng chủ động đầu tự vào ô, người chơi gán lại ở tab Kỹ năng)")
    for i in ids:
        if skills.get(i, {}).get("learn") is not None: warns.append(f"lớp {cid}: kỹ năng '{i}' là kỹ năng học được (có khối 'learn') nhưng nằm trong danh sách skills của lớp: nó chỉ hiện sau khi học, nên bỏ khỏi danh sách")
    if active and skills.get(active[0], {}).get("unlock_level", 1) != 1: warns.append(f"lớp {cid}: kỹ năng chủ động đầu tiên nên mở khoá ở cấp 1")
    levels = [skills.get(i, {}).get("unlock_level", 1) for i in active]
    if levels != sorted(levels): warns.append(f"lớp {cid}: kỹ năng chủ động nên xếp theo cấp mở khoá tăng dần")
    if ids and all(skills.get(i, {}).get("parent") in ids for i in ids): err(f"lớp {cid}: cây kỹ năng không có kỹ năng gốc")
    for i in ids:
        p = skills.get(i, {}).get("parent")
        if p is not None and p not in ids: err(f"lớp {cid}: kỹ năng {i} có parent '{p}' không thuộc cùng lớp")

# điểm cộng chỉ số + kỹ năng (config.json) và hiệu ứng trạng thái lên quái
ppl = cfg.get("points_per_level", {})
if not (isinstance(ppl, dict) and all(isinstance(ppl.get(k), int) and ppl[k] >= 0 for k in ("attr", "skill"))): err("config.points_per_level phải có 'attr' và 'skill' là số nguyên không âm")
for f in ("max_skill_level", "special_level"):
    if not (isinstance(cfg.get(f), int) and cfg[f] >= 1): err(f"config.{f} phải là số nguyên >= 1")
if isinstance(cfg.get("special_level"), int) and isinstance(cfg.get("max_skill_level"), int) and cfg["special_level"] > cfg["max_skill_level"]:
    warns.append("config.special_level lớn hơn max_skill_level: chỉ đạt được nhờ trang bị 'Kỹ năng tấn công +N'")
attrs = cfg.get("attributes", {})
if not isinstance(attrs, dict) or not attrs: err("config.attributes: thiếu các thuộc tính (str, agi, vit, int)"); attrs = {}
for key, a in attrs.items():
    if not a.get("name"): err(f"config.attributes.{key}: thiếu 'name'")
    pp = a.get("per_point")
    if not isinstance(pp, dict) or not pp: err(f"config.attributes.{key}: cần 'per_point' ví dụ {{\"hp\": 6}}"); continue
    for st, v in pp.items():
        if st not in stats: err(f"config.attributes.{key}.per_point: chỉ số '{st}' không có trong stat_rules.stats")
        elif not isinstance(v, (int, float)) or v <= 0: err(f"config.attributes.{key}.per_point.{st} phải là số dương")
for cid, c in classes.items():
    for key in c.get("attr_off", []):
        if key not in attrs: err(f"class {cid}.attr_off: thuộc tính '{key}' không có trong config.attributes")
    for key, extra in c.get("attr_bonus", {}).items():
        if key not in attrs: err(f"class {cid}.attr_bonus: thuộc tính '{key}' không có trong config.attributes")
        for st, v in extra.items():
            if st not in stats: err(f"class {cid}.attr_bonus.{key}: chỉ số '{st}' không có trong stat_rules.stats")
            elif not isinstance(v, (int, float)) or v <= 0: err(f"class {cid}.attr_bonus.{key}.{st} phải là số dương")
scfg = cfg.get("status", {})
for f in ("boss_cc_scale", "elite_cc_scale", "boss_dot_scale", "elite_dot_scale"):
    if not isinstance(scfg.get(f), (int, float)) or scfg[f] < 0: err(f"config.status.{f} phải là số không âm")
for f in ("chieftain_cc_scale", "chieftain_dot_scale"):
    if f in scfg and (not isinstance(scfg[f], (int, float)) or scfg[f] < 0): err(f"config.status.{f} phải là số không âm")

# kỹ năng của Boss / Tinh Anh
MSKILL_KINDS = ["aoe_self", "aoe_target", "charge", "projectile", "summon", "buff"]
MSKILL_NUM = {  # kind -> các trường số bắt buộc phải có
    "aoe_self": ["radius", "damage_mult"], "aoe_target": ["radius", "damage_mult"],
    "charge": ["length", "width", "damage_mult"], "projectile": ["speed", "range", "damage_mult"],
    "summon": ["count"], "buff": ["amount", "duration"]}
import struct
def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n": return None
    return struct.unpack(">II", head[16:24])
# hoạt ảnh kỹ năng (sprite sheet): khối "anim" trong skills.json + assets/effects/skills/<id>/<giai đoạn>.png
# (danh sách giai đoạn phải khớp SkillFx.STAGES trong scripts/entities/skill_fx.gd)
FX_STAGES = ["cast", "slash", "projectile", "hit", "beam", "warn", "warn_line", "area", "tick", "body"]
FX_ANIM_KINDS = ATTACK_KINDS + ["heal"]  # kỹ năng hồi máu chỉ có giai đoạn "cast" (quanh người lúc hồi)
FX_KINDS = {  # giai đoạn nào có tác dụng với loại kỹ năng nào
    "cast": FX_ANIM_KINDS, "hit": ATTACK_KINDS,
    "slash": ["target_hit", "dash", "chain_dash", "cone"], "projectile": ["projectile", "turret", "meteor"],
    "beam": ["beam", "dash", "chain_dash", "volley", "lightning_strike", "chain_lightning", "turret", "leap"],
    "warn": ["aoe_self", "aoe_target", "lightning_strike", "meteor"], "warn_line": ["spike_line"],
    "area": ["aoe_self", "aoe_target", "area", "spike_line", "lightning_strike", "meteor", "shockwave", "turret", "vortex", "leap"], "tick": ["area"],
    "body": ["turret", "orbit", "vortex", "boomerang"],
}
FX_KEYS = ["sheet", "frame_w", "frame_h", "frames", "fps", "loop", "scale", "offset", "rotate", "mirror", "tint", "blend", "layer", "fit",
           "anchor", "duration", "follow", "where", "count", "stretch", "zone"]
def asset_png(rel):
    for ext in ("png", "webp", "jpg"):
        pth = os.path.join(root, "assets", rel + "." + ext)
        if os.path.exists(pth): return pth
    return None
def check_sheet(where, path, cfgd):
    sz = png_size(path) if path.lower().endswith(".png") else None
    if sz is None: return
    w, h = sz
    fh = int(cfgd.get("frame_h", h)) if is_num(cfgd.get("frame_h", h)) and cfgd.get("frame_h", h) >= 1 else h
    fw = int(cfgd.get("frame_w", fh)) if is_num(cfgd.get("frame_w", fh)) and cfgd.get("frame_w", fh) >= 1 else fh
    if fw > w or fh > h: err(f"{where}: khung {fw}x{fh} lớn hơn ảnh {w}x{h}"); return
    cols, rows = w // fw, h // fh
    if w % fw or h % fh: warns.append(f"{where}: ảnh {w}x{h} không chia hết cho khung {fw}x{fh} (phần dư bị bỏ). Ảnh dải ngang mặc định: khung vuông cạnh = chiều cao ảnh")
    if is_num(cfgd.get("frames")) and cfgd["frames"] > cols * rows: err(f"{where}: frames {cfgd['frames']} nhiều hơn số khung có trong ảnh ({cols}x{rows} = {cols * rows})")
fx_sheets = set()
for sid, s in skills.items():
    anim = s.get("anim")
    if anim is None: continue
    w0 = f"skill {sid}.anim"
    if not isinstance(anim, dict): err(f"{w0} phải là object {{giai đoạn: cấu hình}}"); continue
    if s.get("kind") not in FX_ANIM_KINDS: warns.append(f"{w0}: chỉ kỹ năng tấn công ({', '.join(ATTACK_KINDS)}) và hồi máu (heal, giai đoạn cast) mới có hoạt ảnh, kỹ năng '{s.get('kind')}' bỏ qua khối này")
    for stg, c in anim.items():
        w1 = f"{w0}.{stg}"
        if stg not in FX_STAGES: err(f"{w1}: giai đoạn không có (dùng {', '.join(FX_STAGES)})"); continue
        if s.get("kind") in FX_ANIM_KINDS and s.get("kind") not in FX_KINDS[stg]: warns.append(f"{w1}: giai đoạn này không dùng cho kỹ năng loại '{s.get('kind')}' (chỉ dùng cho {', '.join(FX_KINDS[stg])})")
        if not isinstance(c, dict): err(f"{w1} phải là object"); continue
        for k, v in c.items():
            if k not in FX_KEYS: warns.append(f"{w1}.{k}: khoá không dùng (có: {', '.join(FX_KEYS)})"); continue
            if k in ("frame_w", "frame_h", "frames", "count") and not (isinstance(v, int) and not isinstance(v, bool) and v >= 1): err(f"{w1}.{k} phải là số nguyên từ 1 trở lên")
            if k in ("fps", "scale") and not (is_num(v) and v > 0): err(f"{w1}.{k} phải là số dương")
            if k == "duration" and not (is_num(v) and v >= 0): err(f"{w1}.duration phải là số giây không âm")
            if k in ("loop", "rotate", "mirror", "tint", "fit", "follow") and not isinstance(v, bool): err(f"{w1}.{k} phải là true hoặc false")
            if k == "offset" and not (isinstance(v, list) and len(v) == 2 and all(is_num(x) for x in v)): err(f"{w1}.offset phải là [x, y] (px)")
            if k == "blend" and v not in ("mix", "add"): err(f"{w1}.blend phải là \"mix\" hoặc \"add\"")
            if k == "layer" and v not in ("above", "floor"): err(f"{w1}.layer phải là \"above\" (trên nhân vật) hoặc \"floor\" (dưới nhân vật)")
            if k == "anchor" and v not in ("center", "left", "bottom"): err(f"{w1}.anchor phải là \"center\", \"left\" hoặc \"bottom\"")
            if k == "where" and v not in ("random", "targets", "feet"): err(f"{w1}.where phải là \"random\", \"targets\" hoặc \"feet\"")
            if k == "sheet" and not isinstance(v, str): err(f"{w1}.sheet phải là đường dẫn chữ (tính từ assets/, không có đuôi), ví dụ \"effects/shared/slash_a\"")
        if stg != "tick" and ("where" in c or "count" in c): warns.append(f"{w1}: where / count chỉ dùng cho giai đoạn tick")
        rel = c.get("sheet") if isinstance(c.get("sheet"), str) else f"effects/skills/{sid}/{stg}"
        pth = asset_png(rel)
        if pth: fx_sheets.add(pth); check_sheet(w1, pth, c)
        elif isinstance(c.get("sheet"), str): warns.append(f"{w1}.sheet: không tìm thấy assets/{rel}.png")
fx_root = os.path.join(root, "assets/effects/skills")
if os.path.isdir(fx_root):
    for sid in sorted(os.listdir(fx_root)):
        d = os.path.join(fx_root, sid)
        if not os.path.isdir(d) or sid.startswith("."): continue
        if sid not in skills: warns.append(f"assets/effects/skills/{sid}/: không có kỹ năng '{sid}' trong skills.json nên game bỏ qua thư mục này"); continue
        for fn in sorted(os.listdir(d)):
            base, ext = os.path.splitext(fn)
            if ext.lower() not in (".png", ".webp", ".jpg"): continue
            where = f"assets/effects/skills/{sid}/{fn}"
            if base not in FX_STAGES: warns.append(f"{where}: tên giai đoạn lạ nên game bỏ qua (hợp lệ: {', '.join(FX_STAGES)})"); continue
            k = skills[sid].get("kind")
            if k in FX_ANIM_KINDS and k not in FX_KINDS[base]: warns.append(f"{where}: giai đoạn '{base}' không dùng cho kỹ năng loại '{k}' (chỉ dùng cho {', '.join(FX_KINDS[base])}), ảnh sẽ không được phát")
            full = os.path.join(d, fn)
            cfgd = (skills[sid].get("anim") or {}).get(base, {}) if isinstance(skills[sid].get("anim"), dict) else {}
            if full not in fx_sheets and not (isinstance(cfgd, dict) and isinstance(cfgd.get("sheet"), str)): check_sheet(where, full, cfgd if isinstance(cfgd, dict) else {})

for sid, s in mskills.items():
    k = s.get("kind")
    if k not in MSKILL_KINDS: err(f"monster_skill {sid}: kind '{k}' không hỗ trợ (dùng {MSKILL_KINDS})"); continue
    for f in MSKILL_NUM[k]:
        if not isinstance(s.get(f), (int, float)) or s[f] <= 0: err(f"monster_skill {sid}: kind '{k}' cần '{f}' là số dương")
    if not s.get("name"): err(f"monster_skill {sid}: thiếu 'name'")
    if s.get("windup", 0.8) < 0.3: warns.append(f"monster_skill {sid}: windup {s.get('windup')}s quá ngắn, người chơi không kịp né")
    if k == "summon":
        t = s.get("monster")
        if t not in mons: err(f"monster_skill {sid}: summon quái '{t}' không có")
        elif mons[t].get("rank", "normal") != "normal": err(f"monster_skill {sid}: không được triệu hồi Boss / Tinh Anh ('{t}')")
        elif mons[t].get("skills"): warns.append(f"monster_skill {sid}: quái triệu hồi '{t}' có kỹ năng, nhưng bản triệu hồi sẽ không dùng")
    if k == "buff" and s.get("stat") not in ("atk", "def", "speed"): err(f"monster_skill {sid}: buff 'stat' phải là atk / def / speed")

# monsters (thường / Tinh Anh / Boss)
ecfg = cfg.get("elite", {})
if not isinstance(ecfg, dict): err("config.elite phải là một khối {...}"); ecfg = {}
if not 0 <= ecfg.get("chance", 0.04) <= 1: err("config.elite.chance phải từ 0 tới 1")
for f in ("hp_mult", "atk_mult", "def_mult", "speed_mult", "exp_mult", "gold_mult", "drop_mult", "size_mult"):
    if f in ecfg and (not isinstance(ecfg[f], (int, float)) or ecfg[f] <= 0): err(f"config.elite.{f} phải là số dương")
# quái Thủ lĩnh (config.chieftain)
ccfg = cfg.get("chieftain", {})
if not isinstance(ccfg, dict): err("config.chieftain phải là một khối {...}"); ccfg = {}
if not (isinstance(ccfg.get("kills_required", 10), int) and ccfg.get("kills_required", 10) >= 1): err("config.chieftain.kills_required phải là số nguyên >= 1")
for f in ("chance", "max_chance"):
    if f in ccfg and not (is_num(ccfg[f]) and 0 <= ccfg[f] <= 1): err(f"config.chieftain.{f} phải từ 0 tới 1")
if "chance_per_kill" in ccfg and not (is_num(ccfg["chance_per_kill"]) and 0 <= ccfg["chance_per_kill"] <= 1): err("config.chieftain.chance_per_kill phải từ 0 tới 1")
if ccfg.get("chance", 0) > ccfg.get("max_chance", 1): err("config.chieftain.chance không được lớn hơn max_chance")
if ccfg.get("max_chance", 0.3) > 0.5: warns.append("config.chieftain.max_chance > 50%: Thủ lĩnh nên hiếm")
if "max_alive" in ccfg and not (isinstance(ccfg["max_alive"], int) and ccfg["max_alive"] >= 1): err("config.chieftain.max_alive phải là số nguyên >= 1")
for f in ("hp_mult", "atk_mult", "def_mult", "speed_mult", "exp_mult", "gold_mult", "drop_mult", "size_mult"):
    if f in ccfg and (not is_num(ccfg[f]) or ccfg[f] <= 0): err(f"config.chieftain.{f} phải là số dương")
for f in ("enrage_hp",):
    if f in ccfg and not (is_num(ccfg[f]) and 0 <= ccfg[f] < 1): err(f"config.chieftain.{f} phải từ 0 tới dưới 1")
if "skill_gap" in ccfg and not (isinstance(ccfg["skill_gap"], list) and len(ccfg["skill_gap"]) == 2 and all(is_num(x) and x > 0 for x in ccfg["skill_gap"])): err("config.chieftain.skill_gap phải là [nhỏ, lớn] số dương")
if "tint" in ccfg and not hex_ok(ccfg["tint"]): err("config.chieftain.tint phải dạng #rrggbb")
if ccfg.get("hp_mult", 14) <= ecfg.get("hp_mult", 4): warns.append("config.chieftain.hp_mult nên lớn hơn config.elite.hp_mult (Thủ lĩnh phải trâu hơn Tinh Anh)")

def need_mskills(ids, where):
    for i in ids:
        if i not in mskills: err(f"{where}: kỹ năng quái '{i}' không có trong monster_skills.json")
for mid, m in mons.items():
    rank = m.get("rank", "normal")
    if rank not in ("normal", "boss"): err(f"monster {mid}: rank '{rank}' không hợp lệ (dùng normal hoặc boss; Tinh Anh và Thủ lĩnh tự sinh từ quái thường)")
    for d in m.get("drops", []): need_item(d["item"], f"monster {mid}.drops")
    for n, pool in enumerate(m.get("pools", [])):
        if not pool.get("items"): err(f"monster {mid}.pools[{n}]: danh sách items rỗng")
        for i in pool.get("items", []): need_item(i, f"monster {mid}.pools[{n}]")
        if not 0 <= pool.get("chance", 1) <= 1: err(f"monster {mid}.pools[{n}]: chance phải từ 0 tới 1")
    need_mskills(m.get("skills", []), f"monster {mid}.skills")
    if rank == "boss":
        if not m.get("skills"): err(f"boss {mid}: chưa có kỹ năng nào (trường 'skills')")
        if not m.get("pools") and not any(d.get("chance", 0) >= 1 for d in m.get("drops", [])): warns.append(f"boss {mid}: không có phần thưởng đảm bảo (pools hoặc drop chance 1.0)")
        if not 0 <= m.get("enrage_hp", 0) < 1: err(f"boss {mid}: enrage_hp phải từ 0 tới dưới 1 (0 = không nổi cuồng)")
        if m.get("respawn", 0) < 60: warns.append(f"boss {mid}: respawn {m.get('respawn')}s ngắn, Boss sẽ bị cày liên tục")
        if "elite" in m: warns.append(f"boss {mid}: khối 'elite' không có tác dụng với Boss")
        if "chieftain" in m: warns.append(f"boss {mid}: khối 'chieftain' không có tác dụng với Boss")
    e = m.get("elite")
    if isinstance(e, dict):
        need_mskills(e.get("skills", []), f"monster {mid}.elite.skills")
        for d in e.get("drops", []): need_item(d["item"], f"monster {mid}.elite.drops")
        if not 0 <= e.get("chance", 0) <= 1: err(f"monster {mid}.elite.chance phải từ 0 tới 1")
    elif e is not None and e is not False: err(f"monster {mid}: 'elite' phải là khối {{...}} hoặc false")
    if rank == "normal" and e is not False and not (isinstance(e, dict) and e.get("skills")) and not ecfg.get("skills"):
        warns.append(f"monster {mid}: bản Tinh Anh không có kỹ năng (thêm 'elite': {{'skills': [...]}})")
    c = m.get("chieftain")
    if isinstance(c, dict):
        need_mskills(c.get("skills", []), f"monster {mid}.chieftain.skills")
        for d in c.get("drops", []): need_item(d["item"], f"monster {mid}.chieftain.drops")
        for n, pool in enumerate(c.get("pools", [])):
            if not pool.get("items"): err(f"monster {mid}.chieftain.pools[{n}]: danh sách items rỗng")
            for i in pool.get("items", []): need_item(i, f"monster {mid}.chieftain.pools[{n}]")
            if not 0 <= pool.get("chance", 1) <= 1: err(f"monster {mid}.chieftain.pools[{n}]: chance phải từ 0 tới 1")
        for f in ("hp_mult", "atk_mult", "def_mult", "speed_mult", "exp_mult", "gold_mult", "drop_mult", "size_mult"):
            if f in c and (not is_num(c[f]) or c[f] <= 0): err(f"monster {mid}.chieftain.{f} phải là số dương")
        if "chance_mult" in c and not (is_num(c["chance_mult"]) and c["chance_mult"] >= 0): err(f"monster {mid}.chieftain.chance_mult phải là số không âm")
        for f in ("color", "tint"):
            if f in c and not hex_ok(c[f]): err(f"monster {mid}.chieftain.{f} phải dạng #rrggbb")
        if "sprite" in c and not (isinstance(c["sprite"], dict) and c["sprite"].get("path")): err(f"monster {mid}.chieftain.sprite phải là khối {{'path': ...}}")
        if "def_bonus" in c and not is_num(c["def_bonus"]): err(f"monster {mid}.chieftain.def_bonus phải là số")
    elif c is not None and c is not False: err(f"monster {mid}: 'chieftain' phải là khối {{...}} hoặc false")
    if rank == "normal" and c is not False:
        cc = c if isinstance(c, dict) else {}
        if not cc.get("skills") and not ccfg.get("skills"): warns.append(f"monster {mid}: bản Thủ lĩnh không có kỹ năng (thêm 'chieftain': {{'skills': [...]}})")
        if not any(k in cc for k in ("name", "color", "tint", "sprite")): warns.append(f"monster {mid}: bản Thủ lĩnh chưa có tên / màu / sprite riêng nên trông giống quái gốc (thêm name, color, tint hoặc sprite vào 'chieftain')")
        if "name" in cc and (cc["name"] == m.get("name") or cc["name"] == (e.get("name") if isinstance(e, dict) else None)): warns.append(f"monster {mid}: tên Thủ lĩnh trùng tên quái gốc / Tinh Anh")
        if "name" in cc and any(cc["name"] == o.get("name") for o in mons.values()): warns.append(f"monster {mid}: tên Thủ lĩnh '{cc['name']}' trùng tên một quái khác")

# npcs
for nid, n in npcs.items():
    for i in n.get("shop", []) or []: need_item(i, f"npc {nid}.shop")
    for q in n.get("quests", []):
        if q not in quests: err(f"npc {nid}: quest '{q}' không có")
        elif quests[q].get("giver") != nid: err(f"npc {nid} liệt kê '{q}' nhưng giver là '{quests[q].get('giver')}'")

# quests
for qid, q in quests.items():
    g = q.get("giver")
    if g not in npcs: err(f"quest {qid}: giver '{g}' không có")
    elif qid not in npcs[g].get("quests", []): err(f"quest {qid}: NPC '{g}' không liệt kê nhiệm vụ này")
    if q.get("prereq") and q["prereq"] not in quests: err(f"quest {qid}: prereq không có")
    for k in ("offer", "progress", "done"):
        if k not in q: err(f"quest {qid}: thiếu '{k}'")
    for o in q["objectives"]:
        if o["type"] == "kill" and o["target"] not in mons: err(f"quest {qid}: quái '{o['target']}' không có")
        if o["type"] == "collect": need_item(o.get("item", ""), f"quest {qid}.objective")
    for it in q.get("reward", {}).get("items", []): need_item(it["id"], f"quest {qid}.reward")

# maps
for mid, m in maps.items():
    grid = m["grid"]; H = len(grid); W = len(grid[0]); tiles = m["tiles"]
    for y, row in enumerate(grid):
        if len(row) != W: err(f"map {mid}: hàng {y} dài {len(row)} (chuẩn {W})")
        for x, ch in enumerate(row):
            if ch not in tiles: err(f"map {mid}: ký tự '{ch}' tại ({x},{y}) chưa khai báo"); break
    solid = lambda x, y: 0 <= x < W and 0 <= y < H and x < len(grid[y]) and tiles.get(grid[y][x], {}).get("solid", False)
    for name, (x, y) in m.get("spawns", {}).items():
        if not (0 <= x < W and 0 <= y < H): err(f"map {mid}: spawn '{name}' ngoài map")
        elif solid(x, y): err(f"map {mid}: spawn '{name}' nằm trên ô chặn")
    for p in m.get("portals", []):
        x, y, w, h = p["rect"]
        if x < 0 or y < 0 or x + w > W or y + h > H: err(f"map {mid}: cổng → {p['to']} vượt biên (rect {p['rect']}, map {W}x{H})")
        if p["to"] not in maps: err(f"map {mid}: cổng tới map '{p['to']}' không có")
        elif p["spawn"] == "@stone":
            if not any(isinstance(npcs.get(n["id"], {}).get("teleport"), dict) for n in maps[p["to"]].get("npcs", [])): err(f"map {mid}: cổng tới '{p['to']}' dùng spawn '@stone' nhưng map đó chưa có đá dịch chuyển")
        elif p["spawn"] not in maps[p["to"]].get("spawns", {}): err(f"map {mid}: cổng tới '{p['to']}' dùng spawn '{p['spawn']}' không có")
    for n in m.get("npcs", []):
        if n["id"] not in npcs: err(f"map {mid}: NPC '{n['id']}' không có trong npcs.json")
        x, y = n["pos"]
        if solid(x, y): err(f"map {mid}: NPC '{n['id']}' đứng trên ô chặn")
    for s in m.get("spawners", []):
        if s["monster"] not in mons: err(f"map {mid}: quái '{s['monster']}' không có")
        elif mons[s["monster"]].get("rank") == "boss" and s.get("max", 1) != 1: err(f"map {mid}: Boss '{s['monster']}' phải để max = 1")
        x, y = s["pos"]
        if solid(x, y): err(f"map {mid}: spawner '{s['monster']}' đặt trên ô chặn ({x},{y})")

# Gem, cường hóa, đục lỗ / khảm đá (data/forge.json + items / npcs / quests / config.rank_drops)
forge = L("data/forge.json")
SERVICES = ["enhance", "socket", "wings", "storage"]  # "storage" = nút Kho đồ trong hội thoại (mở rương đồ), không phải dịch vụ của thợ
def num_list(v, n, where, lo=None, hi=None):
    if not (isinstance(v, list) and len(v) == n and all(is_num(x) for x in v)):
        err(f"{where}: phải là mảng {n} số"); return False
    for x in v:
        if (lo is not None and x < lo) or (hi is not None and x > hi): err(f"{where}: giá trị {x} ngoài khoảng [{lo}, {hi}]")
    return True
enh = forge.get("enhance", {})
mx = enh.get("max_level", 0)
if not isinstance(mx, int) or mx < 1: err("forge.enhance.max_level phải là số nguyên >= 1"); mx = 0
if not is_num(enh.get("bonus_per_level")) or enh.get("bonus_per_level", -1) < 0: err("forge.enhance.bonus_per_level phải là số không âm")
dg = enh.get("downgrade_from_level")
if not isinstance(dg, int) or not 1 <= dg <= max(mx, 1): err("forge.enhance.downgrade_from_level phải nằm trong 1..max_level")
for k in ("shard_item", "stone_item"): need_item(enh.get(k), f"forge.enhance.{k}")
if mx:
    if num_list(enh.get("rates"), mx, "forge.enhance.rates", 0.01, 100):
        r = enh["rates"]
        if r[0] != 100: warns.append("forge.enhance.rates[0] nên là 100 (cấp đầu luôn thành công)")
        if r != sorted(r, reverse=True): warns.append("forge.enhance.rates không giảm dần")
    costs = enh.get("costs", [])
    if not (isinstance(costs, list) and len(costs) == mx): err(f"forge.enhance.costs: phải có {mx} phần tử")
    else:
        for n, c in enumerate(costs):
            for k in ("shard", "stone", "gold"):
                if not isinstance(c.get(k), int) or c[k] < 0: err(f"forge.enhance.costs[{n}].{k}: phải là số nguyên không âm")
for cid, c in enh.get("clovers", {}).items():
    need_item(cid, "forge.enhance.clovers")
    if not is_num(c.get("luck")) or not 0 <= c["luck"] <= 100: err(f"forge.enhance.clovers.{cid}.luck phải trong 0..100")
    if not isinstance(c.get("protect"), bool): err(f"forge.enhance.clovers.{cid}.protect phải là true / false")
    if cid in items and not (items[cid].get("gem_price", 0) > 0 or items[cid].get("price", 0) > 0): warns.append(f"cỏ '{cid}' chưa có giá (gem_price / price)")
sk = forge.get("socket", {})
ms = sk.get("max_sockets", 0)
if not isinstance(ms, int) or ms < 1: err("forge.socket.max_sockets phải là số nguyên >= 1"); ms = 0
need_item(sk.get("drill_item"), "forge.socket.drill_item")
if ms:
    if num_list(sk.get("rates"), ms, "forge.socket.rates", 0.01, 100):
        if sk["rates"] != sorted(sk["rates"], reverse=True): warns.append("forge.socket.rates không giảm dần")
    costs = sk.get("costs", [])
    if not (isinstance(costs, list) and len(costs) == ms): err(f"forge.socket.costs: phải có {ms} phần tử")
    else:
        for n, c in enumerate(costs):
            for k in ("drill", "gold", "gems"):
                if not isinstance(c.get(k), int) or c[k] < 0: err(f"forge.socket.costs[{n}].{k}: phải là số nguyên không âm")
for kind, st in sk.get("stones", {}).items():
    where = f"forge.socket.stones.{kind}"
    for k in ("name", "color", "stats"):
        if k not in st: err(f"{where}: thiếu '{k}'")
    for sl in st.get("slots", []):
        if sl not in ITEM_SLOTS: err(f"{where}.slots: '{sl}' không hợp lệ (dùng {ITEM_SLOTS})")
    for k, vals in st.get("stats", {}).items():
        if k not in stats: err(f"{where}.stats: chỉ số '{k}' không có trong stat_rules.stats")
        if num_list(vals, 5, f"{where}.stats.{k}", 0) and vals != sorted(vals): err(f"{where}.stats.{k}: phải tăng dần theo cấp đá")
    for lvl in range(1, 6):
        sid = f"stone_{kind}_{lvl}"
        it = items.get(sid)
        if it is None: err(f"{where}: thiếu vật phẩm '{sid}' trong items.json"); continue
        if it.get("stone") != {"kind": kind, "level": lvl}: err(f"item {sid}: 'stone' phải là {{\"kind\": \"{kind}\", \"level\": {lvl}}}")
for iid, it in items.items():
    if "stone" in it:
        st = it["stone"]
        if not (isinstance(st, dict) and st.get("kind") in sk.get("stones", {}) and st.get("level") in range(1, 6)): err(f"item {iid}: 'stone' không hợp lệ")
    if "gem_price" in it and not (isinstance(it["gem_price"], int) and it["gem_price"] > 0): err(f"item {iid}: gem_price phải là số nguyên > 0")
    if "desc" in it and not isinstance(it["desc"], str): err(f"item {iid}: desc phải là chữ")
    if "bonus" in it and it.get("type") != "equip": warns.append(f"item {iid}: 'bonus' chỉ có tác dụng với trang bị")
    if "no_sell" in it and not isinstance(it["no_sell"], bool): err(f"item {iid}: no_sell phải là true hoặc false")
placed = {n["id"] for m in maps.values() for n in m.get("npcs", [])}
for nid, n in npcs.items():
    for sv in n.get("services", []):
        if sv not in SERVICES: err(f"npc {nid}: dịch vụ '{sv}' không hợp lệ (dùng {SERVICES})")
        elif nid not in placed: warns.append(f"npc {nid} có dịch vụ '{sv}' nhưng chưa đặt trên map nào")
for sv in SERVICES:
    if sv != "storage" and not any(sv in n.get("services", []) for n in npcs.values()): warns.append(f"chưa có NPC nào làm dịch vụ '{sv}'")
rd = cfg.get("rank_drops", {})
for rk, t in rd.items():
    if rk.startswith("_"): continue
    if rk not in ("normal", "elite", "chieftain", "boss"): err(f"config.rank_drops: hạng '{rk}' không hợp lệ (normal / elite / chieftain / boss)"); continue
    def chance_ok(c, w):
        if not (is_num(c) and 0 <= c <= 1): err(f"{w}: chance phải trong 0..1")
    def count_ok(c, w):
        if not (isinstance(c, list) and len(c) == 2 and all(isinstance(x, int) for x in c) and 1 <= c[0] <= c[1]): err(f"{w}: count phải là [nhỏ, lớn] số nguyên >= 1")
    if "gem" in t: chance_ok(t["gem"].get("chance"), f"config.rank_drops.{rk}.gem"); count_ok(t["gem"].get("count"), f"config.rank_drops.{rk}.gem")
    for n, e in enumerate(t.get("items", [])):
        w = f"config.rank_drops.{rk}.items[{n}]"
        need_item(e.get("item"), w); chance_ok(e.get("chance"), w); count_ok(e.get("count"), w)
    if "stones" in t:
        w = f"config.rank_drops.{rk}.stones"
        chance_ok(t["stones"].get("chance"), w)
        lv = t["stones"].get("levels", {})
        if not lv or any(k not in ("1", "2", "3", "4", "5") or not is_num(v) or v <= 0 for k, v in lv.items()): err(f"{w}.levels: khoá là cấp đá '1'..'5', giá trị là trọng số > 0")
    if rk == "normal" and t.get("gem", {}).get("chance", 0) > 0.02: warns.append("config.rank_drops.normal.gem.chance > 2%: Gem là tiền tệ hiếm, quái thường nên rơi cực thấp")
if not (rd.get("normal", {}).get("gem", {}).get("chance", 0) < rd.get("elite", {}).get("gem", {}).get("chance", 0) < rd.get("boss", {}).get("gem", {}).get("chance", 0)):
    warns.append("config.rank_drops: tỉ lệ rơi Gem nên tăng dần normal < elite < boss")
if "chieftain" in rd and not (rd.get("elite", {}).get("gem", {}).get("chance", 0) < rd["chieftain"].get("gem", {}).get("chance", 0) <= rd.get("boss", {}).get("gem", {}).get("chance", 0)):
    warns.append("config.rank_drops: tỉ lệ rơi Gem của Thủ lĩnh nên nằm giữa Tinh Anh và Boss")
if "chieftain" not in rd: warns.append("config.rank_drops: chưa có bảng 'chieftain' cho quái Thủ lĩnh")
# Cánh (data/wings.json + items "wing" + config.rank_drops / dungeon_drops + NPC dịch vụ "wings")
COST_KEYS = ("blue", "yellow", "purple", "orange", "bone", "gold")
FEATHERS = ("blue", "yellow", "purple", "orange")
wings_path = os.path.join(root, "data/wings.json")
if not os.path.exists(wings_path):
    warns.append("chưa có data/wings.json: tính năng Cánh sẽ không chạy")
else:
    W = L("data/wings.json")
    def cost_ok(c, w):
        if not isinstance(c, dict): err(f"{w}: phải là khối {{blue, yellow, purple, orange, bone, gold: số}}"); return
        for k, v in c.items():
            if k.startswith("_"): continue
            if k not in COST_KEYS: err(f"{w}: khoá '{k}' không hợp lệ (dùng {list(COST_KEYS)})")
            elif not (isinstance(v, int) and not isinstance(v, bool) and v >= 0): err(f"{w}.{k}: phải là số nguyên không âm")
        if not any(isinstance(v, int) and v > 0 for k, v in c.items() if not k.startswith("_")): warns.append(f"{w}: chi phí rỗng (miễn phí)")
    if W.get("slot") != "wings": err("wings.slot phải là 'wings' (ô trang bị Cánh)")
    feathers = W.get("feathers", {})
    for col in FEATHERS:
        if col not in feathers: err(f"wings.feathers: thiếu lông '{col}'")
        else: need_item(feathers[col], f"wings.feathers.{col}")
    need_item(W.get("bone_item"), "wings.bone_item")
    bch = W.get("bone_chance", 0.5)
    if not (is_num(bch) and 0 <= bch <= 1): err("wings.bone_chance phải trong 0..1")
    bcn = W.get("bone_count", [1, 1])
    if not (isinstance(bcn, list) and len(bcn) == 2 and all(isinstance(x, int) for x in bcn) and 1 <= bcn[0] <= bcn[1]): err("wings.bone_count phải là [nhỏ, lớn] số nguyên >= 1")
    cost_ok(W.get("craft", {}), "wings.craft")
    we = W.get("enhance", {})
    wmax = we.get("max_level", 10)
    if not (isinstance(wmax, int) and wmax >= 1): err("wings.enhance.max_level phải là số nguyên >= 1"); wmax = 10
    steps = we.get("steps", [])
    if not isinstance(steps, list) or not steps: err("wings.enhance.steps phải là danh sách chi phí (mỗi bước nâng một cấp)"); steps = []
    elif len(steps) < wmax: warns.append(f"wings.enhance.steps chỉ có {len(steps)} bước nhưng max_level = {wmax}: các cấp sau dùng lại bước cuối")
    for n, c in enumerate(steps): cost_ok(c, f"wings.enhance.steps[{n}]")
    rts = we.get("rates", [])
    if not isinstance(rts, list) or any(not (is_num(r) and 0 < r <= 100) for r in rts): err("wings.enhance.rates: mỗi bước là số trong (0, 100]")
    elif rts and len(rts) < wmax: warns.append(f"wings.enhance.rates chỉ có {len(rts)} mục nhưng max_level = {wmax}")
    wtypes = W.get("types", {})
    if not wtypes: err("wings.types: cần ít nhất một loại cánh")
    for tid, t in wtypes.items():
        w = f"wings.types.{tid}"
        if not t.get("name"): err(f"{w}: thiếu 'name'")
        iid = t.get("item")
        if iid not in items: err(f"{w}.item: vật phẩm '{iid}' không tồn tại")
        else:
            it = items[iid]
            if it.get("type") != "equip" or it.get("slot") != "wings": err(f"{w}.item '{iid}': phải là trang bị có slot 'wings'")
            if it.get("wing") != tid: err(f"item {iid}: trường 'wing' phải là '{tid}'")
        if t.get("stat") not in stats: err(f"{w}.stat: chỉ số '{t.get('stat')}' không có trong stat_rules.stats")
        if not (is_num(t.get("base")) and t["base"] >= 0): err(f"{w}.base phải là số không âm")
        if not (is_num(t.get("per_level")) and t["per_level"] >= 0): err(f"{w}.per_level phải là số không âm")
        if "color" in t and not hex_ok(t["color"]): err(f"{w}.color phải dạng #rrggbb")
        if "craft" in t: cost_ok(t["craft"], w + ".craft")
        k = t.get("stat")
        if k in caps and is_num(t.get("base")) and is_num(t.get("per_level")) and t["base"] + t["per_level"] * wmax > caps[k]:
            warns.append(f"{w}: chỉ số ở cấp tối đa ({t['base'] + t['per_level'] * wmax:g}) vượt giới hạn {caps[k]} trong stat_rules.caps")
        if k in cfg.get("attributes", {}) and k not in stats: err(f"{w}: chỉ số điểm thuộc tính '{k}' cần khai báo trong stat_rules.stats")
    for iid, it in items.items():
        if "wing" in it and (it.get("type") != "equip" or it["wing"] not in wtypes): err(f"item {iid}: 'wing' = '{it['wing']}' không phải loại cánh trong wings.json")
        if it.get("slot") == "wings" and "wing" not in it: err(f"item {iid}: ô 'wings' cần trường 'wing' (loại cánh)")
    tiers = W.get("tiers", [])
    if not isinstance(tiers, list) or not tiers: warns.append("wings.tiers rỗng: cánh sẽ chỉ có một màu viền")
    else:
        prev = -1
        for n, tr in enumerate(tiers):
            if not (isinstance(tr, dict) and isinstance(tr.get("from"), int) and tr["from"] > prev): err(f"wings.tiers[{n}]: 'from' phải là số nguyên tăng dần"); break
            prev = tr["from"]
            if tr.get("feather") not in FEATHERS: err(f"wings.tiers[{n}].feather phải là một trong {list(FEATHERS)}")
        if tiers[0].get("from") != 0: err("wings.tiers[0].from phải là 0")
    if not (is_num(W.get("image_scale", 1.0)) and W.get("image_scale", 1.0) > 0): err("wings.image_scale phải là số dương")
    # nguồn lông: rank_drops + dungeon_drops (mỗi loại lông nên có nơi rơi)
    dd = cfg.get("dungeon_drops", {})
    drop_src = {e.get("item") for t in cfg.get("rank_drops", {}).values() if isinstance(t, dict) for e in t.get("items", [])} \
             | {e.get("item") for e in dd.get("items", [])}
    for col, fid in feathers.items():
        if fid not in drop_src: warns.append(f"wings.feathers.{col}: '{fid}' chưa rơi từ đâu (config.rank_drops / dungeon_drops)")
    if not any(isinstance(m, dict) and m.get("slot") == "wings" for m in items.values()): warns.append("chưa có vật phẩm cánh nào (slot 'wings')")
dd = cfg.get("dungeon_drops", {})
if dd:
    for n, e in enumerate(dd.get("items", [])):
        w = f"config.dungeon_drops.items[{n}]"
        need_item(e.get("item"), w)
        if not (is_num(e.get("chance")) and 0 <= e["chance"] <= 1): err(f"{w}: chance phải trong 0..1")
        c = e.get("count", [1, 1])
        if not (isinstance(c, list) and len(c) == 2 and all(isinstance(x, int) for x in c) and 1 <= c[0] <= c[1]): err(f"{w}: count phải là [nhỏ, lớn] số nguyên >= 1")
for qid, q in quests.items():
    g = q.get("reward", {}).get("gems", 0)
    if not isinstance(g, int) or g < 0: err(f"quest {qid}: reward.gems phải là số nguyên không âm")
for nid, n in npcs.items():
    for i in n.get("shop", []):
        if i in items and items[i].get("gem_price", 0) <= 0 and items[i].get("price", 0) <= 0: warns.append(f"npc {nid}: bán '{i}' nhưng chưa có giá")

# Thú cưng (data/pets.json) và thú cưỡi (data/mounts.json)
pets = L("data/pets.json")
mounts = L("data/mounts.json")
pc = cfg.get("pets", {})
for k in ("max_level", "exp_base", "exp_power", "power_per_level", "support_per_level", "follow_distance", "teleport_distance", "engage_range", "crit_chance", "crit_multiplier", "exp_share"):
    if not is_num(pc.get(k)) or pc[k] < 0: err(f"config.pets.{k}: phải là số không âm")
pet_max = int(pc.get("max_level", 30)) if is_num(pc.get("max_level")) else 30
ATK_KINDS = ["strike", "bolt", "nova"]; SUP_KINDS = ["heal", "mana", "buff"]
for pid, d in pets.items():
    w = f"pet {pid}"
    for k in ("name", "color", "attack", "skills"):
        if k not in d: err(f"{w}: thiếu '{k}'")
    if d.get("move") not in ("ground", "fly"): err(f"{w}: move phải là 'ground' hoặc 'fly'")
    if not hex_ok(d.get("color")): err(f"{w}: color phải dạng #rrggbb")
    for k in ("size", "atk_ratio", "speed"):
        if not is_num(d.get(k)) or d[k] <= 0: err(f"{w}: {k} phải là số > 0")
    if d.get("move") == "fly" and not is_num(d.get("hover", 24)): err(f"{w}: hover phải là số")
    a = d.get("attack", {})
    if a.get("kind") not in ("melee", "ranged"): err(f"{w}.attack.kind phải là 'melee' hoặc 'ranged'")
    for k in ("range", "cooldown"):
        if not is_num(a.get(k)) or a[k] <= 0: err(f"{w}.attack.{k} phải là số > 0")
    sks = d.get("skills", [])
    if not sks: err(f"{w}: cần ít nhất 1 chiêu")
    seen = set()
    for n, sk in enumerate(sks):
        ww = f"{w}.skills[{n}]"
        sid = sk.get("id")
        if not sid or sid in seen: err(f"{ww}: id thiếu hoặc trùng"); 
        seen.add(sid)
        if not sk.get("name"): err(f"{ww}: thiếu name")
        ul = sk.get("unlock_level")
        if not isinstance(ul, int) or not 1 <= ul <= pet_max: err(f"{ww}.unlock_level phải là số nguyên trong 1..{pet_max}")
        if not is_num(sk.get("cooldown")) or sk["cooldown"] <= 0: err(f"{ww}.cooldown phải là số > 0")
        kind = sk.get("kind")
        if kind not in ATK_KINDS + SUP_KINDS: err(f"{ww}.kind '{kind}' không hợp lệ (dùng {ATK_KINDS + SUP_KINDS})"); continue
        need = {"strike": ["mult", "range"], "bolt": ["mult", "range"], "nova": ["mult", "radius"], "heal": ["heal_pct", "hp_below"], "mana": ["mana_pct", "mp_below"], "buff": ["stat", "amount", "duration"]}[kind]
        for k in need:
            if k not in sk: err(f"{ww}: chiêu '{kind}' thiếu '{k}'")
        if kind == "nova" and sk.get("at", "self") not in ("self", "target"): err(f"{ww}.at phải là 'self' hoặc 'target'")
        if kind == "buff":
            if sk.get("stat") not in ("atk", "def", "speed"): err(f"{ww}.stat phải là atk / def / speed")
            if sk.get("when", "combat") not in ("combat", "any"): err(f"{ww}.when phải là 'combat' hoặc 'any'")
        for k in ("heal_pct", "hp_below", "mana_pct", "mp_below", "slow"):
            if k in sk and not (is_num(sk[k]) and 0 < sk[k] <= 1): err(f"{ww}.{k} phải trong (0, 1]")
        if not hex_ok(sk.get("color", "#ffffff")): err(f"{ww}.color phải dạng #rrggbb")
    if sks and min((sk.get("unlock_level", 99) for sk in sks), default=99) != 1: warns.append(f"{w}: nên có ít nhất 1 chiêu mở ở cấp 1")
    if not any(sk.get("kind") in ATK_KINDS for sk in sks) and a.get("kind") == "melee" and d.get("atk_ratio", 1) < 0.3: warns.append(f"{w}: thú cận chiến mà không có chiêu tấn công và atk_ratio thấp")
for mid, d in mounts.items():
    w = f"mount {mid}"
    for k in ("name", "color", "speed_pct", "req_level"):
        if k not in d: err(f"{w}: thiếu '{k}'")
    if not hex_ok(d.get("color")): err(f"{w}: color phải dạng #rrggbb")
    if not is_num(d.get("speed_pct")) or not 0 < d["speed_pct"] <= 200: err(f"{w}: speed_pct phải trong (0, 200]")
    if not isinstance(d.get("req_level"), int) or not 1 <= d["req_level"] <= cfg.get("max_level", 50): err(f"{w}: req_level phải là số nguyên từ 1 tới max_level")
    for k in ("size", "rider_lift"):
        if k in d and not is_num(d[k]): err(f"{w}.{k} phải là số")
    if "rider_crop" in d and not (is_num(d["rider_crop"]) and 0 <= d["rider_crop"] <= 0.8): err(f"{w}.rider_crop phải trong [0, 0.8] (phần khung sprite người cưỡi bị cắt ở dưới để giấu chân)")
    if "sprite_front" in d and not (isinstance(d["sprite_front"], dict) and d["sprite_front"].get("path")): err(f"{w}.sprite_front phải là khối sprite có 'path' (lớp phủ vẽ sau người cưỡi)")
granted = {"pet": set(), "mount": set()}
for iid, it in items.items():
    if it.get("type") == "companion":
        c = it.get("companion", {})
        pool = pets if c.get("kind") == "pet" else mounts if c.get("kind") == "mount" else None
        if pool is None or c.get("id") not in pool: err(f"item {iid}: companion phải là {{kind: pet|mount, id: <id có thật>}}")
        else: granted[c["kind"]].add(c["id"])
        if it.get("stack", 1) != 1: warns.append(f"item {iid}: trứng / dây cương nên có stack = 1")
        src = (iid in {i for n in npcs.values() for i in n.get("shop", [])}) or any(e.get("item") == iid for t in cfg.get("rank_drops", {}).values() if isinstance(t, dict) for e in t.get("items", [])) \
              or any(iid == (i.get("id") if isinstance(i, dict) else i) for q in quests.values() for i in q.get("reward", {}).get("items", [])) \
              or any(iid == e.get("item") or iid in e.get("items", []) for m in mons.values() for key in ("drops", "pools") for e in m.get(key, []) if isinstance(e, dict))
        if not src: warns.append(f"item {iid} chưa có nguồn nào (shop / rơi / thưởng nhiệm vụ)")
# rương báu: type "chest" + khối "chest" {rolls, loot} (xem scripts/systems/chests.gd)
def _rng(v, lo_min):
    return isinstance(v, list) and len(v) == 2 and all(isinstance(x, int) and not isinstance(x, bool) for x in v) and v[0] >= lo_min and v[0] <= v[1]
for iid, it in items.items():
    if it.get("type") != "chest":
        if "chest" in it: warns.append(f"item {iid}: khối 'chest' chỉ có tác dụng với type 'chest'")
        continue
    w = f"item {iid} (rương)"
    if "quality" in it and it["quality"] not in qualities: err(f"{w}: quality '{it['quality']}' không có trong qualities.json")
    elif "quality" not in it: warns.append(f"{w}: chưa có quality (Vàng / Tím / Cam...) nên không có viền màu")
    ch = it.get("chest")
    if not isinstance(ch, dict): err(f"{w}: thiếu khối 'chest' {{\"rolls\": [1, 1], \"loot\": [...]}}"); continue
    for k in ch:
        if k not in ("rolls", "loot"): warns.append(f"{w}.chest.{k}: khoá không dùng (chỉ có rolls, loot)")
    if "rolls" in ch and not _rng(ch["rolls"], 1): err(f"{w}: rolls phải là [nhỏ, lớn] số nguyên, nhỏ >= 1 và nhỏ <= lớn")
    loot = ch.get("loot")
    if not isinstance(loot, list) or not loot: err(f"{w}: 'loot' phải là danh sách không rỗng"); continue
    total = 0; worst = 0
    for n, e in enumerate(loot):
        t = f"{w}.loot[{n}]"
        if not isinstance(e, dict): err(f"{t} phải là object"); continue
        wt = e.get("weight")
        if not (isinstance(wt, (int, float)) and not isinstance(wt, bool) and wt > 0): err(f"{t}: weight phải là số > 0")
        else: total += wt
        kinds = [k for k in ("item", "gold", "gem") if k in e]
        if len(kinds) != 1: err(f"{t}: cần đúng một trong 'item' / 'gold' / 'gem'"); continue
        for k in e:
            if k not in ("weight", "item", "count", "gold", "gem"): warns.append(f"{t}.{k}: khoá không dùng")
        k = kinds[0]
        if k == "item":
            if e["item"] == iid: err(f"{t}: rương không được chứa chính nó")
            elif e["item"] not in items: err(f"{t}: vật phẩm '{e['item']}' không tồn tại")
            if "count" in e and not _rng(e["count"], 1): err(f"{t}: count phải là [nhỏ, lớn] số nguyên, nhỏ >= 1")
            if e["item"] in items and _rng(e.get("count", [1, 1]), 1):
                d2 = items[e["item"]]; cmax = e.get("count", [1, 1])[1]
                worst = max(worst, cmax if d2.get("type") == "equip" else -(-cmax // max(1, d2.get("stack", 1))))
        else:
            if "count" in e: warns.append(f"{t}: 'count' chỉ dùng cho dòng 'item'")
            if not _rng(e[k], 0): err(f"{t}: {k} phải là [nhỏ, lớn] số nguyên, nhỏ >= 0")
    if total <= 0: err(f"{w}: tổng weight phải > 0")
    r = ch.get("rolls", [1, 1]) if _rng(ch.get("rolls", [1, 1]), 1) else [1, 1]
    if worst * r[1] > 12: warns.append(f"{w}: có thể cần tới {worst * r[1]} ô túi trống mới mở được (rolls lớn hoặc count/trang bị nhiều)")
    src = (iid in {i for n in npcs.values() for i in n.get("shop", [])}) or any(e.get("item") == iid for t in cfg.get("rank_drops", {}).values() if isinstance(t, dict) for e in t.get("items", [])) \
          or any(iid == (i.get("id") if isinstance(i, dict) else i) for q in quests.values() for i in q.get("reward", {}).get("items", [])) \
          or any(iid == e.get("item") or iid in e.get("items", []) for m in mons.values() for key in ("drops", "pools") for e in m.get(key, []) if isinstance(e, dict)) \
          or any(isinstance(l, dict) and l.get("item") == iid for o in items.values() if o.get("type") == "chest" for l in (o.get("chest") or {}).get("loot", []))
    if not src: warns.append(f"{w}: chưa có nguồn nào (cửa hàng / rơi từ quái / thưởng nhiệm vụ / nằm trong rương khác); hiện chỉ lấy được bằng bảng GM")
# kỹ năng học qua sách / NPC dạy: khối "learn" (+ "classes") trong skills.json, vật phẩm type "skillbook" (xem scripts/systems/skill_learn.gd)
def has_source(iid):
    return (iid in {i for n in npcs.values() for i in n.get("shop", [])}) or any(e.get("item") == iid for t in cfg.get("rank_drops", {}).values() if isinstance(t, dict) for e in t.get("items", [])) \
          or any(iid == (i.get("id") if isinstance(i, dict) else i) for q in quests.values() for i in q.get("reward", {}).get("items", [])) \
          or any(iid == e.get("item") or iid in e.get("items", []) for m in mons.values() for key in ("drops", "pools") for e in m.get(key, []) if isinstance(e, dict)) \
          or any(isinstance(l, dict) and l.get("item") == iid for o in items.values() if o.get("type") == "chest" for l in (o.get("chest") or {}).get("loot", []))
LEARN_KEYS = ("npcs", "gold", "gems", "items", "level")
books_of = {}
for iid, it in items.items():
    if it.get("type") != "skillbook": continue
    sb = it.get("skillbook")
    if not isinstance(sb, dict) or sb.get("skill") not in skills: err(f"item {iid}: sách kỹ năng cần khối {{\"skillbook\": {{\"skill\": <id kỹ năng có thật>}}}}"); continue
    books_of.setdefault(sb["skill"], []).append(iid)
    if not has_source(iid): warns.append(f"item {iid} (sách kỹ năng): chưa có nguồn nào (cửa hàng / rơi từ quái / thưởng nhiệm vụ / nằm trong rương); hiện chỉ lấy được bằng bảng GM")
for sid, s in skills.items():
    learn = s.get("learn")
    in_cls = [cid for cid, c in classes.items() if sid in c.get("skills", [])]
    if "classes" in s:
        if not isinstance(s["classes"], list) or not all(c in classes for c in s["classes"]): err(f"skill {sid}: classes phải là danh sách id lớp có trong classes.json")
        elif learn is None: warns.append(f"skill {sid}: 'classes' chỉ dùng cho kỹ năng học được (có khối 'learn'); kỹ năng tự mở khóa theo danh sách skills của lớp")
    if learn is None:
        if sid in books_of: warns.append(f"skill {sid}: có sách kỹ năng ({', '.join(books_of[sid])}) nhưng kỹ năng này tự mở khóa nên sách không dùng được")
        if not in_cls: warns.append(f"skill {sid}: không thuộc danh sách skills của lớp nào và không có khối 'learn', nên không ai có được")
        continue
    if not isinstance(learn, dict): err(f"skill {sid}: 'learn' phải là khối {{...}} (có thể rỗng {{}} nếu chỉ học bằng sách)"); continue
    w = f"skill {sid}.learn"
    for k in learn:
        if k not in LEARN_KEYS: warns.append(f"{w}.{k}: khoá không dùng (có: {', '.join(LEARN_KEYS)})")
    tr = learn.get("npcs", [])
    if not isinstance(tr, list) or not all(isinstance(n, str) for n in tr): err(f"{w}.npcs phải là danh sách id NPC"); tr = []
    for n in tr:
        if n not in npcs: err(f"{w}.npcs: NPC '{n}' không tồn tại")
    for k in ("gold", "gems"):
        if k in learn and not (isinstance(learn[k], int) and not isinstance(learn[k], bool) and learn[k] >= 0): err(f"{w}.{k} phải là số nguyên không âm")
    if "level" in learn and not (isinstance(learn["level"], int) and not isinstance(learn["level"], bool) and learn["level"] >= 1): err(f"{w}.level phải là số nguyên từ 1 trở lên")
    li = learn.get("items", [])
    if not isinstance(li, list): err(f"{w}.items phải là danh sách {{id, count}}"); li = []
    for e in li:
        if not isinstance(e, dict) or not isinstance(e.get("count", 1), int) or e.get("count", 1) < 1: err(f"{w}.items: mỗi dòng cần {{\"id\": ..., \"count\": số nguyên >= 1}}"); continue
        need_item(e.get("id"), f"{w}.items")
    if not tr and sid not in books_of: warns.append(f"skill {sid}: kỹ năng học được nhưng chưa có NPC dạy ('learn.npcs') lẫn sách kỹ năng nào; hiện chỉ có bảng GM")
    if (learn.get("gold") or learn.get("gems") or li) and not tr: warns.append(f"{w}: có học phí nhưng không có NPC dạy (học phí chỉ áp dụng khi học từ NPC, sách thì miễn phí)")
    if in_cls: warns.append(f"skill {sid}: kỹ năng học được nằm trong danh sách skills của lớp {', '.join(in_cls)} (nên bỏ khỏi đó)")
    if isinstance(learn.get("level"), int) and learn["level"] > cfg.get("max_level", 99): warns.append(f"{w}.level vượt cấp tối đa của nhân vật")
for pid in pets:
    if pid not in granted["pet"]: warns.append(f"pet {pid}: chưa có vật phẩm trứng nào (items.json, type 'companion') để nhận")
for mid in mounts:
    if mid not in granted["mount"]: warns.append(f"mount {mid}: chưa có vật phẩm dây cương nào (items.json, type 'companion') để nhận")

# Hảo hữu, tặng quà, cảnh riêng, đồng hành (config.bond + khối "bond" của từng NPC + vật phẩm "gift")
bc = cfg.get("bond", {})
if not isinstance(bc, dict): err("config.bond phải là một khối {...}"); bc = {}
def check_levels(lv, w):
    if not isinstance(lv, list) or not lv: err(f"{w}: phải là danh sách cấp không rỗng"); return False
    prev = -1
    for n, e in enumerate(lv):
        if not isinstance(e, dict) or not isinstance(e.get("at"), int) or e["at"] < 0: err(f"{w}[{n}]: 'at' phải là số nguyên >= 0"); return False
        if n == 0 and e["at"] != 0: err(f"{w}[0]: cấp đầu tiên phải có at = 0")
        if e["at"] <= prev: err(f"{w}[{n}]: 'at' phải tăng dần")
        prev = e["at"]
        if not e.get("title"): err(f"{w}[{n}]: thiếu title")
        if "greeting" in e and not (isinstance(e["greeting"], list) and all(isinstance(x, str) for x in e["greeting"])): err(f"{w}[{n}].greeting phải là danh sách câu thoại")
    return True
common_levels = bc.get("levels", [])
if bc: check_levels(common_levels, "config.bond.levels")
elif any(n.get("bond") for n in npcs.values()): err("có NPC dùng 'bond' nhưng config.json chưa có khối 'bond'")
for f in ("talk_points", "gifts_per_day", "default_gift", "max_active_allies"):
    if f in bc and not (isinstance(bc[f], int) and bc[f] >= 0): err(f"config.bond.{f} phải là số nguyên >= 0")
for f in ("like_mult", "dislike_mult", "ally_power_per_level"):
    if f in bc and not (is_num(bc[f]) and bc[f] >= 0): err(f"config.bond.{f} phải là số không âm")
if bc and common_levels and isinstance(bc.get("max_points"), int) and bc["max_points"] < common_levels[-1].get("at", 0): err("config.bond.max_points nhỏ hơn mốc cao nhất của levels")
if bc and not bc.get("gift_lines"): warns.append("config.bond.gift_lines trống: NPC sẽ đáp '...' khi nhận quà nếu không có câu riêng")
for iid, it in items.items():
    if "gift" in it and not (isinstance(it["gift"], int) and it["gift"] > 0): err(f"item {iid}: 'gift' phải là số nguyên > 0")
    if it.get("type") == "gift" and "gift" not in it: err(f"item {iid}: type 'gift' phải có trường 'gift' (điểm hảo hữu)")
SCENE_IDS = {}
def check_gift_lines(gl, w):
    if not isinstance(gl, dict): err(f"{w}: phải là khối {{like, neutral, dislike, full}}"); return
    for k, v in gl.items():
        if k not in ("like", "neutral", "dislike", "full"): err(f"{w}: khóa '{k}' không hợp lệ")
        elif not (isinstance(v, list) and all(isinstance(x, str) for x in v)): err(f"{w}.{k} phải là danh sách câu")
def check_reward(rw, w):
    if not isinstance(rw, dict): err(f"{w}: phải là khối {{...}}"); return
    for k in ("exp", "gold", "gems", "bond"):
        if k in rw and not (isinstance(rw[k], int) and rw[k] >= 0): err(f"{w}.{k} phải là số nguyên >= 0")
    for e in rw.get("items", []):
        if not (isinstance(e, dict) and isinstance(e.get("count"), int) and e["count"] > 0): err(f"{w}.items: mỗi mục cần {{id, count > 0}}"); continue
        need_item(e.get("id", ""), f"{w}.items")
for nid, n in npcs.items():
    b = n.get("bond")
    if b is None: continue
    w = f"npc {nid}.bond"
    if not isinstance(b, dict): err(f"{w}: phải là khối {{...}}"); continue
    for k in ("likes", "dislikes"):
        for i in b.get(k, []): need_item(i, f"{w}.{k}")
    both = set(b.get("likes", [])) & set(b.get("dislikes", []))
    if both: err(f"{w}: món vừa thích vừa ghét: {sorted(both)}")
    if "chat" in b and not (isinstance(b["chat"], list) and all(isinstance(x, str) for x in b["chat"])): err(f"{w}.chat phải là danh sách câu")
    if not b.get("chat") and not bc.get("chat"): warns.append(f"{w}: không có câu trò chuyện nào (chat) nên khi 'Trò chuyện' NPC chỉ nói '...'")
    if "gift_lines" in b: check_gift_lines(b["gift_lines"], f"{w}.gift_lines")
    lv = common_levels
    if "levels" in b and check_levels(b["levels"], f"{w}.levels"): lv = b["levels"]
    top_at = lv[-1]["at"] if lv else 0
    maxp = bc.get("max_points", 250) if isinstance(bc.get("max_points"), int) else 250
    if top_at > maxp: warns.append(f"{w}: mốc cao nhất ({top_at}) vượt max_points ({maxp}) nên không bao giờ đạt được")
    has_gift_path = any(i for i in b.get("likes", [])) or any(it.get("gift") for it in items.values())
    if not has_gift_path: warns.append(f"{w}: chưa có quà nào tặng được")
    for k, sc in enumerate(b.get("scenes", [])):
        ww = f"{w}.scenes[{k}]"
        if not isinstance(sc, dict): err(f"{ww}: phải là khối {{...}}"); continue
        sid = sc.get("id")
        if not sid or not isinstance(sid, str): err(f"{ww}: thiếu id"); 
        elif sid in SCENE_IDS: err(f"{ww}: id '{sid}' trùng với cảnh của '{SCENE_IDS[sid]}' (id cảnh phải duy nhất trong cả game)")
        else: SCENE_IDS[sid] = nid
        if not sc.get("name"): err(f"{ww}: thiếu name")
        if not (isinstance(sc.get("at"), int) and sc["at"] >= 0): err(f"{ww}: 'at' phải là số nguyên >= 0")
        elif sc["at"] > maxp: err(f"{ww}: 'at' ({sc['at']}) vượt max_points ({maxp}) nên không bao giờ mở được")
        if sc.get("quest") and sc["quest"] not in quests: err(f"{ww}: quest '{sc['quest']}' không có")
        ls = sc.get("lines")
        if not (isinstance(ls, list) and ls): err(f"{ww}: cần ít nhất 1 câu thoại (lines)"); ls = []
        for j, ln in enumerate(ls):
            if not (isinstance(ln, dict) and isinstance(ln.get("text"), str) and ln["text"].strip()): err(f"{ww}.lines[{j}]: cần {{who, text}} với text không rỗng")
            elif not isinstance(ln.get("who", "npc"), str): err(f"{ww}.lines[{j}].who phải là chuỗi (npc / player / narrator / tên riêng)")
        if "reward" in sc: check_reward(sc["reward"], f"{ww}.reward")
    r = b.get("recruit")
    if r is None: continue
    w = f"{w}.recruit"
    if not isinstance(r, dict): err(f"{w}: phải là khối {{...}}"); continue
    if not (isinstance(r.get("at"), int) and r["at"] >= 0): err(f"{w}.at phải là số nguyên >= 0")
    elif r["at"] > maxp: err(f"{w}.at ({r['at']}) vượt max_points ({maxp}) nên không bao giờ mời được")
    if "cost" in r and not (isinstance(r["cost"], dict) and isinstance(r["cost"].get("gold", 0), int) and r["cost"].get("gold", 0) >= 0): err(f"{w}.cost phải là {{gold: số nguyên >= 0}}")
    if r.get("move", "ground") not in ("ground", "fly"): err(f"{w}.move phải là 'ground' hoặc 'fly'")
    for k in ("size", "atk_ratio", "speed"):
        if k in r and not (is_num(r[k]) and r[k] > 0): err(f"{w}.{k} phải là số > 0")
    if not is_num(r.get("atk_ratio")): err(f"{w}: thiếu atk_ratio")
    a = r.get("attack", {})
    if a.get("kind") not in ("melee", "ranged"): err(f"{w}.attack.kind phải là 'melee' hoặc 'ranged'")
    for k in ("range", "cooldown"):
        if not is_num(a.get(k)) or a[k] <= 0: err(f"{w}.attack.{k} phải là số > 0")
    if a.get("color") and not hex_ok(a["color"]): err(f"{w}.attack.color phải dạng #rrggbb")
    sks = r.get("skills", [])
    ally_max = len(lv) if lv else 1
    seen = set()
    for q2, sk in enumerate(sks):
        ww = f"{w}.skills[{q2}]"
        sid = sk.get("id")
        if not sid or sid in seen: err(f"{ww}: id thiếu hoặc trùng")
        seen.add(sid)
        if not sk.get("name"): err(f"{ww}: thiếu name")
        ul = sk.get("unlock_level")
        if not isinstance(ul, int) or not 1 <= ul <= ally_max: err(f"{ww}.unlock_level phải là số nguyên trong 1..{ally_max} (cấp đồng hành = cấp hảo hữu + 1, NPC này có {ally_max} cấp)")
        if not is_num(sk.get("cooldown")) or sk["cooldown"] <= 0: err(f"{ww}.cooldown phải là số > 0")
        kind = sk.get("kind")
        if kind not in ATK_KINDS + SUP_KINDS: err(f"{ww}.kind '{kind}' không hợp lệ (dùng {ATK_KINDS + SUP_KINDS})"); continue
        need = {"strike": ["mult", "range"], "bolt": ["mult", "range"], "nova": ["mult", "radius"], "heal": ["heal_pct", "hp_below"], "mana": ["mana_pct", "mp_below"], "buff": ["stat", "amount", "duration"]}[kind]
        for k in need:
            if k not in sk: err(f"{ww}: chiêu '{kind}' thiếu '{k}'")
        if kind == "nova" and sk.get("at", "self") not in ("self", "target"): err(f"{ww}.at phải là 'self' hoặc 'target'")
        if kind == "buff":
            if sk.get("stat") not in ("atk", "def", "speed"): err(f"{ww}.stat phải là atk / def / speed")
            if sk.get("when", "combat") not in ("combat", "any"): err(f"{ww}.when phải là 'combat' hoặc 'any'")
        for k in ("heal_pct", "hp_below", "mana_pct", "mp_below", "slow"):
            if k in sk and not (is_num(sk[k]) and 0 < sk[k] <= 1): err(f"{ww}.{k} phải trong (0, 1]")
        if not hex_ok(sk.get("color", "#ffffff")): err(f"{ww}.color phải dạng #rrggbb")
    if not sks: warns.append(f"{w}: đồng hành không có chiêu nào, chỉ đánh thường")
    elif min((s.get("unlock_level", 99) for s in sks), default=99) != 1: warns.append(f"{w}: nên có ít nhất 1 chiêu mở ở cấp 1")
    lines = r.get("lines", {})
    if lines and not (isinstance(lines, dict) and all(k in ("join", "leave") and isinstance(v, str) for k, v in lines.items())): err(f"{w}.lines phải là {{join, leave}} với giá trị là chuỗi")
    if not n.get("sprite"): warns.append(f"{w}: NPC chưa có sprite, đồng hành sẽ dùng hình tạm")

# phó bản phòng thủ (data/dungeons.json + khối "defense" trong map + NPC có trường "dungeon")
dungeons = L("data/dungeons.json") if os.path.exists(os.path.join(root, "data/dungeons.json")) else {}
RANKS = ("normal", "elite", "chieftain", "boss")
def seg_cells(a, b):
    """Các ô mà đoạn a->b đi qua (lấy mẫu mỗi 1/4 ô)."""
    n = max(1, int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) * 4))
    out = []
    for i in range(n + 1):
        t = i / n
        c = (int(a[0] + (b[0] - a[0]) * t + 0.5), int(a[1] + (b[1] - a[1]) * t + 0.5))
        if not out or out[-1] != c: out.append(c)
    return out
for mid, m in maps.items():
    df = m.get("defense")
    if df is None: continue
    w = f"map {mid}.defense"
    if not isinstance(df, dict): err(f"{w}: phải là khối {{core, lanes}}"); continue
    grid = m["grid"]; H = len(grid); W = len(grid[0]); tiles = m["tiles"]
    solid = lambda x, y: not (0 <= x < W and 0 <= y < H) or tiles.get(grid[y][x], {}).get("solid", False)
    core = df.get("core")
    if not (isinstance(core, list) and len(core) == 2 and all(isinstance(v, int) for v in core)): err(f"{w}.core phải là [x, y] (số nguyên, tính theo ô)"); core = None
    elif solid(*core): err(f"{w}.core: thiên thạch nằm trên ô chặn / ngoài map {core}")
    lanes = df.get("lanes")
    if not (isinstance(lanes, list) and lanes): err(f"{w}.lanes: cần ít nhất 1 tuyến đường"); lanes = []
    elif len(lanes) != 4: warns.append(f"{w}: có {len(lanes)} tuyến (thiết kế chuẩn là 4)")
    names = set()
    for i, ln in enumerate(lanes):
        lw = f"{w}.lanes[{i}]"
        if not isinstance(ln, dict): err(f"{lw}: phải là {{name, points}}"); continue
        if not ln.get("name"): err(f"{lw}: thiếu name")
        elif ln["name"] in names: err(f"{lw}: tên '{ln['name']}' bị trùng")
        names.add(ln.get("name"))
        if "color" in ln and not hex_ok(ln["color"]): err(f"{lw}.color phải dạng #rrggbb")
        pts = ln.get("points")
        if not (isinstance(pts, list) and len(pts) >= 2 and all(isinstance(q, list) and len(q) == 2 and all(isinstance(v, int) for v in q) for q in pts)):
            err(f"{lw}.points: cần ít nhất 2 điểm [x, y] (số nguyên, tính theo ô; điểm đầu là cổng sinh quái, điểm cuối gần thiên thạch)"); continue
        for j, q in enumerate(pts):
            if solid(*q): err(f"{lw}.points[{j}] {q} nằm trên ô chặn / ngoài map")
        for j in range(1, len(pts)):
            bad = [c for c in seg_cells(pts[j - 1], pts[j]) if solid(*c)]
            if bad: warns.append(f"{lw}: đoạn {pts[j-1]} -> {pts[j]} đi xuyên ô chặn (ví dụ {bad[0]}), quái có thể bị kẹt tường")
        if core and ((pts[-1][0] - core[0]) ** 2 + (pts[-1][1] - core[1]) ** 2) ** 0.5 > 12: warns.append(f"{lw}: điểm cuối cách thiên thạch hơn 12 ô, quái sẽ đi thẳng một đoạn dài")
    if "default" not in m.get("spawns", {}): err(f"map {mid}: map phòng thủ cần spawn 'default' (chỗ người chơi xuất hiện và hồi sinh)")
    if not any(d.get("map") == mid for d in dungeons.values()): warns.append(f"{w}: chưa có phó bản nào (data/dungeons.json) dùng map '{mid}'")
for did, d in dungeons.items():
    w = f"dungeon {did}"
    if not isinstance(d, dict): err(f"{w}: phải là khối {{...}}"); continue
    if not d.get("name"): err(f"{w}: thiếu name")
    dm = d.get("map")
    if dm not in maps: err(f"{w}.map '{dm}' không có"); lane_n = 0
    elif "defense" not in maps[dm]: err(f"{w}.map '{dm}' chưa có khối \"defense\" (đặt thiên thạch + tuyến đường bằng map_editor)"); lane_n = 0
    else: lane_n = len(maps[dm]["defense"].get("lanes", []))
    if d.get("exit_map", "village") not in maps: err(f"{w}.exit_map '{d.get('exit_map')}' không có")
    ml = int(cfg.get("max_level", 50))
    if not (isinstance(d.get("min_level", 1), int) and 1 <= d.get("min_level", 1) <= ml): err(f"{w}.min_level phải là số nguyên 1..{ml}")
    e = d.get("entry", {})
    fpd = e.get("free_per_day", 1); mpd = e.get("max_per_day", 3); gc = e.get("gem_costs", [])
    if not (isinstance(fpd, int) and fpd >= 0): err(f"{w}.entry.free_per_day phải là số nguyên >= 0")
    if not (isinstance(mpd, int) and mpd >= 1): err(f"{w}.entry.max_per_day phải là số nguyên >= 1")
    elif isinstance(fpd, int) and fpd > mpd: err(f"{w}.entry: free_per_day ({fpd}) lớn hơn max_per_day ({mpd})")
    if not (isinstance(gc, list) and all(isinstance(v, int) and v >= 0 for v in gc)): err(f"{w}.entry.gem_costs phải là danh sách số nguyên >= 0 (Gem cho lượt thêm thứ 1, 2, ...)")
    elif isinstance(fpd, int) and isinstance(mpd, int) and len(gc) < mpd - fpd: warns.append(f"{w}.entry.gem_costs có {len(gc)} giá nhưng có {mpd - fpd} lượt trả phí: lượt cuối dùng lại giá cuối")
    for k, lo in (("prepare_seconds", 0), ("wave_gap_seconds", 0), ("revive_seconds", 1), ("engage_range", 0), ("drop_scale", 0), ("wave_timeout_seconds", 30)):
        if k in d and not (is_num(d[k]) and d[k] >= lo): err(f"{w}.{k} phải là số >= {lo}")
    al = d.get("attack_lane", {})
    if not isinstance(al, dict): err(f"{w}.attack_lane phải là khối {{mode, avoid_repeat, warn_seconds}}"); al = {}
    for k, v in al.items():
        if k == "mode":
            if v not in ("one", "all"): err(f"{w}.attack_lane.mode phải là \"one\" (mỗi đợt một hướng) hoặc \"all\" (mọi hướng)")
        elif k == "avoid_repeat":
            if not isinstance(v, bool): err(f"{w}.attack_lane.avoid_repeat phải là true / false")
        elif k == "warn_seconds":
            if not (is_num(v) and v >= 0): err(f"{w}.attack_lane.warn_seconds phải là số >= 0 (0 = không cảnh báo lần hai)")
        else: err(f"{w}.attack_lane: khóa '{k}' không hợp lệ (dùng mode, avoid_repeat, warn_seconds)")
    al_mode = al.get("mode", "one") if al.get("mode", "one") in ("one", "all") else "one"
    if is_num(al.get("warn_seconds", 5)):
        ws_ = al.get("warn_seconds", 5)
        for k in ("prepare_seconds", "wave_gap_seconds"):
            if ws_ > 0 and is_num(d.get(k, 20 if k == "prepare_seconds" else 12)) and d.get(k, 20 if k == "prepare_seconds" else 12) <= ws_:
                warns.append(f"{w}: attack_lane.warn_seconds ({ws_}) không nhỏ hơn {k} ({d.get(k, 20 if k == 'prepare_seconds' else 12)}), lần cảnh báo thứ hai bị bỏ ở giai đoạn đó")
    if al_mode == "one" and lane_n == 1: warns.append(f"{w}: map chỉ có 1 tuyến nên \"mỗi đợt một hướng\" không có gì để chọn")
    c = d.get("core", {})
    if not (isinstance(c.get("hp"), int) and c["hp"] > 0): err(f"{w}.core.hp phải là số nguyên > 0")
    if "radius" in c and not (is_num(c["radius"]) and c["radius"] >= 8): err(f"{w}.core.radius phải là số >= 8")
    if "color" in c and not hex_ok(c["color"]): err(f"{w}.core.color phải dạng #rrggbb")
    if "heal_between_waves" in c and not (is_num(c["heal_between_waves"]) and 0 <= c["heal_between_waves"] <= 1): err(f"{w}.core.heal_between_waves phải trong [0, 1]")
    for k, v in d.get("core_damage", {}).items():
        if k not in RANKS: err(f"{w}.core_damage: hạng '{k}' không hợp lệ (dùng {RANKS})")
        elif not (is_num(v) and v >= 0): err(f"{w}.core_damage.{k} phải là số >= 0")
    for k, v in d.get("scale", {}).items():
        if k not in ("hp_per_floor", "atk_per_floor", "def_per_floor"): err(f"{w}.scale: khóa '{k}' không hợp lệ")
        elif not (is_num(v) and v >= 0): err(f"{w}.scale.{k} phải là số >= 0")
    cap = d.get("captain")
    if cap is not None:
        if cap not in npcs: err(f"{w}.captain: NPC '{cap}' không có")
        elif npcs[cap].get("dungeon") != did: err(f"{w}.captain: NPC '{cap}' phải có \"dungeon\": \"{did}\" trong npcs.json")
        elif not any(n["id"] == cap for mp in maps.values() for n in mp.get("npcs", [])): warns.append(f"{w}: NPC đội trưởng '{cap}' chưa được đặt vào map nào")
    ws = d.get("waves")
    if not (isinstance(ws, list) and ws): err(f"{w}.waves: cần ít nhất 1 đợt (mỗi đợt là một tầng)"); continue
    for i, wv in enumerate(ws):
        ww = f"{w}.waves[{i}] (tầng {i + 1})"
        if not isinstance(wv, dict): err(f"{ww}: phải là khối {{...}}"); continue
        gs = wv.get("groups")
        if not (isinstance(gs, list) and gs): err(f"{ww}.groups: cần ít nhất 1 nhóm quái"); continue
        has_boss = False
        wl = wv.get("lane", "auto")
        wl_ok = wl in ("auto", "random", "all") or (isinstance(wl, int) and not isinstance(wl, bool)) or (isinstance(wl, list) and wl and all(isinstance(v, int) and not isinstance(v, bool) for v in wl))
        if not wl_ok: err(f"{ww}.lane phải là \"auto\", \"random\", \"all\", một số (tuyến cố định) hoặc danh sách số (chọn ngẫu nhiên trong đó)")
        else:
            for v in ([wl] if isinstance(wl, int) else (wl if isinstance(wl, list) else [])):
                if lane_n and not 0 <= v < lane_n: err(f"{ww}.lane {v}: map chỉ có {lane_n} tuyến (0..{lane_n - 1})")
        multi_wave = wl == "all" or (wl in ("auto",) and al_mode == "all")
        for j, g in enumerate(gs):
            gw = f"{ww}.groups[{j}]"
            mid2 = g.get("monster"); rk = g.get("rank", "normal")
            if mid2 not in mons: err(f"{gw}.monster '{mid2}' không có"); continue
            if rk not in RANKS: err(f"{gw}.rank '{rk}' không hợp lệ (dùng {RANKS})"); continue
            base = mons[mid2].get("rank", "normal")
            if rk == "boss":
                has_boss = True
                if base != "boss": err(f"{gw}: rank 'boss' nhưng quái '{mid2}' không phải Boss (đặt \"rank\": \"boss\" trong monsters.json)")
            elif base == "boss": warns.append(f"{gw}: '{mid2}' là Boss nên luôn ra Boss, dù rank khai báo là '{rk}'")
            elif rk in ("elite", "chieftain") and mons[mid2].get(rk) is False: err(f"{gw}: quái '{mid2}' tắt bản {rk} (\"{rk}\": false)")
            if not (isinstance(g.get("count", 1), int) and g.get("count", 1) >= 1): err(f"{gw}.count phải là số nguyên >= 1")
            if "interval" in g and not (is_num(g["interval"]) and g["interval"] > 0): err(f"{gw}.interval phải là số > 0")
            if "delay" in g and not (is_num(g["delay"]) and g["delay"] >= 0): err(f"{gw}.delay phải là số >= 0")
            ln = g.get("lane", "all")
            if not multi_wave and "lane" in g and ln != "all": warns.append(f"{gw}.lane bị bỏ qua: đợt này chỉ ra từ một hướng (chỉ đợt \"lane\": \"all\" mới dùng lane của từng nhóm)")
            ok = ln in ("all", "random") or (isinstance(ln, int) and not isinstance(ln, bool)) or (isinstance(ln, list) and ln and all(isinstance(v, int) for v in ln))
            if not ok: err(f"{gw}.lane phải là \"all\", \"random\", một số hoặc danh sách số (chỉ số tuyến, tính từ 0)")
            else:
                for v in ([ln] if isinstance(ln, int) else (ln if isinstance(ln, list) else [])):
                    if lane_n and not 0 <= v < lane_n: err(f"{gw}.lane {v}: map chỉ có {lane_n} tuyến (0..{lane_n - 1})")
        if "reward" in wv: check_reward(wv["reward"], f"{ww}.reward")
        if (i + 1) % 5 == 0 and not has_boss: warns.append(f"{ww}: tầng chia hết cho 5 thường là đợt Boss (1 Boss + 1 Thủ lĩnh + 2 Tinh Anh) nhưng đợt này chưa có Boss")
        if has_boss:
            kinds = [g.get("rank", "normal") for g in gs for _ in range(int(g.get("count", 1)) if isinstance(g.get("count", 1), int) else 1)]
            if kinds.count("chieftain") < 1 or kinds.count("elite") < 2: warns.append(f"{ww}: đợt Boss nên có 1 Thủ lĩnh và 2 Tinh Anh (hiện {kinds.count('chieftain')} Thủ lĩnh, {kinds.count('elite')} Tinh Anh)")
    if "clear_reward" in d: check_reward(d["clear_reward"], f"{w}.clear_reward")
for nid, n in npcs.items():
    if "dungeon" in n and n["dungeon"] not in dungeons: err(f"npc {nid}.dungeon '{n['dungeon']}' không có trong dungeons.json")

# cảnh gục (data/death_scenes.json): hoạt ảnh gục riêng + cut scene khi người chơi bị quái hạ
DS_ANIMS = ("collapse", "knockback", "spin", "fade", "shatter", "none")
death_path = os.path.join(root, "data/death_scenes.json")
death = json.load(open(death_path, encoding="utf-8")) if os.path.exists(death_path) else {}
dscenes = death.get("scenes", {}) if isinstance(death, dict) else {}
if not isinstance(dscenes, dict): err("death_scenes.scenes phải là object"); dscenes = {}
if dscenes and "default" not in dscenes: warns.append("death_scenes: chưa có cảnh \"default\" (người chơi chết ngoài phó bản mà không cảnh nào khớp thì không có cut scene)")
seen_match = {}
for sid, sc in dscenes.items():
    w = f"death_scene {sid}"
    if not isinstance(sc, dict): err(f"{w}: phải là object"); continue
    md = sc.get("match", {})
    if not isinstance(md, dict): err(f"{w}.match phải là object"); md = {}
    for k in md:
        if k not in ("monster", "rank", "map", "dungeon"): err(f"{w}.match.{k}: khoá không hợp lệ (monster / rank / map / dungeon)")
    for k, pool, nm in (("monster", mons, "quái"), ("rank", RANKS, "hạng"), ("map", maps, "map")):
        if k in md:
            lst = md[k] if isinstance(md[k], list) else [md[k]]
            if not lst: err(f"{w}.match.{k}: danh sách rỗng")
            for v in lst:
                if v not in pool: err(f"{w}.match.{k}: {nm} '{v}' không tồn tại")
    if "dungeon" in md and not isinstance(md["dungeon"], bool): err(f"{w}.match.dungeon phải là true / false")
    key = json.dumps(md, sort_keys=True)
    if key in seen_match and md: warns.append(f"{w}: điều kiện match trùng với cảnh '{seen_match[key]}' (cảnh khai báo trước được dùng)")
    seen_match.setdefault(key, sid)
    if "anim" in sc and sc["anim"] not in DS_ANIMS: err(f"{w}.anim '{sc['anim']}' không hợp lệ (dùng {DS_ANIMS})")
    for k, lo, hi in (("anim_seconds", 0.4, 8), ("zoom", 1, 3), ("shake", 0, 40), ("title_seconds", 0.5, 10)):
        if k in sc and not (is_num(sc[k]) and lo <= sc[k] <= hi): err(f"{w}.{k} phải là số trong {lo}..{hi}")
    for k in ("flash", "title_color"):
        if k in sc and not hex_ok(sc[k]): err(f"{w}.{k} phải là màu dạng #rrggbb")
    sl = sc.get("slowmo")
    if sl is not None:
        if not isinstance(sl, dict): err(f"{w}.slowmo phải là object {{scale, seconds}}")
        else:
            if "scale" in sl and not (is_num(sl["scale"]) and 0.1 <= sl["scale"] <= 1): err(f"{w}.slowmo.scale phải trong 0.1..1")
            if "seconds" in sl and not (is_num(sl["seconds"]) and 0 <= sl["seconds"] <= 5): err(f"{w}.slowmo.seconds phải trong 0..5")
    dm = sc.get("dim")
    if dm is not None:
        if not isinstance(dm, dict): err(f"{w}.dim phải là object {{color, alpha}}")
        else:
            if "color" in dm and not hex_ok(dm["color"]): err(f"{w}.dim.color phải là màu #rrggbb")
            if "alpha" in dm and not (is_num(dm["alpha"]) and 0 <= dm["alpha"] <= 1): err(f"{w}.dim.alpha phải trong 0..1")
    sp = sc.get("sprite")
    if sp is not None:
        if not isinstance(sp, dict) or not sp.get("path"): err(f"{w}.sprite cần có path")
        else:
            for k in ("frame_w", "frame_h", "frames"):
                if k in sp and not (isinstance(sp[k], int) and sp[k] >= 1): err(f"{w}.sprite.{k} phải là số nguyên >= 1")
            if "fps" in sp and not (is_num(sp["fps"]) and sp["fps"] > 0): err(f"{w}.sprite.fps phải > 0")
    for k in ("title", "subtitle", "sfx"):
        if k in sc and not isinstance(sc[k], str): err(f"{w}.{k} phải là chuỗi")
    bt = sc.get("beats", [])
    if not isinstance(bt, list): err(f"{w}.beats phải là danh sách"); bt = []
    if md.get("dungeon") is True and bt: warns.append(f"{w}: cảnh trong phó bản không phát thoại (beats bị bỏ qua)")
    for i, b in enumerate(bt):
        bw = f"{w}.beats[{i}]"
        if not isinstance(b, dict): err(f"{bw} phải là object"); continue
        if not (isinstance(b.get("text"), str) and b["text"].strip()): err(f"{bw}.text không được rỗng")
        if "who" in b and not (isinstance(b["who"], str) and b["who"].strip()): err(f"{bw}.who phải là chuỗi (narrator / player / killer / tên bất kỳ)")
        if "seconds" in b and not (is_num(b["seconds"]) and b["seconds"] > 0): err(f"{bw}.seconds phải là số > 0")
        if "shake" in b and not (is_num(b["shake"]) and 0 <= b["shake"] <= 40): err(f"{bw}.shake phải trong 0..40")
        for k in ("flash", "color"):
            if k in b and not hex_ok(b[k]): err(f"{bw}.{k} phải là màu #rrggbb")

# ---- môi trường (ánh sáng, thời tiết, bóng, shader): data/environment.json + khối "env" của từng map
ENV_QUALITIES = ["off", "low", "medium", "high"]          # khớp EnvData.QUALITIES
ENV_WEATHER = ["none", "rain", "snow", "storm", "fireflies", "embers"]  # khớp EnvData.WEATHER_TYPES
ENV_SHAPES = ["blob", "block"]                             # khớp EnvData.SHAPES
envd = {}
if os.path.exists(os.path.join(root, "data/environment.json")):
    envd = L("data/environment.json")
env_light_types = envd.get("light_types", {}) if isinstance(envd.get("light_types"), dict) else {}
env_presets = envd.get("presets", {}) if isinstance(envd.get("presets"), dict) else {}

def rng(w, o, k, lo, hi):
    if k in o and not (is_num(o[k]) and lo <= o[k] <= hi): err(f"{w}.{k} phải là số trong {lo}..{hi}")

def hexk(w, o, k):
    if k in o and not hex_ok(o[k]): err(f"{w}.{k} phải là màu dạng #rrggbb")

def env_light_check(l, w, mp):
    if not isinstance(l, dict): err(f"{w} phải là object"); return
    t = l.get("type")
    if t is not None and t not in env_light_types: err(f"{w}.type '{t}' không có trong environment.json light_types ({list(env_light_types)})")
    pos = l.get("pos")
    if not (isinstance(pos, list) and len(pos) == 2 and all(is_num(v) for v in pos)): err(f"{w}.pos phải là [ô x, ô y]")
    elif mp is not None:
        mw, mh = len(mp["grid"][0]), len(mp["grid"])
        if not (0 <= pos[0] < mw and 0 <= pos[1] < mh): err(f"{w}.pos {pos} nằm ngoài map ({mw}x{mh})")
    hexk(w, l, "color")
    if "radius" in l and not (is_num(l["radius"]) and 16 <= l["radius"] <= 800): err(f"{w}.radius phải trong 16..800 px")
    rng(w, l, "energy", 0, 4); rng(w, l, "flicker", 0, 1); rng(w, l, "day", 0, 1.5)
    if "height" in l: warns.append(f"{w}.height không còn tác dụng (bóng chỉ nằm dưới chân vật thể), có thể xoá")
    if "shadows" in l and not isinstance(l["shadows"], bool): err(f"{w}.shadows phải là true/false")

def env_check(e, w, mp=None):
    if not isinstance(e, dict): err(f"{w} phải là object"); return
    if "preset" in e and e["preset"] not in env_presets: err(f"{w}.preset '{e['preset']}' không có trong environment.json presets ({list(env_presets)})")
    t = e.get("time")
    if t is not None and not (t in ("none", "cycle") or (is_num(t) and 0 <= t <= 24)): err(f"{w}.time phải là \"none\", \"cycle\" hoặc số giờ 0..24")
    for k in ("ambient", "tint"):
        if k in e and e[k] != "" and not hex_ok(e[k]): err(f"{w}.{k} phải là màu #rrggbb")
    rng(w, e, "min_light", 0, 1)
    f = e.get("fog")
    if f is not None:
        if not isinstance(f, dict): err(f"{w}.fog phải là object")
        else:
            rng(w + ".fog", f, "density", 0, 1); rng(w + ".fog", f, "speed", 0, 10); rng(w + ".fog", f, "scale", 32, 4000); rng(w + ".fog", f, "angle", -720, 720)
            hexk(w + ".fog", f, "color")
    wt = e.get("weather")
    if wt is not None:
        ww = w + ".weather"
        if not isinstance(wt, dict): err(f"{ww} phải là object")
        else:
            ty = wt.get("type", "none")
            if ty != "random" and ty not in ENV_WEATHER: err(f"{ww}.type '{ty}' không hợp lệ (dùng {ENV_WEATHER + ['random']})")
            rng(ww, wt, "intensity", 0, 1); rng(ww, wt, "wind", -1, 1)
            if "period_minutes" in wt and not (is_num(wt["period_minutes"]) and wt["period_minutes"] >= 1): err(f"{ww}.period_minutes phải >= 1")
            if "sfx" in wt and not isinstance(wt["sfx"], str): err(f"{ww}.sfx phải là đường dẫn (chuỗi)")
            tb = wt.get("random")
            if ty == "random" and not (isinstance(tb, list) and tb): err(f"{ww}: type random cần danh sách \"random\" không rỗng")
            for i, r in enumerate(tb or []):
                rw = f"{ww}.random[{i}]"
                if not isinstance(r, dict): err(f"{rw} phải là object"); continue
                if r.get("type", "none") not in ENV_WEATHER: err(f"{rw}.type '{r.get('type')}' không hợp lệ (dùng {ENV_WEATHER})")
                if "weight" in r and not (is_num(r["weight"]) and r["weight"] >= 0): err(f"{rw}.weight phải >= 0")
                rng(rw, r, "intensity", 0, 1); rng(rw, r, "wind", -1, 1)
            if isinstance(tb, list) and tb and all(isinstance(r, dict) and r.get("weight", 1) == 0 for r in tb): err(f"{ww}.random: tổng weight = 0")
    po = e.get("post")
    if po is not None:
        pw = w + ".post"
        if not isinstance(po, dict): err(f"{pw} phải là object")
        else:
            rng(pw, po, "vignette", 0, 1); rng(pw, po, "blur", 0, 1); rng(pw, po, "bloom", 0, 2); rng(pw, po, "saturation", 0, 2)
            rng(pw, po, "contrast", 0.5, 1.5); rng(pw, po, "brightness", -0.5, 0.5); rng(pw, po, "tint_amount", 0, 1); hexk(pw, po, "tint")
    sh = e.get("shadows")
    if sh is not None:
        sw = w + ".shadows"
        if not isinstance(sh, dict): err(f"{sw} phải là object")
        else:
            if "enabled" in sh and not isinstance(sh["enabled"], bool): err(f"{sw}.enabled phải là true/false")
            rng(sw, sh, "alpha", 0, 0.9); hexk(sw, sh, "color")
            for ok in ("angle", "sweep", "length"):
                if ok in sh: warns.append(f"{sw}.{ok} không còn tác dụng (bóng chỉ nằm dưới chân vật thể, không theo mặt trời / đèn), có thể xoá")
    pl = e.get("player_light")
    if pl is not None and pl is not False:
        pw = w + ".player_light"
        if not isinstance(pl, dict): err(f"{pw} phải là false hoặc object {{radius, energy, color, auto}}")
        else:
            if "radius" in pl and not (is_num(pl["radius"]) and 16 <= pl["radius"] <= 800): err(f"{pw}.radius phải trong 16..800 px")
            rng(pw, pl, "energy", 0, 4); hexk(pw, pl, "color")
            if "auto" in pl and not isinstance(pl["auto"], bool): err(f"{pw}.auto phải là true/false")
    ls = e.get("lights")
    if ls is not None:
        if not isinstance(ls, list): err(f"{w}.lights phải là danh sách")
        else:
            for i, l in enumerate(ls): env_light_check(l, f"{w}.lights[{i}]", mp)
            if envd.get("light_occlusion") and sum(1 for l in ls if isinstance(l, dict) and l.get("shadows")) > 8: warns.append(f"{w}: hơn 8 đèn chặn sáng thật (shadows) — nặng máy yếu")
            if not envd.get("light_occlusion") and any(isinstance(l, dict) and l.get("shadows") for l in ls): warns.append(f"{w}: có đèn bật shadows nhưng environment.light_occlusion đang tắt nên không có tác dụng")
            if len(ls) > 64: warns.append(f"{w}: {len(ls)} đèn — nên giữ dưới 64")

if envd:
    if envd.get("quality", "high") not in ENV_QUALITIES: err(f"environment.quality phải thuộc {ENV_QUALITIES}")
    if not (is_num(envd.get("day_minutes", 24)) and envd.get("day_minutes", 24) > 0): err("environment.day_minutes phải > 0")
    if not (is_num(envd.get("start_hour", 9)) and 0 <= envd.get("start_hour", 9) <= 24): err("environment.start_hour phải trong 0..24")
    if envd.get("default_preset", "clear") not in env_presets: err(f"environment.default_preset '{envd.get('default_preset')}' không có trong presets")
    dc = envd.get("day_curve", [])
    if not (isinstance(dc, list) and dc): err("environment.day_curve phải là danh sách có ít nhất 1 mốc")
    else:
        hrs = []
        for i, k in enumerate(dc):
            kw = f"environment.day_curve[{i}]"
            if not (isinstance(k, dict) and is_num(k.get("hour")) and 0 <= k["hour"] < 24): err(f"{kw}.hour phải là số trong 0..24 (không gồm 24)"); continue
            hrs.append(k["hour"])
            if not hex_ok(k.get("ambient", "")): err(f"{kw}.ambient phải là màu #rrggbb")
            rng(kw, k, "sun", 0, 1)
        if len(set(hrs)) != len(hrs): err("environment.day_curve: có hai mốc trùng giờ")
    for lid, lt in env_light_types.items():
        lw = f"environment.light_types.{lid}"
        if not isinstance(lt, dict): err(f"{lw} phải là object"); continue
        hexk(lw, lt, "color")
        if "radius" in lt and not (is_num(lt["radius"]) and 16 <= lt["radius"] <= 800): err(f"{lw}.radius phải trong 16..800 px")
        rng(lw, lt, "energy", 0, 4); rng(lw, lt, "flicker", 0, 1); rng(lw, lt, "day", 0, 1.5)
        if "height" in lt: warns.append(f"{lw}.height không còn tác dụng (bóng chỉ nằm dưới chân vật thể), có thể xoá")
    for k, st in (envd.get("shadow_tiles", {}) or {}).items():
        if not isinstance(st, dict): err(f"environment.shadow_tiles.{k} phải là object {{height, shape}}"); continue
        rng(f"environment.shadow_tiles.{k}", st, "height", 0, 6)
        if st.get("shape", "blob") not in ENV_SHAPES: err(f"environment.shadow_tiles.{k}.shape phải thuộc {ENV_SHAPES}")
    if "light_occlusion" in envd and not isinstance(envd["light_occlusion"], bool): err("environment.light_occlusion phải là true/false")
    if not isinstance(envd.get("occluder_tiles", []), list): err("environment.occluder_tiles phải là danh sách tên ô")
    for pid, pe in env_presets.items():
        if isinstance(pe, dict) and "preset" in pe: err(f"environment.presets.{pid}: preset không được lồng preset khác")
        env_check(pe, f"environment.presets.{pid}")
for mid, m in maps.items():
    if "env" in m: env_check(m["env"], f"map {mid}.env", m)
    for ch, td in m.get("tiles", {}).items():
        tw = f"map {mid}.tiles['{ch}']"
        if "shadow" in td:
            sv = td["shadow"]
            if isinstance(sv, dict):
                rng(tw + ".shadow", sv, "height", 0, 6)
                if sv.get("shape", "blob") not in ENV_SHAPES: err(f"{tw}.shadow.shape phải thuộc {ENV_SHAPES}")
            elif not (isinstance(sv, bool) or (is_num(sv) and 0 <= sv <= 6)): err(f"{tw}.shadow phải là số 0..6, true/false hoặc {{height, shape}}")
        if "occlude" in td and not isinstance(td["occlude"], bool): err(f"{tw}.occlude phải là true/false")

# đá dịch chuyển (NPC có khối "teleport", xem scripts/systems/teleports.gd)
tc = cfg.get("teleport")
if tc is not None:
    if not isinstance(tc, dict): err("config.teleport phải là object {fee_base, fee_per_level}")
    else:
        for k in ("fee_base", "fee_per_level"):
            if k in tc and not (is_num(tc[k]) and tc[k] >= 0): err(f"config.teleport.{k} phải là số >= 0")
        for k in tc:
            if k not in ("fee_base", "fee_per_level"): warns.append(f"config.teleport.{k}: khoá không dùng (chỉ có fee_base, fee_per_level)")
# hoạt ảnh mở rương báu (scripts/ui/chest_anim.gd)
ca = cfg.get("chest_anim")
if ca is not None:
    if not isinstance(ca, dict): err("config.chest_anim phải là object {enabled, speed, shake_time, reveal_gap}")
    else:
        if "enabled" in ca and not isinstance(ca["enabled"], bool): err("config.chest_anim.enabled phải là true/false")
        for k, lo, hi in (("speed", 0.25, 4.0), ("shake_time", 0.2, 5.0), ("reveal_gap", 0.08, 2.0)):
            if k in ca:
                if not is_num(ca[k]): err(f"config.chest_anim.{k} phải là số")
                elif not (lo <= ca[k] <= hi): warns.append(f"config.chest_anim.{k} = {ca[k]} ngoài khoảng {lo}..{hi}: game sẽ tự cắt về khoảng này")
        if "sfx" in ca:
            if not isinstance(ca["sfx"], dict): err("config.chest_anim.sfx phải là object {shake, open, reveal, rare} -> đường dẫn âm thanh")
            else:
                for k, v in ca["sfx"].items():
                    if k not in ("shake", "open", "reveal", "rare"): warns.append(f"config.chest_anim.sfx.{k}: khoá không dùng (chỉ có shake, open, reveal, rare)")
                    elif not isinstance(v, str): err(f"config.chest_anim.sfx.{k} phải là chuỗi đường dẫn")
        for k in ca:
            if k not in ("enabled", "speed", "shake_time", "reveal_gap", "sfx"): warns.append(f"config.chest_anim.{k}: khoá không dùng (chỉ có enabled, speed, shake_time, reveal_gap, sfx)")
# hoạt ảnh cường hóa / đục lỗ / khảm đá (scripts/ui/forge_fx.gd)
fa = cfg.get("forge_anim")
if fa is not None:
    if not isinstance(fa, dict): err("config.forge_anim phải là object {enabled, speed}")
    else:
        if "enabled" in fa and not isinstance(fa["enabled"], bool): err("config.forge_anim.enabled phải là true/false")
        if "speed" in fa:
            if not is_num(fa["speed"]): err("config.forge_anim.speed phải là số")
            elif not (0.3 <= fa["speed"] <= 4.0): warns.append(f"config.forge_anim.speed = {fa['speed']} ngoài khoảng 0.3..4.0: game sẽ tự cắt về khoảng này")
        for k in fa:
            if k not in ("enabled", "speed"): warns.append(f"config.forge_anim.{k}: khoá không dùng (chỉ có enabled, speed)")
# ---------- bố cục bàn rèn (data/forge_ui.json): 4 bàn, ô nguyên liệu, nối chòm sao, nền
_WK = ["blue", "yellow", "purple", "orange", "bone", "gold"]
FORGE_STAGES = {"enhance": ["shard", "stone", "gold", "clover1", "clover2"], "socket": ["hole%d" % i for i in range(1, 6)], "wing_craft": _WK, "wing_enhance": _WK}
fu_path = os.path.join(root, "data/forge_ui.json")
if not os.path.exists(fu_path):
    err("Thiếu data/forge_ui.json (bố cục các bàn rèn: Cường hóa, Đục lỗ, Chế tạo cánh, Cường hóa cánh)")
else:
    try: fu = json.load(open(fu_path, encoding="utf-8"))
    except Exception as e_: fu = None; err(f"data/forge_ui.json sai cú pháp JSON: {e_}")
    if fu is not None:
        fst = fu.get("stages")
        if not isinstance(fst, dict): err("forge_ui.stages phải là object {tên bàn: cấu hình}")
        else:
            for sid in fst:
                if sid not in FORGE_STAGES: warns.append(f"forge_ui.stages.{sid}: bàn không có trong game (chỉ có {', '.join(FORGE_STAGES)})")
            def _fpt(v): return isinstance(v, list) and len(v) == 2 and all(is_num(x) for x in v)
            for sid, fkeys in FORGE_STAGES.items():
                c = fst.get(sid)
                w = f"forge_ui.stages.{sid}"
                if c is None: warns.append(f"{w}: thiếu, game dùng bố cục vòng mặc định"); continue
                if not isinstance(c, dict): err(f"{w} phải là object"); continue
                for k in ("slot", "center_size"):
                    lo, hi = (36, 90) if k == "slot" else (40, 140)
                    if k in c and not is_num(c[k]): err(f"{w}.{k} phải là số")
                    elif k in c and not (lo <= c[k] <= hi): warns.append(f"{w}.{k} = {c[k]} ngoài khoảng {lo}..{hi}: game tự cắt về khoảng này")
                if "style" in c and c["style"] not in ("altar", "stars"): warns.append(f"{w}.style = {c['style']!r}: chỉ có 'altar' hoặc 'stars', game dùng 'altar'")
                if "accent" in c and not (isinstance(c["accent"], str) and re.fullmatch(r"#[0-9a-fA-F]{6}", c["accent"])): warns.append(f"{w}.accent phải là màu dạng #rrggbb")
                bg = c.get("background", "")
                if not isinstance(bg, str): err(f"{w}.background phải là chữ (đường dẫn trong assets/, không ghi đuôi)"); bg = ""
                bgp = asset_png(bg) if bg else asset_png("ui/forge_bg_" + sid)
                if bg and bgp is None: warns.append(f"{w}.background: không thấy assets/{bg}.png (hoặc .webp / .jpg), game dùng nền vẽ bằng code")
                if bgp and bgp.lower().endswith(".png"):
                    sz_ = png_size(bgp)
                    if sz_ and abs(sz_[0] / sz_[1] - 480 / 256) > 0.02: warns.append(f"{w}: ảnh nền {sz_[0]}x{sz_[1]} không đúng tỉ lệ 15:8, sẽ bị kéo giãn (nên vẽ 480x256 hoặc 960x512)")
                ctr = c.get("center", None)
                if ctr is not None and not _fpt(ctr): err(f"{w}.center phải là [x, y]")
                slots_ = c.get("slots", {})
                if not isinstance(slots_, dict): err(f"{w}.slots phải là object {{khoá: [x, y]}}"); slots_ = {}
                for k, v in slots_.items():
                    if k not in fkeys: warns.append(f"{w}.slots.{k}: khoá không dùng (có: {', '.join(fkeys)})")
                    if not _fpt(v): err(f"{w}.slots.{k} phải là [x, y]")
                lk = c.get("links", "spokes")
                if lk != "spokes":
                    if not isinstance(lk, list): err(f"{w}.links phải là \"spokes\" hoặc danh sách cặp khoá [[a, b], ...]")
                    else:
                        known_ = set(fkeys) | {"center"}
                        for pr in lk:
                            if not (isinstance(pr, list) and len(pr) == 2 and all(isinstance(x, str) for x in pr)): err(f"{w}.links: mỗi phần tử phải là cặp khoá [a, b]"); continue
                            for x in pr:
                                if x not in known_: warns.append(f"{w}.links: khoá '{x}' không có trong bàn này, game bỏ qua")
                # kiểm tra ô chồng nhau / bị cắt (khung chiếm chỗ = ô vuông + dòng chữ 18px, rộng tối thiểu 64)
                sq_ = c["slot"] if is_num(c.get("slot")) else 50
                csq_ = c["center_size"] if is_num(c.get("center_size")) else 84
                nodes_ = []
                if _fpt(ctr): nodes_.append(("center", ctr, csq_))
                for k, v in slots_.items():
                    if k in fkeys and _fpt(v): nodes_.append((k, v, sq_))
                rects_ = [(k, v[0] - max(s_ + 12, 64) / 2, v[1] - s_ / 2, max(s_ + 12, 64), s_ + 18) for k, v, s_ in nodes_]
                for k, x_, y_, w_, h_ in rects_:
                    if x_ < -1 or y_ < -1 or x_ + w_ > 481 or y_ + h_ > 257: warns.append(f"{w}: ô '{k}' (kèm dòng chữ bên dưới) bị cắt ra ngoài bàn rèn 480x256")
                for i_ in range(len(rects_)):
                    for j_ in range(i_ + 1, len(rects_)):
                        a_, b_ = rects_[i_], rects_[j_]
                        if min(a_[1] + a_[3], b_[1] + b_[3]) - max(a_[1], b_[1]) > 4 and min(a_[2] + a_[4], b_[2] + b_[4]) - max(a_[2], b_[2]) > 4:
                            warns.append(f"{w}: ô '{a_[0]}' chồng lên ô '{b_[0]}' (kể cả dòng chữ bên dưới)")
stones = {nid: n for nid, n in npcs.items() if "teleport" in n}
for nid, n in stones.items():
    tb = n["teleport"]; w = f"npc {nid}.teleport"
    if not isinstance(tb, dict): err(f"{w} phải là object (có thể để rỗng {{}})"); continue
    if "area" in tb and not (isinstance(tb["area"], str) and tb["area"].strip()): err(f"{w}.area phải là chữ không rỗng")
    if "fee" in tb and not (isinstance(tb["fee"], int) and not isinstance(tb["fee"], bool) and tb["fee"] >= 0): err(f"{w}.fee phải là số nguyên >= 0 (0 = miễn phí)")
    if "order" in tb and not is_num(tb["order"]): err(f"{w}.order phải là số")
    for k in tb:
        if k not in ("area", "fee", "order"): warns.append(f"{w}.{k}: khoá không dùng (chỉ có area, fee, order)")
    for k in ("shop", "services", "quests", "dungeon", "bond", "greeting"):
        if n.get(k): warns.append(f"npc {nid}: đá dịch chuyển mở thẳng bảng chọn khu vực nên '{k}' không được dùng")
stone_maps = []
for mid, m in maps.items():
    here = [n for n in m.get("npcs", []) if n["id"] in stones]
    if not here: continue
    if "defense" in m: err(f"map {mid}: map phó bản (khối \"defense\") không được đặt đá dịch chuyển")
    else: stone_maps.append(mid)
    if len(here) > 1: warns.append(f"map {mid}: có {len(here)} đá dịch chuyển, chỉ viên đầu tiên ('{here[0]['id']}') làm điểm đến")
    g = m["grid"]; sx, sy = here[0]["pos"]
    free = [(dx, dy) for dy in range(-3, 4) for dx in range(-3, 4) if (dx or dy) and 0 <= sx + dx < len(g[0]) and 0 <= sy + dy < len(g) and not m["tiles"].get(g[sy + dy][sx + dx], {}).get("solid", False)]
    if not free: err(f"map {mid}: quanh đá dịch chuyển ({sx},{sy}) không có ô trống nào trong bán kính 3 ô để người chơi hạ cánh")
placed_all = {n["id"] for m in maps.values() for n in m.get("npcs", [])}
for nid in stones:
    if nid not in placed_all: warns.append(f"npc {nid} là đá dịch chuyển nhưng chưa đặt trên map nào")
if stones and len(stone_maps) == 1: warns.append(f"chỉ có 1 map có đá dịch chuyển ('{stone_maps[0]}'): cần ít nhất 2 map thì bảng mới có nơi để đi")

# rương đồ (NPC có khối "storage", xem scripts/systems/storage.gd)
def slots_ok(v): return isinstance(v, int) and not isinstance(v, bool) and 1 <= v <= 400
scs = cfg.get("storage")
if scs is not None:
    if not isinstance(scs, dict): err("config.storage phải là object {slots}")
    else:
        if "slots" in scs and not slots_ok(scs["slots"]): err("config.storage.slots phải là số nguyên từ 1 đến 400")
        for k in scs:
            if k != "slots": warns.append(f"config.storage.{k}: khoá không dùng (chỉ có slots)")
chest_default = scs.get("slots", 50) if isinstance(scs, dict) and slots_ok(scs.get("slots", 50)) else 50
chests = {nid: n for nid, n in npcs.items() if "storage" in n}
stash_slots = {}
for nid, n in chests.items():
    sb = n["storage"]; w = f"npc {nid}.storage"
    if not isinstance(sb, dict): err(f"{w} phải là object (có thể để rỗng {{}})"); continue
    if "id" in sb and not (isinstance(sb["id"], str) and re.fullmatch(r"[A-Za-z0-9_\-]+", sb["id"])): err(f"{w}.id phải là chữ không dấu / số / _ / - (id kho; rương cùng id dùng chung một kho)")
    if "slots" in sb and not slots_ok(sb["slots"]): err(f"{w}.slots phải là số nguyên từ 1 đến 400")
    if "title" in sb and not (isinstance(sb["title"], str) and sb["title"].strip()): err(f"{w}.title phải là chữ không rỗng")
    for k in sb:
        if k not in ("id", "slots", "title"): warns.append(f"{w}.{k}: khoá không dùng (chỉ có id, slots, title)")
    if "teleport" in n: err(f"npc {nid}: không thể vừa là đá dịch chuyển (teleport) vừa là rương đồ (storage)")
    for k in ("shop", "services", "quests", "dungeon", "bond", "greeting"):
        if n.get(k): warns.append(f"npc {nid}: rương đồ mở thẳng bảng Kho đồ nên '{k}' không được dùng")
    sl = sb.get("slots", chest_default)
    stash_slots.setdefault(str(sb.get("id", "main")), set()).add(sl if slots_ok(sl) else chest_default)
    if nid not in placed: warns.append(f"npc {nid} là rương đồ nhưng chưa đặt trên map nào")
for sid, ss in stash_slots.items():
    if len(ss) > 1: warns.append(f"kho '{sid}': các rương khai số ô khác nhau {sorted(ss)}, kho sẽ dùng số ô lớn nhất")

# giao diện (skin ảnh): data/ui_skin.json + assets/ui/*.png  (danh sách tên phải khớp UISkin.NAMES trong scripts/ui/ui_skin.gd)
UI_NAMES = ["panel", "panel_inner", "button", "button_hover", "button_pressed", "button_disabled", "button_active", "input", "input_focus",
            "slot", "slot_selected", "bar_bg", "bar_fill", "bar_frame", "action_btn", "action_btn_pressed", "joystick_base", "joystick_knob", "title_bg"]
UI_GROUPS = ["button", "input", "slot", "bar", "action_btn", "joystick"]  # nhóm có biến thể (button_hover...): dùng chung mục cấu hình; panel / panel_inner có mục riêng
UI_OPTS = {  # khoá hợp lệ của từng mục trong ui_skin.json
    "panel": ("slice", "padding", "expand", "tile"), "panel_inner": ("slice", "padding", "expand", "tile"),
    "button": ("slice", "padding", "expand", "tile"), "input": ("slice", "padding", "expand", "tile"),
    "slot": ("slice", "padding", "expand", "tile", "quality_border"), "bar": ("slice", "padding", "expand", "tile", "inset", "tint_fill"),
    "action_btn": ("tint",), "joystick": ("base_size", "knob_size"),
}
def four_ok(v): return (isinstance(v, list) and len(v) == 4 and all(is_num(x) and x >= 0 for x in v)) or (is_num(v) and v >= 0)
def four_list(v): return list(v) if isinstance(v, list) else [v] * 4
skin_path = os.path.join(root, "data/ui_skin.json")
skin = {}
if os.path.exists(skin_path):
    try: skin = json.load(open(skin_path, encoding="utf-8"))
    except Exception as e: err(f"data/ui_skin.json sai cú pháp JSON: {e}")
    if not isinstance(skin, dict): err("data/ui_skin.json phải là object"); skin = {}
for k, v in skin.items():
    if k.startswith("_"): continue
    if k == "colors":
        if not isinstance(v, dict): err("ui_skin.colors phải là object"); continue
        for ck, cv in v.items():
            if ck not in ("button_text", "button_text_disabled"): warns.append(f"ui_skin.colors.{ck}: khoá không dùng (chỉ có button_text, button_text_disabled)")
            elif not hex_ok(cv): err(f"ui_skin.colors.{ck} phải là màu dạng #rrggbb")
        continue
    if k not in UI_OPTS: warns.append(f"ui_skin.{k}: mục không dùng (có: {', '.join(UI_OPTS)}, colors)"); continue
    if not isinstance(v, dict): err(f"ui_skin.{k} phải là object"); continue
    for ok, ov in v.items():
        if ok not in UI_OPTS[k]: warns.append(f"ui_skin.{k}.{ok}: khoá không dùng (có: {', '.join(UI_OPTS[k])})"); continue
        if ok in ("slice", "padding", "expand", "inset") and not four_ok(ov): err(f"ui_skin.{k}.{ok} phải là 4 số không âm [trái, trên, phải, dưới] (hoặc một số cho cả bốn cạnh)")
        if ok in ("base_size", "knob_size") and not (is_num(ov) and ov > 0): err(f"ui_skin.{k}.{ok} phải là số dương (px)")
        if ok in ("quality_border", "tint_fill", "tint", "tile") and not isinstance(ov, bool): err(f"ui_skin.{k}.{ok} phải là true hoặc false")
ui_dir = os.path.join(root, "assets/ui")
ui_files = {}
if os.path.isdir(ui_dir):
    for fn in sorted(os.listdir(ui_dir)):
        base, ext = os.path.splitext(fn)
        if ext.lower() not in (".png", ".webp", ".jpg") or fn.startswith("."): continue
        if base.startswith("forge_bg_"): continue  # nền bàn rèn: kiểm ở khối forge_ui.json
        if base not in UI_NAMES: warns.append(f"assets/ui/{fn}: tên lạ nên game bỏ qua (tên hợp lệ: {', '.join(UI_NAMES)})"); continue
        ui_files[base] = os.path.join(ui_dir, fn)
# dấu hiệu và khung nhỏ: assets/misc/<tên>.png (danh sách tên phải khớp các lời gọi Assets.tex("misc/...") trong scripts/)
MISC_NAMES = ["portal", "crown", "marker_quest_new", "marker_quest_done", "marker_bond", "ring_target_monster", "ring_target_npc"]
misc_dir = os.path.join(root, "assets/misc")
if os.path.isdir(misc_dir):
    for fn in sorted(os.listdir(misc_dir)):
        base, ext = os.path.splitext(fn)
        if ext.lower() not in (".png", ".webp", ".jpg") or fn.startswith("."): continue
        if base not in MISC_NAMES: warns.append(f"assets/misc/{fn}: tên lạ nên game bỏ qua (tên hợp lệ: {', '.join(MISC_NAMES)})")
def ui_group(n):
    for g in UI_GROUPS:
        if n == g or n.startswith(g + "_"): return g
    return n
for name, path in ui_files.items():
    sz = png_size(path) if path.lower().endswith(".png") else None
    if sz is None: continue
    w, h = sz; g = ui_group(name); cfgg = skin.get(g, {}) if isinstance(skin.get(g, {}), dict) else {}
    if name in ("panel", "panel_inner", "button", "button_hover", "button_pressed", "button_disabled", "button_active", "input", "input_focus", "slot", "slot_selected", "bar_bg", "bar_frame"):
        sl = four_list(cfgg["slice"]) if "slice" in cfgg and four_ok(cfgg["slice"]) else [w // 3, h // 3, w // 3, h // 3]
        if sl[0] + sl[2] >= w or sl[1] + sl[3] >= h: err(f"assets/ui/{name}: viền cắt (slice) {sl} lớn hơn ảnh {w}x{h} (trái + phải phải nhỏ hơn rộng, trên + dưới phải nhỏ hơn cao)")
    if name.startswith("button_") and name != "button_active" and "button" not in ui_files: warns.append(f"assets/ui/{name}: chưa có button.png nên game không dùng ảnh nút (hover / pressed chỉ có tác dụng cùng button.png)")
    if name in ("input_focus",) and "input" not in ui_files: warns.append(f"assets/ui/{name}: chưa có input.png nên không dùng")
    if name in ("action_btn_pressed",) and "action_btn" not in ui_files: warns.append(f"assets/ui/{name}: chưa có action_btn.png nên không dùng")
    if name == "slot_selected" and "slot" not in ui_files: warns.append("assets/ui/slot_selected.png: vẫn dùng được nhưng nên có slot.png đi cùng")
if ui_files.get("bar_fill") and not (ui_files.get("bar_frame") or ui_files.get("bar_bg")): warns.append("assets/ui/bar_fill.png: nên có thêm bar_frame.png hoặc bar_bg.png (không thì chỉ có phần đầy, không có nền / viền)")

# ---------------------------------------------------------------------------------------------------------------------
# Bố cục HUD: data/hud_elements.json (danh mục thành phần + mặc định, không sửa tay) và data/hud_layout.json (phần đã chỉnh, riêng "pc" / "touch")
# Điểm neo và ID thành phần phải khớp HudLayout (scripts/systems/hud_layout.gd) và hud.gd
HUD_ANCHORS = ("tl", "tc", "tr", "ml", "c", "mr", "bl", "bc", "br")
HUD_OV_KEYS = ("anchor", "x", "y", "scale", "visible", "w", "h", "rect", "radius")
hud_els = {}
hud_cat_path = os.path.join(root, "data/hud_elements.json")
if not os.path.exists(hud_cat_path): err("thiếu data/hud_elements.json (danh mục thành phần HUD, game cần file này)")
else:
    try: _hc = json.load(open(hud_cat_path, encoding="utf-8"))
    except Exception as e: _hc = {}; err(f"data/hud_elements.json sai cú pháp JSON: {e}")
    hud_els = _hc.get("elements", {}) if isinstance(_hc, dict) and isinstance(_hc.get("elements"), dict) else {}
    if not hud_els: err("data/hud_elements.json: thiếu khối elements")
    for hid, he in hud_els.items():
        if not isinstance(he, dict): err(f"hud_elements.{hid} phải là object"); continue
        if he.get("zone"):
            r = he.get("rect")
            if not (isinstance(r, list) and len(r) == 4 and all(is_num(v) and 0 <= v <= 1 for v in r) and r[2] > r[0] and r[3] > r[1]): err(f"hud_elements.{hid}.rect phải là [trái, trên, phải, dưới] trong 0..1, phải > trái và dưới > trên")
            continue
        if he.get("anchor") not in HUD_ANCHORS: err(f"hud_elements.{hid}.anchor phải là một trong {', '.join(HUD_ANCHORS)}")
        for k in ("x", "y", "w", "h"):
            if not is_num(he.get(k)): err(f"hud_elements.{hid}.{k} phải là số")
        if not (isinstance(he.get("name"), str) and he["name"]): warns.append(f"hud_elements.{hid}: thiếu name")
hud_lay_path = os.path.join(root, "data/hud_layout.json")
hud_lay = {}
if os.path.exists(hud_lay_path):
    try: hud_lay = json.load(open(hud_lay_path, encoding="utf-8"))
    except Exception as e: hud_lay = {}; err(f"data/hud_layout.json sai cú pháp JSON: {e}")
    if not isinstance(hud_lay, dict): err("data/hud_layout.json phải là object"); hud_lay = {}
for hmode, hov in hud_lay.items():
    if hmode in ("version", "_doc"): continue
    if hmode not in ("pc", "touch"): warns.append(f"hud_layout.{hmode}: không dùng (chỉ có pc, touch)"); continue
    if not isinstance(hov, dict): err(f"hud_layout.{hmode} phải là object {{ID thành phần: phần chỉnh}}"); continue
    for hid, ov in hov.items():
        w1 = f"hud_layout.{hmode}.{hid}"
        if hid not in hud_els: err(f"{w1}: không có thành phần này trong hud_elements.json"); continue
        if not isinstance(ov, dict): err(f"{w1} phải là object"); continue
        he = hud_els[hid]
        for k, v in ov.items():
            if k not in HUD_OV_KEYS: warns.append(f"{w1}.{k}: khoá không dùng (có: {', '.join(HUD_OV_KEYS)})"); continue
            if he.get("zone"):
                if k not in ("rect", "radius"): warns.append(f"{w1}.{k}: vùng joystick chỉ có rect và radius"); continue
            elif k in ("rect", "radius"): warns.append(f"{w1}.{k}: chỉ dùng cho vùng joystick"); continue
            if k == "anchor" and v not in HUD_ANCHORS: err(f"{w1}.anchor phải là một trong {', '.join(HUD_ANCHORS)}")
            elif k in ("x", "y") and not is_num(v): err(f"{w1}.{k} phải là số (px)")
            elif k == "scale" and not (is_num(v) and 0.3 <= v <= 3): err(f"{w1}.scale phải trong khoảng 0.3 đến 3")
            elif k == "visible":
                if not isinstance(v, bool): err(f"{w1}.visible phải là true hoặc false")
                elif v is False and he.get("hideable") is False: err(f"{w1}.visible: thành phần này không ẩn được ({he.get('name', hid)})")
            elif k in ("w", "h"):
                if not (is_num(v) and 0 <= v <= 2000): err(f"{w1}.{k} phải là số từ 0 đến 2000 (px, 0 = tự theo nội dung)")
                elif not he.get("resize"): warns.append(f"{w1}.{k}: thành phần này không đổi cỡ được (dùng scale), game bỏ qua")
            elif k == "rect" and not (isinstance(v, list) and len(v) == 4 and all(is_num(n) and 0 <= n <= 1 for n in v) and v[2] > v[0] and v[3] > v[1]): err(f"{w1}.rect phải là [trái, trên, phải, dưới] trong 0..1, phải > trái và dưới > trên")
            elif k == "radius" and not (is_num(v) and 20 <= v <= 200): err(f"{w1}.radius phải trong khoảng 20 đến 200 (px)")
        # thành phần nằm hẳn ngoài màn hình 960x540: không thấy được
        if not he.get("zone") and ov.get("visible", True) is not False and he.get("anchor") in HUD_ANCHORS:
            try:
                ax, ay = {"tl": (0, 0), "tc": (.5, 0), "tr": (1, 0), "ml": (0, .5), "c": (.5, .5), "mr": (1, .5), "bl": (0, 1), "bc": (.5, 1), "br": (1, 1)}[ov.get("anchor", he["anchor"])]
                hx, hy = ov.get("x", he["x"]), ov.get("y", he["y"]); sc = ov.get("scale", 1) if is_num(ov.get("scale", 1)) else 1
                bw = (ov.get("w", he["w"]) if he.get("resize") else he["w"]) or (he.get("mock") or [60, 30])[0]
                bh = (ov.get("h", he["h"]) if he.get("resize") else he["h"]) or (he.get("mock") or [60, 30])[1]
                cx = ax * 960 + (-hx if ax > .75 else hx) - ax * bw * sc + bw * sc / 2; cy = ay * 540 + (-hy if ay > .75 else hy) - ay * bh * sc + bh * sc / 2
                if cx < 0 or cx > 960 or cy < 0 or cy > 540: warns.append(f"{w1}: nằm ngoài màn hình 960x540 nên không thấy được")
            except (KeyError, TypeError): pass
_HUD_REF = re.compile(r'HudLayout\.(?:place\(\w+,\s*|shown\(|anchor_of\()"([a-z_0-9%d]+)"')
_hud_gd = os.path.join(root, "scripts/ui/hud.gd")
if os.path.exists(_hud_gd) and hud_els:
    for hid in sorted(set(_HUD_REF.findall(open(_hud_gd, encoding="utf-8").read()))):
        for real in ([f"skill{i}" for i in range(1, 6)] if hid == "skill%d" else [hid]):
            if real not in hud_els: err(f"scripts/ui/hud.gd dùng thành phần HUD \"{real}\" nhưng hud_elements.json không có")
if cfg.get("hud_layout_mode", "auto") not in ("auto", "pc", "touch"): err("config.hud_layout_mode phải là auto, pc hoặc touch")

# ---------------------------------------------------------------------------------------------------------------------
# Bố cục bảng UI: data/ui_panels.json (danh mục bảng + khối + mặc định, không sửa tay) và data/ui_layout.json (phần đã chỉnh, riêng "pc" / "touch")
# ID bảng và khối phải khớp UiLayout (scripts/systems/ui_layout.gd) và các script trong scripts/ui
UI_PANEL_OV_KEYS = ("anchor", "x", "y", "scale", "content", "tabs", "order", "blocks")
UI_BLOCK_OV_KEYS = ("x", "y", "w", "h", "visible")
ui_panels, ui_blocks = {}, {}
ui_cat_path = os.path.join(root, "data/ui_panels.json")
if not os.path.exists(ui_cat_path): err("thiếu data/ui_panels.json (danh mục bảng UI, game cần file này)")
else:
    try: _uc = json.load(open(ui_cat_path, encoding="utf-8"))
    except Exception as e: _uc = {}; err(f"data/ui_panels.json sai cú pháp JSON: {e}")
    ui_panels = _uc.get("panels", {}) if isinstance(_uc, dict) and isinstance(_uc.get("panels"), dict) else {}
    ui_blocks = _uc.get("blocks", {}) if isinstance(_uc, dict) and isinstance(_uc.get("blocks"), dict) else {}
    if not ui_panels: err("data/ui_panels.json: thiếu khối panels")
    for pid, pc in ui_panels.items():
        if not isinstance(pc, dict): err(f"ui_panels.panels.{pid} phải là object"); continue
        if pc.get("anchor") not in HUD_ANCHORS: err(f"ui_panels.panels.{pid}.anchor phải là một trong {', '.join(HUD_ANCHORS)}")
        for k in ("x", "y"):
            if not is_num(pc.get(k)): err(f"ui_panels.panels.{pid}.{k} phải là số")
        if "content" in pc and not (isinstance(pc["content"], list) and len(pc["content"]) == 2 and all(is_num(v) and v > 0 for v in pc["content"])): err(f"ui_panels.panels.{pid}.content phải là [rộng, cao] dương")
        if "tabs" in pc:
            tl = pc["tabs"]
            if not (isinstance(tl, list) and tl and all(isinstance(x, list) and len(x) == 2 and all(isinstance(s, str) and s for s in x) for x in tl)): err(f"ui_panels.panels.{pid}.tabs phải là danh sách [id, tên]")
            elif len({x[0] for x in tl}) != len(tl): err(f"ui_panels.panels.{pid}.tabs có id trùng nhau")
    for bid, bc in ui_blocks.items():
        if not isinstance(bc, dict): err(f"ui_panels.blocks.{bid} phải là object"); continue
        pc = ui_panels.get(bc.get("panel"))
        if pc is None: err(f"ui_panels.blocks.{bid}.panel \"{bc.get('panel')}\" không có trong panels"); continue
        if bc.get("tab") not in [x[0] for x in (pc.get("tabs") or []) if isinstance(x, list) and x]: err(f"ui_panels.blocks.{bid}.tab \"{bc.get('tab')}\" không phải tab của bảng {bc.get('panel')}")
        if not bid.startswith(f"{bc.get('tab')}."): warns.append(f"ui_panels.blocks.{bid}: ID khối nên có dạng <tab>.<tên>")
        for k in ("x", "y", "w", "h"):
            if not is_num(bc.get(k)): err(f"ui_panels.blocks.{bid}.{k} phải là số")
        if not (isinstance(bc.get("min"), list) and len(bc["min"]) == 2 and all(is_num(v) for v in bc["min"])): err(f"ui_panels.blocks.{bid}.min phải là [rộng, cao]")
        if not (isinstance(bc.get("kind"), str) and bc["kind"]): warns.append(f"ui_panels.blocks.{bid}: thiếu kind")
ui_lay_path = os.path.join(root, "data/ui_layout.json")
ui_lay = {}
if os.path.exists(ui_lay_path):
    try: ui_lay = json.load(open(ui_lay_path, encoding="utf-8"))
    except Exception as e: ui_lay = {}; err(f"data/ui_layout.json sai cú pháp JSON: {e}")
    if not isinstance(ui_lay, dict): err("data/ui_layout.json phải là object"); ui_lay = {}
for umode, uov in ui_lay.items():
    if umode in ("version", "_doc"): continue
    if umode not in ("pc", "touch"): warns.append(f"ui_layout.{umode}: không dùng (chỉ có pc, touch)"); continue
    if not isinstance(uov, dict): err(f"ui_layout.{umode} phải là object {{ID bảng: phần chỉnh}}"); continue
    for pid, ov in uov.items():
        w1 = f"ui_layout.{umode}.{pid}"
        pc = ui_panels.get(pid)
        if pc is None: err(f"{w1}: không có bảng này trong ui_panels.json"); continue
        if not isinstance(ov, dict): err(f"{w1} phải là object"); continue
        tab_ids = [x[0] for x in (pc.get("tabs") or []) if isinstance(x, list) and x]
        for k, v in ov.items():
            if k not in UI_PANEL_OV_KEYS: warns.append(f"{w1}.{k}: khoá không dùng (có: {', '.join(UI_PANEL_OV_KEYS)})"); continue
            if k == "anchor" and v not in HUD_ANCHORS: err(f"{w1}.anchor phải là một trong {', '.join(HUD_ANCHORS)}")
            elif k in ("x", "y") and not is_num(v): err(f"{w1}.{k} phải là số (px)")
            elif k == "scale" and not (is_num(v) and 0.3 <= v <= 3): err(f"{w1}.scale phải trong khoảng 0.3 đến 3")
            elif k == "content":
                if "content" not in pc: warns.append(f"{w1}.content: bảng này không đổi được vùng nội dung, game bỏ qua")
                elif not (isinstance(v, list) and len(v) == 2 and all(is_num(n) and 200 <= n <= 1400 for n in v[:1]) and is_num(v[1]) and 150 <= v[1] <= 900): err(f"{w1}.content phải là [rộng 200..1400, cao 150..900]")
            elif k == "order":
                if not tab_ids: warns.append(f"{w1}.order: bảng này không có tab, game bỏ qua")
                elif not (isinstance(v, list) and all(isinstance(s, str) for s in v)): err(f"{w1}.order phải là danh sách ID tab")
                else:
                    for s in v:
                        if s not in tab_ids: err(f"{w1}.order: tab \"{s}\" không có (có: {', '.join(tab_ids)})")
                    if len(set(v)) != len(v): err(f"{w1}.order có tab bị lặp")
            elif k == "tabs":
                if not tab_ids: warns.append(f"{w1}.tabs: bảng này không có tab, game bỏ qua")
                elif not isinstance(v, dict): err(f"{w1}.tabs phải là object {{ID tab: {{name, visible}}}}")
                else:
                    for tid, tv in v.items():
                        if tid not in tab_ids: err(f"{w1}.tabs.{tid}: không có tab này (có: {', '.join(tab_ids)})"); continue
                        if not isinstance(tv, dict): err(f"{w1}.tabs.{tid} phải là object"); continue
                        for tk, tvv in tv.items():
                            if tk == "name" and not (isinstance(tvv, str) and tvv.strip()): err(f"{w1}.tabs.{tid}.name phải là chuỗi không rỗng")
                            elif tk == "visible" and not isinstance(tvv, bool): err(f"{w1}.tabs.{tid}.visible phải là true hoặc false")
                            elif tk not in ("name", "visible"): warns.append(f"{w1}.tabs.{tid}.{tk}: khoá không dùng (có name, visible)")
                    if tab_ids and all((v.get(t) or {}).get("visible") is False for t in tab_ids): warns.append(f"{w1}: đã ẩn hết tab, game vẫn mở tab đầu tiên")
            elif k == "blocks":
                if not isinstance(v, dict): err(f"{w1}.blocks phải là object {{ID khối: {{x, y, w, h, visible}}}}"); continue
                for bid, bv in v.items():
                    w2 = f"{w1}.blocks.{bid}"
                    bc = ui_blocks.get(bid)
                    if bc is None: err(f"{w2}: không có khối này trong ui_panels.json"); continue
                    if bc.get("panel") != pid: err(f"{w2}: khối này thuộc bảng \"{bc.get('panel')}\", không phải \"{pid}\""); continue
                    if not isinstance(bv, dict): err(f"{w2} phải là object"); continue
                    for bk, bvv in bv.items():
                        if bk not in UI_BLOCK_OV_KEYS: warns.append(f"{w2}.{bk}: khoá không dùng (có: {', '.join(UI_BLOCK_OV_KEYS)})")
                        elif bk in ("x", "y") and not is_num(bvv): err(f"{w2}.{bk} phải là số (px)")
                        elif bk in ("w", "h") and not (is_num(bvv) and 0 <= bvv <= 2000): err(f"{w2}.{bk} phải là số từ 0 đến 2000 (px, 0 = tự theo nội dung)")
                        elif bk == "visible":
                            if not isinstance(bvv, bool): err(f"{w2}.visible phải là true hoặc false")
                            elif bvv is False and bc.get("essential"): warns.append(f"{w2}: khối \"{bc.get('name', bid)}\" chứa chức năng cần thiết, ẩn đi thì người chơi mất chức năng đó")
                    if is_num(bv.get("w", 0)) and bv.get("w", 0) > 0 and bv["w"] < bc["min"][0]: warns.append(f"{w2}.w nhỏ hơn mức tối thiểu {bc['min'][0]}, game tự nới ra")
                    if is_num(bv.get("h", 0)) and bv.get("h", 0) > 0 and bv["h"] < bc["min"][1]: warns.append(f"{w2}.h nhỏ hơn mức tối thiểu {bc['min'][1]}, game tự nới ra")
# ID bảng / khối được dùng trong scripts/ phải có trong danh mục
_UI_PANEL_REF = re.compile(r'UiLayout\.(?:place_panel\(\w+,\s*|panel\(|content_size\(|tab_name\(|tab_visible\(|tab_order\()"([a-z_0-9]+)"')
_UI_BLOCK_REF = re.compile(r'UiLayout\.(?:add_block\(\w+,\s*|block\()"([a-z_0-9.]+)"')
_UI_PLACED = re.compile(r'var placed: Dictionary = \{([^}]*)\}', re.S)
_UI_PANEL_CONST = re.compile(r'const PANEL_ID\s*:?=\s*"([a-z_0-9]+)"')
if ui_panels and os.path.isdir(os.path.join(root, "scripts")):
    _ui_refs_p, _ui_refs_b = {}, {}
    for _dp, _dn, _fn in os.walk(os.path.join(root, "scripts")):
        for _f in _fn:
            if not _f.endswith(".gd"): continue
            _fp = os.path.join(_dp, _f); _src = open(_fp, encoding="utf-8").read(); _rel = os.path.relpath(_fp, root).replace(os.sep, "/")
            for m in _UI_PANEL_REF.findall(_src) + _UI_PANEL_CONST.findall(_src): _ui_refs_p.setdefault(m, _rel)
            for m in _UI_BLOCK_REF.findall(_src): _ui_refs_b.setdefault(m, _rel)
            for body in _UI_PLACED.findall(_src):
                for m in re.findall(r'"([a-z_0-9]+)"\s*:', body): _ui_refs_p.setdefault(m, _rel)
    for pid, f in sorted(_ui_refs_p.items()):
        if pid not in ui_panels: err(f"{f} dùng bảng UI \"{pid}\" nhưng ui_panels.json không có")
    for bid, f in sorted(_ui_refs_b.items()):
        if bid not in ui_blocks: err(f"{f} dùng khối UI \"{bid}\" nhưng ui_panels.json không có")
    for bid in sorted(ui_blocks):
        if bid not in _ui_refs_b: warns.append(f"ui_panels.blocks.{bid}: không script nào dùng khối này (UiLayout.add_block), chỉnh sửa sẽ không có tác dụng")
    for pid in sorted(ui_panels):
        if pid not in _ui_refs_p: warns.append(f"ui_panels.panels.{pid}: không script nào đặt bảng này (UiLayout.place_panel), chỉnh sửa sẽ không có tác dụng")

# ---------------------------------------------------------------------------------------------------------------------
# Hoạt ảnh thực thể theo trạng thái (quái, thú cưng, đồng hành NPC, NPC, thú cưỡi): sheet <path>_<trạng thái>.png cạnh sheet chính
# (danh sách trạng thái phải khớp Assets.STATE_FPS / LOOP_STATES trong scripts/autoload/assets.gd)
ENT_STATES = ["idle", "walk", "talk", "attack", "cast", "hurt", "die", "dash", "open", "active"]
ENT_ANIM_KEYS = ["sheet", "frames", "fps", "hit_frame", "frame_w", "frame_h", "loop", "scale", "foot_offset", "dir_rows", "flip_left", "hold"]
def _ids(lst): return [x.get("id") for x in (lst or []) if isinstance(x, dict) and isinstance(x.get("id"), str)]
def _recruit(n):
    b = n.get("bond") if isinstance(n.get("bond"), dict) else {}
    return b.get("recruit") if isinstance(b.get("recruit"), dict) else {}
ent_specs = []  # (nhãn, spec, id chiêu của chủ, vai trò)
for mid, d in mons.items():
    ids = [x for x in (d.get("skills") or []) if isinstance(x, str)]
    for k in ("elite", "chieftain"):
        if isinstance(d.get(k), dict): ids += [x for x in (d[k].get("skills") or []) if isinstance(x, str)]
    if isinstance(d.get("sprite"), dict): ent_specs.append((f"monster {mid}", d["sprite"], ids, "monster"))
for pid, d in pets.items():
    if isinstance(d.get("sprite"), dict): ent_specs.append((f"pet {pid}", d["sprite"], _ids(d.get("skills")), "pet"))
for nid, n in npcs.items():
    if isinstance(n.get("sprite"), dict): ent_specs.append((f"npc {nid}", n["sprite"], _ids(_recruit(n).get("skills")), "npc"))
for mid, d in mounts.items():
    if isinstance(d.get("sprite"), dict): ent_specs.append((f"mount {mid}", d["sprite"], [], "mount"))
    if isinstance(d.get("sprite_front"), dict): ent_specs.append((f"mount {mid}.sprite_front", d["sprite_front"], [], "mount"))
ent_main_paths = {sp.get("path") for _, sp, _, _ in ent_specs if isinstance(sp.get("path"), str)}
for lab, sp, ids, role in ent_specs:
    path = sp.get("path")
    if not isinstance(path, str) or not path: continue
    names = list(ENT_STATES) + ids + [f"{i}_cast" for i in ids] + [f"{i}_dash" for i in ids]
    for i in ids:
        if i in ENT_STATES: warns.append(f"{lab}: id chiêu '{i}' trùng tên trạng thái hoạt ảnh nên sheet {path}_{i}.png dùng cho cả hai (đổi id chiêu nếu muốn tách)")
    anims = sp.get("anims")
    if anims is not None and not isinstance(anims, dict): err(f"{lab}.sprite.anims phải là object {{trạng thái: cấu hình}}"); anims = None
    for st, c in (anims or {}).items():
        w1 = f"{lab}.sprite.anims.{st}"
        if st not in names: warns.append(f"{w1}: tên trạng thái lạ nên game không bao giờ phát (hợp lệ: {', '.join(ENT_STATES)} hoặc id chiêu của chủ, thêm _cast / _dash)")
        if not isinstance(c, dict): err(f"{w1} phải là object"); continue
        for k, v in c.items():
            if k not in ENT_ANIM_KEYS: warns.append(f"{w1}.{k}: khoá không dùng (có: {', '.join(ENT_ANIM_KEYS)})"); continue
            if k in ("frames", "frame_w", "frame_h") and not (isinstance(v, int) and not isinstance(v, bool) and v >= 1): err(f"{w1}.{k} phải là số nguyên từ 1 trở lên")
            if k == "hit_frame" and not (isinstance(v, int) and not isinstance(v, bool) and v >= 0): err(f"{w1}.hit_frame phải là số nguyên không âm (khung thứ mấy đòn trúng, tính từ 0)")
            if k in ("fps", "scale") and not (is_num(v) and v > 0): err(f"{w1}.{k} phải là số dương")
            if k == "hold" and not (is_num(v) and v >= 0): err(f"{w1}.hold phải là số giây không âm")
            if k == "foot_offset" and not is_num(v): err(f"{w1}.foot_offset phải là số")
            if k in ("loop", "flip_left") and not isinstance(v, bool): err(f"{w1}.{k} phải là true hoặc false")
            if k == "sheet" and not isinstance(v, str): err(f"{w1}.sheet phải là đường dẫn chữ (tính từ assets/, không có đuôi)")
            if k == "dir_rows" and not (isinstance(v, list) and v and all(isinstance(x, int) and not isinstance(x, bool) and x >= 0 for x in v)): err(f"{w1}.dir_rows phải là danh sách số hàng, ví dụ [0, 1, 2, 3]")
    # mọi sheet trạng thái nằm cạnh sheet chính
    d0, b0 = os.path.split(path)
    full_dir = os.path.join(root, "assets", d0)
    found = []
    if os.path.isdir(full_dir):
        for fn in sorted(os.listdir(full_dir)):
            base, ext = os.path.splitext(fn)
            if ext.lower() not in (".png", ".webp", ".jpg") or not base.startswith(b0 + "_"): continue
            if (d0 + "/" + base if d0 else base) in ent_main_paths: continue  # là sheet chính của thực thể khác (vd monsters/slime_king)
            found.append((base[len(b0) + 1:], os.path.join(full_dir, fn), fn))
    for c_st, c in ((st, c) for st, c in (anims or {}).items() if isinstance(c, dict) and isinstance(c.get("sheet"), str)):
        pth = asset_png(c["sheet"])
        if pth: found.append((c_st, pth, os.path.basename(pth)))
        else: warns.append(f"{lab}.sprite.anims.{c_st}.sheet: không tìm thấy assets/{c['sheet']}.png")
    if found and not (is_num(sp.get("frame_w")) and is_num(sp.get("frame_h"))):
        warns.append(f"{lab}.sprite: có sheet trạng thái nhưng thiếu frame_w / frame_h nên game coi mỗi ảnh là MỘT khung (không chạy hoạt ảnh)")
    for st, pth, fn in found:
        where = f"{lab}: {fn}"
        if st not in names: warns.append(f"{where}: tên trạng thái '{st}' lạ nên game không dùng (hợp lệ: {', '.join(ENT_STATES)} hoặc id chiêu của chủ, thêm _cast / _dash)"); continue
        sz = png_size(pth) if pth.lower().endswith(".png") else None
        if sz is None: continue
        w, h = sz
        c = (anims or {}).get(st, {}) if isinstance((anims or {}).get(st, {}), dict) else {}
        fw = c.get("frame_w", sp.get("frame_w", w)); fh = c.get("frame_h", sp.get("frame_h", h))
        if not (is_num(fw) and is_num(fh) and fw >= 1 and fh >= 1): continue
        fw, fh = int(fw), int(fh)
        if fw > w or fh > h: err(f"{where}: khung {fw}x{fh} lớn hơn ảnh {w}x{h}"); continue
        cols, rows = w // fw, h // fh
        if w % fw or h % fh: warns.append(f"{where}: ảnh {w}x{h} không chia hết cho khung {fw}x{fh} (phần dư bị bỏ)")
        if rows in (2, 3): warns.append(f"{where}: ảnh có {rows} hàng, game chỉ dùng 1 hàng (mọi hướng, hướng trái lật) hoặc 4 hàng (xuống, trái, phải, lên); hàng thừa dùng theo dir_rows")
        nfr = c.get("frames", cols)
        if isinstance(nfr, int) and nfr > cols: err(f"{where}: frames {nfr} nhiều hơn số cột {cols} của ảnh")
        hf = c.get("hit_frame")
        if isinstance(hf, int) and isinstance(nfr, int) and hf >= min(nfr, cols): err(f"{where}: hit_frame {hf} phải nhỏ hơn số khung ({min(nfr, cols)})")

# Hiệu ứng chiêu bằng sprite sheet cho quái / Boss / thú cưng / đồng hành NPC / đòn đánh thường (SkillFx, không gian tên)
# (danh sách giai đoạn phải khớp SkillFx.STAGES)
FX_ALL = FX_STAGES
ALL_MK = MSKILL_KINDS
NS_FX = {  # ns -> (thư mục, {giai đoạn: loại chiêu có dùng})
    "monster_skills": ("effects/monster_skills", {
        "cast": ALL_MK, "hit": ["aoe_self", "aoe_target", "charge", "projectile"], "warn": ["aoe_self", "aoe_target"], "warn_line": ["charge"],
        "area": ["aoe_self", "aoe_target", "summon", "buff"], "projectile": ["projectile"], "beam": ["charge"]}),
    "pet_skills": ("effects/pet_skills", {
        "cast": ["strike", "bolt", "nova", "heal", "mana", "buff"], "slash": ["strike"], "beam": ["bolt"],
        "area": ["nova", "heal", "mana", "buff"], "hit": ["strike", "bolt", "nova"]}),
    "attacks": ("effects/attacks", {"slash": ["attack"], "hit": ["attack"], "beam": ["attack"]}),
}
NS_FX["npc_skills"] = ("effects/npc_skills", NS_FX["pet_skills"][1])
fx_defs = {"monster_skills": dict(mskills), "pet_skills": {}, "npc_skills": {}, "attacks": {}}
for pid, d in pets.items():
    for sk in d.get("skills", []) or []:
        if isinstance(sk, dict) and isinstance(sk.get("id"), str):
            if sk["id"] in fx_defs["pet_skills"]: warns.append(f"pet {pid}: id chiêu '{sk['id']}' trùng với thú khác nên hoạt ảnh dùng chung (đổi id cho khác nhau)")
            fx_defs["pet_skills"][sk["id"]] = sk
    if isinstance(d.get("attack"), dict): fx_defs["attacks"][pid] = d["attack"]
for nid, n in npcs.items():
    for sk in _recruit(n).get("skills", []) or []:
        if isinstance(sk, dict) and isinstance(sk.get("id"), str):
            if sk["id"] in fx_defs["npc_skills"]: warns.append(f"npc {nid}: id chiêu '{sk['id']}' trùng với NPC khác nên hoạt ảnh dùng chung (đổi id cho khác nhau)")
            fx_defs["npc_skills"][sk["id"]] = sk
    if isinstance(_recruit(n).get("attack"), dict): fx_defs["attacks"][nid] = _recruit(n)["attack"]
for mid, d in mons.items(): fx_defs["attacks"][mid] = d
def fx_kind(ns, d): return "attack" if ns == "attacks" else d.get("kind")
def fx_cfg_check(w1, c):
    if not isinstance(c, dict): err(f"{w1} phải là object"); return
    for k, v in c.items():
        if k not in FX_KEYS: warns.append(f"{w1}.{k}: khoá không dùng (có: {', '.join(FX_KEYS)})"); continue
        if k in ("frame_w", "frame_h", "frames", "count") and not (isinstance(v, int) and not isinstance(v, bool) and v >= 1): err(f"{w1}.{k} phải là số nguyên từ 1 trở lên")
        if k in ("fps", "scale") and not (is_num(v) and v > 0): err(f"{w1}.{k} phải là số dương")
        if k == "duration" and not (is_num(v) and v >= 0): err(f"{w1}.duration phải là số giây không âm")
        if k in ("loop", "rotate", "mirror", "tint", "fit", "follow", "stretch") and not isinstance(v, bool): err(f"{w1}.{k} phải là true hoặc false")
        if k == "offset" and not (isinstance(v, list) and len(v) == 2 and all(is_num(x) for x in v)): err(f"{w1}.offset phải là [x, y] (px)")
        if k == "blend" and v not in ("mix", "add"): err(f"{w1}.blend phải là \"mix\" hoặc \"add\"")
        if k == "layer" and v not in ("above", "floor"): err(f"{w1}.layer phải là \"above\" hoặc \"floor\"")
        if k == "anchor" and v not in ("center", "left", "bottom"): err(f"{w1}.anchor phải là \"center\", \"left\" hoặc \"bottom\"")
        if k == "zone" and v not in ("edge", "full", "hide"): err(f"{w1}.zone phải là \"edge\" (chỉ viền), \"full\" (vùng đỏ đầy đủ) hoặc \"hide\" (ẩn)")
        if k == "sheet" and not isinstance(v, str): err(f"{w1}.sheet phải là đường dẫn chữ (tính từ assets/, không có đuôi)")
for ns, (ns_dir, kmap) in NS_FX.items():
    defs = fx_defs[ns]
    for sid, d in defs.items():
        anim = d.get("anim")
        if anim is None: continue
        w0 = f"{ns} {sid}.anim"
        if not isinstance(anim, dict): err(f"{w0} phải là object {{giai đoạn: cấu hình}}"); continue
        for stg, c in anim.items():
            w1 = f"{w0}.{stg}"
            if stg not in FX_ALL: err(f"{w1}: giai đoạn không có (dùng {', '.join(kmap)})"); continue
            if stg not in kmap: warns.append(f"{w1}: giai đoạn này không dùng cho {ns} (có: {', '.join(kmap)})"); continue
            if fx_kind(ns, d) not in kmap[stg]: warns.append(f"{w1}: không dùng cho loại '{fx_kind(ns, d)}' (chỉ dùng cho {', '.join(kmap[stg])})")
            fx_cfg_check(w1, c)
            rel = c.get("sheet") if isinstance(c, dict) and isinstance(c.get("sheet"), str) else f"{ns_dir}/{sid}/{stg}"
            pth = asset_png(rel)
            if pth and isinstance(c, dict): fx_sheets.add(pth); check_sheet(w1, pth, c)
            elif isinstance(c, dict) and isinstance(c.get("sheet"), str): warns.append(f"{w1}.sheet: không tìm thấy assets/{rel}.png")
    ns_root = os.path.join(root, "assets", ns_dir)
    if not os.path.isdir(ns_root): continue
    for sid in sorted(os.listdir(ns_root)):
        dd = os.path.join(ns_root, sid)
        if not os.path.isdir(dd) or sid.startswith("."): continue
        if sid not in defs: warns.append(f"assets/{ns_dir}/{sid}/: không có '{sid}' trong dữ liệu {ns} nên game bỏ qua thư mục này"); continue
        k = fx_kind(ns, defs[sid])
        for fn in sorted(os.listdir(dd)):
            base, ext = os.path.splitext(fn)
            if ext.lower() not in (".png", ".webp", ".jpg"): continue
            where = f"assets/{ns_dir}/{sid}/{fn}"
            if base not in kmap: warns.append(f"{where}: giai đoạn '{base}' không dùng cho {ns} nên game bỏ qua (hợp lệ: {', '.join(kmap)})"); continue
            if k not in kmap[base]: warns.append(f"{where}: giai đoạn '{base}' không dùng cho loại '{k}' (chỉ dùng cho {', '.join(kmap[base])}), ảnh sẽ không được phát")
            full = os.path.join(dd, fn)
            cfgd = (defs[sid].get("anim") or {}).get(base, {}) if isinstance(defs[sid].get("anim"), dict) else {}
            if full not in fx_sheets and not (isinstance(cfgd, dict) and isinstance(cfgd.get("sheet"), str)): check_sheet(where, full, cfgd if isinstance(cfgd, dict) else {})

# Avatar hội thoại: trường "avatar" của NPC / quái (đường dẫn trong assets/, không đuôi file) và "face" của câu thoại
if "dialogue_avatar" in cfg and not isinstance(cfg["dialogue_avatar"], bool): err("config.dialogue_avatar phải là true / false")
def _check_avatar(where, d):
    if "avatar" in d and not (isinstance(d["avatar"], str) and d["avatar"].strip()): err(f"{where}.avatar phải là chuỗi đường dẫn không rỗng (ví dụ \"portraits/captain\")")
    elif isinstance(d.get("avatar"), str) and (d["avatar"].startswith("/") or d["avatar"].startswith("res:") or ".." in d["avatar"]): err(f"{where}.avatar: ghi đường dẫn tương đối trong assets/ (ví dụ \"portraits/captain\"), không ghi res:// hay ..")
def _check_lines(where, lines):
    for li, ln in enumerate(lines if isinstance(lines, list) else []):
        if isinstance(ln, dict) and "face" in ln and not (isinstance(ln["face"], str) and ln["face"].strip() and all(c.isalnum() or c in "_-" for c in ln["face"])): err(f"{where}[{li}].face phải là một từ (chữ, số, _ hoặc -), ví dụ \"angry\"")
for nid, n in npcs.items():
    _check_avatar(f"npc {nid}", n)
    for sc in (n.get("bond", {}) or {}).get("scenes", []) if isinstance(n.get("bond", {}), dict) else []:
        if isinstance(sc, dict): _check_lines(f"npc {nid} cảnh {sc.get('id', '?')}.lines", sc.get("lines", []))
for mid, m in mons.items():
    _check_avatar(f"monster {mid}", m)

# Boss ngẫu nhiên (khối "roaming" trong monsters.json) và config.roaming_boss
import re as _re
_hex = lambda v: isinstance(v, str) and _re.fullmatch(r"#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?", v) is not None
_isnum = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)
def check_scene(where, sc):
    """Cảnh BossScene: title, subtitle, color, title_seconds, flash, shake, bars, skippable, first_only, lines [{who, text, face}]."""
    if not isinstance(sc, dict): err(f"{where}: cảnh phải là object"); return
    for k in ("title", "subtitle"):
        if k in sc and not isinstance(sc[k], str): err(f"{where}.{k} phải là chuỗi")
    for k in ("color", "flash"):
        if k in sc and sc[k] != "" and not _hex(sc[k]): err(f"{where}.{k} '{sc[k]}' phải là màu dạng #rrggbb")
    if "title_seconds" in sc and not (_isnum(sc["title_seconds"]) and 0.5 <= sc["title_seconds"] <= 10): err(f"{where}.title_seconds phải trong khoảng 0.5 - 10")
    if "shake" in sc and not (_isnum(sc["shake"]) and 0 <= sc["shake"] <= 30): err(f"{where}.shake phải trong khoảng 0 - 30")
    for k in ("bars", "skippable", "first_only"):
        if k in sc and not isinstance(sc[k], bool): err(f"{where}.{k} phải là true / false")
    lines = sc.get("lines", [])
    if not isinstance(lines, list): err(f"{where}.lines phải là danh sách"); return
    if not lines and not str(sc.get("title", "")).strip(): warns.append(f"{where}: cảnh không có tiêu đề lẫn câu thoại nên sẽ không hiện gì")
    for li, ln in enumerate(lines):
        if not isinstance(ln, dict): err(f"{where}.lines[{li}] phải là object {{who, text}}"); continue
        if not (isinstance(ln.get("who", "npc"), str) and ln.get("who", "npc").strip()): err(f"{where}.lines[{li}].who phải là npc / player / narrator hoặc một tên riêng")
        if not (isinstance(ln.get("text"), str) and ln["text"].strip()): err(f"{where}.lines[{li}].text không được trống")
    _check_lines(f"{where}.lines", lines)
_rb = cfg.get("roaming_boss", {})
if not isinstance(_rb, dict): err("config.roaming_boss phải là một khối {...}")
else:
    for _k in _rb:
        if _k not in ("enabled", "first_roll_seconds", "roll_seconds", "max_active"): warns.append(f"config.roaming_boss.{_k}: khoá không dùng")
    if "enabled" in _rb and not isinstance(_rb["enabled"], bool): err("config.roaming_boss.enabled phải là true / false")
    if "first_roll_seconds" in _rb and not (_isnum(_rb["first_roll_seconds"]) and _rb["first_roll_seconds"] >= 0): err("config.roaming_boss.first_roll_seconds phải là số >= 0")
    if "roll_seconds" in _rb:
        _rs = _rb["roll_seconds"]
        if not (isinstance(_rs, list) and len(_rs) == 2 and all(_isnum(x) for x in _rs) and 0 < _rs[0] <= _rs[1]): err("config.roaming_boss.roll_seconds phải là [nhỏ, lớn] với 0 < nhỏ <= lớn (giây)")
    if "max_active" in _rb and not (isinstance(_rb["max_active"], int) and not isinstance(_rb["max_active"], bool) and _rb["max_active"] >= 1): err("config.roaming_boss.max_active phải là số nguyên >= 1")
for mid, m in mons.items():
    w = f"monster {mid}"
    if "humanoid" in m and not isinstance(m["humanoid"], bool): err(f"{w}.humanoid phải là true / false")
    for k, lo, hi in (("patrol_speed", 0.05, 5.0), ("hunt_bias", 0.0, 1.0)):
        if k in m and not (_isnum(m[k]) and lo <= m[k] <= hi): err(f"{w}.{k} phải là số trong khoảng {lo} - {hi}")
    if "roaming" not in m: continue
    r = m["roaming"]
    if not isinstance(r, dict): err(f"{w}.roaming phải là một khối {{...}}"); continue
    if m.get("rank") != "boss": err(f"{w}.roaming: chỉ Boss (rank = boss) mới xuất hiện ngẫu nhiên"); continue
    for k in r:
        if k not in ("enabled", "maps", "weight", "chance", "min_level", "lifetime", "cooldown", "announce", "announce_color", "intro", "outro"): warns.append(f"{w}.roaming.{k}: khoá không dùng")
    if "enabled" in r and not isinstance(r["enabled"], bool): err(f"{w}.roaming.enabled phải là true / false")
    ml = r.get("maps", [])
    if not (isinstance(ml, list) and all(isinstance(x, str) for x in ml)): err(f"{w}.roaming.maps phải là danh sách id map"); ml = []
    good = 0
    for mp in ml:
        if mp not in maps: err(f"{w}.roaming.maps: map '{mp}' không có file trong data/maps/")
        elif maps[mp].get("safe"): warns.append(f"{w}.roaming.maps: map '{mp}' là khu an toàn nên game bỏ qua")
        elif "defense" in maps[mp]: warns.append(f"{w}.roaming.maps: map '{mp}' là map phó bản nên game bỏ qua")
        else: good += 1
    if r.get("enabled", True) and not good: err(f"{w}.roaming: không có map hợp lệ nào trong 'maps' nên Boss sẽ không bao giờ xuất hiện")
    if "weight" in r and not (_isnum(r["weight"]) and r["weight"] >= 0): err(f"{w}.roaming.weight phải là số >= 0")
    if "chance" in r and not (_isnum(r["chance"]) and 0 < r["chance"] <= 1): err(f"{w}.roaming.chance phải trong khoảng (0, 1]")
    if "min_level" in r and not (isinstance(r["min_level"], int) and not isinstance(r["min_level"], bool) and r["min_level"] >= 0): err(f"{w}.roaming.min_level phải là số nguyên >= 0")
    if "lifetime" in r and not (_isnum(r["lifetime"]) and r["lifetime"] >= 30): err(f"{w}.roaming.lifetime phải là số >= 30 (giây)")
    if "cooldown" in r and not (_isnum(r["cooldown"]) and r["cooldown"] >= 0): err(f"{w}.roaming.cooldown phải là số >= 0 (giây)")
    if "announce" in r and not isinstance(r["announce"], str): err(f"{w}.roaming.announce phải là chuỗi")
    if "announce_color" in r and not _hex(r["announce_color"]): err(f"{w}.roaming.announce_color phải là màu dạng #rrggbb")
    for k in ("intro", "outro"):
        if k in r: check_scene(f"{w}.roaming.{k}", r[k])
    if not (m.get("skills") or []): warns.append(f"{w}: Boss ngẫu nhiên chưa có kỹ năng (khoá skills) nên chỉ đánh thường")
    for mp, md in maps.items():
        for sp in md.get("spawners", []):
            if sp.get("monster") == mid: warns.append(f"map {mp}: Boss '{mid}' vừa có bãi quái cố định vừa xuất hiện ngẫu nhiên (khối roaming)")

# NPC hóa Boss (khối "boss_form" trong npcs.json)
Teleports_is_stone = lambda n: isinstance(n.get("teleport"), dict)
for nid, n in npcs.items():
    if "boss_form" not in n: continue
    w = f"npc {nid}.boss_form"; bf = n["boss_form"]
    if not isinstance(bf, dict): err(f"{w} phải là một khối {{...}}"); continue
    for k in bf:
        if k not in ("monster", "prompt", "ask", "confirm", "cancel", "min_level", "scene", "outro", "after", "return_delay", "return_text", "vanish_text"): warns.append(f"{w}.{k}: khoá không dùng")
    if bf.get("monster") not in mons: err(f"{w}.monster '{bf.get('monster')}' không có trong monsters.json")
    elif not mons[bf["monster"]].get("skills"): warns.append(f"{w}: quái '{bf['monster']}' chưa có kỹ năng nên Boss chỉ đánh thường")
    for k in ("prompt", "ask", "confirm", "cancel", "return_text", "vanish_text"):
        if k in bf and not isinstance(bf[k], str): err(f"{w}.{k} phải là chuỗi")
    if "min_level" in bf and not (isinstance(bf["min_level"], int) and not isinstance(bf["min_level"], bool) and bf["min_level"] >= 0): err(f"{w}.min_level phải là số nguyên >= 0")
    if bf.get("after", "return") not in ("return", "vanish"): err(f"{w}.after phải là \"return\" (quay lại làm NPC) hoặc \"vanish\" (biến mất hẳn)")
    if "return_delay" in bf and not (_isnum(bf["return_delay"]) and bf["return_delay"] >= 0): err(f"{w}.return_delay phải là số >= 0 (giây)")
    for k in ("scene", "outro"):
        if k in bf: check_scene(f"{w}.{k}", bf[k])
    if Teleports_is_stone(n) or "storage" in n: warns.append(f"{w}: NPC là đá dịch chuyển / rương đồ, hóa Boss sẽ làm mất chức năng đó trong lúc đánh")
    if bf.get("after") == "vanish" and (n.get("quests") or n.get("shop") is not None or n.get("services")): warns.append(f"{w}: after = vanish nên NPC (kèm nhiệm vụ / cửa hàng / dịch vụ) sẽ mất vĩnh viễn ở map đó sau khi hạ")
    if not any(nid == x.get("id") for mp in maps.values() for x in mp.get("npcs", [])): warns.append(f"{w}: NPC chưa được đặt ở map nào")

# Hiệu ứng vật phẩm tiêu thụ (buff theo thời gian, hồi sinh, điểm đói): scripts/systems/item_effects.gd
_isnum = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)
_hg = cfg.get("hunger", {})
if not isinstance(_hg, dict): err("config.hunger phải là một khối {...}")
else:
    if "enabled" in _hg and not isinstance(_hg["enabled"], bool): err("config.hunger.enabled phải là true hoặc false")
    if "max" in _hg and not (_isnum(_hg["max"]) and _hg["max"] > 0): err("config.hunger.max phải là số lớn hơn 0")
    for _k in ("per_attack", "per_skill", "rest_regen", "rest_delay", "warn_below"):
        if _k in _hg and not (_isnum(_hg[_k]) and _hg[_k] >= 0): err(f"config.hunger.{_k} phải là số không âm")
    for _k in _hg:
        if _k not in ("enabled", "max", "per_attack", "per_skill", "rest_regen", "rest_delay", "warn_below"): warns.append(f"config.hunger.{_k}: khoá không dùng")
    if _hg.get("enabled", True) and _hg.get("rest_regen", 0.5) == 0: warns.append("config.hunger.rest_regen = 0: không có cách nghỉ ngơi để hồi điểm đói, người chơi chỉ còn cách ăn")
_ie = cfg.get("item_effects", {})
if not isinstance(_ie, dict): err("config.item_effects phải là một khối {...}")
else:
    if "luck_min_rank" in _ie and not (isinstance(_ie["luck_min_rank"], int) and not isinstance(_ie["luck_min_rank"], bool) and 0 <= _ie["luck_min_rank"] < len(qualities)): err(f"config.item_effects.luck_min_rank phải là số nguyên từ 0 đến {len(qualities) - 1} (rank phẩm chất)")
    for _k in ("revive_hp", "revive_mp"):
        if _k in _ie and not (_isnum(_ie[_k]) and 0 <= _ie[_k] <= 1): err(f"config.item_effects.{_k} phải là số trong [0, 1] (phần trăm tối đa)")
    for _k in ("revive_invincible", "revive_prompt_seconds"):
        if _k in _ie and not (_isnum(_ie[_k]) and _ie[_k] >= 0): err(f"config.item_effects.{_k} phải là số giây không âm")
    for _k in _ie:
        if _k not in ("luck_min_rank", "revive_hp", "revive_mp", "revive_invincible", "revive_prompt_seconds"): warns.append(f"config.item_effects.{_k}: khoá không dùng")
BUFF_KINDS = ("exp", "damage", "guard", "luck")
# Thời gian hồi của bình HP / MP (config.potion_cooldown, hoặc effect.cooldown của từng vật phẩm) và hoạt ảnh hồi phục / hồi sinh (config.status_fx,
# scripts/entities/heal_fx.gd, sprite sheet assets/effects/status/<id>/cast.png)
_pc = cfg.get("potion_cooldown", {})
if not isinstance(_pc, dict): err("config.potion_cooldown phải là một khối {hp, mp} (giây)")
else:
    for _k, _v in _pc.items():
        if _k not in ("hp", "mp"): warns.append(f"config.potion_cooldown.{_k}: khoá không dùng (chỉ hp, mp)"); continue
        if not (_isnum(_v) and _v >= 0): err(f"config.potion_cooldown.{_k} phải là số giây không âm (0 = không hồi chiêu)")
STATUS_FX_IDS = ["potion_hp", "potion_mp", "heal", "mana", "revive"]
_sfx = cfg.get("status_fx", {})
if not isinstance(_sfx, dict): err("config.status_fx phải là một khối {...}")
else:
    for _k, _v in _sfx.items():
        if _k == "_doc": continue
        if _k == "enabled":
            if not isinstance(_v, bool): err("config.status_fx.enabled phải là true hoặc false")
            continue
        w1 = f"config.status_fx.{_k}"
        if _k not in STATUS_FX_IDS: warns.append(f"{w1}: loại không có (dùng {', '.join(STATUS_FX_IDS)})"); continue
        if not isinstance(_v, dict): err(f"{w1} phải là một khối {{color, anim}}"); continue
        for _kk, _vv in _v.items():
            if _kk == "color":
                if not (isinstance(_vv, str) and re.fullmatch(r"#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?", _vv)): err(f"{w1}.color phải là mã màu dạng #rrggbb")
            elif _kk == "anim":
                if not isinstance(_vv, dict): err(f"{w1}.anim phải là object {{cast: cấu hình}}"); continue
                for _st, _c in _vv.items():
                    if _st != "cast": warns.append(f"{w1}.anim.{_st}: hiệu ứng hồi phục chỉ có giai đoạn cast, bỏ qua"); continue
                    if not isinstance(_c, dict): err(f"{w1}.anim.cast phải là object"); continue
                    for _fk, _fv in _c.items():
                        if _fk not in FX_KEYS: warns.append(f"{w1}.anim.cast.{_fk}: khoá không dùng (có: {', '.join(FX_KEYS)})"); continue
                        if _fk in ("frame_w", "frame_h", "frames") and not (isinstance(_fv, int) and not isinstance(_fv, bool) and _fv >= 1): err(f"{w1}.anim.cast.{_fk} phải là số nguyên từ 1 trở lên")
                        if _fk in ("fps", "scale") and not (_isnum(_fv) and _fv > 0): err(f"{w1}.anim.cast.{_fk} phải là số dương")
                        if _fk == "offset" and not (isinstance(_fv, list) and len(_fv) == 2 and all(_isnum(x) for x in _fv)): err(f"{w1}.anim.cast.offset phải là [x, y] (px)")
                        if _fk == "blend" and _fv not in ("mix", "add"): err(f"{w1}.anim.cast.blend phải là \"mix\" hoặc \"add\"")
                    _pth = asset_png(_c.get("sheet") if isinstance(_c.get("sheet"), str) else f"effects/status/{_k}/cast")
                    if _pth: check_sheet(f"{w1}.anim.cast", _pth, _c)
            else: warns.append(f"{w1}.{_kk}: khoá không dùng (chỉ color, anim)")
_fxs = os.path.join(root, "assets/effects/status")
if os.path.isdir(_fxs):
    for _sid in sorted(os.listdir(_fxs)):
        _d = os.path.join(_fxs, _sid)
        if not os.path.isdir(_d) or _sid.startswith("."): continue
        if _sid not in STATUS_FX_IDS: warns.append(f"assets/effects/status/{_sid}/: không có loại hiệu ứng '{_sid}' (dùng {', '.join(STATUS_FX_IDS)}) nên game bỏ qua thư mục này"); continue
        for _fn in sorted(os.listdir(_d)):
            _base, _ext = os.path.splitext(_fn)
            if _ext.lower() not in (".png", ".webp", ".jpg"): continue
            _where = f"assets/effects/status/{_sid}/{_fn}"
            if _base != "cast": warns.append(f"{_where}: tên giai đoạn lạ nên game bỏ qua (chỉ có cast)"); continue
            _cfgd = ((_sfx.get(_sid) or {}).get("anim") or {}).get("cast", {}) if isinstance(_sfx, dict) and isinstance(_sfx.get(_sid), dict) and isinstance((_sfx.get(_sid) or {}).get("anim"), dict) else {}
            check_sheet(_where, os.path.join(_d, _fn), _cfgd if isinstance(_cfgd, dict) else {})
# Hiệu ứng hoạt ảnh cho TRẠNG THÁI trên quái (StatusFx, scripts/entities/status_fx.gd):
# config.status_anim + assets/effects/status_fx/<id>/body.png (riêng burst: burst/burst.png)
STATUS_ANIM_IDS = ["burn", "poison", "chill", "freeze", "stun", "root", "weaken", "slow", "dot", "mark", "paralyze", "burst"]
_san = cfg.get("status_anim", {})
if not isinstance(_san, dict): err("config.status_anim phải là một khối {...}")
else:
    for _k, _v in _san.items():
        if _k == "_doc": continue
        w1 = f"config.status_anim.{_k}"
        if _k not in STATUS_ANIM_IDS: warns.append(f"{w1}: id không có (dùng {', '.join(STATUS_ANIM_IDS)})"); continue
        if not isinstance(_v, dict): err(f"{w1} phải là một khối {{fps, scale, offset, ...}}"); continue
        for _fk, _fv in _v.items():
            if _fk not in FX_KEYS: warns.append(f"{w1}.{_fk}: khoá không dùng (có: {', '.join(FX_KEYS)})"); continue
            if _fk in ("frame_w", "frame_h", "frames") and not (isinstance(_fv, int) and not isinstance(_fv, bool) and _fv >= 1): err(f"{w1}.{_fk} phải là số nguyên từ 1 trở lên")
            if _fk in ("fps", "scale") and not (_isnum(_fv) and _fv > 0): err(f"{w1}.{_fk} phải là số dương")
            if _fk == "duration" and not (_isnum(_fv) and _fv >= 0): err(f"{w1}.duration phải là số giây không âm")
            if _fk == "offset" and not (isinstance(_fv, list) and len(_fv) == 2 and all(_isnum(x) for x in _fv)): err(f"{w1}.offset phải là [x, y] (px)")
            if _fk == "blend" and _fv not in ("mix", "add"): err(f"{w1}.blend phải là \"mix\" hoặc \"add\"")
            if _fk == "tint" and not isinstance(_fv, bool): err(f"{w1}.tint phải là true hoặc false")
            if _fk == "color" and not (isinstance(_fv, str) and re.fullmatch(r"#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?", _fv)): err(f"{w1}.color phải là mã màu dạng #rrggbb")
            if _fk == "sheet" and not isinstance(_fv, str): err(f"{w1}.sheet phải là đường dẫn chữ (tính từ assets/, không có đuôi)")
        _rel = _v.get("sheet") if isinstance(_v.get("sheet"), str) else f"effects/status_fx/{_k}/{'burst' if _k == 'burst' else 'body'}"
        _pth = asset_png(_rel)
        if _pth: check_sheet(w1, _pth, _v)
        elif isinstance(_v.get("sheet"), str): warns.append(f"{w1}.sheet: không tìm thấy assets/{_rel}.png")
_sfx_root = os.path.join(root, "assets/effects/status_fx")
if os.path.isdir(_sfx_root):
    for _sid in sorted(os.listdir(_sfx_root)):
        _d = os.path.join(_sfx_root, _sid)
        if not os.path.isdir(_d) or _sid.startswith("."): continue
        if _sid not in STATUS_ANIM_IDS: warns.append(f"assets/effects/status_fx/{_sid}/: id không có (dùng {', '.join(STATUS_ANIM_IDS)}) nên game bỏ qua thư mục này"); continue
        _want = "burst" if _sid == "burst" else "body"
        for _fn in sorted(os.listdir(_d)):
            _base, _ext = os.path.splitext(_fn)
            if _ext.lower() not in (".png", ".webp", ".jpg"): continue
            _where = f"assets/effects/status_fx/{_sid}/{_fn}"
            if _base != _want: warns.append(f"{_where}: tên file lạ nên game bỏ qua (chỉ dùng {_want}.png)"); continue
            _cfgd = (_san.get(_sid) or {}) if isinstance(_san, dict) and isinstance(_san.get(_sid), dict) else {}
            if not (isinstance(_cfgd.get("sheet"), str)):
                check_sheet(_where, os.path.join(_d, _fn), _cfgd)
revive_items = []
for iid, it in items.items():
    if it.get("type") != "consumable": continue
    w = f"item {iid} (tiêu thụ)"
    eff = it.get("effect")
    if not isinstance(eff, dict) or not eff: err(f"{w}: thiếu khối effect (hp / mp / hunger / buff / revive)"); continue
    for _k in eff:
        if _k not in ("hp", "mp", "hunger", "buff", "revive", "cooldown"): warns.append(f"{w}: effect.{_k} không được game dùng (chỉ hp, mp, hunger, buff, revive, cooldown)")
    for _k in ("hp", "mp", "hunger"):
        if _k in eff and not (_isnum(eff[_k]) and eff[_k] > 0): err(f"{w}: effect.{_k} phải là số lớn hơn 0")
    if "cooldown" in eff:
        if not (_isnum(eff["cooldown"]) and eff["cooldown"] >= 0): err(f"{w}: effect.cooldown phải là số giây không âm (0 = không hồi chiêu)")
        elif not ("hp" in eff or "mp" in eff): warns.append(f"{w}: effect.cooldown chỉ có tác dụng với vật phẩm hồi HP / MP (nhóm hồi chiêu tính theo hp / mp)")
    if "hunger" in eff and not (_hg.get("enabled", True) if isinstance(_hg, dict) else True): warns.append(f"{w}: effect.hunger nhưng config.hunger.enabled = false nên không có tác dụng")
    if "buff" in eff:
        _bl = eff["buff"] if isinstance(eff["buff"], list) else [eff["buff"]]
        _seen = set()
        for _i, _b in enumerate(_bl):
            if not isinstance(_b, dict): err(f"{w}: effect.buff[{_i}] phải là một khối {{kind, amount, duration}}"); continue
            _kd = _b.get("kind")
            if _kd not in BUFF_KINDS: err(f"{w}: effect.buff.kind '{_kd}' không có (chỉ {', '.join(BUFF_KINDS)})"); continue
            if _kd in _seen: warns.append(f"{w}: có hai buff cùng loại '{_kd}', chỉ buff mạnh hơn có tác dụng")
            _seen.add(_kd)
            if not (_isnum(_b.get("amount")) and _b["amount"] > 0): err(f"{w}: effect.buff.amount phải là số lớn hơn 0 (1.0 = +100%)")
            elif _kd == "guard" and _b["amount"] >= 1: err(f"{w}: buff guard (giảm sát thương nhận) phải nhỏ hơn 1 (0.3 = giảm 30%, game giới hạn tối đa 90%)")
            if not (_isnum(_b.get("duration")) and _b["duration"] > 0): err(f"{w}: effect.buff.duration phải là số giây lớn hơn 0")
            elif _b["duration"] > 86400: warns.append(f"{w}: buff kéo dài hơn 24 giờ")
    if "revive" in eff:
        _rv = eff["revive"]
        if _rv is True: pass
        elif isinstance(_rv, dict):
            for _k, _lo in (("hp", 0.01), ("mp", 0.0)):
                if _k in _rv and not (_isnum(_rv[_k]) and _lo <= _rv[_k] <= 1): err(f"{w}: effect.revive.{_k} phải là số trong [{_lo}, 1] (phần trăm tối đa)")
            if "invincible" in _rv and not (_isnum(_rv["invincible"]) and _rv["invincible"] >= 0): err(f"{w}: effect.revive.invincible phải là số giây không âm")
        else: err(f"{w}: effect.revive phải là true hoặc một khối {{hp, mp, invincible}}")
        revive_items.append(iid)
        if len(eff) > 1: warns.append(f"{w}: vật phẩm hồi sinh có thêm hiệu ứng khác, nhưng game chỉ dùng phần hồi sinh khi gục (không dùng bình thường được)")
    elif not any(k in eff for k in ("hp", "mp", "hunger", "buff")): err(f"{w}: effect không có hiệu ứng nào dùng được")
if not revive_items: warns.append("không có vật phẩm hồi sinh nào (effect.revive) trong items.json")

bosses = [i for i, m in mons.items() if m.get("rank") == "boss"]
chiefs = [i for i, m in mons.items() if m.get("rank", "normal") == "normal" and m.get("chieftain") is not False]
print(f"{len(maps)} map, {len(items)} vật phẩm, {len(mons)} quái ({len(bosses)} boss, {len(chiefs)} loài có Thủ lĩnh), {len(mskills)} kỹ năng quái, {len(npcs)} NPC, {len(quests)} quest, {len(skills)} skill")
if warns: print("Cảnh báo (không chặn):\n  " + "\n  ".join(warns))
print("\n".join(errs) if errs else "OK: không có lỗi tham chiếu")
sys.exit(1 if errs else 0)
