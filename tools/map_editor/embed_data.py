"""Nhúng dữ liệu mẫu (quái, kỹ năng quái, phó bản, cảnh gục, môi trường, NPC, nhiệm vụ, vật phẩm, map, config) vào map_editor.html để mở file là dùng được, không cần nối thư mục.
Chạy lại sau khi sửa data/ nếu muốn bản nhúng cập nhật:  python3 tools/map_editor/embed_data.py
(Khi nối thư mục dự án trong editor, nó đọc thẳng data/ nên không cần bước này.)"""
import json, glob, os, re, sys

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(os.path.join(here, "..", ".."))
L = lambda p: json.load(open(os.path.join(root, p), encoding="utf-8"))

monsters = L("data/monsters.json")  # nguyên khối: trình sửa Quái / Boss cần đủ chỉ số, đồ rơi, khối elite / chieftain...
mskills = L("data/monster_skills.json")
dungeons = L("data/dungeons.json") if os.path.exists(os.path.join(root, "data/dungeons.json")) else {}
death_scenes = L("data/death_scenes.json") if os.path.exists(os.path.join(root, "data/death_scenes.json")) else {}
environment = L("data/environment.json") if os.path.exists(os.path.join(root, "data/environment.json")) else {}
npcs = L("data/npcs.json")  # nguyên khối: trình sửa NPC cần đủ thoại, cửa hàng, hảo hữu, cảnh riêng...
quests = L("data/quests.json")
skills = L("data/skills.json")  # nguyên khối: trình sửa Kỹ năng cần đủ thông số, hiệu ứng đặc biệt, hoạt ảnh, khối learn / classes...
classes_raw = L("data/classes.json")  # nguyên khối: trình sửa Kỹ năng ghi lại danh sách "skills" của từng lớp
items = L("data/items.json")  # nguyên khối: trình sửa Vật phẩm cần đủ mô tả, chỉ số chính, dòng phụ riêng, đá khảm, ngoại hình...
maps = {os.path.basename(f)[:-5]: json.load(open(f, encoding="utf-8")) for f in sorted(glob.glob(os.path.join(root, "data/maps/*.json")))}
cfg = L("data/config.json")
config = {k: cfg[k] for k in ("start_map", "respawn_map", "respawn_spawn", "bond", "elite", "chieftain", "max_level", "rank_drops", "dungeon_drops", "drop_quality", "teleport", "storage", "max_skill_level", "special_level", "points_per_level", "potion_cooldown", "item_effects") if k in cfg}

# Dữ liệu tham chiếu cho trình sửa Vật phẩm (phản chiếu REF_FILES trong map_editor.html)
def opt(p):
    return L(p) if os.path.exists(os.path.join(root, p)) else {}
names = lambda o: [k for k in o if not k.startswith("_")]
cls, app, frg, wg = opt("data/classes.json"), opt("data/appearance.json"), opt("data/forge.json"), opt("data/wings.json")
ref = {
    "statRules": opt("data/stat_rules.json"), "qualities": opt("data/qualities.json"),
    "classes": {k: {"name": v.get("name", k)} for k, v in cls.items() if not k.startswith("_") and isinstance(v, dict)},
    "genders": app.get("genders", {}), "stoneKinds": list((frg.get("socket", {}).get("stones", {})).keys()),
    "petIds": names(opt("data/pets.json")), "mountIds": names(opt("data/mounts.json")),
    "wingTypes": {k: v.get("name", k) for k, v in wg.get("types", {}).items()},
    "wingItems": [x for x in list(wg.get("feathers", {}).values()) + [wg.get("bone_item")] + [v.get("item") for v in wg.get("types", {}).values()] if x],
}

blob = json.dumps({"monsters": monsters, "mskills": mskills, "dungeons": dungeons, "deathScenes": death_scenes, "environment": environment, "npcs": npcs, "quests": quests, "items": items, "skills": skills, "classes": classes_raw, "ref": ref, "hudCat": opt("data/hud_elements.json"), "hudLayout": opt("data/hud_layout.json"), "uiCat": opt("data/ui_panels.json"), "uiLayout": opt("data/ui_layout.json"), "forgeUi": opt("data/forge_ui.json"), "maps": maps, "config": config}, ensure_ascii=False, separators=(",", ":"))
blob = blob.replace("</", "<\\/")  # không để </script> trong dữ liệu
path = os.path.join(here, "map_editor.html")
html = open(path, encoding="utf-8").read()
new, n = re.subn(r"/\*EMBED_START\*/.*?/\*EMBED_END\*/", lambda m: "/*EMBED_START*/const EMBED = " + blob + ";/*EMBED_END*/", html, flags=re.S)
if n != 1:
    sys.exit("Không thấy cặp /*EMBED_START*/ ... /*EMBED_END*/ trong map_editor.html")
open(path, "w", encoding="utf-8").write(new)
print(f"Đã nhúng {len(maps)} map, {len(monsters)} quái, {len(mskills)} kỹ năng quái, {len(dungeons)} phó bản, {len(death_scenes.get("scenes", {}))} cảnh gục, {len(environment.get("presets", {}))} preset môi trường, {len(npcs)} NPC, {len(quests)} nhiệm vụ, {len(items)} vật phẩm, {len(skills)} kỹ năng vào map_editor.html")
