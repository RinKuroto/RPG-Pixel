#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Vẽ sprite sheet hiệu ứng hoạt ảnh cho các TRẠNG THÁI trên quái — art vector bằng code, chỉ dùng thư viện chuẩn
(không cần Pillow).

Kết quả: assets/effects/status_fx/<id>/<giai đoạn>.png  (dải khung xếp ngang, khung vuông, nền trong suốt)
  body.png   lặp liên tục, bám theo quái: cháy, bỏng lạnh, trúng độc, choáng, đóng băng, trói, thiêu đốt, làm chậm,
             đánh dấu gai, DoT chung
  burst.png  phát một lần lúc bung gai nhọn

Chỉnh màu / số khung / tốc độ / kích thước / vị trí trong config.json -> "status_anim" (xem scripts/entities/status_fx.gd).
Chạy lại script sẽ ghi đè các file đã tạo. Xem thử ảnh chạy: mở tools/anim_preview.html rồi kéo PNG vào.
"""
import math
import os
import random
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "effects", "status_fx")
TAU = math.tau


def C(h):
    """Màu '#rrggbb' -> (r, g, b) trong khoảng 0..1."""
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


# ------------------------------------------------------------------ khung vẽ vector (siêu lấy mẫu rồi thu nhỏ)
class Canvas:
    def __init__(self, w, h, ss=4):
        self.w, self.h, self.ss = w, h, ss
        self.W, self.H = w * ss, h * ss
        self.px = [0.0] * (self.W * self.H * 4)

    def _blend(self, x, y, r, g, b, a, add):
        if x < 0 or y < 0 or x >= self.W or y >= self.H or a <= 0.0:
            return
        i = (y * self.W + x) * 4
        px = self.px
        if add:
            px[i] = min(1.0, px[i] + r * a)
            px[i + 1] = min(1.0, px[i + 1] + g * a)
            px[i + 2] = min(1.0, px[i + 2] + b * a)
            px[i + 3] = min(1.0, px[i + 3] + a)
            return
        pa = px[i + 3]
        na = a + pa * (1.0 - a)
        if na <= 0.0:
            return
        k = pa * (1.0 - a)
        px[i] = (r * a + px[i] * k) / na
        px[i + 1] = (g * a + px[i + 1] * k) / na
        px[i + 2] = (b * a + px[i + 2] * k) / na
        px[i + 3] = na

    def poly(self, pts, col, alpha=1.0, add=False):
        """Tô đa giác (pts theo toạ độ khung, không nhân ss)."""
        ss = self.ss
        P = [(x * ss, y * ss) for x, y in pts]
        if len(P) < 3:
            return
        ys = [p[1] for p in P]
        y0 = max(0, int(math.floor(min(ys))))
        y1 = min(self.H - 1, int(math.ceil(max(ys))))
        n = len(P)
        r, g, b = col
        for y in range(y0, y1 + 1):
            yc = y + 0.5
            xs = []
            for i in range(n):
                x1, ya = P[i]
                x2, yb = P[(i + 1) % n]
                if (ya <= yc < yb) or (yb <= yc < ya):
                    xs.append(x1 + (yc - ya) * (x2 - x1) / (yb - ya))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                xa = max(0, int(math.ceil(xs[k] - 0.5)))
                xb = min(self.W - 1, int(math.floor(xs[k + 1] - 0.5)))
                for x in range(xa, xb + 1):
                    self._blend(x, y, r, g, b, alpha, add)

    def stroke(self, pts, w, col, alpha=1.0, closed=True, add=False):
        """Viền đa giác / đường gấp khúc dày w."""
        n = len(pts)
        m = n if closed else n - 1
        for i in range(m):
            x1, y1 = pts[i]
            x2, y2 = pts[(i + 1) % n]
            self.poly(line_poly(x1, y1, x2, y2, w), col, alpha, add)

    def glow(self, cx, cy, rad, col, alpha=1.0, add=True):
        """Quầng sáng tròn mờ dần ra mép."""
        ss = self.ss
        cx *= ss
        cy *= ss
        rad *= ss
        x0 = max(0, int(cx - rad))
        x1 = min(self.W - 1, int(cx + rad))
        y0 = max(0, int(cy - rad))
        y1 = min(self.H - 1, int(cy + rad))
        r, g, b = col
        for y in range(y0, y1 + 1):
            dy = y + 0.5 - cy
            for x in range(x0, x1 + 1):
                dx = x + 0.5 - cx
                d = math.sqrt(dx * dx + dy * dy) / rad
                if d >= 1.0:
                    continue
                self._blend(x, y, r, g, b, (1.0 - d) ** 2 * alpha, add)

    def png(self):
        """Các dòng ảnh RGBA 8-bit (mỗi dòng mở đầu bằng byte lọc 0), đã thu nhỏ về cỡ khung."""
        ss = self.ss
        W = self.W
        px = self.px
        n = float(ss * ss)
        rows = bytearray()
        for y in range(self.h):
            rows.append(0)
            for x in range(self.w):
                r = g = b = a = 0.0
                for dy in range(ss):
                    base = ((y * ss + dy) * W + x * ss) * 4
                    for dx in range(ss):
                        i = base + dx * 4
                        pa = px[i + 3]
                        if pa > 0.0:
                            r += px[i] * pa
                            g += px[i + 1] * pa
                            b += px[i + 2] * pa
                            a += pa
                if a > 0.0:
                    r /= a
                    g /= a
                    b /= a
                rows += bytes((
                    int(max(0.0, min(1.0, r)) * 255.0 + 0.5),
                    int(max(0.0, min(1.0, g)) * 255.0 + 0.5),
                    int(max(0.0, min(1.0, b)) * 255.0 + 0.5),
                    int(max(0.0, min(1.0, a / n)) * 255.0 + 0.5),
                ))
        return bytes(rows)


# ------------------------------------------------------------------ hình cơ bản
def circle(cx, cy, r, n=26, ry=None):
    ry = r if ry is None else ry
    return [(cx + math.cos(TAU * i / n) * r, cy + math.sin(TAU * i / n) * ry) for i in range(n)]


def ring(cx, cy, r, w, a0=0.0, a1=TAU, steps=36, ry=None):
    ry = r if ry is None else ry
    outer, inner = [], []
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        outer.append((cx + math.cos(a) * (r + w * 0.5), cy + math.sin(a) * (ry + w * 0.5)))
        inner.append((cx + math.cos(a) * (r - w * 0.5), cy + math.sin(a) * (ry - w * 0.5)))
    return outer + inner[::-1]


def star(cx, cy, ro, ri, n=5, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        a = rot + TAU * i / (n * 2)
        r = ro if i % 2 == 0 else ri
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def bez(p0, p1, p2, n=10):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1.0 - t
        out.append((u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
                    u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]))
    return out


def line_poly(x1, y1, x2, y2, w):
    dx, dy = x2 - x1, y2 - y1
    L = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / L * w * 0.5, dx / L * w * 0.5
    return [(x1 + nx, y1 + ny), (x2 + nx, y2 + ny), (x2 - nx, y2 - ny), (x1 - nx, y1 - ny)]


def spike(cx, cy, a, r0, r1, w):
    """Gai nhọn: đáy rộng w ở bán kính r0, mũi nhọn ở r1, hướng a."""
    nx, ny = -math.sin(a), math.cos(a)
    bx, by = cx + math.cos(a) * r0, cy + math.sin(a) * r0
    tx, ty = cx + math.cos(a) * r1, cy + math.sin(a) * r1
    return [(bx + nx * w * 0.5, by + ny * w * 0.5), (tx, ty), (bx - nx * w * 0.5, by - ny * w * 0.5)]


def flame(cv, x, y, w, h, sway, col, alpha=1.0):
    """Một ngọn lửa: đáy rộng w ở (x, y), mũi nhọn lệch sway ở độ cao h."""
    tip = (x + sway, y - h)
    left = bez((x - w * 0.5, y), (x - w * 0.62, y - h * 0.55), tip, 10)
    right = bez((x + w * 0.5, y), (x + w * 0.62, y - h * 0.55), tip, 10)
    cv.poly(left + right[::-1][1:-1], col, alpha)


def jagged(p0, p1, segs, amp, seed):
    """Đường gấp khúc ngoằn ngoèo (tia điện) từ p0 tới p1, lệch ngẫu nhiên theo seed."""
    rnd = random.Random(seed)
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / L, dx / L
    pts = [p0]
    for i in range(1, segs):
        t = i / segs
        off = rnd.uniform(-amp, amp) * (1.0 - abs(t - 0.5) * 0.7)
        pts.append((p0[0] + dx * t + nx * off, p0[1] + dy * t + ny * off))
    pts.append(p1)
    return pts


def snowflake(cv, x, y, r, col, alpha, rot=0.0):
    for k in range(3):
        a = rot + math.pi * k / 3.0
        dx, dy = math.cos(a) * r, math.sin(a) * r
        cv.poly(line_poly(x - dx, y - dy, x + dx, y + dy, max(0.9, r * 0.24)), col, alpha)
    cv.poly(circle(x, y, r * 0.3, 10), col, alpha)


# ------------------------------------------------------------------ từng hiệu ứng trạng thái
def fx_burn(n=6, S=48):
    """Cháy: ba ngọn lửa bập bùng, lõi vàng sáng."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        cv.glow(S / 2, S * 0.66, 19, C("#ff5a1e"), 0.30, add=True)
        for k in range(3):
            x = S / 2 + (k - 1) * 8.5 + math.sin((u + k * 0.37) * TAU) * 1.8
            h = 20 + 6 * math.sin((u + k * 0.5) * TAU)
            w = 9.0 - k * 1.2
            y0 = S * 0.74 - k * 2.0
            sway = math.sin((u + k * 0.25) * TAU) * 3.2
            flame(cv, x, y0, w, h, sway, C("#ff5a1e"), 0.90)
            flame(cv, x, y0 - 1.0, w * 0.58, h * 0.72, sway * 0.8, C("#ffb347"), 0.95)
            flame(cv, x, y0 - 2.0, w * 0.30, h * 0.45, sway * 0.6, C("#fff2a8"), 1.0)
        frames.append(cv)
    return frames


def fx_poison(n=6, S=48):
    """Trúng độc: bong bóng xanh nổi lên, có quầng khí độc dưới chân."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        cv.glow(S / 2, S * 0.70, 17, C("#3fa62e"), 0.26, add=True)
        for k in range(5):
            ph = (u + k / 5.0) % 1.0
            x = S / 2 + math.sin((k * 1.7 + ph * 2.0) * TAU) * 8.0
            y = S * 0.76 - ph * 26.0
            r = 4.0 * (1.0 - ph * 0.55) + 1.2
            a = 0.15 + (1.0 - ph) * 0.85
            cv.poly(circle(x, y, r), C("#7bd44a"), a * 0.92)
            cv.poly(circle(x - r * 0.30, y - r * 0.30, r * 0.34, 12), C("#d6ffb0"), a * 0.95)
            cv.stroke(circle(x, y, r), 1.0, C("#2f7a22"), a * 0.85)
        frames.append(cv)
    return frames


def fx_chill(n=6, S=48):
    """Bỏng lạnh: bông tuyết nhỏ trôi xuống, quầng xanh băng."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        cv.glow(S / 2, S * 0.5, 21, C("#6fc8ff"), 0.22, add=True)
        cv.poly(ring(S / 2, S * 0.5, 17, 1.6, ry=19), C("#bfeaff"), 0.35)
        for k in range(6):
            ph = (u + k / 6.0) % 1.0
            x = S / 2 + math.sin((k * 1.3 + ph * 1.6) * TAU) * 11.0
            y = S * 0.20 + ph * 26.0
            r = 3.4 * (1.0 - ph * 0.35)
            snowflake(cv, x, y, r, C("#e6f8ff"), 0.55 + 0.4 * (1.0 - ph), rot=ph * 2.0 + k)
        frames.append(cv)
    return frames


def fx_freeze(n=4, S=48):
    """Đóng băng: vỏ băng lục giác trong suốt, viền sáng, ánh lấp lánh."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        pulse = 0.5 + 0.5 * math.sin(u * TAU)
        cx = cy = S / 2
        hexp = [(cx + math.cos(math.pi / 6 + TAU * k / 6) * 16.5, cy + math.sin(math.pi / 6 + TAU * k / 6) * 18.5) for k in range(6)]
        cv.poly(hexp, C("#8fd8ff"), 0.28 + 0.10 * pulse)
        cv.stroke(hexp, 1.8, C("#e6f8ff"), 0.80 + 0.15 * pulse)
        for k in range(6):
            a = math.pi / 6 + TAU * k / 6
            cv.poly(line_poly(cx, cy, cx + math.cos(a) * 14.0, cy + math.sin(a) * 16.0, 1.0), C("#d0f0ff"), 0.30 + 0.25 * pulse)
        cv.glow(cx - 6, cy - 8, 7, C("#ffffff"), 0.30 + 0.35 * pulse, add=True)
        frames.append(cv)
    return frames


def fx_stun(n=4, S=48):
    """Choáng: ba ngôi sao vàng xoay vòng trên đầu."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        cx, cy = S / 2, S * 0.28
        for k in range(3):
            a = u * TAU + TAU * k / 3.0
            x = cx + math.cos(a) * 13.0
            y = cy + math.sin(a) * 4.5
            s = 5.0 + 1.4 * math.sin(a)
            cv.poly(star(x, y, s, s * 0.45, 5, rot=a * 0.6), C("#ffe066"), 0.95)
            cv.poly(star(x, y, s * 0.55, s * 0.26, 5, rot=a * 0.6), C("#fff8cc"), 0.95)
        frames.append(cv)
    return frames


def fx_root(n=4, S=48):
    """Trói chân: dây leo xanh quấn quanh chân."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        pulse = 0.5 + 0.5 * math.sin(u * TAU)
        cx, cy = S / 2, S * 0.68
        for k in range(2):
            a0 = -0.35 + k * 0.5
            pts = bez((cx - 16, cy + 2 - k * 4), (cx, cy - 9 - k * 3 + pulse * 1.5), (cx + 16, cy + 2 - k * 4), 12)
            cv.stroke(pts, 3.0, C("#2f7a22"), 0.9)
            cv.stroke(pts, 1.4, C("#7bd44a"), 0.9)
        for k in range(3):
            lx = cx - 10 + k * 10
            ly = cy - 6 - (k % 2) * 3
            cv.poly([(lx, ly), (lx + 4.5, ly - 3.2), (lx + 6.5, ly + 0.6), (lx + 2.0, ly + 2.4)], C("#7bd44a"), 0.95)
        frames.append(cv)
    return frames


def fx_weaken(n=4, S=48):
    """Thiêu đốt (giảm sát thương): mũi tên chĩa xuống màu lửa, tro bay lên."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        pulse = 0.5 + 0.5 * math.sin(u * TAU)
        cx = S / 2
        for k in range(3):
            y = S * 0.30 + k * 7.0 + pulse * 2.0
            w = 9.0 - k * 1.2
            cv.poly([(cx - w, y), (cx, y + 5.0), (cx + w, y), (cx + w * 0.45, y), (cx, y + 2.2), (cx - w * 0.45, y)], C("#ff8a3c"), 0.55 + 0.35 * (1.0 - k / 3.0))
        for k in range(4):
            ph = (u + k / 4.0) % 1.0
            x = cx + (k - 1.5) * 6.0
            y = S * 0.74 - ph * 14.0
            cv.poly(circle(x, y, 1.4, 8), C("#c05a2a"), 0.8 * (1.0 - ph))
        frames.append(cv)
    return frames


def fx_slow(n=4, S=48):
    """Làm chậm: vòng đồng hồ xanh, kim quay chậm."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        cx = cy = S / 2
        cv.poly(ring(cx, cy, 17, 2.2, ry=19), C("#6fb6ff"), 0.75)
        for k in range(8):
            a = TAU * k / 8.0
            r0, r1 = 13.5, 16.0
            cv.poly(line_poly(cx + math.cos(a) * r0, cy + math.sin(a) * r0 * 1.1, cx + math.cos(a) * r1, cy + math.sin(a) * r1 * 1.1, 1.4), C("#cfe8ff"), 0.8)
        a = -math.pi / 2 + u * TAU
        cv.poly(line_poly(cx, cy, cx + math.cos(a) * 10.0, cy + math.sin(a) * 11.0, 2.2), C("#e6f4ff"), 0.95)
        cv.poly(circle(cx, cy, 2.2, 10), C("#e6f4ff"), 0.95)
        frames.append(cv)
    return frames


def fx_dot(n=6, S=48):
    """DoT chung (mất % HP tối đa): giọt đỏ tím rơi xuống."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        cv.glow(S / 2, S * 0.55, 16, C("#c0285a"), 0.22, add=True)
        for k in range(5):
            ph = (u + k / 5.0) % 1.0
            x = S / 2 + math.sin((k * 1.9 + ph * 1.4) * TAU) * 9.0
            y = S * 0.22 + ph * 24.0
            r = 3.2 * (1.0 - ph * 0.3)
            cv.poly([(x, y - r * 1.8), (x + r, y + r * 0.4), (x, y + r * 1.4), (x - r, y + r * 0.4)], C("#ff6a8a"), 0.55 + 0.4 * (1.0 - ph))
            cv.poly(circle(x - r * 0.3, y + r * 0.2, r * 0.3, 8), C("#ffd0dc"), 0.9 * (1.0 - ph))
        frames.append(cv)
    return frames


def fx_mark(n=4, S=48):
    """Đánh dấu gai: ấn ký xanh có bốn gai nhọn, nhấp nháy chờ bung."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        pulse = 0.5 + 0.5 * math.sin(u * TAU)
        cx = cy = S / 2
        cv.glow(cx, cy, 18, C("#66bb6a"), 0.20 + 0.15 * pulse, add=True)
        cv.poly(ring(cx, cy, 12.0 + pulse * 1.2, 2.0), C("#b6f0a0"), 0.75 + 0.25 * pulse)
        for k in range(4):
            a = TAU * k / 4.0 + math.pi / 4.0
            cv.poly(spike(cx, cy, a, 11.0, 18.0 + pulse * 2.0, 4.2), C("#66bb6a"), 0.95)
            cv.poly(spike(cx, cy, a, 12.0, 16.0 + pulse * 2.0, 1.6), C("#e6ffd0"), 0.95)
        cv.poly(circle(cx, cy, 3.4 + pulse * 0.8, 14), C("#d6ffb0"), 0.95)
        frames.append(cv)
    return frames


def fx_paralyze(n=6, S=64):
    """Tê liệt: tia điện giật ngoằn ngoèo bao quanh thân, tia lửa nhỏ bắn ra, quầng xanh tím."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / n
        cx, cy = S / 2, S / 2
        pulse = 0.5 + 0.5 * math.sin(u * TAU)
        cv.glow(cx, cy, 26, C("#7a5cff"), 0.30 + 0.16 * pulse, add=True)
        # vòng điện mờ bao quanh người
        cv.poly(ring(cx, cy, 21.0, 2.0, ry=23.0), C("#9fd8ff"), 0.45 + 0.30 * pulse)
        # 4 tia điện lớn vòng quanh thân, mỗi khung đổi hình
        for k in range(4):
            a0 = u * TAU + TAU * k / 4.0
            a1 = a0 + 0.95 + 0.25 * math.sin((u + k * 0.3) * TAU)
            r0, r1 = 19.0, 22.0
            p0 = (cx + math.cos(a0) * r0, cy + math.sin(a0) * r0 * 1.05)
            p1 = (cx + math.cos(a1) * r1, cy + math.sin(a1) * r1 * 1.05)
            pts = jagged(p0, p1, 5, 5.5, seed=i * 17 + k * 31)
            cv.stroke(pts, 3.6, C("#6f8cff"), 0.70 + 0.30 * pulse, closed=False, add=True)
            cv.stroke(pts, 1.8, C("#eaf6ff"), 0.95 + 0.05 * pulse, closed=False, add=True)
        # 2 tia ngắn bắn ra ngoài
        for k in range(2):
            a = u * TAU * 1.0 + 1.1 + k * 2.4
            p0 = (cx + math.cos(a) * 14.0, cy + math.sin(a) * 15.0)
            p1 = (cx + math.cos(a) * (27.0 + 3.0 * pulse), cy + math.sin(a) * (28.0 + 3.0 * pulse))
            pts = jagged(p0, p1, 4, 4.0, seed=i * 53 + k * 11 + 7)
            cv.stroke(pts, 2.4, C("#8aa4ff"), 0.50 + 0.35 * pulse, closed=False, add=True)
            cv.stroke(pts, 1.1, C("#ffffff"), 0.80 + 0.20 * pulse, closed=False, add=True)
        # tia lửa nhỏ nhấp nháy
        for k in range(5):
            a = TAU * k / 5.0 + u * TAU * 0.5
            rr = 24.0 + 3.0 * math.sin((u + k * 0.2) * TAU)
            x = cx + math.cos(a) * rr
            y = cy + math.sin(a) * rr * 1.05
            s = 2.2 + 1.4 * (0.5 + 0.5 * math.sin((u * 2.0 + k * 0.37) * TAU))
            cv.poly(star(x, y, s, s * 0.35, 4, rot=a), C("#fff6c8"), 0.75 + 0.25 * pulse, add=True)
        frames.append(cv)
    return frames


def fx_burst(n=6, S=64):
    """Bung gai nhọn: mười gai bắn toả ra từ tâm rồi mờ dần."""
    frames = []
    for i in range(n):
        cv = Canvas(S, S)
        u = i / (n - 1)
        cx = cy = S / 2
        if i == 0:
            cv.glow(cx, cy, 26, C("#d6ffb0"), 0.85, add=True)
        for k in range(10):
            a = TAU * k / 10.0 + 0.2
            r0 = 4.0 + 22.0 * u
            r1 = r0 + 16.0 * (1.0 - u * 0.55)
            w = 5.6 * (1.0 - u * 0.6)
            cv.poly(spike(cx, cy, a, r0, r1, w), C("#8fe07a"), 1.0 - u * 0.75)
            cv.poly(spike(cx, cy, a, r0, r0 + (r1 - r0) * 0.62, w * 0.42), C("#e6ffd0"), 1.0 - u * 0.65)
        if i <= 1:
            cv.poly(circle(cx, cy, 9.0 - i * 4.0, 20), C("#ffffff"), 0.75 - i * 0.35)
        frames.append(cv)
    return frames


# ------------------------------------------------------------------ ghi PNG
def write_png(path, w, h, rows):
    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(png)


def save(fx_id, stage, frames, S):
    d = os.path.join(OUT, fx_id)
    os.makedirs(d, exist_ok=True)
    # ghép các khung NẰM NGANG: mỗi dòng ảnh = dòng y của từng khung nối tiếp nhau
    per = [f.png() for f in frames]
    stride = 1 + S * 4
    rows = bytearray()
    for y in range(S):
        rows.append(0)  # một byte lọc 0 cho cả dòng ghép
        for p in per:
            rows += p[y * stride + 1:(y + 1) * stride]
    path = os.path.join(d, stage + ".png")
    write_png(path, S * len(frames), S, bytes(rows))
    print("  %-8s %-6s %2d khung %dx%d -> %s" % (fx_id, stage, len(frames), S * len(frames), S, os.path.relpath(path, ROOT)))


def main():
    print("Tạo sprite sheet hiệu ứng trạng thái -> assets/effects/status_fx/")
    save("burn", "body", fx_burn(), 48)
    save("poison", "body", fx_poison(), 48)
    save("chill", "body", fx_chill(), 48)
    save("freeze", "body", fx_freeze(), 48)
    save("stun", "body", fx_stun(), 48)
    save("root", "body", fx_root(), 48)
    save("weaken", "body", fx_weaken(), 48)
    save("slow", "body", fx_slow(), 48)
    save("dot", "body", fx_dot(), 48)
    save("mark", "body", fx_mark(), 48)
    save("paralyze", "body", fx_paralyze(), 64)
    save("burst", "burst", fx_burst(), 64)
    print("Xong. Mở tools/anim_preview.html và kéo PNG vào để xem chạy thử.")


if __name__ == "__main__":
    main()
