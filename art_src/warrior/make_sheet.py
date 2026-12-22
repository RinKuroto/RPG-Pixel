#!/usr/bin/env python3
"""Ghép các khung đã render thành sprite sheet đúng định dạng game: mỗi hàng một hướng (xuống, trái, phải, lên),
mỗi cột một khung (0 đứng yên, 1-3 bước đi), khung 32x48.   python3 make_sheet.py <thư mục base/frames> <warrior.png> [preview.png]"""
import sys, os
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
prev = sys.argv[3] if len(sys.argv) > 3 else None
FW, FH = 32, 48
rows = ['down', 'left', 'right', 'up']
def frame(d, i):
    p = os.path.join(src, f'{d}_{i}.png')
    if not os.path.exists(p): p = os.path.join(src, f'{d}_0.png') if i == 2 else p  # khung 2 dùng lại khung 0
    return Image.open(p).convert('RGBA')
sheet = Image.new('RGBA', (FW * 4, FH * 4), (0, 0, 0, 0))
for r, d in enumerate(rows):
    for c in range(4): sheet.paste(frame(d, c), (c * FW, r * FH))
sheet.save(out)
if prev:
    S = 5; bg = Image.new('RGBA', (sheet.width * S + 20, sheet.height * S + 20), (58, 66, 82, 255))
    big = sheet.resize((sheet.width * S, sheet.height * S), Image.NEAREST)
    bg.alpha_composite(big, (10, 10)); bg.convert('RGB').save(prev)
print(out)
