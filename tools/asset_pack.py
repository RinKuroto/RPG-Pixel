#!/usr/bin/env python3
"""Kho asset: danh sách MỌI hình đang vẽ bằng code + file trống để bạn vẽ thay thế.

  python3 tools/asset_pack.py            dựng lại kho (đọc data/, tạo art_src/asset_pack/)
  python3 tools/asset_pack.py status     in tiến độ theo từng nhóm
  python3 tools/asset_pack.py install    chép các ảnh bạn đã vẽ trong art_src/asset_pack/draw_here/ vào assets/
                                         (--dry-run: chỉ xem; --force: cho ghi đè ảnh đã có trong assets/)

Kết quả trong art_src/asset_pack/:
  ASSET_BOARD.html     bảng việc: mở bằng trình duyệt (mở từ trong thư mục dự án để nó tự thấy ảnh nào đã có)
  asset_manifest.json  cùng danh sách ở dạng dữ liệu
  draw_here/           bản sao cây thư mục assets/, mỗi ô cần vẽ là một file PNG trong suốt đúng kích thước
                       (ô giao diện thì là ảnh mẫu giống hệt giao diện hiện tại)

Chỉ dùng thư viện chuẩn của Python. Chạy lại bao nhiêu lần cũng được: file bạn đã vẽ trong draw_here/ không bao giờ bị ghi đè.
"""
import ast
import hashlib
import json
import os
import re
import shutil
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PACK = os.path.join(ROOT, "art_src", "asset_pack")
DRAW = os.path.join(PACK, "draw_here")
ASSETS = os.path.join(ROOT, "assets")
IMG_EXTS = ("png", "webp", "jpg")
DIRS = ["Xuống", "Trái", "Phải", "Lên"]


# ------------------------------------------------------------------ đọc dữ liệu
def load(name, default=None):
    p = os.path.join(ROOT, "data", name)
    if not os.path.exists(p):
        return {} if default is None else default
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def png_size(path):
    try:
        with open(path, "rb") as f:
            head = f.read(24)
    except OSError:
        return None
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", head[16:24])


def blank_png(w, h):
    """PNG RGBA trong suốt, w x h (chỉ dùng thư viện chuẩn, kết quả luôn giống nhau từng byte)."""
    raw = (b"\x00" + b"\x00" * (w * 4)) * h

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def sha(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def asset_file(rel):
    for e in IMG_EXTS:
        p = os.path.join(ASSETS, rel + "." + e)
        if os.path.exists(p):
            return p
    return None


def kinds_from_validate():
    """Danh sách loại kỹ năng tấn công, đọc từ validate.py để luôn khớp với game."""
    base = ["target_hit", "aoe_self", "aoe_target", "projectile", "beam", "dash", "chain_dash", "area", "volley"]
    new = ["spike_line", "lightning_strike", "chain_lightning", "turret", "meteor", "shockwave", "cone", "orbit", "vortex", "boomerang", "leap"]
    try:
        t = open(os.path.join(HERE, "validate.py"), encoding="utf-8").read()
        m = re.search(r"^NEW_ATTACK_KINDS\s*=\s*(\[[^\]]*\])", t, re.M)
        if m:
            new = ast.literal_eval(m.group(1))
    except OSError:
        pass
    return base + new


# ------------------------------------------------------------------ nhóm và mô tả
CATS = [
    ("ui", "Giao diện", "Khung, nút, ô đồ, thanh HP/MP, joystick, nền màn hình chính và nền bàn rèn.",
     "UIKit vẽ khung bằng StyleBoxFlat (màu phẳng, bo góc)."),
    ("class", "Nhân vật theo lớp", "Sprite 4 hướng của từng lớp nhân vật.",
     "Hình người ghép từ khối màu (đầu, thân, chân) theo màu lớp."),
    ("gear", "Ngụy trang và cánh trên người", "Ngụy trang thay cả người, cánh vẽ phía sau lưng.",
     "Hình khối màu theo `look.placeholder` của món; cánh vẽ bằng các chiếc lông xoè theo bậc."),
    ("monster", "Quái và Boss", "Sprite 4 hướng của từng loài quái và Boss.",
     "Khối màu theo `color` của quái, kèm mắt."),
    ("npc", "NPC", "Sprite của NPC, đá dịch chuyển, rương đồ.",
     "Hình thang và đầu tròn; đá dịch chuyển và rương đồ có hình vẽ riêng bằng code."),
    ("companion", "Thú cưng và thú cưỡi", "Sprite thú cưng đi theo và thú cưỡi dưới chân nhân vật.",
     "Hình tròn màu (thú bay có thêm cánh)."),
    ("portrait", "Chân dung hội thoại", "Ảnh bán thân hiện trong hộp thoại và cảnh riêng.",
     "Hình bán thân tạm vẽ bằng code theo màu NPC."),
    ("icon_item", "Icon vật phẩm", "Icon trong túi đồ, cửa hàng, rương, đồ rơi. Không vẽ viền phẩm chất (game tự vẽ).",
     "Chữ cái đầu của tên món trên nền màu theo loại."),
    ("icon_skill", "Icon kỹ năng", "Icon kỹ năng trong cây kỹ năng và thanh phím tắt.",
     "Chữ cái đầu của tên kỹ năng trên nền màu."),
    ("icon_other", "Icon thú cưng và thú cưỡi", "Icon dùng ở tab Thú cưng và Menu.", "Hình tròn màu."),
    ("tile", "Ô nền bản đồ", "Mỗi tên tile trong phần `tiles` của các map là một ô 32x32.",
     "Ô màu phẳng theo `color` của tile, thêm vài nét tuỳ loại (cây, nhà, nước, hoa...)."),
    ("chest", "Rương báu", "Hình rương trong hoạt ảnh mở rương (đóng và mở).",
     "Rương gỗ có đai kim loại, nắp bật tung, vẽ bằng code."),
    ("misc", "Dấu hiệu và khung nhỏ", "Dấu !, ?, vương miện, vòng chọn mục tiêu, cổng dịch chuyển, trái tim hảo hữu.",
     "Chữ ! và ? màu, vương miện đa giác, vòng cung, hình chữ nhật xanh, trái tim ghép vòng tròn."),
    ("dungeon", "Phó bản", "Thiên Thạch trong phó bản phòng thủ.", "Khối đá đa giác có vết nứt phát sáng."),
    ("fx_common", "Hiệu ứng chung", "Một ảnh tĩnh dùng cho mọi kỹ năng chưa có hoạt ảnh riêng.",
     "Vệt chém, vòng sáng, chấm trúng đòn, đạn: vẽ bằng đường và hình tròn."),
    ("fx_skill", "Hiệu ứng kỹ năng người chơi", "Mỗi kỹ năng tấn công có tối đa vài giai đoạn, mỗi giai đoạn một dải khung.",
     "Hình tạm vẽ bằng code theo loại kỹ năng (vệt chém, đạn, vùng nổ...)."),
    ("fx_monster", "Hiệu ứng chiêu quái và Boss", "Chiêu trong `monster_skills.json`.", "Vùng cảnh báo đỏ, vòng sóng, đạn tròn vẽ bằng code."),
    ("fx_pet", "Hiệu ứng chiêu thú cưng và đồng hành", "Chiêu thú cưng (`pets.json`) và NPC đồng hành (`bond.recruit`).",
     "Vòng sáng và đạn tròn vẽ bằng code."),
    ("fx_attack", "Hiệu ứng đòn đánh thường", "Đòn cận chiến của quái, thú cưng, NPC đồng hành.", "Vệt chém và chấm trúng đòn vẽ bằng code."),
    ("anim", "Hoạt ảnh trạng thái (tuỳ chọn)", "Sheet riêng cho đòn đánh, trúng đòn, gục... đặt cạnh sprite chính.",
     "Dùng lại khung đi bộ, hình tạm nháy sáng khi trúng đòn."),
    ("gear_opt", "Trang bị hiện trên người (tuỳ chọn)", "Chỉ cần nếu bạn muốn mũ, áo, quần đổi hình nhân vật.",
     "Hình tạm ghép bộ phận theo `look` của món (bỏ qua nếu nhân vật không đổi theo trang bị)."),
    ("audio", "Âm thanh và font", "Không có mẫu để vẽ, chỉ liệt kê tên file cần có.", "Không có âm thanh, font mặc định của Godot."),
]
CAT_IDX = {c[0]: i for i, c in enumerate(CATS)}


class Pack:
    def __init__(self):
        self.slots = []
        self.paths = set()

    def add(self, cat, group, sid, label, path, w, h, **kw):
        if path in self.paths:
            return
        self.paths.add(path)
        s = {"cat": cat, "group": group, "id": sid, "label": label, "path": path, "w": int(w), "h": int(h),
             "guide": kw.pop("guide", "single"), "optional": bool(kw.pop("optional", False))}
        s.update({k: v for k, v in kw.items() if v is not None})
        self.slots.append(s)

    def sheet(self, cat, group, sid, label, path, fw, fh, cols=4, rows=4, **kw):
        self.add(cat, group, sid, label, path, fw * cols, fh * rows, guide="sheet", fw=fw, fh=fh, cols=cols, rows=rows, **kw)

    def strip(self, cat, group, sid, label, path, fw, fh, n=6, **kw):
        self.add(cat, group, sid, label, path, fw * n, fh, guide="strip", fw=fw, fh=fh, cols=n, rows=1, **kw)


def spec_snippet(path, fw, fh, cols):
    return '"sprite": {"path": "%s", "frame_w": %d, "frame_h": %d, "walk_frames": %d, "fps": 8}' % (path, fw, fh, cols)


def frame_of(spec, dfw, dfh):
    """Cỡ khung: lấy theo khai báo sẵn trong data nếu có, không thì dùng mặc định."""
    if isinstance(spec, dict):
        fw, fh = spec.get("frame_w"), spec.get("frame_h")
        if isinstance(fw, (int, float)) and isinstance(fh, (int, float)) and fw > 0 and fh > 0:
            return int(fw), int(fh), int(spec.get("walk_frames", 4) or 4)
    return dfw, dfh, 4


def collect():
    P = Pack()
    items = load("items.json")
    skills = load("skills.json")
    monsters = load("monsters.json")
    npcs = load("npcs.json")
    classes = load("classes.json")
    pets = load("pets.json")
    mounts = load("mounts.json")
    mskills = load("monster_skills.json")
    wings = load("wings.json")

    # --- giao diện
    starter = os.path.join(ROOT, "art_src", "ui_skin", "starter")
    ui_names = []
    if os.path.isdir(starter):
        for fn in sorted(os.listdir(starter)):
            if fn.endswith(".png"):
                ui_names.append(fn[:-4])
    for n in ui_names:
        sz = png_size(os.path.join(starter, n + ".png")) or (32, 32)
        P.add("ui", "Khung, nút, ô, thanh", n, n, "ui/" + n, sz[0], sz[1], guide="nine" if n in ("panel", "panel_inner", "button", "button_hover", "button_pressed", "button_disabled", "button_active", "input", "input_focus", "slot", "slot_selected", "bar_bg", "bar_frame") else "single",
              starter="art_src/ui_skin/starter/%s.png" % n, optional=n in ("button_hover", "button_pressed", "button_disabled", "button_active", "input_focus", "slot_selected", "action_btn_pressed"),
              replaces="Khung vẽ bằng code (data/ui_skin.json chỉnh viền cắt 9 mảnh)", where="README › Giao diện (skin)")
    P.add("ui", "Nền", "title_bg", "Nền màn hình chính", "ui/title_bg", 960, 540, replaces="Nền tối vẽ bằng code")
    for sid, nm in (("enhance", "Cường hóa"), ("socket", "Đục lỗ và khảm đá"), ("wing_craft", "Chế tạo cánh"), ("wing_enhance", "Cường hóa cánh")):
        P.add("ui", "Nền", "forge_bg_" + sid, "Nền bàn rèn: " + nm, "ui/forge_bg_" + sid, 960, 512, optional=True,
              replaces="Nền tối vẽ bằng code (vầng sáng, sao)", where="map editor › Thiết kế Bàn rèn (xuất khung hướng dẫn ở đó)")

    # --- lớp nhân vật
    for cid, c in classes.items():
        fw, fh, cols = frame_of(c.get("sprite"), 32, 48)
        path = (c.get("sprite") or {}).get("path") or "characters/" + cid
        P.sheet("class", "Sprite lớp", cid, "Lớp " + str(c.get("name", cid)), path, fw, fh, cols=cols,
                replaces="Người ghép từ khối màu", where="data/classes.json › %s › sprite" % cid,
                hint=spec_snippet(path, fw, fh, cols))

    # --- ngụy trang và cánh
    for iid, it in items.items():
        if it.get("slot") == "disguise":
            P.sheet("gear", "Ngụy trang (thay cả người)", iid, str(it.get("name", iid)), "characters/gear/" + iid, 32, 48,
                    replaces="Hình khối theo look.placeholder", where="data/items.json › %s › look" % iid,
                    hint='"look": {"sprite": {"frame_w": 32, "frame_h": 48}}  (chỉ cần nếu khung khác 32x48)')
    wcfg = wings.get("types", {}) if isinstance(wings, dict) else {}
    for tid, t in wcfg.items():
        item = t.get("item", "wing_" + tid)
        P.add("gear", "Cánh (một cặp cánh dang rộng, căn giữa theo thân)", item, str(t.get("name", item)),
              "characters/wings/" + item, 96, 64, replaces="Các chiếc lông xoè vẽ bằng code",
              where="data/wings.json (image_scale chỉnh cỡ)")

    # --- quái
    for mid, m in monsters.items():
        sp = m.get("sprite") or {}
        boss = m.get("rank") == "boss"
        size = float(m.get("size", 12) or 12)
        dfw = 96 if (boss or size >= 20) else (64 if size >= 16 else 48)
        fw, fh, cols = frame_of(sp, dfw, dfw)
        path = sp.get("path") or "monsters/" + mid
        P.sheet("monster", "Boss" if boss else "Quái thường", mid, str(m.get("name", mid)), path, fw, fh, cols=cols,
                replaces="Khối màu %s + mắt" % m.get("color", ""), where="data/monsters.json › %s › sprite" % mid,
                hint=spec_snippet(path, fw, fh, cols) if not sp.get("frame_w") else None)
        for st, lab in (("attack", "đánh"), ("hurt", "trúng đòn"), ("die", "gục")):
            P.sheet("anim", "Quái và Boss", mid + "_" + st, "%s: %s" % (m.get("name", mid), lab), path + "_" + st, fw, fh, cols=cols, optional=True,
                    replaces="Dùng khung đi bộ", where="README › Hoạt ảnh thực thể")

    # --- NPC
    for nid, n in npcs.items():
        sp = n.get("sprite") or {}
        path = sp.get("path") or "npcs/" + nid
        if nid == "teleport_stone":
            P.add("npc", "Đá dịch chuyển và rương đồ", nid, str(n.get("name", nid)), path, 64, 64, guide="single",
                  replaces="Cột đá khắc ký tự vẽ bằng code (tối khi chưa chạm, sáng khi đã chạm)",
                  where="data/npcs.json › %s" % nid, hint='"sprite": {"path": "%s"}' % path)
            continue
        if nid == "storage_chest":
            P.add("npc", "Đá dịch chuyển và rương đồ", nid, str(n.get("name", nid)), path, 64, 64, guide="single",
                  replaces="Rương gỗ có đai vẽ bằng code", where="data/npcs.json › %s" % nid, hint='"sprite": {"path": "%s"}' % path)
            P.add("anim", "NPC", nid + "_open", "Rương đồ mở nắp", path + "_open", 64, 64, guide="single", optional=True,
                  replaces="Nắp rương vẽ bằng code", where="README › Rương đồ")
            continue
        fw, fh, cols = frame_of(sp, 32, 48)
        P.sheet("npc", "NPC", nid, str(n.get("name", nid)), path, fw, fh, cols=cols,
                replaces="Hình thang + đầu tròn theo màu NPC", where="data/npcs.json › %s › sprite" % nid,
                hint=spec_snippet(path, fw, fh, cols) if not sp.get("frame_w") else None)
        P.sheet("anim", "NPC", nid + "_talk", "%s: nói chuyện" % n.get("name", nid), path + "_talk", fw, fh, cols=cols, optional=True,
                replaces="Dùng khung đứng yên", where="README › Hoạt ảnh thực thể")

    # --- thú cưng, thú cưỡi
    for pid, p in pets.items():
        sp = p.get("sprite") or {}
        path = sp.get("path") or "pets/" + pid
        fw, fh, cols = frame_of(sp, 48, 48)
        P.sheet("companion", "Thú cưng", pid, str(p.get("name", pid)), path, fw, fh, cols=cols,
                replaces="Hình tròn màu %s" % p.get("color", ""), where="data/pets.json › %s" % pid,
                hint=spec_snippet(path, fw, fh, cols) if not sp else None)
        P.sheet("anim", "Thú cưng", pid + "_attack", "%s: đánh" % p.get("name", pid), path + "_attack", fw, fh, cols=cols, optional=True,
                replaces="Dùng khung đi bộ", where="README › Hoạt ảnh thực thể")
        if p.get("icon"):
            P.add("icon_other", "Thú cưng", pid, str(p.get("name", pid)), str(p["icon"]), 64, 64, guide="icon", replaces="Hình tròn màu", where="data/pets.json › %s › icon" % pid)
    for mid, m in mounts.items():
        sp = m.get("sprite") or {}
        path = sp.get("path") or "mounts/" + mid
        fw, fh, cols = frame_of(sp, 64, 64)
        P.sheet("companion", "Thú cưỡi", mid, str(m.get("name", mid)), path, fw, fh, cols=cols,
                replaces="Hình tròn màu %s" % m.get("color", ""), where="data/mounts.json › %s" % mid,
                hint=spec_snippet(path, fw, fh, cols) if not sp else None)
        if m.get("icon"):
            P.add("icon_other", "Thú cưỡi", mid, str(m.get("name", mid)), str(m["icon"]), 64, 64, guide="icon", replaces="Hình tròn màu", where="data/mounts.json › %s › icon" % mid)

    # --- chân dung
    for nid, n in npcs.items():
        base = str(n.get("avatar") or "portraits/" + nid)
        P.add("portrait", "NPC", nid, str(n.get("name", nid)), base, 192, 192, guide="portrait", replaces="Hình bán thân tạm",
              where="data/npcs.json › %s › avatar (thêm _<nét mặt> nếu muốn đổi nét mặt)" % nid)
    for mid, m in monsters.items():
        if m.get("rank") == "boss":
            P.add("portrait", "Boss", mid, str(m.get("name", mid)), str(m.get("avatar") or "portraits/" + mid), 192, 192, guide="portrait",
                  replaces="Hình bán thân tạm", where="data/monsters.json › %s › avatar" % mid)
    for cid, c in classes.items():
        P.add("portrait", "Người chơi", cid, "Người chơi: " + str(c.get("name", cid)), "portraits/player_" + cid, 192, 192, guide="portrait",
              replaces="Hình bán thân tạm", where="chung cho cả lớp (thiếu thì dùng portraits/player)")

    # --- icon vật phẩm và kỹ năng
    tname = {"equip": "Trang bị", "material": "Nguyên liệu", "gift": "Quà tặng", "companion": "Trứng và dây cương",
             "consumable": "Thuốc", "chest": "Rương báu", "skillbook": "Sách kỹ năng"}
    for iid, it in items.items():
        if it.get("icon"):
            g = tname.get(it.get("type"), str(it.get("type", "Khác")))
            if it.get("type") == "equip":
                g += ": " + str(it.get("slot", ""))
            P.add("icon_item", g, iid, str(it.get("name", iid)), str(it["icon"]), 64, 64, guide="icon",
                  replaces="Chữ cái đầu trên nền màu", where="data/items.json › %s › icon" % iid)
    for sid, s in skills.items():
        if s.get("icon"):
            P.add("icon_skill", "Kỹ năng", sid, str(s.get("name", sid)), str(s["icon"]), 64, 64, guide="icon",
                  replaces="Chữ cái đầu trên nền màu", where="data/skills.json › %s › icon" % sid)

    # --- ô nền
    seen = {}
    import glob
    for f in sorted(glob.glob(os.path.join(ROOT, "data", "maps", "*.json"))):
        try:
            m = json.load(open(f, encoding="utf-8"))
        except (OSError, ValueError):
            continue
        for ch, t in (m.get("tiles") or {}).items():
            if isinstance(t, dict) and t.get("name") and t["name"] not in seen:
                seen[t["name"]] = (os.path.basename(f), t.get("color", ""), bool(t.get("solid")))
    for name, (mf, col, solid) in sorted(seen.items()):
        P.add("tile", "Ô nền 32x32", name, name, "tiles/" + name, 32, 32, guide="tile",
              replaces="Ô màu %s%s" % (col, " (chặn đường)" if solid else ""), where="data/maps/%s › tiles" % mf)

    # --- rương
    for iid, it in items.items():
        if it.get("type") == "chest":
            P.add("chest", "Rương báu", iid + "_closed", str(it.get("name", iid)) + ": đóng", "chests/%s_closed" % iid, 128, 128, guide="single",
                  replaces="Rương gỗ vẽ bằng code (thiếu thì dùng icon của rương)", where="README › Rương báu")
            P.add("chest", "Rương báu", iid + "_open", str(it.get("name", iid)) + ": mở", "chests/%s_open" % iid, 128, 128, guide="single", optional=True,
                  replaces="Dùng hình đóng khi mở", where="README › Rương báu")

    # --- dấu hiệu nhỏ (misc)
    for sid, lab, w, h, rep in (
            ("portal", "Cổng dịch chuyển (kéo giãn vừa ô cổng)", 64, 64, "Hình chữ nhật xanh mờ có viền"),
            ("crown", "Vương miện Thủ lĩnh", 32, 32, "Vương miện vàng đa giác"),
            ("marker_quest_new", "Dấu ! có nhiệm vụ mới", 32, 32, "Chữ ! vàng"),
            ("marker_quest_done", "Dấu ? có thể trả nhiệm vụ", 32, 32, "Chữ ? xanh"),
            ("marker_bond", "Trái tim cảnh hảo hữu mới", 32, 32, "Trái tim hồng vẽ bằng vòng tròn"),
            ("ring_target_monster", "Vòng chọn quái (vẽ vòng tròn nhìn từ trên xuống, game tự ép dẹt)", 96, 96, "Vòng đỏ"),
            ("ring_target_npc", "Vòng chọn NPC (vòng tròn nhìn từ trên xuống)", 96, 96, "Vòng xanh lá nhấp nháy")):
        P.add("misc", "Dấu hiệu và khung nhỏ", sid, lab, "misc/" + sid, w, h, guide="single", replaces=rep, where="README › Dấu hiệu và khung nhỏ")
    P.add("dungeon", "Thiên Thạch", "meteor_core", "Thiên Thạch (lõi cần bảo vệ)", "dungeon/meteor_core", 96, 96, replaces="Khối đá đa giác có vết nứt phát sáng",
          where="README › Phó bản")

    # --- hiệu ứng chung
    for sid, lab, w, h in (("slash", "Vệt chém", 64, 64), ("ring", "Vòng sáng", 64, 64), ("hit", "Chấm trúng đòn", 32, 32),
                           ("projectile", "Đạn của người chơi", 24, 24), ("enemy_projectile", "Đạn của Boss", 24, 24)):
        P.add("fx_common", "Một ảnh tĩnh dùng chung", sid, lab, "effects/" + sid, w, h, guide="single", optional=True,
              replaces="Vẽ bằng đường và hình tròn", where="README › Hiệu ứng chung")

    # --- hiệu ứng theo giai đoạn
    attack_kinds = kinds_from_validate()
    fx_kinds = {
        "cast": attack_kinds, "hit": attack_kinds,
        "slash": ["target_hit", "dash", "chain_dash", "cone"], "projectile": ["projectile", "turret", "meteor"],
        "beam": ["beam", "dash", "chain_dash", "volley", "lightning_strike", "chain_lightning", "turret", "leap"],
        "warn": ["aoe_self", "aoe_target", "lightning_strike", "meteor"], "warn_line": ["spike_line"],
        "area": ["aoe_self", "aoe_target", "area", "spike_line", "lightning_strike", "meteor", "shockwave", "turret", "vortex", "leap"],
        "tick": ["area"], "body": ["turret", "orbit", "vortex", "boomerang"],
    }
    order = ["cast", "slash", "projectile", "beam", "warn", "warn_line", "area", "tick", "body", "hit"]
    stage_size = {"cast": (64, 64, 6), "slash": (64, 64, 6), "projectile": (32, 32, 6), "hit": (48, 48, 6), "beam": (32, 32, 6),
                  "warn": (128, 128, 4), "warn_line": (32, 32, 4), "area": (128, 128, 6), "tick": (64, 64, 6), "body": (64, 64, 6)}
    stage_what = {"cast": "quanh người lúc tung", "slash": "nhát chém lên mục tiêu", "projectile": "đạn đang bay (lặp)", "hit": "lên mỗi kẻ địch trúng",
                  "beam": "tia / vệt lướt (kéo giãn theo chiều dài)", "warn": "vùng cảnh báo trước khi rơi", "warn_line": "vạch cảnh báo đòn lao / gai",
                  "area": "vùng nổ / vùng phép (tự vừa bán kính)", "tick": "hiệu ứng mỗi nhịp của kỹ năng vùng", "body": "thân vật thể kỹ năng (trụ, tinh cầu, hố hút)"}

    def fx(cat, ns, sid, label, stages, group):
        for st in stages:
            fw, fh, n = stage_size[st]
            P.strip(cat, group, "%s/%s" % (sid, st), "%s: %s" % (label, st), "effects/%s/%s/%s" % (ns, sid, st), fw, fh, n, optional=True,
                    replaces="Hình tạm vẽ bằng code (%s)" % stage_what[st], where="README › Hoạt ảnh kỹ năng (khối anim chỉnh tốc độ, cỡ)")

    for sid, s in skills.items():
        k = s.get("kind")
        if k in attack_kinds:
            fx("fx_skill", "skills", sid, str(s.get("name", sid)), [st for st in order if k in fx_kinds[st]], "%s (%s)" % (s.get("name", sid), k))
    mon_stages = {"aoe_self": ["cast", "warn", "area"], "aoe_target": ["cast", "warn", "area"], "projectile": ["cast", "projectile", "hit"],
                  "charge": ["cast", "warn_line", "beam", "hit"], "summon": ["cast"], "buff": ["cast"]}
    for sid, s in mskills.items():
        fx("fx_monster", "monster_skills", sid, str(s.get("name", sid)), mon_stages.get(s.get("kind"), ["cast"]), "%s (%s)" % (s.get("name", sid), s.get("kind")))
    pet_stages = {"strike": ["slash", "hit"], "bolt": ["cast", "projectile", "hit"], "nova": ["cast", "area"], "heal": ["cast"], "mana": ["cast"], "buff": ["cast"]}
    for pid, p in pets.items():
        for s in p.get("skills", []):
            fx("fx_pet", "pet_skills", s.get("id"), "%s: %s" % (p.get("name", pid), s.get("name", s.get("id"))),
               pet_stages.get(s.get("kind"), ["cast"]), "Thú cưng: %s" % p.get("name", pid))
    for nid, n in npcs.items():
        rec = (n.get("bond") or {}).get("recruit") or {}
        for s in rec.get("skills", []):
            fx("fx_pet", "npc_skills", s.get("id"), "%s: %s" % (n.get("name", nid), s.get("name", s.get("id"))),
               pet_stages.get(s.get("kind"), ["cast"]), "Đồng hành: %s" % n.get("name", nid))
    for mid, m in monsters.items():
        fx("fx_attack", "attacks", mid, "Đòn đánh của " + str(m.get("name", mid)), ["slash", "hit"], "Quái và Boss")
    for pid, p in pets.items():
        fx("fx_attack", "attacks", pid, "Đòn đánh của " + str(p.get("name", pid)), ["slash", "hit"], "Thú cưng")
    for nid, n in npcs.items():
        if (n.get("bond") or {}).get("recruit"):
            fx("fx_attack", "attacks", nid, "Đòn đánh của " + str(n.get("name", nid)), ["slash", "hit"], "NPC đồng hành")

    # --- trang bị hiện trên người (tuỳ chọn)
    for iid, it in items.items():
        if it.get("type") == "equip" and it.get("slot") in ("helmet", "armor", "pants"):
            P.sheet("gear_opt", "Mũ, áo, quần", iid, str(it.get("name", iid)), "characters/gear/" + iid, 32, 48, optional=True,
                    replaces="Hình tạm ghép theo look", where="README › Diện mạo nhân vật (thêm _<lớp> hoặc _female cho bản riêng)")

    # --- âm thanh, font
    bgms = set()
    for f in sorted(glob.glob(os.path.join(ROOT, "data", "maps", "*.json"))):
        try:
            m = json.load(open(f, encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if m.get("bgm"):
            bgms.add(re.sub(r"\.(ogg|wav|mp3)$", "", str(m["bgm"])))
    for b in sorted(bgms):
        P.add("audio", "Nhạc nền", b.split("/")[-1], "Nhạc nền: " + b.split("/")[-1], b, 0, 0, guide="none", ext="ogg", nofile=True,
              replaces="Không có nhạc", where="data/maps › bgm (.ogg, .wav hoặc .mp3)")
    P.add("audio", "Font", "main", "Font tiếng Việt cho chữ trong thế giới và giao diện", "fonts/main", 0, 0, guide="none", ext="ttf", nofile=True,
          replaces="Font mặc định của Godot", where="assets/fonts/main.ttf (hoặc .otf)")
    P.slots.sort(key=lambda s: CAT_IDX[s["cat"]])
    return P.slots


# ------------------------------------------------------------------ dựng kho
def build(quiet=False):
    slots = collect()
    os.makedirs(DRAW, exist_ok=True)
    made = kept = present = 0
    for s in slots:
        s["present"] = bool(asset_file(s["path"])) if not s.get("nofile") else False
        if s.get("nofile"):
            continue
        dst = os.path.join(DRAW, s["path"] + ".png")
        if s["present"] or s.get("no_blank"):
            continue
        if s["optional"] and s["cat"] in ("gear_opt",):
            continue  # chỉ liệt kê, không tạo hàng trăm file trống cho thứ không bắt buộc
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        if os.path.exists(dst):
            kept += 1
            continue
        if s.get("starter"):
            shutil.copyfile(os.path.join(ROOT, s["starter"]), dst)
        else:
            with open(dst, "wb") as f:
                f.write(blank_png(s["w"], s["h"]))
        made += 1
    present = sum(1 for s in slots if s["present"])
    manifest = {"version": 1, "cats": [{"id": c[0], "name": c[1], "desc": c[2], "code": c[3]} for c in CATS], "slots": slots}
    with open(os.path.join(PACK, "asset_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
        f.write("\n")
    tpl = os.path.join(HERE, "asset_board_template.html")
    with open(tpl, encoding="utf-8") as f:
        html = f.read()
    data = json.dumps(manifest, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = html.replace("/*__MANIFEST__*/null", data)
    with open(os.path.join(PACK, "ASSET_BOARD.html"), "w", encoding="utf-8") as f:
        f.write(html)
    if not quiet:
        print("Đã dựng kho: %d ô (%d bắt buộc, %d tuỳ chọn). Tạo %d file mới trong draw_here/, giữ nguyên %d file bạn đã có." % (
            len(slots), sum(1 for s in slots if not s["optional"]), sum(1 for s in slots if s["optional"]), made, kept))
        print("Đã có ảnh trong assets/: %d ô." % present)
        print("Mở art_src/asset_pack/ASSET_BOARD.html để xem bảng việc.")
    return slots


def status():
    slots = collect()
    rows = {}
    for s in slots:
        if s.get("nofile"):
            continue
        r = rows.setdefault(s["cat"], [0, 0, 0, 0])
        have = 1 if asset_file(s["path"]) else 0
        if s["optional"]:
            r[2] += 1
            r[3] += have
        else:
            r[0] += 1
            r[1] += have
    name = {c[0]: c[1] for c in CATS}
    tot = got = 0
    for cid, r in rows.items():
        print("%-34s bắt buộc %3d/%-3d   tuỳ chọn %3d/%-3d" % (name[cid], r[1], r[0], r[3], r[2]))
        tot += r[0]
        got += r[1]
    print("-" * 70)
    print("Tổng bắt buộc: %d/%d (%.0f%%)" % (got, tot, 100.0 * got / max(1, tot)))


def is_painted(s, src):
    """Ảnh trong draw_here có khác file trống / ảnh mẫu ban đầu không."""
    if s.get("starter"):
        return sha(src) != sha(os.path.join(ROOT, s["starter"]))
    try:
        from PIL import Image  # có Pillow thì kiểm tra theo điểm ảnh: có điểm nào không trong suốt là đã vẽ
        return Image.open(src).convert("RGBA").getchannel("A").getbbox() is not None
    except ImportError:
        return sha(src) != hashlib.sha256(blank_png(s["w"], s["h"])).hexdigest()
    except Exception:
        return True  # file lạ (không đọc được): cứ chép, để Godot báo nếu hỏng


def install(force=False, dry=False):
    slots = collect()
    n_new = n_skip = 0
    hints = []
    for s in slots:
        if s.get("nofile"):
            continue
        src = os.path.join(DRAW, s["path"] + ".png")
        if not os.path.exists(src) or not is_painted(s, src):
            continue
        dst = os.path.join(ASSETS, s["path"] + ".png")
        if asset_file(s["path"]) and not force:
            print("Bỏ qua (assets/ đã có, dùng --force để ghi đè): " + s["path"])
            n_skip += 1
            continue
        print(("Sẽ chép: " if dry else "Chép: ") + s["path"] + ".png")
        if not dry:
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(src, dst)
        n_new += 1
        if s.get("hint"):
            hints.append(s)
    print("Xong: %d ảnh %s, %d bỏ qua." % (n_new, "sẽ được chép" if dry else "đã chép", n_skip))
    if hints and not dry:
        print("\nCác ảnh dưới đây là sprite sheet, cần khai khung trong file dữ liệu (xem README, mục Thêm assets của bạn):")
        for s in hints:
            print("  %s -> %s\n      %s" % (s["path"], s.get("where", ""), s["hint"]))


def main():
    args = sys.argv[1:]
    cmd = args[0] if args and not args[0].startswith("--") else "build"
    if cmd == "build":
        build()
    elif cmd == "status":
        status()
    elif cmd == "install":
        install(force="--force" in args, dry="--dry-run" in args)
    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
