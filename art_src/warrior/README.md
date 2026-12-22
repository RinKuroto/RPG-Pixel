# Đấu sĩ: sprite mẫu (code-drawn, no image model)

Bản mẫu để xem và sửa, **vẽ bằng code** (PixelSpec), không phải ảnh do mô hình tạo. Phiên làm việc này không có nguồn tạo ảnh (không có API key, không có Codex / Grok CLI), nên dùng nhánh dự phòng codeart2d.

| Tệp | Là gì |
|---|---|
| `warrior.png` | Sprite sheet **128×192**, đúng định dạng game: mỗi hàng một hướng (xuống, trái, phải, lên), 4 cột (0 đứng yên, 1 - 3 bước đi), khung 32×48, gốc là chân |
| `preview_sheet_x5.png`, `walk_preview.gif` | Ảnh phóng 5 lần và ảnh động bước đi 4 hướng (8 khung/giây) để xem |
| `warrior.pixelspec.json` | **Nguồn để sửa**: bảng màu + từng hàng chữ, mỗi ký tự là một pixel |
| `gen_warrior.py` | Sinh `warrior.pixelspec.json` (sửa màu ở `PALETTE`, sửa hình ở các hàm `head_*`, `torso_*`, `side`) |
| `make_sheet.py` | Ghép khung đã render thành `warrior.png` |
| `out/`, `qa.json`, `qa_review.png` | Khung đã render, `codeart-meta.json` (ghi nhận nguồn "code") và kết quả kiểm tra |

## Cách dùng trong game (chưa cài sẵn, để bạn xem trước đã)

1. Chép `warrior.png` vào `assets/characters/warrior.png`.
2. Trong `data/classes.json`, lớp `warrior` đổi `"sprite"` thành:
   `"sprite": {"path": "characters/warrior", "frame_w": 32, "frame_h": 48, "walk_frames": 4, "fps": 8}`
   (thiếu `frame_w` / `frame_h` thì game vẽ cả tấm 128×192 như một khung).
3. Hình đã có sẵn giáp ngực, vai giáp và kiếm sau lưng. Trang bị mặc thêm sẽ vẽ **đè lên** sprite này (xem README chính, mục *Diện mạo nhân vật*). Muốn đổi theo từng món thì tách thành `warrior_head`, `warrior_body`, `warrior_legs`.

## Sửa và vẽ lại

```text
python3 gen_warrior.py                      # sinh lại warrior.pixelspec.json
python3 <skill>/scripts/render_pixelspec.py --spec warrior.pixelspec.json --output-dir out_new --strict-qc --allow-duplicate-half-cycle
python3 make_sheet.py out_new/base/frames warrior.png preview_sheet_x5.png
```

Khung `_2` dùng lại khung `_0` (bước đi là đứng, bước trái, đứng, bước phải); hướng trái là bản lật của hướng phải.
