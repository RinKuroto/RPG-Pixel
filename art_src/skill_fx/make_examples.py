#!/usr/bin/env python3
"""Tạo bản MẪU định dạng sprite sheet hoạt ảnh kỹ năng (không phải hình đẹp cuối cùng, chỉ để bạn thấy cách xếp khung):
  examples/<id kỹ năng>/<giai đoạn>.png   cùng cấu trúc với assets/effects/skills/ (chép nguyên thư mục vào đó là chạy)
  template_frames.png / template_beam.png  khung trắng có đánh số để bạn vẽ vào
  examples_preview.gif                     xem các mẫu chạy
Chạy lại script sẽ ghi đè các file mẫu. Cần: pip install pillow"""
import math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SS = 4

def new(w, h): return Image.new("RGBA", (w * SS, h * SS), (255, 255, 255, 0))
def done(im, w, h): return im.resize((w, h), Image.LANCZOS)
def strip(frames):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames): out.paste(f, (i * w, 0))
    return out
def rgba(c, a=255): return (c[0], c[1], c[2], int(a))
def poly_arc(cx, cy, r, a0, a1, width, taper=True, steps=28):
    outer, inner = [], []
    for k in range(steps + 1):
        u = k / steps
        a = a0 + (a1 - a0) * u
        wd = width * (math.sin(math.pi * u) if taper else 1.0)
        outer.append((cx + math.cos(a) * (r + wd * 0.5), cy + math.sin(a) * (r + wd * 0.5)))
        inner.append((cx + math.cos(a) * (r - wd * 0.5), cy + math.sin(a) * (r - wd * 0.5)))
    return outer + inner[::-1]

ORANGE, YELLOW, WHITE, ICE, ICE2 = (255, 122, 48), (255, 220, 110), (255, 255, 255), (150, 220, 255), (220, 246, 255)

def f_slash(n=6, S=64):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im)
        u = (i + 1) / n
        a0 = math.radians(-100); a1 = a0 + math.radians(210) * min(1.0, u * 1.4)
        fade = 1.0 if i < n - 2 else (0.55 if i == n - 2 else 0.25)
        c = S * SS / 2
        d.polygon([(x * SS, y * SS) for x, y in poly_arc(S / 2, S / 2, 22, a0, a1, 11 * (1 - 0.4 * u))], fill=rgba(ORANGE, 230 * fade))
        d.polygon([(x * SS, y * SS) for x, y in poly_arc(S / 2, S / 2, 22, a0 + 0.1, a1 - 0.05, 5 * (1 - 0.4 * u))], fill=rgba(YELLOW, 255 * fade))
        out.append(done(im, S, S))
    return strip(out)

def f_hit(n=5, S=48):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im)
        u = i / (n - 1); c = S / 2 * SS
        if i < 2: d.ellipse([c - (10 - i * 3) * SS, c - (10 - i * 3) * SS, c + (10 - i * 3) * SS, c + (10 - i * 3) * SS], fill=rgba(WHITE, 220))
        for k in range(8):
            a = math.tau * k / 8 + 0.3
            r0 = (4 + 14 * u) * SS; r1 = (9 + 15 * u) * SS
            d.line([c + math.cos(a) * r0, c + math.sin(a) * r0, c + math.cos(a) * r1, c + math.sin(a) * r1], fill=rgba(YELLOW, 255 * (1 - u * 0.8)), width=max(1, int((3 - 2 * u) * SS)))
        out.append(done(im, S, S))
    return strip(out)

def f_cast(n=6, S=64):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im)
        u = i / (n - 1); c = S / 2 * SS
        for k in range(10):
            a = math.tau * k / 10 + u * 2.2
            r = (26 - 10 * u) * SS
            x, y = c + math.cos(a) * r, c + math.sin(a) * r
            rr = (3.2 - 1.6 * u) * SS
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=rgba(ORANGE if k % 2 else YELLOW, 255 * (1 - u * 0.7)))
        out.append(done(im, S, S))
    return strip(out)

def f_projectile(n=4, S=32):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im)
        tail = 12 + (i % 2) * 3; cy = S / 2
        d.polygon([((S / 2 - tail) * SS, cy * SS), ((S / 2 + 2) * SS, (cy - 4) * SS), ((S / 2 + 10) * SS, cy * SS), ((S / 2 + 2) * SS, (cy + 4) * SS)], fill=rgba(ICE, 210))
        d.polygon([((S / 2 - 2) * SS, cy * SS), ((S / 2 + 3) * SS, (cy - 2) * SS), ((S / 2 + 9) * SS, cy * SS), ((S / 2 + 3) * SS, (cy + 2) * SS)], fill=rgba(ICE2, 255))
        out.append(done(im, S, S))
    return strip(out)

def f_ice_hit(n=5, S=48):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im)
        u = i / (n - 1); c = S / 2 * SS
        for k in range(6):
            a = math.tau * k / 6 + 0.2
            r = (5 + 15 * u) * SS; ln = (7 - 3 * u) * SS
            pts = [(c + math.cos(a) * r, c + math.sin(a) * r), (c + math.cos(a + 0.3) * (r + ln * 0.5), c + math.sin(a + 0.3) * (r + ln * 0.5)),
                   (c + math.cos(a) * (r + ln), c + math.sin(a) * (r + ln)), (c + math.cos(a - 0.3) * (r + ln * 0.5), c + math.sin(a - 0.3) * (r + ln * 0.5))]
            d.polygon(pts, fill=rgba(ICE2, 255 * (1 - u * 0.75)))
        out.append(done(im, S, S))
    return strip(out)

def f_warn(n=4, S=128):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); c = S / 2 * SS
        r = (54 + 3 * math.sin(i / n * math.tau)) * SS
        d.ellipse([c - r, c - r, c + r, c + r], fill=rgba(ICE, 40), outline=rgba(ICE2, 200), width=int(2 * SS))
        for k in range(16):
            a0 = math.tau * k / 16 + i * 0.05
            d.arc([c - r * 0.8, c - r * 0.8, c + r * 0.8, c + r * 0.8], math.degrees(a0), math.degrees(a0 + 0.12), fill=rgba(ICE2, 150), width=int(2 * SS))
        out.append(done(im, S, S))
    return strip(out)

def f_area(n=8, S=128):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); c = S / 2 * SS
        u = i / (n - 1)
        if i < 3: 
            rr = (22 - i * 6) * SS; d.ellipse([c - rr, c - rr, c + rr, c + rr], fill=rgba(WHITE, 230))
        r = (8 + 54 * u ** 0.6) * SS; th = max(1, (9 * (1 - u) + 1)) * SS
        d.ellipse([c - r, c - r, c + r, c + r], outline=rgba(ICE2, 255 * (1 - u * 0.85)), width=int(th))
        for k in range(10):
            a = math.tau * k / 10 + 0.15
            r0 = (6 + 44 * u) * SS; ln = (12 - 6 * u) * SS
            d.polygon([(c + math.cos(a) * r0, c + math.sin(a) * r0), (c + math.cos(a + 0.18) * (r0 + ln * 0.5), c + math.sin(a + 0.18) * (r0 + ln * 0.5)),
                       (c + math.cos(a) * (r0 + ln), c + math.sin(a) * (r0 + ln)), (c + math.cos(a - 0.18) * (r0 + ln * 0.5), c + math.sin(a - 0.18) * (r0 + ln * 0.5))], fill=rgba(ICE, 255 * (1 - u * 0.8)))
        out.append(done(im, S, S))
    return strip(out)

def f_beam(n=4, W=32, H=32):  # tia cũng dùng khung vuông; ảnh bị kéo giãn theo chiều dài tia
    out = []
    for i in range(n):
        im = new(W, H); d = ImageDraw.Draw(im)
        for x in range(W * SS):
            ph = math.sin((x / SS) / W * math.tau * 2 + i * math.pi / 2) * 0.5 + 0.5
            cy = H / 2 * SS
            d.line([x, cy - (12 + 3 * ph) * SS, x, cy + (12 + 3 * ph) * SS], fill=rgba((120, 255, 150), 110))
            d.line([x, cy - (6 + 2 * ph) * SS, x, cy + (6 + 2 * ph) * SS], fill=rgba((200, 255, 210), 230))
            d.line([x, cy - 2.2 * SS, x, cy + 2.2 * SS], fill=rgba(WHITE, 255))
        out.append(done(im, W, H))
    return strip(out)

def numbered_template(n, fw, fh, path):
    im = Image.new("RGBA", (fw * n, fh), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    font = ImageFont.load_default()
    for i in range(n):
        x0 = i * fw
        d.rectangle([x0, 0, x0 + fw - 1, fh - 1], outline=(255, 90, 90, 255))
        d.line([x0 + fw // 2, 0, x0 + fw // 2, fh - 1], fill=(90, 160, 255, 140))
        d.line([x0, fh // 2, x0 + fw - 1, fh // 2], fill=(90, 160, 255, 140))
        d.text((x0 + 3, 2), str(i + 1), fill=(255, 255, 255, 255), font=font)
    im.save(path)

files = {
    "fire_sword/slash": f_slash(), "fire_sword/hit": f_hit(), "fire_sword/cast": f_cast(),
    "ice_bolt/projectile": f_projectile(), "ice_bolt/hit": f_ice_hit(),
    "ice_boulder/warn": f_warn(), "ice_boulder/area": f_area(),
    "piercing_shot/beam": f_beam(),
}
for rel, im in files.items():
    p = os.path.join(HERE, "examples", rel + ".png")
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)
numbered_template(8, 64, 64, os.path.join(HERE, "template_frames.png"))
numbered_template(4, 32, 32, os.path.join(HERE, "template_beam.png"))

# ---- GIF xem thử: mỗi mẫu một ô, lặp theo số khung của riêng nó
specs = [("fire_sword/slash", 64, 12, 2), ("fire_sword/hit", 48, 14, 2), ("fire_sword/cast", 64, 12, 2), ("ice_bolt/projectile", 32, 12, 3),
         ("ice_bolt/hit", 48, 14, 2), ("ice_boulder/warn", 128, 8, 1), ("ice_boulder/area", 128, 14, 1), ("piercing_shot/beam", 32, 10, 3)]
labels = {k: k for k, *_ in specs}
cells = []
for rel, fw, fps, z in specs:
    im = files[rel]; n = im.width // fw; fh = im.height
    cells.append((rel, im, fw, fh, n, fps, z))
CW, CH = 280, 150
cols = 4; rowsn = 2
font = ImageFont.load_default()
gif = []
STEP = 1 / 30; total = 60
for t in range(total):
    sec = t * STEP
    sheet = Image.new("RGBA", (CW * cols, CH * rowsn), (34, 38, 46, 255))
    d = ImageDraw.Draw(sheet)
    for idx, (rel, im, fw, fh, n, fps, z) in enumerate(cells):
        cx0, cy0 = (idx % cols) * CW, (idx // cols) * CH
        fi = int(sec * fps) % n
        fr = im.crop((fi * fw, 0, fi * fw + fw, fh)).resize((fw * z, fh * z), Image.NEAREST)
        if rel == "ice_boulder/area" or rel == "ice_boulder/warn": fr = fr.resize((int(fw * 0.9), int(fh * 0.9)), Image.NEAREST)
        if rel == "piercing_shot/beam": fr = fr.resize((220, fh * 2), Image.NEAREST)
        sheet.alpha_composite(fr, (cx0 + (CW - fr.width) // 2, cy0 + 8 + (CH - 30 - fr.height) // 2))
        d.text((cx0 + 8, cy0 + CH - 18), rel, fill=(200, 205, 215, 255), font=font)
    gif.append(sheet.convert("P", palette=Image.ADAPTIVE))
gif[0].save(os.path.join(HERE, "examples_preview.gif"), save_all=True, append_images=gif[1:], duration=int(STEP * 1000), loop=0, disposal=2)
print("đã tạo", len(files), "ảnh mẫu, 2 khung vẽ, examples_preview.gif")
