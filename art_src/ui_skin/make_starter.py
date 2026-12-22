#!/usr/bin/env python3
"""Tạo bộ ảnh giao diện MẪU trong art_src/ui_skin/starter/: trông giống hệt kiểu vẽ bằng code hiện tại của game,
để bạn mở bằng phần mềm vẽ rồi vẽ đè lên. Kích thước và viền cắt khớp với data/ui_skin.json.
Chạy lại script này sẽ ghi đè các file mẫu (không đụng assets/ui/). Cần: pip install pillow"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "starter")
SS = 8  # vẽ phóng to rồi thu nhỏ để mép bo tròn mượt

def rgba(r, g, b, a=1.0):
    return (round(r * 255), round(g * 255), round(b * 255), round(a * 255))

def darker(c, f):  return tuple(round(v * (1 - f)) for v in c[:3]) + (c[3],)
def lighter(c, f): return tuple(round(v + (255 - v) * f) for v in c[:3]) + (c[3],)

def box(w, h, bg, border, radius, bw, hollow=False):
    """Hộp bo góc có viền (giống StyleBoxFlat). hollow=True: ruột trong suốt (khung đè lên trên)."""
    im = Image.new("RGBA", (w * SS, h * SS), border[:3] + (0,))  # nền trong suốt nhưng mang màu viền: thu nhỏ không bị viền đen
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, w * SS - 1, h * SS - 1], radius=radius * SS, fill=border)
    if bw * 2 < min(w, h):
        inner = (0, 0, 0, 0) if hollow else bg
        d.rounded_rectangle([bw * SS, bw * SS, (w - bw) * SS - 1, (h - bw) * SS - 1], radius=max(0, radius - bw) * SS, fill=inner)
    return im.resize((w, h), Image.LANCZOS)

def disc(d_px, fill, ring=None, ring_w=2, inner_dark=None):
    im = Image.new("RGBA", (d_px * SS, d_px * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([0, 0, d_px * SS - 1, d_px * SS - 1], fill=inner_dark or (0, 0, 0, 140))
    d.ellipse([2 * SS, 2 * SS, (d_px - 2) * SS - 1, (d_px - 2) * SS - 1], fill=fill)
    if ring:
        d.ellipse([SS, SS, (d_px - 1) * SS - 1, (d_px - 1) * SS - 1], outline=ring, width=ring_w * SS)
    return im.resize((d_px, d_px), Image.LANCZOS)

COL_BG = rgba(0.08, 0.10, 0.16, 0.95)
COL_BORDER = rgba(0.45, 0.55, 0.80)
COL_BTN = rgba(0.20, 0.25, 0.38)
GOLD = rgba(1.0, 0.88, 0.3)

files = {}
files["panel"] = box(40, 40, COL_BG, COL_BORDER, 8, 2)
files["panel_inner"] = box(32, 32, rgba(0.09, 0.12, 0.2), darker(COL_BORDER, 0.3), 8, 1)
bb = darker(COL_BORDER, 0.3)
files["button"] = box(32, 32, COL_BTN, bb, 6, 2)
files["button_hover"] = box(32, 32, lighter(COL_BTN, 0.18), COL_BORDER, 6, 2)
files["button_pressed"] = box(32, 32, darker(COL_BTN, 0.2), lighter(COL_BORDER, 0.2), 6, 2)
files["button_disabled"] = box(32, 32, rgba(0.15, 0.16, 0.2), rgba(0.3, 0.3, 0.35), 6, 2)
files["button_active"] = box(32, 32, rgba(0.30, 0.38, 0.62), GOLD, 6, 2)
inbg = rgba(0.05, 0.06, 0.1)
files["input"] = box(24, 24, inbg, darker(COL_BORDER, 0.3), 4, 2)
files["input_focus"] = box(24, 24, inbg, lighter(COL_BORDER, 0.2), 4, 2)
files["slot"] = box(44, 44, rgba(0.04, 0.05, 0.09, 0.9), rgba(0.4, 0.45, 0.6), 0, 1)
files["slot_selected"] = box(44, 44, (0, 0, 0, 0), rgba(1.0, 0.85, 0.3), 0, 2, hollow=True)
files["bar_bg"] = box(24, 14, rgba(0, 0, 0, 0.65), rgba(0, 0, 0, 0.65), 0, 1)
files["bar_frame"] = box(24, 14, (0, 0, 0, 0), rgba(1, 1, 1, 0.35), 0, 1, hollow=True)
fill = Image.new("RGBA", (24, 10), (255, 255, 255, 255))  # ảnh sáng: game nhân với màu thanh (đỏ HP, xanh MP, vàng EXP)
fd = ImageDraw.Draw(fill)
fd.rectangle([0, 0, 23, 3], fill=(255, 255, 255, 255))
fd.rectangle([0, 4, 23, 9], fill=(214, 214, 214, 255))
files["bar_fill"] = fill
c = rgba(0.3, 0.4, 0.7)
files["action_btn"] = disc(56, darker(c, 0.45), ring=rgba(0.55, 0.62, 0.8, 0.9))
files["action_btn_pressed"] = disc(56, lighter(c, 0.1), ring=rgba(0.8, 0.88, 1.0, 0.9))
jb = Image.new("RGBA", (116 * SS, 116 * SS), (255, 255, 255, 0))
jd = ImageDraw.Draw(jb)
jd.ellipse([0, 0, 116 * SS - 1, 116 * SS - 1], fill=(0, 0, 0, 64))
jd.ellipse([SS, SS, 115 * SS - 1, 115 * SS - 1], outline=(255, 255, 255, 128), width=3 * SS)
files["joystick_base"] = jb.resize((116, 116), Image.LANCZOS)
jk = Image.new("RGBA", (48 * SS, 48 * SS), (255, 255, 255, 0))
ImageDraw.Draw(jk).ellipse([0, 0, 48 * SS - 1, 48 * SS - 1], fill=(255, 255, 255, 140))
files["joystick_knob"] = jk.resize((48, 48), Image.LANCZOS)

os.makedirs(OUT, exist_ok=True)
for name, im in files.items():
    im.save(os.path.join(OUT, name + ".png"))

# ---- bảng hướng dẫn: mỗi ảnh phóng to, vạch đỏ = viền cắt 9 mảnh (slice), vạch xanh = đệm nội dung (padding)
import json
cfg = json.load(open(os.path.join(os.path.dirname(OUT), "..", "..", "data", "ui_skin.json"), encoding="utf-8"))
def group(n):
    for g in ("button", "input", "slot", "bar", "action_btn", "joystick"):
        if n == g or n.startswith(g + "_"): return g
    return n
Z = 3
cell_w, pad = 0, 14
tiles = []
try:
    font = ImageFont.load_default()
except Exception:
    font = None
for name, im in files.items():
    g = cfg.get(group(name), {})
    z = Z if max(im.size) <= 64 else 1
    big = im.resize((im.width * z, im.height * z), Image.NEAREST)
    bg = Image.new("RGBA", (big.width + 2 * pad, big.height + 2 * pad + 14), (60, 60, 66, 255))
    # nền caro để thấy phần trong suốt
    cd = ImageDraw.Draw(bg)
    for yy in range(0, bg.height, 8):
        for xx in range(0, bg.width, 8):
            if (xx // 8 + yy // 8) % 2: cd.rectangle([xx, yy, xx + 7, yy + 7], fill=(72, 72, 78, 255))
    bg.alpha_composite(big, (pad, pad + 14))
    d = ImageDraw.Draw(bg)
    d.text((pad, 3), f"{name}  {im.width}x{im.height}", fill=(255, 255, 255, 255), font=font)
    sl = g.get("slice")
    if isinstance(sl, list) and len(sl) == 4 and name not in ("action_btn", "action_btn_pressed", "joystick_base", "joystick_knob", "bar_fill"):
        l, t, r, b = [v * z for v in sl]
        x0, y0 = pad, pad + 14
        x1, y1 = x0 + big.width, y0 + big.height
        for x in (x0 + l, x1 - r): d.line([x, y0 - 4, x, y1 + 4], fill=(255, 70, 70, 255), width=1)
        for y in (y0 + t, y1 - b): d.line([x0 - 4, y, x1 + 4, y], fill=(255, 70, 70, 255), width=1)
    tiles.append(bg)
W = 640
x = y = 8; row_h = 0
pos = []
for t in tiles:
    if x + t.width + 8 > W:
        x = 8; y += row_h + 8; row_h = 0
    pos.append((x, y)); x += t.width + 8; row_h = max(row_h, t.height)
sheet = Image.new("RGBA", (W, y + row_h + 8), (40, 40, 44, 255))
for t, p in zip(tiles, pos): sheet.alpha_composite(t, p)
sheet.save(os.path.join(os.path.dirname(OUT), "ui_guide_sheet.png"))
print("đã tạo", len(files), "ảnh mẫu +", "ui_guide_sheet.png")
