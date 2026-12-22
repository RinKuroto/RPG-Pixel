#!/usr/bin/env python3
"""Sinh PixelSpec cho sprite Đấu sĩ (32x48, 4 hướng x 4 khung) - vẽ bằng code, không dùng mô hình ảnh.
Chạy:  python3 gen_warrior.py  ->  warrior.pixelspec.json  (và preview_quick.png để xem nhanh)
Muốn đổi màu: sửa PALETTE. Muốn đổi hình dáng: sửa các hàm head_* / torso_* / legs_* bên dưới, hoặc sửa thẳng các hàng chữ
trong warrior.pixelspec.json (mỗi ký tự là một pixel, ký tự -> màu theo "palette")."""
import json, sys, os
W, H = 32, 48
PALETTE = {
    # da
    's': '#e8b98f', 'S': '#c4906a', 'h': '#f6d6b4',
    # tóc
    'r': '#5a3a20', 'R': '#80583a', 'q': '#33200f',
    # áo chiến (đỏ gạch)
    't': '#b0563c', 'T': '#85402c', 'y': '#d07a58',
    # giáp thép
    'm': '#b4bece', 'M': '#818ca2', 'n': '#566075', 'w': '#eef3fa',
    # quần
    'p': '#4d5470', 'P': '#373d54', 'o': '#6a7190',
    # da thuộc (đai, ủng, bao kiếm)
    'b': '#6a4527', 'B': '#43291a', 'l': '#8f6339',
    # bao kiếm đỏ thẫm
    'c': '#9a2f3e', 'C': '#661c2a',
    # vàng (khoá đai, đốc kiếm)
    'g': '#ecbc3c', 'G': '#b8892a',
    # mắt, miệng
    'e': '#1c1620', 'u': '#a85c48',
    # màu viền (selout)
    'Z': '#6e3d2e', 'Q': '#1f1209', 'N': '#46190f', 'Y': '#262c3e', 'X': '#1d2030', 'V': '#21140b',
}
OUTLINE_MAP = {  # ô tô màu -> màu viền ngoài
    's': 'Z', 'S': 'Z', 'h': 'Z', 'r': 'Q', 'R': 'Q', 'q': 'Q', 't': 'N', 'T': 'N', 'y': 'N',
    'm': 'Y', 'M': 'Y', 'n': 'Y', 'w': 'Y', 'p': 'X', 'P': 'X', 'o': 'X',
    'b': 'V', 'B': 'V', 'l': 'V', 'g': 'V', 'G': 'V', 'c': 'N', 'C': 'N', 'e': 'Q', 'u': 'Z',
}

class Grid:
    def __init__(self): self.g = [['.'] * W for _ in range(H)]
    def p(self, x, y, c):
        if 0 <= x < W and 0 <= y < H: self.g[y][x] = c
    def r(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): self.p(x, y, c)
    def row(self, x, y, s):  # đặt chuỗi, '.' = bỏ qua
        for i, ch in enumerate(s):
            if ch != '.': self.p(x + i, y, ch)
    def line(self, x0, y0, x1, y1, c, w=1):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            x = round(x0 + (x1 - x0) * i / n); y = round(y0 + (y1 - y0) * i / n)
            for k in range(w): self.p(x + k, y, c)
    def rows(self): return [''.join(r) for r in self.g]

def mirror_x(c):  # lật theo trục giữa x=15.5
    return 31 - c

# ---------------------------------------------------------------- phần dùng chung
def pauldron(g, xl, dy, side):  # vai giáp thép; side 'L' (trái màn hình) hay 'R'
    sh = 'm' if side == 'L' else 'M'
    pts = {17: (8, 11), 18: (7, 11), 19: (7, 11), 20: (8, 10)}
    for y, (a, b) in pts.items():
        a2, b2 = (a, b) if side == 'L' else (31 - b, 31 - a)
        g.r(a2, y + dy, b2, y + dy, sh)
    if side == 'L':
        g.p(8, 17 + dy, 'w'); g.p(9, 17 + dy, 'w'); g.p(7, 18 + dy, 'w'); g.p(8, 18 + dy, 'w')
        g.r(11, 17 + dy, 11, 19 + dy, 'M')
        g.r(8, 20 + dy, 10, 20 + dy, 'n')
    else:
        g.p(23, 17 + dy, 'm'); g.p(22, 17 + dy, 'm')
        g.r(20, 17 + dy, 20, 19 + dy, 'n')
        g.r(21, 20 + dy, 23, 20 + dy, 'n')
        g.r(24, 18 + dy, 24, 19 + dy, 'n')

def boots_front(g, x0, top, bottom=46):
    g.r(x0, top, x0 + 4, bottom, 'b')
    g.r(x0, top, x0 + 4, top, 'l')              # miệng ủng sáng
    g.r(x0 + 4, top + 1, x0 + 4, bottom, 'B')   # mặt tối
    g.r(x0, bottom, x0 + 4, bottom, 'B')        # đế
    g.p(x0 + 1, top + 1, 'l'); g.p(x0 + 1, top + 2, 'l')

def leg_front(g, x0, top, boot_top, side):
    # ống quần rộng 4 (x0..x0+3), ủng rộng 5 (x0-1..x0+3)
    g.r(x0, top, x0 + 3, boot_top - 1, 'p')
    g.r(x0, top, x0, boot_top - 1, 'o')
    g.r(x0 + 3, top, x0 + 3, boot_top - 1, 'P')
    boots_front(g, x0 - 1, boot_top)

# ---------------------------------------------------------------- HƯỚNG XUỐNG (mặt trước)
def head_front(g, dy):
    g.r(11, 7 + dy, 20, 14 + dy, 's'); g.r(12, 15 + dy, 19, 15 + dy, 's')
    g.r(20, 8 + dy, 20, 14 + dy, 'S'); g.r(12, 15 + dy, 19, 15 + dy, 'S')
    g.r(12, 3 + dy, 19, 3 + dy, 'r'); g.r(11, 4 + dy, 20, 4 + dy, 'r'); g.r(10, 5 + dy, 21, 6 + dy, 'r')
    g.r(10, 7 + dy, 11, 9 + dy, 'r'); g.r(20, 7 + dy, 21, 9 + dy, 'r')
    g.r(12, 7 + dy, 17, 7 + dy, 'r'); g.r(12, 8 + dy, 13, 8 + dy, 'r'); g.p(14, 8 + dy, 'r')
    for x, y in ((13, 4), (14, 4), (15, 3), (12, 5), (13, 5), (16, 4)): g.p(x, y + dy, 'R')
    g.p(10, 10 + dy, 'S'); g.p(10, 11 + dy, 'S'); g.p(21, 10 + dy, 'S'); g.p(21, 11 + dy, 'S')
    for x in (12, 13, 14, 17, 18, 19): g.p(x, 9 + dy, 'q')
    for x in (13, 18):
        g.p(x, 10 + dy, 'e'); g.p(x, 11 + dy, 'e')
    g.p(16, 12 + dy, 'S'); g.p(15, 13 + dy, 'u'); g.p(16, 13 + dy, 'u')
    g.p(12, 12 + dy, 'h'); g.p(19, 12 + dy, 'h')

def torso_front(g, dy, arm_l, arm_r):
    # đốc kiếm sau vai (vai phải nhân vật = trái màn hình)
    g.r(7, 10 + dy, 8, 11 + dy, 'g'); g.r(7, 12 + dy, 8, 15 + dy, 'B'); g.p(7, 12 + dy, 'b'); g.p(7, 14 + dy, 'b')
    g.r(6, 16 + dy, 9, 16 + dy, 'g')
    # cổ + áo
    g.r(14, 16 + dy, 17, 16 + dy, 'S')
    g.r(11, 17 + dy, 20, 28 + dy, 't'); g.r(19, 17 + dy, 20, 28 + dy, 'T'); g.r(11, 18 + dy, 11, 24 + dy, 'y')
    g.r(14, 17 + dy, 17, 17 + dy, 's'); g.r(15, 18 + dy, 16, 18 + dy, 's')
    # giáp ngực
    g.row(13, 19 + dy, '......'.replace('.', 'm')); g.r(12, 20 + dy, 19, 24 + dy, 'm'); g.r(13, 25 + dy, 18, 25 + dy, 'm')
    g.r(18, 19 + dy, 19, 24 + dy, 'M'); g.r(18, 19 + dy, 18, 19 + dy, 'M'); g.r(13, 25 + dy, 18, 25 + dy, 'n')
    for x, y in ((13, 19), (13, 20), (13, 21), (14, 19), (12, 20), (12, 21)): g.p(x, y + dy, 'w')
    # dây đeo kiếm chéo ngực
    g.line(11, 17 + dy, 20, 26 + dy, 'B'); g.r(15, 21 + dy, 16, 22 + dy, 'g'); g.p(16, 22 + dy, 'G')
    # đai lưng + váy áo
    g.r(11, 26 + dy, 20, 27 + dy, 'b'); g.r(11, 27 + dy, 20, 27 + dy, 'B'); g.r(15, 26 + dy, 16, 27 + dy, 'g'); g.p(16, 27 + dy, 'G')
    g.r(11, 28 + dy, 20, 30 + dy, 't'); g.r(19, 28 + dy, 20, 30 + dy, 'T'); g.r(11, 30 + dy, 20, 30 + dy, 'T')
    # tay (arm_l / arm_r là độ lệch dọc của tay)
    for (xa, side, d) in ((8, 'L', arm_l), (21, 'R', arm_r)):
        sl = 't' if side == 'L' else 'T'
        g.r(xa, 21 + dy + d, xa + 2, 24 + dy + d, sl)
        g.r(xa, 25 + dy + d, xa + 2, 28 + dy + d, 'm' if side == 'L' else 'M')
        g.r(xa, 28 + dy + d, xa + 2, 28 + dy + d, 'n')
        g.r(xa, 29 + dy + d, xa + 2, 30 + dy + d, 's' if side == 'L' else 'S')
    pauldron(g, 0, dy, 'L'); pauldron(g, 0, dy, 'R')
    head_front(g, dy)

def front(bob, legs, arm_l, arm_r):
    g = Grid()
    top = 29 + bob
    # legs: 'stand' | 'L' (chân trái màn hình nhấc) | 'R'
    lift = 2
    lt, rt = 42, 42
    if legs == 'L': lt = 42 - lift
    if legs == 'R': rt = 42 - lift
    g.r(11, top, 20, top + 5, 'p'); g.r(19, top, 20, top + 5, 'P'); g.r(11, top, 11, top + 5, 'o')
    leg_front(g, 11, top + 6, lt, 'L'); leg_front(g, 17, top + 6, rt, 'R')
    torso_front(g, bob, arm_l, arm_r)
    return g

# ---------------------------------------------------------------- HƯỚNG LÊN (mặt sau)
def head_back(g, dy):
    g.r(12, 3 + dy, 19, 3 + dy, 'r'); g.r(11, 4 + dy, 20, 4 + dy, 'r'); g.r(10, 5 + dy, 21, 12 + dy, 'r')
    g.r(11, 13 + dy, 20, 13 + dy, 'q'); g.r(12, 14 + dy, 19, 14 + dy, 'q')
    g.r(14, 15 + dy, 17, 15 + dy, 'S')
    # ánh tóc và vệt chia
    for x, y in ((13, 4), (14, 4), (15, 3), (16, 3), (12, 5), (13, 5), (14, 5), (12, 6), (17, 5), (18, 5)): g.p(x, y + dy, 'R')
    g.line(15, 6 + dy, 15, 11 + dy, 'q'); g.line(16, 6 + dy, 16, 10 + dy, 'q')
    g.line(12, 8 + dy, 13, 11 + dy, 'q'); g.line(19, 8 + dy, 18, 11 + dy, 'q')
    g.r(10, 11 + dy, 10, 12 + dy, 'q'); g.r(21, 11 + dy, 21, 12 + dy, 'q')

def torso_back(g, dy, arm_l, arm_r):
    g.r(14, 16 + dy, 17, 16 + dy, 'S')
    g.r(11, 17 + dy, 20, 28 + dy, 't'); g.r(19, 17 + dy, 20, 28 + dy, 'T'); g.r(11, 18 + dy, 11, 24 + dy, 'y')
    # giáp lưng
    g.r(13, 19 + dy, 18, 19 + dy, 'm'); g.r(12, 20 + dy, 19, 24 + dy, 'm'); g.r(13, 25 + dy, 18, 25 + dy, 'n')
    g.r(18, 19 + dy, 19, 24 + dy, 'M')
    for x, y in ((13, 19), (13, 20), (13, 21), (12, 20)): g.p(x, y + dy, 'w')
    g.r(15, 20 + dy, 16, 25 + dy, 'M')  # sống lưng
    # bao kiếm chéo lưng: từ vai phải nhân vật (phải màn hình) xuống hông trái
    g.line(21, 15 + dy, 11, 29 + dy, 'C', 2); g.line(22, 15 + dy, 12, 29 + dy, 'c')
    for (bx, by) in ((20, 17), (17, 21), (14, 25)): g.line(bx, by + dy, bx + 2, by + dy - 1, 'g')
    g.p(11, 29 + dy, 'g'); g.p(12, 29 + dy, 'g')
    # đai + váy
    g.r(11, 26 + dy, 20, 27 + dy, 'b'); g.r(11, 27 + dy, 20, 27 + dy, 'B')
    g.r(11, 28 + dy, 20, 30 + dy, 't'); g.r(19, 28 + dy, 20, 30 + dy, 'T'); g.r(11, 30 + dy, 20, 30 + dy, 'T')
    # đốc kiếm trên vai phải màn hình
    g.r(22, 9 + dy, 23, 10 + dy, 'g'); g.r(22, 11 + dy, 23, 14 + dy, 'B'); g.p(22, 12 + dy, 'b'); g.p(22, 14 + dy, 'b')
    g.r(21, 15 + dy, 24, 15 + dy, 'g')
    for (xa, side, d) in ((8, 'L', arm_l), (21, 'R', arm_r)):
        sl = 't' if side == 'L' else 'T'
        g.r(xa, 21 + dy + d, xa + 2, 24 + dy + d, sl)
        g.r(xa, 25 + dy + d, xa + 2, 28 + dy + d, 'm' if side == 'L' else 'M')
        g.r(xa, 28 + dy + d, xa + 2, 28 + dy + d, 'n')
        g.r(xa, 29 + dy + d, xa + 2, 30 + dy + d, 's' if side == 'L' else 'S')
    pauldron(g, 0, dy, 'L'); pauldron(g, 0, dy, 'R')
    head_back(g, dy)

def back(bob, legs, arm_l, arm_r):
    g = Grid()
    top = 29 + bob
    lt, rt = 42, 42
    if legs == 'L': lt = 40
    if legs == 'R': rt = 40
    g.r(11, top, 20, top + 5, 'p'); g.r(19, top, 20, top + 5, 'P'); g.r(11, top, 11, top + 5, 'o')
    leg_front(g, 11, top + 6, lt, 'L'); leg_front(g, 17, top + 6, rt, 'R')
    torso_back(g, bob, arm_l, arm_r)
    return g

# ---------------------------------------------------------------- HƯỚNG PHẢI (nhìn nghiêng; hướng trái = lật)
def limb_slant(g, cx, y0, y1, sw, wdt, body, edge=None):
    for y in range(y0, y1 + 1):
        t = (y - y0) / max(1, (y1 - y0))
        x = cx + round(sw * t)
        g.r(x, y, x + wdt - 1, y, body)
        if edge: g.p(x + wdt - 1, y, edge)

def boot_side(g, x, top, bottom=46):  # mũi ủng hướng phải; x là cột trái của cổ ủng
    g.r(x, top, x + 4, bottom, 'b'); g.r(x + 5, top + 2, x + 6, bottom, 'b')
    g.r(x, top, x + 4, top, 'l'); g.r(x, bottom, x + 6, bottom, 'B'); g.r(x + 4, top + 1, x + 4, bottom - 1, 'B')
    g.p(x + 1, top + 1, 'l'); g.p(x + 6, top + 2, 'l')

def head_side(g, dy):
    g.r(14, 8 + dy, 20, 14 + dy, 's'); g.r(15, 15 + dy, 19, 15 + dy, 's'); g.p(21, 11 + dy, 's'); g.p(21, 12 + dy, 's')
    g.r(15, 15 + dy, 19, 15 + dy, 'S'); g.r(20, 13 + dy, 20, 14 + dy, 'S')
    g.r(12, 3 + dy, 19, 3 + dy, 'r'); g.r(11, 4 + dy, 20, 4 + dy, 'r'); g.r(10, 5 + dy, 21, 6 + dy, 'r')
    g.r(10, 7 + dy, 14, 10 + dy, 'r'); g.r(11, 11 + dy, 13, 11 + dy, 'q'); g.r(14, 7 + dy, 20, 7 + dy, 'r'); g.r(14, 8 + dy, 15, 8 + dy, 'r')
    g.r(10, 9 + dy, 11, 10 + dy, 'q')
    for x, y in ((13, 4), (14, 4), (15, 3), (12, 5), (13, 5), (16, 4)): g.p(x, y + dy, 'R')
    g.r(14, 10 + dy, 15, 12 + dy, 'S'); g.p(14, 11 + dy, 's')   # tai
    g.p(18, 10 + dy, 'e'); g.p(18, 11 + dy, 'e'); g.r(17, 9 + dy, 19, 9 + dy, 'q')
    g.p(20, 13 + dy, 'u'); g.p(19, 13 + dy, 'u'); g.p(19, 12 + dy, 'h')

def side(bob, legs, arm, torso_only=False):
    """legs: 'stand' | 'A' (chân gần bước tới) | 'B' (chân gần lùi ra sau); arm: độ vung của tay gần (-3, 0, 3)."""
    g = Grid()
    sw = {'stand': 0, 'A': 4, 'B': -4}[legs]
    top = 29 + bob
    # bao kiếm sau lưng + đốc (phía sau): đỏ thẫm, dải vàng, mũi bao vàng
    g.line(12, 16 + bob, 7, 33 + bob, 'C', 2); g.line(13, 16 + bob, 8, 33 + bob, 'c')
    for (bx, by) in ((12, 19), (11, 24), (9, 29)): g.r(bx - 1, by + bob, bx + 1, by + bob, 'g')
    g.p(7, 33 + bob, 'g'); g.p(8, 33 + bob, 'g')
    g.r(11, 9 + bob, 12, 10 + bob, 'g'); g.r(11, 11 + bob, 12, 14 + bob, 'B'); g.p(11, 12 + bob, 'b'); g.p(11, 14 + bob, 'b')
    g.r(10, 15 + bob, 13, 15 + bob, 'g')
    # tay xa (sau thân): tối màu
    limb_slant(g, 14, 21 + bob, 24 + bob, -arm, 3, 'T')
    limb_slant(g, 14 - arm, 25 + bob, 28 + bob, 0, 3, 'M')
    g.r(14 - arm, 28 + bob, 16 - arm, 28 + bob, 'n'); g.r(14 - arm, 29 + bob, 16 - arm, 30 + bob, 'S')
    fx = 14 - sw
    limb_slant(g, 14, top, 41, -sw, 5, 'P')
    boot_side(g, fx - 2 + 0, 42)
    for y in range(42, 47):  # tối hoá ủng xa
        for x in range(fx - 3, fx + 6):
            if 0 <= x < W and g.g[y][x] == 'b': g.g[y][x] = 'B'
            elif 0 <= x < W and g.g[y][x] == 'l': g.g[y][x] = 'b'
    # thân
    g.r(12, 17 + bob, 19, 28 + bob, 't'); g.r(12, 17 + bob, 13, 28 + bob, 'T'); g.r(18, 18 + bob, 18, 24 + bob, 'y')
    g.r(14, 16 + bob, 17, 16 + bob, 'S')
    g.r(13, 19 + bob, 19, 24 + bob, 'm'); g.r(13, 19 + bob, 14, 24 + bob, 'M'); g.r(14, 25 + bob, 19, 25 + bob, 'n')
    for x, y in ((18, 19), (17, 19), (18, 20), (19, 20)): g.p(x, y + bob, 'w')
    g.r(17, 21 + bob, 18, 22 + bob, 'g'); g.p(17, 22 + bob, 'G')
    g.r(12, 26 + bob, 19, 27 + bob, 'b'); g.r(12, 27 + bob, 19, 27 + bob, 'B'); g.r(18, 26 + bob, 19, 27 + bob, 'g')
    g.r(12, 28 + bob, 19, 30 + bob, 't'); g.r(12, 28 + bob, 13, 30 + bob, 'T'); g.r(12, 30 + bob, 19, 30 + bob, 'T')
    # chân gần (sáng)
    limb_slant(g, 14, top, 41, sw, 5, 'p', 'P')
    for y in range(top, 42): g.p(14 + round(sw * (y - top) / max(1, 41 - top)), y, 'o')
    boot_side(g, 14 + sw - 2 + 0, 42)
    # tay gần
    limb_slant(g, 14, 21 + bob, 24 + bob, arm, 3, 't')
    limb_slant(g, 14 + arm, 25 + bob, 28 + bob, 0, 3, 'm')
    ax = 14 + arm
    g.r(ax, 28 + bob, ax + 2, 28 + bob, 'n'); g.r(ax, 29 + bob, ax + 2, 30 + bob, 's')
    # vai gần
    g.r(13, 17 + bob, 18, 17 + bob, 'm'); g.r(12, 18 + bob, 18, 19 + bob, 'm'); g.r(13, 20 + bob, 17, 20 + bob, 'n')
    g.p(13, 17 + bob, 'w'); g.p(14, 17 + bob, 'w'); g.p(12, 18 + bob, 'w'); g.r(18, 18 + bob, 18, 19 + bob, 'M')
    head_side(g, bob)
    return g

# ---------------------------------------------------------------- lắp 16 khung
BOB = 1
def build():
    poses = {}
    # cột: 0 đứng, 1 bước A, 2 đứng, 3 bước B
    seq = [('stand', 0, 0, 0), ('A', BOB, 0, 0), ('stand', 0, 0, 0), ('B', BOB, 0, 0)]
    for d, fn in (('down', front), ('up', back)):
        poses[f'{d}_stand'] = fn(0, 'stand', 0, 0).rows()
        poses[f'{d}_1'] = fn(BOB, 'L', 1, -1).rows()
        poses[f'{d}_3'] = fn(BOB, 'R', -1, 1).rows()
    poses['right_stand'] = side(0, 'stand', 0).rows()
    poses['right_1'] = side(BOB, 'A', -3).rows()
    poses['right_3'] = side(BOB, 'B', 3).rows()
    return poses

def main(out_dir):
    poses = build()
    frames = []
    order = ['down', 'left', 'right', 'up']
    pose_of = {'down': 'down', 'up': 'up', 'right': 'right', 'left': 'right'}
    for d in order:
        for i in range(4):
            pn = f'{pose_of[d]}_stand' if i in (0, 2) else f'{pose_of[d]}_{i}'
            fr = {'name': f'{d}_{i}', 'layers': {'sprite': {'rows': pn}}}
            if d == 'left': fr['flip_x'] = True
            frames.append(fr)
    clips = {}
    for d in order:
        clips[f'walk_{d}'] = {'frames': [f'{d}_{i}' for i in range(4)], 'duration_ms': 125, 'loop': True}
        clips[f'idle_{d}'] = {'frames': [f'{d}_0'], 'duration_ms': 250, 'loop': True}
    spec = {
        'schema': 'codeart2d.pixelspec.v1', 'name': 'warrior', 'canvas': [W, H], 'anchor_px': [16, 47],
        'palette': PALETTE, 'outline': {'mode': 'selout', 'color': 'Q', 'map': OUTLINE_MAP},
        'poses': poses,
        'layers': [{'name': 'sprite', 'origin': [0, 0], 'rows': 'down_stand'}],
        'frames': frames, 'clips': clips,
    }
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, 'warrior.pixelspec.json')
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(spec, f, ensure_ascii=False, indent=1)
    print(path)

if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__)))
