# -*- coding: utf-8 -*-
"""Sinh dữ liệu cho cảnh cốt truyện: 2 map mới (story_arena, forest_edge), NPC, Boss, nhiệm vụ.
Chạy: python tools/_make_story_data.py  (chỉ dùng một lần khi dựng; sửa tay JSON sau đó được)."""
import json, os

root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def load(p):
    return json.load(open(os.path.join(root, p), encoding="utf-8"))


def save(p, d):
    open(os.path.join(root, p), "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")


# ---------------- map: story_arena (đấu trường tối nơi gặp Boss)
W, H = 24, 16
grid = []
for y in range(H):
    if y == 0 or y == H - 1:
        grid.append("T" * W)
    else:
        grid.append("T" + "." * (W - 2) + "T")
for (x, y) in [(2, 2), (21, 2), (2, 13), (21, 13), (11, 1), (12, 14)]:
    r = list(grid[y]); r[x] = "x"; grid[y] = "".join(r)
arena = {
    "name": "Đấu Trường Hắc Ảnh",
    "tile_size": 32,
    "safe": False,
    "recommended_level": 50,
    "bgm": "audio/bgm_graveyard.ogg",
    "tiles": {
        ".": {"name": "grave_ground", "color": "#3a3a44", "solid": False},
        ",": {"name": "grave_path", "color": "#5a5a66", "solid": False},
        "T": {"name": "dead_tree", "color": "#2a2a32", "solid": True},
        "x": {"name": "tombstone", "color": "#8a8a92", "solid": True},
    },
    "grid": grid,
    "spawns": {"default": [4, 8]},
    "portals": [],
    "npcs": [{"id": "story_mentor", "pos": [7, 8]}],
    "spawners": [],
    "env": {"preset": "night", "tint": "#b9a8ff"},
}
save("data/maps/story_arena.json", arena)

# ---------------- map: forest_edge (bìa rừng, nơi hồi sinh)
W2, H2 = 30, 18
g2 = []
for y in range(H2):
    if y == 0 or y == H2 - 1:
        g2.append("T" * W2)
    else:
        g2.append("T" + "." * (W2 - 2) + "T")
for y in (8, 9):
    r = list(g2[y])
    for x in range(1, W2 - 1):
        r[x] = ","
    g2[y] = "".join(r)
for y in (8, 9):
    r = list(g2[y]); r[0] = ","; r[W2 - 1] = ","; g2[y] = "".join(r)
for (x, y, ch) in [(4, 4, "T"), (9, 3, "T"), (14, 4, "T"), (20, 3, "T"), (25, 5, "T"), (5, 13, "T"), (12, 14, "T"), (19, 13, "T"), (24, 14, "T"), (7, 6, "f"), (16, 12, "f"), (22, 11, "f")]:
    r = list(g2[y]); r[x] = ch; g2[y] = "".join(r)
edge = {
    "name": "Bìa Rừng Sương Mờ",
    "tile_size": 32,
    "safe": False,
    "recommended_level": 1,
    "bgm": "audio/bgm_forest.ogg",
    "tiles": {
        ".": {"name": "forest_grass", "color": "#2f5a2c", "solid": False},
        ",": {"name": "forest_path", "color": "#6a5a3a", "solid": False},
        "T": {"name": "forest_tree", "color": "#1f4a20", "solid": True},
        "f": {"name": "mushroom", "color": "#7a5a8a", "solid": False},
    },
    "grid": g2,
    "spawns": {"default": [5, 9]},
    "portals": [{"rect": [28, 8, 2, 2], "to": "village", "spawn": "default", "label": "Làng Khởi Đầu", "need_quest": "q_story_slime"}],
    "npcs": [{"id": "story_guide", "pos": [8, 9]}],
    "spawners": [
        {"monster": "slime", "pos": [18, 9], "radius": 4, "max": 4},
        {"monster": "slime", "pos": [23, 5], "radius": 3, "max": 3},
    ],
    "env": {"preset": "day_night"},
}
save("data/maps/forest_edge.json", edge)

# ---------------- NPC mới
npcs = load("data/npcs.json")
npcs["story_mentor"] = {
    "name": "Kiếm sư Varen",
    "color": "#c9a86a",
    "sprite": {"path": "npcs/story_mentor"},
    "greeting": ["Ta là Varen, người canh giữ nơi này.", "Ngươi còn quá yếu để đối đầu với hắn."],
}
npcs["story_guide"] = {
    "name": "Cô gái bìa rừng",
    "color": "#8fd0a8",
    "sprite": {"path": "npcs/story_guide"},
    "greeting": ["Cậu tỉnh rồi à? May quá!", "Slime đang phá ruộng ở phía đông, cậu giúp tớ với!"],
    "quests": ["q_story_slime"],
}
save("data/npcs.json", npcs)

# ---------------- Boss mới: Hắc Ảnh Vương
mons = load("data/monsters.json")
mons["shadow_king"] = {
    "name": "Hắc Ảnh Vương",
    "color": "#7a4fd0",
    "size": 28,
    "rank": "boss",
    "sprite": {"path": "monsters/shadow_king"},
    "level": 50,
    "hp": 60000,
    "atk": 420,
    "def": 120,
    "speed": 96,
    "aggro_range": 400,
    "leash_range": 900,
    "attack_range": 46,
    "attack_cooldown": 0.9,
    "exp": 0,
    "gold": [0, 0],
    "respawn": 3600,
    "skills": ["sk_shadow_cleave", "sk_shadow_rain", "sk_shadow_nova"],
    "skill_gap": [2.0, 3.0],
    "enrage_hp": 0.0,
    "slow_resist": 0.6,
    "drops": [],
    "pools": [],
}
save("data/monsters.json", mons)

# ---------------- kỹ năng Boss mới
ms = load("data/monster_skills.json")
ms["sk_shadow_cleave"] = {"name": "Ảnh Trảm", "kind": "aoe_self", "radius": 96, "windup": 0.8, "recover": 0.5, "damage_mult": 1.9, "cooldown": 6, "cast_range": 100, "color": "#a05cff"}
ms["sk_shadow_rain"] = {"name": "Mưa Bóng Tối", "kind": "aoe_target", "count": 4, "spread": 110, "radius": 48, "windup": 1.1, "recover": 0.6, "damage_mult": 1.4, "cooldown": 8, "cast_range": 320, "color": "#8a5cf0"}
ms["sk_shadow_nova"] = {"name": "Vòng Hắc Ảnh", "kind": "projectile", "pattern": "ring", "count": 12, "speed": 180, "range": 300, "radius": 6, "damage_mult": 0.9, "windup": 0.9, "recover": 0.5, "cooldown": 9, "cast_range": 300, "color": "#c08cff"}
save("data/monster_skills.json", ms)

# ---------------- nhiệm vụ đầu tiên
quests = load("data/quests.json")
quests["q_story_slime"] = {
    "name": "Giải cứu bìa rừng",
    "giver": "story_guide",
    "min_level": 1,
    "objectives": [{"type": "kill", "target": "slime", "count": 5}],
    "reward": {"exp": 60, "gold": 50, "items": [{"id": "potion_hp_small", "count": 3}], "gems": 1},
    "offer": "Slime đang tràn ra bìa rừng! Hạ 5 con giúp tớ, rồi mình sẽ chỉ đường vào làng.",
    "progress": "Cậu hạ chưa đủ 5 con slime đâu. Chúng ở phía đông con đường mòn.",
    "done": "Cậu giỏi thật! Đường vào làng ở phía đông, cậu đi thẳng theo lối mòn nhé.",
}
save("data/quests.json", quests)

# ---------------- config: thêm map mới vào danh sách? (DB tự nạp data/maps/*.json)
print("story data written")
