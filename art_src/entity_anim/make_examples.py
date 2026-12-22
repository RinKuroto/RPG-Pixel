#!/usr/bin/env python3
"""Tạo MẪU định dạng hoạt ảnh thực thể (quái, thú cưng, NPC, thú cưỡi) và hiệu ứng chiêu của chúng. Đây không phải hình đẹp cuối cùng,
chỉ để bạn thấy cách xếp khung rồi vẽ đè lên:
  template_*.png                    khung trắng có đánh số, đủ hướng, có vạch chân, để vẽ vào
  examples/monsters/wolf*.png       bộ sheet của một con thú nhỏ: sheet chính + attack + hurt + die (khung 32x32, 4 hướng; die chỉ 1 hàng)
  examples/effects/...              hiệu ứng chiêu mẫu cho chiêu quái / thú cưng / NPC / đòn đánh thường (cùng cấu trúc assets/effects/)
  examples_preview.gif              xem các mẫu chạy
Chạy lại script sẽ ghi đè các file mẫu. Cần: pip install pillow"""
import math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SS = 4
def new(w, h): return Image.new("RGBA", (w * SS, h * SS), (255, 255, 255, 0))
def done(im, w, h): return im.resize((w, h), Image.LANCZOS)
def rgba(c, a=255): return (c[0], c[1], c[2], int(a))
def strip(frames):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames): out.paste(f, (i * w, 0))
    return out
def grid(rows):  # rows: danh sách các dải (mỗi hàng một hướng)
    w, h = rows[0].size
    out = Image.new("RGBA", (w, h * len(rows)), (0, 0, 0, 0))
    for i, r in enumerate(rows): out.paste(r, (0, i * h))
    return out
def poly_arc(cx, cy, r, a0, a1, width, taper=True, steps=28):
    outer, inner = [], []
    for k in range(steps + 1):
        u = k / steps; a = a0 + (a1 - a0) * u
        wd = width * (math.sin(math.pi * u) if taper else 1.0)
        outer.append((cx + math.cos(a) * (r + wd * 0.5), cy + math.sin(a) * (r + wd * 0.5)))
        inner.append((cx + math.cos(a) * (r - wd * 0.5), cy + math.sin(a) * (r - wd * 0.5)))
    return outer + inner[::-1]

# ------------------------------------------------------------------ khung trắng để vẽ
def template(cols, fw, fh, rows, path, labels=("xuống", "trái", "phải", "lên")):
    font = ImageFont.load_default()
    im = Image.new("RGBA", (fw * cols, fh * rows), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * fw, r * fh
            d.rectangle([x0, y0, x0 + fw - 1, y0 + fh - 1], outline=(255, 90, 90, 255))
            d.line([x0 + fw // 2, y0, x0 + fw // 2, y0 + fh - 1], fill=(90, 160, 255, 140))
            d.line([x0, y0 + fh - 3, x0 + fw - 1, y0 + fh - 3], fill=(255, 220, 90, 200))  # vạch chân
            d.text((x0 + 3, y0 + 2), str(c + 1), fill=(255, 255, 255, 255), font=font)
        if rows == 4: d.text((3, r * fh + 12), labels[r], fill=(190, 255, 190, 255), font=font)
    im.save(path)

# ------------------------------------------------------------------ thú nhỏ vẽ bằng code (4 hướng)
BODY, DARK, LIGHT, EYE, TONGUE = (140, 124, 108), (84, 72, 62), (196, 182, 164), (255, 236, 120), (220, 90, 100)
def wolf_frame(direction, phase, pose="walk", t=0.0, S=32):
    """direction 0 xuống, 1 trái, 2 phải, 3 lên. phase 0..1 chu kỳ bước. pose: walk, attack (t 0..1), hurt (t), die (t)."""
    im = new(S, S); d = ImageDraw.Draw(im)
    def P(x, y): return (x * SS, y * SS)
    def E(cx, cy, rx, ry, fill, outline=None):
        d.ellipse([ (cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS ], fill=fill, outline=outline, width=SS)
    lunge = math.sin(min(1, t) * math.pi) * 5 if pose == "attack" else 0
    squash = 1.0 - (math.sin(min(1, t) * math.pi) * 0.12 if pose == "hurt" else 0)
    step = math.sin(phase * math.tau) * 2.0 if pose == "walk" else 0
    foot = S - 3
    side = direction in (1, 2)
    sgn = -1 if direction == 1 else 1
    if pose == "die":  # ngã nghiêng rồi nằm: dùng góc nhìn ngang
        k = min(1.0, t); sgn = 1
        by = foot - 6 + k * 2
        E(S / 2 - 1, by, 10, 5 - 1.5 * k, rgba(DARK)); E(S / 2 - 1, by - 0.5, 9, 4 - 1.3 * k, rgba(BODY))
        E(S / 2 + 9, by - 1 + k * 2, 4.6, 4 - k, rgba(BODY), rgba(DARK))
        d.line([P(S / 2 + 10, by - 1 + k * 2), P(S / 2 + 12, by - 1 + k * 2)], fill=rgba((40, 30, 30)), width=SS)  # mắt nhắm
        return done(im, S, S)
    if side:
        cx = S / 2 - sgn * 2 + sgn * lunge
        for i, off in enumerate((-7, -2.5, 2.5, 7)):  # 4 chân so le
            ph = step if i % 2 == 0 else -step
            d.line([P(cx + off * sgn * -1 + 0, foot - 7), P(cx + off * sgn * -1 + ph, foot)], fill=rgba(DARK), width=int(2.6 * SS))
        E(cx, foot - 9, 10, 6 * squash, rgba(DARK)); E(cx, foot - 9.5, 9, 5 * squash, rgba(BODY))
        d.line([P(cx - sgn * 9, foot - 11), P(cx - sgn * 13, foot - 15 + math.sin(phase * math.tau) * 1.5)], fill=rgba(DARK), width=int(3 * SS))  # đuôi
        hx = cx + sgn * 9.5
        E(hx, foot - 13, 5, 4.6, rgba(DARK)); E(hx, foot - 13, 4.2, 3.8, rgba(BODY))
        E(hx + sgn * 3.2, foot - 11.5, 2.6, 2, rgba(LIGHT))
        d.polygon([P(hx - sgn * 3, foot - 17), P(hx - sgn * 1, foot - 21), P(hx + sgn * 1, foot - 17)], fill=rgba(DARK))
        d.ellipse([(hx + sgn * 1.5 - 1) * SS, (foot - 14.5) * SS, (hx + sgn * 1.5 + 1) * SS, (foot - 12.5) * SS], fill=rgba(EYE))
        if pose == "attack" and t > 0.25: d.rectangle([min(hx + sgn * 4.5, hx + sgn * 7) * SS, (foot - 11) * SS, max(hx + sgn * 4.5, hx + sgn * 7) * SS, (foot - 9.5) * SS], fill=rgba(TONGUE))
    else:
        up = direction == 3
        cy = foot - 9 - (lunge if direction == 0 else -lunge)
        for off in (-6, 6):
            ph = step if off > 0 else -step
            d.line([P(S / 2 + off, cy + 4), P(S / 2 + off, foot + ph * 0.5)], fill=rgba(DARK), width=int(3 * SS))
        E(S / 2, cy, 9 * squash ** 0.5, 9 * squash, rgba(DARK)); E(S / 2, cy, 8, 8 * squash, rgba(BODY))
        if up:
            d.line([P(S / 2, cy + 6), P(S / 2 + math.sin(phase * math.tau) * 3, cy + 12)], fill=rgba(DARK), width=int(3 * SS))
            E(S / 2, cy - 7, 5.5, 4.5, rgba(DARK)); E(S / 2, cy - 7, 4.5, 3.6, rgba(BODY))
        else:
            hy = cy - 5 + (2 if pose == "attack" else 0)
            E(S / 2, hy, 6, 5.5, rgba(DARK)); E(S / 2, hy, 5, 4.6, rgba(BODY)); E(S / 2, hy + 2.2, 3, 2, rgba(LIGHT))
            for ex in (-3, 3): d.ellipse([(S / 2 + ex - 1) * SS, (hy - 1.8) * SS, (S / 2 + ex + 1) * SS, (hy + 0.2) * SS], fill=rgba(EYE))
            for ex in (-4.5, 4.5): d.polygon([P(S / 2 + ex - 1.5, hy - 3), P(S / 2 + ex, hy - 7.5), P(S / 2 + ex + 1.5, hy - 3)], fill=rgba(DARK))
            if pose == "attack" and t > 0.25: d.rectangle([(S / 2 - 1.5) * SS, (hy + 3.2) * SS, (S / 2 + 1.5) * SS, (hy + 5.2) * SS], fill=rgba(TONGUE))
    if pose == "hurt" and t < 0.7:  # chớp trắng ở vài khung đầu
        fl = Image.new("RGBA", im.size, (255, 255, 255, int(120 * (1 - t))))
        mask = im.split()[3]; im = Image.composite(fl, im, mask)
    return done(im, S, S)

def wolf_sheet(pose, n):
    rows = []
    for dr in range(4):
        rows.append(strip([wolf_frame(dr, i / n, pose, i / max(1, n - 1)) for i in range(n)]))
    return grid(rows)

# ------------------------------------------------------------------ hiệu ứng chiêu mẫu
def tint(c, k): return tuple(int(v * k + 255 * (1 - k)) for v in c)
def f_zone(n, S, col, edge, spin=0.0):  # vòng cảnh báo / vùng
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); c = S / 2 * SS; r = (S / 2 - 4 + 2 * math.sin(i / n * math.tau)) * SS
        d.ellipse([c - r, c - r, c + r, c + r], fill=rgba(col, 42), outline=rgba(edge, 210), width=int(2 * SS))
        for k in range(14):
            a0 = math.tau * k / 14 + i * 0.07 + spin
            d.arc([c - r * 0.8, c - r * 0.8, c + r * 0.8, c + r * 0.8], math.degrees(a0), math.degrees(a0 + 0.13), fill=rgba(edge, 160), width=int(2 * SS))
        out.append(done(im, S, S))
    return strip(out)
def f_burst(n, S, col, edge):  # nổ vòng
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); c = S / 2 * SS; u = i / (n - 1)
        if i < 2: rr = (S * 0.17 - i * 6) * SS; d.ellipse([c - rr, c - rr, c + rr, c + rr], fill=rgba((255, 255, 255), 230))
        r = (S * 0.07 + S * 0.42 * u ** 0.6) * SS
        d.ellipse([c - r, c - r, c + r, c + r], outline=rgba(edge, 255 * (1 - u * 0.85)), width=int(max(1, 8 * (1 - u) + 1) * SS))
        for k in range(10):
            a = math.tau * k / 10 + 0.15; r0 = (S * 0.05 + S * 0.34 * u) * SS; ln = (S * 0.09 - S * 0.04 * u) * SS
            d.polygon([(c + math.cos(a) * r0, c + math.sin(a) * r0), (c + math.cos(a + .18) * (r0 + ln / 2), c + math.sin(a + .18) * (r0 + ln / 2)),
                       (c + math.cos(a) * (r0 + ln), c + math.sin(a) * (r0 + ln)), (c + math.cos(a - .18) * (r0 + ln / 2), c + math.sin(a - .18) * (r0 + ln / 2))], fill=rgba(col, 255 * (1 - u * .8)))
        out.append(done(im, S, S))
    return strip(out)
def f_orb(n, S, col, core):  # đạn tròn có đuôi
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); cy = S / 2; tail = 10 + (i % 2) * 3
        d.polygon([((S / 2 - tail) * SS, cy * SS), ((S / 2) * SS, (cy - 5) * SS), ((S / 2 + 4) * SS, cy * SS), ((S / 2) * SS, (cy + 5) * SS)], fill=rgba(col, 170))
        d.ellipse([(S / 2 - 2) * SS, (cy - 5) * SS, (S / 2 + 10) * SS, (cy + 5) * SS], fill=rgba(col, 255)); d.ellipse([(S / 2) * SS, (cy - 3) * SS, (S / 2 + 7) * SS, (cy + 3) * SS], fill=rgba(core, 255))
        out.append(done(im, S, S))
    return strip(out)
def f_claw(n, S, col, core):  # ba vệt cào chéo
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); u = (i + 1) / n; fade = 1.0 if i < n - 2 else 0.5
        for k in (-1, 0, 1):
            x0 = S * 0.28 + k * S * 0.17; y0 = S * 0.18; ln = S * 0.62 * min(1.0, u * 1.5)
            d.line([x0 * SS, y0 * SS, (x0 + ln * 0.45) * SS, (y0 + ln) * SS], fill=rgba(col, 235 * fade), width=int(4.5 * SS * (1 - 0.3 * u)))
            d.line([x0 * SS, y0 * SS, (x0 + ln * 0.45) * SS, (y0 + ln) * SS], fill=rgba(core, 255 * fade), width=int(1.8 * SS))
        out.append(done(im, S, S))
    return strip(out)
def f_hit(n, S, col):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); u = i / (n - 1); c = S / 2 * SS
        if i < 2: rr = (10 - i * 3) * SS; d.ellipse([c - rr, c - rr, c + rr, c + rr], fill=rgba((255, 255, 255), 220))
        for k in range(8):
            a = math.tau * k / 8 + 0.3; r0 = (4 + 14 * u) * SS; r1 = (9 + 15 * u) * SS
            d.line([c + math.cos(a) * r0, c + math.sin(a) * r0, c + math.cos(a) * r1, c + math.sin(a) * r1], fill=rgba(col, 255 * (1 - u * .8)), width=max(1, int((3 - 2 * u) * SS)))
        out.append(done(im, S, S))
    return strip(out)
def f_band(n, W, H, col, core):  # dải nằm ngang cho warn_line / beam (khung vuông, game kéo giãn)
    out = []
    for i in range(n):
        im = new(W, H); d = ImageDraw.Draw(im)
        for x in range(W * SS):
            ph = math.sin((x / SS) / W * math.tau * 2 - i * math.pi / 2) * 0.5 + 0.5
            cy = H / 2 * SS; hh = (H * 0.42 + 2 * ph) * SS
            d.line([x, cy - hh, x, cy + hh], fill=rgba(col, 60 + 50 * ph)); d.line([x, cy - hh, x, cy - hh + SS * 2], fill=rgba(core, 200)); d.line([x, cy + hh - SS * 2, x, cy + hh], fill=rgba(core, 200))
        out.append(done(im, W, H))
    return strip(out)
def f_swirl(n, S, col, core):
    out = []
    for i in range(n):
        im = new(S, S); d = ImageDraw.Draw(im); u = i / (n - 1)
        for k in range(3):
            a0 = math.tau * k / 3 + i * 0.9
            d.polygon([(x * SS, y * SS) for x, y in poly_arc(S / 2, S / 2, S * 0.3 + S * 0.1 * u, a0, a0 + 2.0, 7 * (1 - 0.5 * u))], fill=rgba(col, 220 * (1 - u * .6)))
        out.append(done(im, S, S))
    return strip(out)

def save(im, rel):
    p = os.path.join(HERE, "examples", rel + ".png"); os.makedirs(os.path.dirname(p), exist_ok=True); im.save(p); return im

if __name__ == "__main__":
    template(6, 32, 48, 4, os.path.join(HERE, "template_4dir_32x48.png"))
    template(6, 64, 64, 4, os.path.join(HERE, "template_4dir_64x64.png"))
    template(6, 48, 48, 1, os.path.join(HERE, "template_1row_48x48.png"))
    wolf = {
        "monsters/wolf": None,
        "monsters/wolf_attack": wolf_sheet("attack", 5),
        "monsters/wolf_hurt": wolf_sheet("hurt", 3),
    }
    # sheet chính: 4 hàng x 4 cột (cột 0 đứng, 0..3 chu kỳ đi)
    main = grid([strip([wolf_frame(dr, i / 4, "walk") for i in range(4)]) for dr in range(4)])
    save(main, "monsters/wolf"); save(wolf["monsters/wolf_attack"], "monsters/wolf_attack"); save(wolf["monsters/wolf_hurt"], "monsters/wolf_hurt")
    die = strip([wolf_frame(1, 0, "die", i / 5) for i in range(6)])  # MỘT hàng: dùng cho mọi hướng, hướng trái được lật
    save(die, "monsters/wolf_die")
    RED, RED2, GRN, GRN2, GOLD, GOLD2, BLU, BLU2 = (255, 96, 70), (255, 190, 160), (110, 220, 110), (210, 255, 200), (255, 200, 70), (255, 245, 190), (120, 170, 255), (220, 235, 255)
    fx = {
        "effects/monster_skills/king_slam/warn": f_zone(4, 128, RED, RED2), "effects/monster_skills/king_slam/area": f_burst(8, 128, GRN, GRN2),
        "effects/monster_skills/king_slam/hit": f_hit(5, 48, GRN2),
        "effects/monster_skills/king_spit/projectile": f_orb(4, 32, GRN, GRN2), "effects/monster_skills/king_spit/hit": f_hit(5, 48, GRN),
        "effects/monster_skills/chief_charge/warn_line": f_band(4, 32, 32, RED, RED2), "effects/monster_skills/chief_charge/beam": f_band(4, 32, 32, GOLD, GOLD2),
        "effects/pet_skills/bite/slash": f_claw(6, 64, GOLD, GOLD2), "effects/pet_skills/bite/hit": f_hit(5, 48, GOLD),
        "effects/pet_skills/rend/area": f_swirl(8, 128, GOLD, GOLD2),
        "effects/npc_skills/guard_whirl/area": f_swirl(8, 128, BLU, BLU2), "effects/npc_skills/guard_slash/slash": f_claw(6, 64, BLU, BLU2),
        "effects/attacks/wolf/slash": f_claw(5, 48, RED, RED2), "effects/attacks/pet_wolf/slash": f_claw(5, 48, GOLD, GOLD2),
    }
    for rel, im in fx.items(): save(im, rel)

    # ---- GIF xem thử
    cells = [("monsters/wolf (4 huong)", main, 32, 32, 4, 8, 2, True), ("wolf_attack", wolf["monsters/wolf_attack"], 32, 32, 5, 10, 2, True),
             ("wolf_hurt", wolf["monsters/wolf_hurt"], 32, 32, 3, 8, 2, True), ("wolf_die (1 hang)", die, 32, 32, 6, 8, 3, False),
             ("monster_skills/king_slam/area", fx["effects/monster_skills/king_slam/area"], 128, 128, 8, 12, 1, False),
             ("pet_skills/bite/slash", fx["effects/pet_skills/bite/slash"], 64, 64, 6, 12, 2, False),
             ("monster_skills/king_spit/projectile", fx["effects/monster_skills/king_spit/projectile"], 32, 32, 4, 12, 3, False),
             ("npc_skills/guard_whirl/area", fx["effects/npc_skills/guard_whirl/area"], 128, 128, 8, 12, 1, False)]
    CW, CH = 300, 170; cols = 4
    font = ImageFont.load_default(); gif = []
    for t in range(60):
        sec = t / 30
        sheet = Image.new("RGBA", (CW * cols, CH * 2), (34, 38, 46, 255)); dd = ImageDraw.Draw(sheet)
        for idx, (label, im, fw, fh, n, fps, z, four) in enumerate(cells):
            cx0, cy0 = (idx % cols) * CW, (idx // cols) * CH
            fi = int(sec * fps) % n; sw = 1 if four else 0
            if four:
                for dr in range(4):
                    fr = im.crop((fi * fw, dr * fh, fi * fw + fw, dr * fh + fh)).resize((fw * z, fh * z), Image.NEAREST)
                    sheet.alpha_composite(fr, (cx0 + 8 + dr * (fw * z + 6), cy0 + 30))
            else:
                fr = im.crop((fi * fw, 0, fi * fw + fw, fh))
                zz = z if fw < 100 else 1; fr = fr.resize((int(fw * zz * (0.9 if fw >= 100 else 1)), int(fh * zz * (0.9 if fw >= 100 else 1))), Image.NEAREST)
                sheet.alpha_composite(fr, (cx0 + (CW - fr.width) // 2, cy0 + (CH - 20 - fr.height) // 2))
            dd.text((cx0 + 8, cy0 + CH - 16), label, fill=(200, 205, 215, 255), font=font)
        gif.append(sheet.convert("P", palette=Image.ADAPTIVE))
    gif[0].save(os.path.join(HERE, "examples_preview.gif"), save_all=True, append_images=gif[1:], duration=33, loop=0, disposal=2)
    print("đã tạo mẫu sprite sheet, hiệu ứng chiêu, 3 khung vẽ, examples_preview.gif")
