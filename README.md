# Khung RPG Top-down (Godot 4, GDScript)

Khung game RPG nhìn từ trên xuống, offline 1 người chơi, lối chơi gần với các MMORPG mobile 2D kiểu Knight Ace Online: đánh quái, kỹ năng, nhặt đồ, trang bị, NPC, nhiệm vụ, cổng dịch chuyển giữa các map. Mọi hình ảnh đều là **hình tạm tự vẽ bằng code**, bạn thả assets của mình vào là game tự dùng, không cần sửa code.

> **Lưu ý:** khung này được viết và kiểm tra tĩnh (dữ liệu JSON, tham chiếu chéo, đường dẫn), **chưa được chạy thử trong Godot** vì môi trường tạo ra nó không có Godot. Lần đầu mở có thể gặp vài lỗi nhỏ, hãy gửi lại thông báo lỗi trong tab *Output/Debugger* để sửa.

## Chạy thử

1. Cài **Godot 4.2 trở lên** (bản Standard, không cần .NET).
2. Mở Godot → *Import* → chọn file `project.godot` → *Run* (F5).
3. Chọn lớp nhân vật (Chiến binh / Cung thủ / Pháp sư), đặt tên, vào game.

## Điều khiển

| Hành động | Bàn phím | Cảm ứng / chuột |
|---|---|---|
| Di chuyển | WASD / phím mũi tên | Joystick ảo (bật / tắt trong Menu), hoặc bấm vào mặt đất |
| Đánh thường | Space / J | Nút tấn công (giữ để đánh liên tục) |
| Kỹ năng 1–5 | 1 2 3 4 5 (hoặc K L U O Y) | Nút kỹ năng |
| Kỹ năng di chuyển (lướt / dịch chuyển / nước rút) | Shift | Nút ở dưới cụm kỹ năng, bên trái nút đánh |
| Nói chuyện với NPC | E / F (đứng gần; ưu tiên NPC đang chọn) | Double click vào NPC (đi tới rồi nói chuyện) |
| Bình máu / bình mana | Z / X | Nút bình |
| Bảng nhân vật, tab *Thông tin* | C | Bấm vào khung trạng thái (góc trên bên trái) |
| Bảng nhân vật, tab *Hành trang* | I / B | Bấm khung trạng thái rồi chọn tab *Hành trang* |
| Bảng nhân vật, tab *Kỹ năng* (cây kỹ năng) | P | Bấm khung trạng thái rồi chọn tab |
| Bảng nhân vật, tab *Thú cưng* | N | Bấm khung trạng thái rồi chọn tab *Thú cưng* |
| Cưỡi / xuống thú cưỡi | R | Nút *Cưỡi thú* trong **Menu** (tab *Chung*) |
| Triệu hồi / cất thú cưng | V | Nút *Triệu hồi thú cưng* trong **Menu** (tab *Chung*), hoặc tab *Thú cưng* |
| Bảng nhân vật, tab *Nhiệm vụ & Phím tắt* | Q | Bấm khung trạng thái rồi chọn tab *Nhiệm vụ* |
| Bật / tắt Auto đánh | T | Menu (Esc) → tab **Auto** |
| Menu / đóng bảng | Esc | Nút *Menu* ở góc trên bên phải |
| Bảng GM (cheat, để thử game) | F1 | Nút *GM* (đỏ) trên HUD |
| Chọn mục tiêu kế | Tab | Click một lần vào quái hoặc NPC để chọn (vòng đỏ = quái, vòng xanh = NPC) |
| Đuổi và đánh quái | Space / J | Double click vào quái |

**Khung trạng thái** (góc trên bên trái) gồm tên, lớp, cấp, thanh HP / MP / EXP và dòng thú cưng đang theo. **Bấm vào khung** để mở / đóng bảng nhân vật (tab *Thông tin*); túi đồ, kỹ năng, thú cưng, nhiệm vụ là các tab trong bảng đó. Khi còn điểm chỉ số hoặc điểm kỹ năng chưa dùng, khung hiện thêm một dòng vàng `! Chưa dùng: ...`. Không còn nút *Nhân vật / Túi đồ / Nhiệm vụ* riêng trên HUD. Nút *Menu* (và *GM*) nằm ở góc trên bên phải, cùng số vàng, Gem và tên map.

Click một lần chỉ **chọn** quái hoặc NPC, double click mới tương tác (quái: đuổi và đánh, NPC: đi tới và nói chuyện). Click vào mặt đất vẫn là đi tới đó. Muốn quay lại kiểu cũ (click một lần là tương tác) thì đặt `"double_click_interact": false` trong `config.json`.

Bấm lại đúng phím của tab đang mở thì bảng đóng lại. Bảng hướng dẫn phím tắt trong game tự đọc từ `InputMap`, nên đổi phím ở `scripts/autoload/game.gd` (hàm `_setup_input`) là bảng tự cập nhật.

Game tự lưu mỗi 60 giây (file `user://savegame.json`) và khi đổi map.

## Có gì trong khung

- **3 lớp nhân vật** (Đấu sĩ, Cung thủ, Pháp sư), mỗi lớp **5 kỹ năng tấn công** mở ở cấp 1 / 5 / 15 / 30 / 50 và 1 kỹ năng bị động. Mỗi cấp nhân vật nhận **5 điểm chỉ số** và **1 điểm kỹ năng**. Xem mục *Kỹ năng, điểm kỹ năng và chỉ số*.
- **12 loại kỹ năng**: chém mục tiêu, quét quanh người, đánh vùng tại mục tiêu, đạn (nhiều tia, xuyên), tia thẳng, lướt xuyên, liên trảm, vùng nhiều nhịp (mưa lửa, bão tuyết...), loạt tên theo từng mục tiêu, buff, hồi máu, bị động.
- **Boss** (3 con, mỗi map săn một con) có kỹ năng riêng, thanh máu lớn trên đầu màn hình, nổi cuồng khi gần hết máu, rơi đồ đảm bảo. **Quái Tinh Anh** sinh ngẫu nhiên với tỉ lệ thấp mỗi khi hạ một quái thường. **Quái Thủ lĩnh** (mạnh gần bằng Boss, có tên / màu / vương miện / kỹ năng riêng cho từng loài) có tỉ lệ thấp xuất hiện khi hạ rất nhiều Tinh Anh trong một map. Xem mục *Boss, quái Tinh Anh và Thủ lĩnh*.
- **Quái có AI**: đứng yên → phát hiện và đuổi → bỏ cuộc và quay về chỗ cũ; rơi vàng, kinh nghiệm, vật phẩm; hồi sinh theo điểm spawn.
- **4 map** nối nhau: Làng (vùng an toàn) → Đồng cỏ → Rừng → Nghĩa địa, cộng **map phó bản** Hố Thiên Thạch (vào qua NPC Đội trưởng ở làng).
- **Phó bản Thiên Thạch** (phòng thủ): mỗi ngày 1 lượt miễn phí, tối đa 3 lượt (lượt thêm tốn Gem). Đội trưởng dẫn vào map; bạn bảo vệ một **Thiên Thạch** ở trung tâm, quái ra từng đợt, **mỗi đợt chỉ từ MỘT hướng (tuyến) chọn ngẫu nhiên và được báo trước** để bạn kịp chạy ra chặn, tiến về phá nó; thiên thạch nổ là thất bại. **15 tầng**, tầng 5 / 10 / 15 là đợt Boss kèm 1 Thủ lĩnh và 2 Tinh Anh. Quái, Boss và từng đợt đều sửa được trong map editor. Xem mục *Phó bản Thiên Thạch*.
- **Cảnh gục** (hoạt ảnh gục riêng + cut scene khi bị quái hạ): người chơi ngã theo kiểu bạn chọn (ngã quỵ, bị hất văng, xoay vòng, tan dần, vỡ vụn, hoặc sprite gục của bạn), thời gian chậm lại, camera phóng vào, màn tối dần, thanh viền điện ảnh, tiêu đề lớn và vài câu thoại chạy chữ. Chọn cảnh theo **quái cụ thể, hạng quái hoặc map**; lời thoại chỉ chiếu lần đầu; trong phó bản chỉ chiếu bản rút gọn để không cắt ngang trận phòng thủ. Xem mục *Cảnh gục*.
- **Rương đồ** (kho riêng 50 ô ngoài túi đồ, mở bằng NPC rương, giữ nguyên chỉ số / cường hóa / lỗ khảm của đồ cất): xem mục *Rương đồ*.
- **Ánh sáng, bóng, sương mù, mưa / tuyết và shader** (vẫn là góc nhìn 2D top-down): chu kỳ ngày đêm, đèn (đuốc, đèn đường, cửa sổ, ma trơi...) nhấp nháy, **bóng dưới chân** của nhà - cây - bia mộ - nhân vật (một vệt cố định, không theo mặt trời hay đèn), sương mù trôi, mưa, tuyết, bão có sét, đom đóm, tàn lửa, tối góc / phát sáng / chỉnh màu bằng shader, 4 mức chất lượng (tắt / nhẹ / vừa / cao) cho máy yếu. Mỗi map chọn một **preset** rồi ghi đè từng mục; xem trước ngay trong map editor. Xem mục *Ánh sáng, thời tiết và shader*.
- **Bảng nhân vật 5 tab**: *Thông tin* (nhân vật ở góc trái **mặc đúng trang bị đang mang** (mũ / áo / quần / Ngụy trang), 11 ô trang bị bên dưới, bảng chỉ số bên phải gồm tổng chỉ số, phần cộng thêm từ trang bị và hiệu ứng đang có; bấm một món đang mang để xem chi tiết và bấm *Tháo trang bị*), *Hành trang*, *Kỹ năng* (cây kỹ năng), *Thú cưng*, *Nhiệm vụ & Phím tắt*.
- **Túi đồ 150 ô** (khung vẫn hiện 6 × 5 ô, kéo / lăn chuột để cuộn xem tiếp; đổi `inventory_size` trong `data/config.json`), cửa hàng mua bán, **11 ô trang bị** (vũ khí, mũ, áo giáp, găng tay, quần, giày, dây chuyền, 2 nhẫn, Ngụy trang, Cánh), giới hạn theo cấp và lớp.
- **6 phẩm chất trang bị**: Trắng → Lam → Vàng → Tím → Cam → Đỏ, hiện bằng màu viền ô, màu tên, vòng sáng dưới chân khi rơi (Tím trở lên có thêm cột sáng, Đỏ còn thêm vòng ngoài và cột rộng). Xem mục *Trang bị và phẩm chất* bên dưới.
- **Chỉ số trang bị ngẫu nhiên**: mỗi món nhặt / mua / nhận thưởng được roll chỉ số riêng trong một khoảng (ví dụ quần vải HP 20 ~ 30). Phẩm chất càng cao càng có thêm dòng thưởng (Vàng có dòng 1, Cam có thêm dòng 2: chí mạng, né đòn, hồi HP / Mana, giảm sát thương, kháng hiệu ứng, +1 cấp kỹ năng...). Đưa trỏ chuột vào bất kỳ ô vật phẩm nào để xem **bảng thông tin** (có so sánh với món đang mang).
- **Kỹ năng bị động** (mỗi lớp 1 kỹ năng, mở ở cấp 10) và **cấp kỹ năng** tăng nhờ trang bị: vũ khí cộng cấp cho kỹ năng tấn công, dây chuyền cộng cấp cho kỹ năng bị động. Cấp kỹ năng tấn công còn tăng bằng điểm kỹ năng (tối đa 10).
- **Gem, cường hóa và khảm đá**: Gem là tiền tệ hiếm (quái thường rơi cực thấp, Tinh Anh vừa, Boss cao, nhiệm vụ có thưởng). **Thợ rèn** cường hóa trang bị tới +10, **Pháp sư Mira** đục tối đa 5 lỗ và khảm 6 loại đá (cấp 1-5). Xem mục *Gem, cường hóa và khảm đá*.
- **Cánh**: ô trang bị thứ 11, **6 loại** (Sức mạnh, Nhanh nhẹn, Thể lực, Tinh thần, Chí mạng, Né đòn), mỗi loại cộng đúng một chỉ số chính. **Thợ Cánh Aria** ở làng chế tạo cánh bằng **80 lông xanh + 60 lông vàng + 40 lông tím + 20 lông cam + 100 xương cánh** rồi cường hóa tới cấp 10 bằng chính các nguyên liệu đó. Lông rơi theo hạng quái (xanh: quái thường, vàng: Tinh Anh, tím: Thủ lĩnh, cam: Boss cực thấp và quái trong phó bản), xương cánh có 50% rơi ra mỗi lần cường hóa trang bị ở Thợ rèn. Cánh hiện sau lưng nhân vật và đổi màu theo cấp. Xem mục *Cánh*.
- **Trình soạn bản đồ riêng** (`tools/map_editor/map_editor.html`): vẽ tile, đặt bãi quái, Boss, NPC, cổng và điểm xuất hiện, kiểm tra lỗi, lưu thẳng vào `data/maps/`; có **Trình sửa NPC** (tên, sprite, thoại, cửa hàng, nhiệm vụ, hảo hữu, quà, cảnh riêng, đồng hành), **Trình sửa Quái / Boss** (chỉ số, sprite, rơi đồ, kỹ năng, bản Tinh Anh và Thủ lĩnh) **Trình sửa Phó bản** (thiên thạch, lượt vào, 15 tầng quái, phần thưởng), **Trình sửa Vật phẩm / Trang bị** (tên, mô tả, phẩm chất, chỉ số chính, chỉ số phụ riêng từng món, giá, công dụng, xem trước như trong game) và **Trình sửa Cảnh gục** (kiểu ngã, tiêu đề, lời thoại, điều kiện theo quái / hạng / map, xem thử), kèm công cụ đặt Thiên thạch và vẽ tuyến đường. Xem mục *Trình soạn bản đồ*.
- **Auto và Menu mới**: Menu (Esc) có hai tab. *Chung*: Cưỡi thú, Triệu hồi thú cưng, joystick, lưu game, thoát (không còn nút CƯỠI / PET ngoài màn hình). *Auto*: **tự đánh** quái gần, **tự dùng kỹ năng** (buff và hồi máu bật riêng từng kỹ năng), **tự nhặt đồ** chỉ từ phẩm chất người chơi chọn. Phím T bật / tắt tự đánh.
- **Kỹ năng di chuyển (Shift)**: Đấu sĩ lướt ngắn, Pháp sư dịch chuyển tức thời, Cung thủ chạy cực nhanh về phía trước. Xem mục *Kỹ năng di chuyển*.
- **Thú cưng và thú cưỡi**: 5 thú cưng (2 loại **di chuyển mặt đất** và **bay**), mỗi con có 3 chiêu riêng mở theo cấp thú, gồm chiêu tấn công và chiêu hỗ trợ (hồi máu / mana / buff cho người chơi); 3 thú cưỡi tăng tốc độ chạy. Xem mục *Thú cưng và thú cưỡi*.
- **NPC**: trưởng làng và thợ rèn giao nhiệm vụ, thương nhân và thợ rèn bán đồ, lính gác chỉ dẫn. Dấu `!` / `?` trên đầu NPC báo nhiệm vụ.
- **Đá dịch chuyển**: một dạng NPC đặt ở mỗi khu vực. Chạm vào đá thì ghi nhớ khu vực và mở bảng các khu vực đã từng chạm đá; chọn một nơi để dịch chuyển tới (trả một ít vàng). Xem mục *Đá dịch chuyển*.
- **Học kỹ năng**: ngoài kỹ năng tự mở theo cấp, có kỹ năng **chỉ học qua Sách kỹ năng** (vật phẩm, bấm Dùng) hoặc **NPC dạy** (có thể thu vàng / Gem / vật phẩm). Cấu hình trong *✨ Sửa Kỹ năng* của map editor.
- **Rương báu** (Vàng / Tím / Cam): bấm Dùng để mở, nhận ngẫu nhiên vật phẩm, vàng hoặc Gem theo bảng rơi có trọng số, từ đồ rác tới trang bị hiếm. Bảng rơi tự chỉnh trong *Sửa Vật phẩm → Công dụng*. Xem mục *Rương báu*.
- **Hảo hữu, quà tặng, cảnh riêng và đồng hành**: mỗi ngày trò chuyện và tặng hoa / quà cho NPC để tăng điểm hảo hữu (thích / ghét khác nhau), đủ điểm thì mở **cảnh riêng** (hội thoại kể chuyện có thưởng) và **mời NPC đi cùng** phiêu lưu như một đồng hành tự đánh, dùng chiêu và hỗ trợ. Xem mục *Hảo hữu, quà tặng, cảnh riêng và đồng hành*.
- **Nhiệm vụ** loại hạ quái và thu thập, có nhiệm vụ tiền đề, thưởng kinh nghiệm / vàng / vật phẩm.
- **Joystick ảo** mặc định bật trên điện thoại (hoặc khi đặt `force_touch_ui` thành `true` trong `data/config.json`). Người chơi bật / tắt bằng nút *Joystick ảo* trong **Menu** (Esc hoặc nút *Menu*); lựa chọn được nhớ ở `user://settings.json`, dùng chung cho mọi nhân vật và các lần chơi sau. Khi bật, vùng góc dưới bên trái màn hình (45% chiều ngang) dành cho joystick.

## Cấu trúc thư mục

```
data/            Toàn bộ nội dung game dạng JSON (sửa ở đây là đủ để thêm nội dung)
  config.json    công thức kinh nghiệm, sát thương, túi đồ, map khởi đầu...
  classes.json   lớp nhân vật: chỉ số gốc, tăng theo cấp, đòn đánh thường, kỹ năng, kỹ năng di chuyển (Shift)
  skills.json    kỹ năng
  items.json     vật phẩm (tiêu hao / trang bị / nguyên liệu)
  qualities.json 6 phẩm chất: tên, màu, hạng
  stat_rules.json luật chỉ số ngẫu nhiên của trang bị: dòng thưởng từng loại, hệ số theo phẩm chất, giới hạn
  monsters.json  quái, Boss (kể cả Boss xuất hiện ngẫu nhiên, khối "roaming") và bảng rơi đồ
  monster_skills.json  kỹ năng của Boss, quái Tinh Anh và Thủ lĩnh
  dungeons.json  phó bản phòng thủ: lượt vào, thiên thạch, hệ số theo tầng, các đợt quái, thưởng
  death_scenes.json  cảnh gục: hoạt ảnh ngã + cut scene khi bị quái hạ, chọn theo quái / hạng / map / phó bản
  appearance.json diện mạo nhân vật: bộ phận cơ thể (chân / thân / đầu) ứng với ô trang bị nào, loại đồ hình tạm, giới tính
  environment.json  môi trường dùng chung: chất lượng đồ họa, chu kỳ ngày đêm, preset (mưa, tuyết, sương, hang...), loại đèn, tile nào đổ bóng / chặn sáng
  wings.json     Cánh: 6 loại, chi phí chế tạo, chi phí / tỉ lệ cường hóa từng cấp, chỉ số theo cấp, bậc hình dáng, tỉ lệ rơi xương cánh
  forge_ui.json  bố cục 4 bàn rèn (Cường hóa, Đục lỗ & khảm đá, Chế tạo cánh, Cường hóa cánh): vị trí ô nguyên liệu, nối chòm sao, màu, kiểu nền, ảnh nền; sửa bằng map editor
  pets.json      thú cưng: kiểu di chuyển, đòn đánh, 3 chiêu riêng, nguồn nhận
  mounts.json    thú cưỡi: % tốc độ, cấp yêu cầu
  npcs.json      NPC: sprite, avatar, thoại, cửa hàng, nhiệm vụ họ giao, khối "bond" (hảo hữu, quà, cảnh riêng, đồng hành), khối "boss_form" (hóa Boss)
  quests.json    nhiệm vụ
  maps/*.json    mỗi map một file: lưới ô, cổng, NPC, điểm spawn quái; map phó bản có thêm khối "defense" (thiên thạch + tuyến đường)
assets/          Nơi thả hình / âm thanh của bạn (đang trống)
shaders/         Shader hậu kỳ: env_fog (sương trôi), env_post (mờ rìa, phát sáng, chỉnh màu, tối góc), env_vignette (tối góc nhẹ, không đọc ảnh màn hình)
scripts/
  autoload/      DB (nạp JSON), Assets (nạp hình), Game (trạng thái, phím, lưu game)
  systems/       AutoPlay (cài đặt Auto lưu theo nhân vật, luật lọc nhặt đồ, chọn kỹ năng tự dùng), SkillLearn (kỹ năng học qua sách / NPC: điều kiện, chi phí, người dạy), Chests (rương báu: quay bảng rơi, ô túi cần trống), Teleports (đá dịch chuyển: ghi nhớ khu vực, phí, điểm hạ cánh), Storage (rương đồ: thông số kho, chuyển đồ túi <-> kho, xếp gọn), UserSettings (cài đặt người chơi lưu ở user://settings.json, hiện có: bật / tắt joystick ảo), Appearance (gom lớp + giới tính + trang bị thành diện mạo), Paperdoll (vẽ nhân vật theo lớp: đầu / thân / chân, Ngụy trang, hình tạm bằng code), PlayerData (chỉ số, túi đồ, trang bị, nhiệm vụ, lưu/tải), ItemGen (chỉ số trang bị ngẫu nhiên), Forge (luật cường hóa / đục lỗ / khảm đá), Wings (chế tạo / cường hóa / chỉ số / hình dáng Cánh), Companions (công thức thú cưng / thú cưỡi), Dungeons (lượt vào phó bản, hệ số theo tầng), DeathScenes (chọn cảnh gục và tư thế ngã), GM (công cụ cheat)
  entities/      Actor, Player (cả phần cưỡi thú), Pet (thú cưng đi theo), Monster (+ MonsterSkills: kỹ năng Boss; trạng thái MARCH đi theo tuyến đường phó bản), MeteorCore (Thiên Thạch), NPC, đạn, vật phẩm rơi, hiệu ứng (Effect: hình tạm bằng code; SkillFx + AnimFx: hoạt ảnh sprite sheet riêng từng kỹ năng; HealFx: hiệu ứng hồi phục và hồi sinh), vùng cảnh báo
  world/         World (nạp map), TileLayer (vẽ nền hoặc vật thể), ShadowLayer (bóng dưới chân cây / nhà / bia mộ, nằm giữa hai lớp tile), Spawner, DefenseMode (điều khiển phó bản: đợt, tuyến, thắng / thua), EnvironmentFX (dựng ánh sáng, đèn, sương, hậu kỳ của map), WeatherLayer (mưa, tuyết, bão, đom đóm, tàn lửa)
  ui/            HUD, cửa hàng, hội thoại, màn hình chính, và bảng nhân vật:
				   ui_skin.gd             skin giao diện bằng ảnh PNG (assets/ui/ + data/ui_skin.json), ui_kit.gd là theme vẽ bằng code
				   (bố cục HUD: scripts/systems/hud_layout.gd + data/hud_elements.json + data/hud_layout.json, xem mục *Thiết kế HUD*)
				   (bố cục bảng UI: scripts/systems/ui_layout.gd + data/ui_panels.json + data/ui_layout.json, xem mục *Thiết kế Bảng UI*)
				   (bố cục bàn rèn: scripts/systems/forge_ui.gd + data/forge_ui.json, xem mục *Bố cục bàn rèn và ảnh nền*)
				   auto_tab.gd            tab Auto trong Menu (tự đánh, kỹ năng tự dùng, lọc nhặt đồ theo phẩm chất)
				   buff_bar.gd, buff_icon.gd   hàng icon buff vật phẩm tiêu hao dưới khung trạng thái (icon, nhãn, thanh và chữ thời gian)
				   character_panel.gd     khung 5 tab (thêm tab mới ở đây)
				   character_info_tab.gd  tab Thông tin
				   character_view.gd      khung hiện nhân vật (dùng sprite lớp nếu có)
				   inventory_panel.gd     tab Hành trang
				   skill_tree_tab.gd      tab Kỹ năng, skill_node.gd là một ô kỹ năng
				   pet_tab.gd             tab Thú cưng, companion_icon.gd vẽ icon thú
				   quest_panel.gd         danh sách nhiệm vụ
				   shortcut_guide.gd      bảng phím tắt
				   gm_panel.gd            bảng GM (cheat), mở bằng F1
				   wing_panel.gd          bảng Thợ Cánh: chế tạo (chòm sao) và cường hóa cánh, hai chế độ trên khung forge_stage_panel.gd
				   forge_stage_panel.gd   khung chung của bảng Cường hóa, Đục lỗ & khảm đá và Thợ Cánh: lưới chọn trang bị + bàn rèn + hoạt ảnh
				   enhance_panel.gd       bảng Cường hóa (lớp con của forge_stage_panel.gd)
				   socket_panel.gd        bảng Đục lỗ & khảm đá (lớp con của forge_stage_panel.gd)
				   forge_slot.gd          ô trên bàn rèn: trang bị ở giữa, nguyên liệu (có / cần), vàng, Gem, lỗ khảm
				   forge_stage.gd         nền bàn rèn: ảnh nền tự vẽ, hoặc vòng rune / chòm sao; đường nối giữa các ô
				   forge_fx.gd            hoạt ảnh cường hóa / đục lỗ / khảm đá / chế tạo cánh / cường hóa cánh (nạp, lộ kết quả, tia, vỡ, lông vũ)
				   shop_panel.gd          bảng Cửa hàng dạng lưới ô: hàng bán bên trái, túi đồ bên phải, Mua / Bán, mua số lượng lớn
				   teleport_panel.gd      bảng Đá dịch chuyển: danh sách khu vực đã khám phá, phí, nút dịch chuyển
				   npc_avatar.gd          ảnh chân dung (avatar) cạnh lời thoại: dùng ảnh trong assets/portraits/, chưa có thì vẽ bán thân tạm
				   boss_scene.gd          cảnh phủ toàn màn hình (tiêu đề, chớp sáng, rung, thoại có avatar) cho Boss ngẫu nhiên và NPC hóa Boss
				   storage_panel.gd       bảng Kho đồ (rương đồ): túi đồ bên trái, kho riêng 50 ô bên phải, cất / lấy / xếp gọn
				   chest_anim.gd          hoạt ảnh mở rương báu (lớp phủ: rung, bật nắp, phần thưởng bay ra)
				   defense_hud.gd         giao diện phó bản (chữ báo đợt, mũi tên chỉ cổng, đếm ngược hồi sinh, bảng kết quả; không có bảng trạng thái cố định)
				   death_scene.gd         cảnh gục: hoạt ảnh ngã, làm chậm, camera, tiêu đề, thoại chạy chữ
art_src/         Nguồn tạo ảnh (không nạp vào game): art_src/warrior là sprite mẫu Đấu sĩ vẽ bằng code, xem art_src/warrior/README.md;
				 art_src/ui_skin có bộ ảnh giao diện mẫu để vẽ đè và bảng hướng dẫn viền cắt, xem mục *Giao diện (skin)*;
				 art_src/asset_pack là kho asset (bảng việc, danh sách, file trống để vẽ), xem mục *Kho asset*;
				 art_src/skill_fx có sprite sheet hoạt ảnh kỹ năng mẫu, khung vẽ trắng đánh số và GIF xem thử, xem mục *Hoạt ảnh kỹ năng*;
				 art_src/entity_anim có khung vẽ trắng (4 hướng, 1 hàng), bộ sheet mẫu một con thú (đứng/đi, đánh, trúng đòn, gục) và hiệu ứng chiêu mẫu cho quái / thú / NPC, xem mục *Hoạt ảnh thực thể*
tools/           Công cụ ngoài game
  validate.py    kiểm tra tham chiếu chéo toàn bộ dữ liệu
  asset_pack.py  kho asset: liệt kê mọi hình đang vẽ bằng code, tạo file trống để vẽ, chép ảnh đã vẽ vào assets/ (xem mục *Kho asset*)
  asset_board_template.html  khuôn của bảng việc art_src/asset_pack/ASSET_BOARD.html
  fx_preview.html  xem thử sprite sheet hoạt ảnh (mở bằng trình duyệt, kéo thả ảnh vào) và sinh đoạn khai báo cho skills.json
  anim_preview.html  xem thử sheet nhân vật / thú / NPC / quái theo 4 hướng (đứng, đi, đánh, gục...) và sinh đoạn khai báo "anims"
  map_editor/   trình soạn bản đồ + trình sửa NPC / Quái-Boss / Phó bản / Cảnh gục (map_editor.html, mở bằng trình duyệt) và embed_data.py
```

`PlayerData` chỉ chứa dữ liệu, không đụng đến giao diện hay node; mọi thay đổi đi qua signal. Nhờ vậy sau này muốn nối server online chỉ cần thay chỗ ghi/đọc dữ liệu và chỗ gửi lệnh, không phải viết lại giao diện.

## Thêm assets của bạn

Đặt file vào đúng thư mục, **tên file trùng với tên trong bảng dưới** (đuôi `png`, `webp` hoặc `jpg`). Thiếu file nào thì game tự vẽ hình tạm cho file đó, nên bạn làm đến đâu thay đến đó.

| Loại | Thư mục | Tên file cần có |
|---|---|---|
| Nhân vật | `assets/characters/` | `warrior` `archer` `mage` (sprite nguyên khối, vẫn dùng được như cũ). Muốn đổi trang bị thấy được trên người: làm thêm ảnh theo bộ phận, xem mục *Diện mạo nhân vật* |
| Trang bị / Ngụy trang trên người | `assets/characters/gear/` | `<id món>` (ví dụ `helm_iron`, `disguise_slime`), thêm `_mage` / `_female` cho bản riêng lớp / giới tính |
| Cánh trên người | `assets/characters/wings/` | `<id vật phẩm cánh>` (`wing_str` `wing_agi` `wing_vit` `wing_int` `wing_crit` `wing_dodge`): một cặp cánh dang rộng, căn giữa theo thân. Chưa có ảnh thì game vẽ tạm bằng code (xem mục *Cánh*) |
| Hoạt ảnh trạng thái (quái, thú cưng, NPC, thú cưỡi) | cùng thư mục với sprite chính | `<tên sprite>_<trạng thái>`: `idle` `walk` `talk` `attack` `cast` `hurt` `die` `dash`, hoặc `<id chiêu>` / `<id chiêu>_cast` / `<id chiêu>_dash`; xem mục *Hoạt ảnh thực thể* |
| Hiệu ứng chiêu của quái, thú, NPC | `assets/effects/monster_skills/` `pet_skills/` `npc_skills/` `attacks/` | `<id>/<giai đoạn>` (`cast` `slash` `projectile` `hit` `beam` `warn` `warn_line` `area`); xem mục *Hoạt ảnh thực thể* |
| Quái | `assets/monsters/` | `slime` `wolf` `goblin` `skeleton`; Boss: `slime_king` `goblin_chief` `bone_lord`. Quái Tinh Anh dùng lại hình quái thường (game tự phóng to và thêm vòng sáng). Quái Thủ lĩnh cũng dùng lại hình quái thường nhưng phóng to hơn, nhuộm màu `tint` và đội vương miện; muốn vẽ hình riêng thì khai báo `"sprite"` trong khối `chieftain` của quái đó |
| NPC | `assets/npcs/` | `elder` `merchant` `smith` `guard` `wingsmith` |
| Ô nền (32×32) | `assets/tiles/` | `grass` `dirt` `house` `tree` `water` `flowers` `forest_grass` `forest_path` `forest_tree` `mushroom` `swamp` `grave_ground` `grave_path` `dead_tree` `tombstone` `bones_decor` |
| Icon vật phẩm | `assets/icons/` | tên trong `items.json` (124 món, gồm trứng thú cưng, dây cương thú cưỡi, 4 loại lông, xương cánh và 6 loại cánh), ví dụ `sword_wood`, `helm_leather`, `ring_phoenix`, `potion_hp_small`. **Không vẽ viền phẩm chất vào icon**, game tự vẽ viền màu theo phẩm chất. |
| Icon kỹ năng | `assets/icons/` | `skill_whirlwind` `skill_power_strike` `skill_fireball`... (xem trường `icon` trong `skills.json`) |
| Nhạc nền | `assets/audio/` | `bgm_village` `bgm_field` `bgm_forest` `bgm_graveyard` (`.ogg` / `.wav` / `.mp3`) |
| Hoạt ảnh gục (không bắt buộc) | `assets/characters/` | `{class}_death` (ví dụ `warrior_death`): một hàng mỗi hướng hoặc một hàng cố định, phát một lần rồi giữ khung cuối. Chỉ dùng khi cảnh gục khai báo `sprite` (xem mục *Cảnh gục*). Âm thanh cảnh gục: `assets/audio/sfx/death` hoặc đường dẫn bạn khai báo |
| Hiệu ứng chung | `assets/effects/` | `slash` `ring` `hit` `projectile` `enemy_projectile` (đạn của Boss): một ảnh tĩnh dùng cho mọi kỹ năng (không bắt buộc) |
| Hoạt ảnh kỹ năng | `assets/effects/skills/<id kỹ năng>/` | `cast` `slash` `projectile` `hit` `beam` `warn` `area` `tick`: sprite sheet riêng từng kỹ năng (không bắt buộc, xem mục *Hoạt ảnh kỹ năng*) |
| Dấu hiệu và khung nhỏ | `assets/misc/` | `portal` (cổng, kéo giãn vừa ô cổng) `crown` (vương miện Thủ lĩnh) `marker_quest_new` (dấu !) `marker_quest_done` (dấu ?) `marker_bond` (trái tim hảo hữu) `ring_target_monster` `ring_target_npc` (vòng chọn mục tiêu, vẽ vòng tròn nhìn từ trên xuống, game tự ép dẹt). Thiếu ảnh thì vẽ bằng code như cũ |
| Font tiếng Việt | `assets/fonts/` | `main.ttf` (hoặc `.otf`) cho chữ vẽ trong thế giới và cả giao diện |
| Giao diện (khung, nút, ô đồ, thanh, joystick) | `assets/ui/` | `panel` `panel_inner` `button` `button_hover` `button_pressed` `button_disabled` `button_active` `input` `input_focus` `slot` `slot_selected` `bar_bg` `bar_fill` `bar_frame` `action_btn` `action_btn_pressed` `joystick_base` `joystick_knob` `title_bg` (không bắt buộc, xem mục *Giao diện (skin)*) |

**Sprite nhân vật / quái / NPC** là một sprite sheet: **mỗi hàng là một hướng** (xuống, trái, phải, lên), **mỗi cột là một khung hình**, cột 0 là đứng yên. Khai báo kích thước khung trong trường `sprite` của file JSON tương ứng:

```json
"sprite": {"path": "characters/warrior", "frame_w": 32, "frame_h": 48,
		   "walk_frames": 4, "fps": 8, "dir_rows": [0, 1, 2, 3], "scale": 1.0}
```

Gốc tọa độ là **chân** nhân vật; sprite được căn giữa-đáy tại đó. Nếu thứ tự hàng của bạn khác, đổi `dir_rows` (thứ tự hướng: xuống, trái, phải, lên). Nếu chỉ có một ảnh đơn, bỏ `frame_w`/`frame_h`, game dùng cả ảnh làm một khung. `foot_offset` chỉnh độ cao của chân nếu ảnh có phần trống ở đáy.

Hiện tại ô nền chỉ lấy theo tên tile; bạn đổi màu / thêm loại tile trong phần `tiles` của từng file map.

## Kho asset (vẽ thay thế toàn bộ hình vẽ bằng code)

Mọi thứ game đang vẽ tạm bằng code đều được liệt kê sẵn, kèm **file trống đúng kích thước** để bạn mở ra vẽ. Bạn không phải tự tìm tên file hay tính kích thước.

```
art_src/asset_pack/
  ASSET_BOARD.html     bảng việc: mở bằng trình duyệt (mở từ ngay trong thư mục dự án)
  asset_manifest.json  cùng danh sách ở dạng dữ liệu
  draw_here/           cây thư mục giống assets/; mỗi ô cần vẽ là một PNG trong suốt đúng cỡ
					   (riêng ô giao diện là ảnh mẫu giống hệt giao diện hiện tại, vẽ đè lên)
```

**Cách làm**
1. Mở `art_src/asset_pack/ASSET_BOARD.html`. Bảng tự kiểm tra thư mục `assets/` và hiện ô nào **đã có ảnh**, ô nào còn thiếu, cùng thanh tiến độ. Lọc theo nhóm, theo trạng thái hoặc tìm theo tên.
2. Bấm một ô để xem đường dẫn, kích thước, lưới khung (sprite sheet: mỗi hàng một hướng, vạch vàng là chân), hình đang được vẽ tạm bằng code, và đoạn khai báo cần dán vào file dữ liệu. Nút **Tải khung mẫu** cho ảnh có lưới để bạn vẽ theo, **Tải file trống** cho PNG trong suốt.
3. Vẽ vào file cùng tên trong `draw_here/`, rồi chép vào `assets/` đúng đường dẫn đó. Hoặc chạy `python3 tools/asset_pack.py install`: nó chép các ảnh **đã vẽ** (bỏ qua file còn trống), không ghi đè ảnh đã có trong `assets/` trừ khi thêm `--force`, và nhắc các sprite sheet cần khai khung. `--dry-run` để chỉ xem.
4. Tải lại bảng việc để thấy ô vừa làm xong.

**Các nhóm** (609 ô, trong đó 261 bắt buộc): giao diện, nhân vật theo lớp, ngụy trang và cánh, quái và Boss, NPC, thú cưng và thú cưỡi, chân dung hội thoại, icon vật phẩm / kỹ năng / thú, ô nền, rương, dấu hiệu nhỏ (`misc`), Thiên Thạch, hiệu ứng (chung, kỹ năng, chiêu quái, chiêu thú, đòn đánh thường), hoạt ảnh trạng thái, âm thanh và font. Ô **tuỳ chọn** là thứ game vẫn chạy tốt khi thiếu (ví dụ hoạt ảnh `attack`, hiệu ứng chiêu).

**Khi bạn thêm hoặc đổi dữ liệu** (thêm quái, vật phẩm, kỹ năng, NPC, map mới...), chạy lại `python3 tools/asset_pack.py` để cập nhật danh sách và tạo file trống cho ô mới. File bạn đã vẽ trong `draw_here/` không bao giờ bị ghi đè. `python3 tools/asset_pack.py status` in tiến độ theo nhóm trên màn hình dòng lệnh.

**Cỡ mẫu chỉ là gợi ý hợp lý:** icon 64x64, nhân vật và NPC khung 32x48, quái khung 48 / 64 / 96 theo cỡ thân, thú cưng khung 48x48, thú cưỡi khung 64x64, chân dung 192x192, ô nền 32x32. Bạn vẽ cỡ khác vẫn được: với sprite sheet thì khai `frame_w` / `frame_h` trong file dữ liệu cho khớp, các ảnh còn lại tự co theo ô.

**Dấu hiệu nhỏ (`assets/misc/`).** Mình đã thêm chỗ thay ảnh cho cổng dịch chuyển, vương miện Thủ lĩnh, dấu `!` và `?` trên đầu NPC, trái tim hảo hữu và vòng chọn mục tiêu (quái, NPC). Thiếu ảnh thì vẫn vẽ bằng code như cũ.

**Vẫn vẽ bằng code (chưa có chỗ thay ảnh):** chữ sát thương nổi và tên / thanh máu trên đầu; bóng dưới chân; thời tiết (mưa, tuyết, đom đóm, tàn lửa); cột sáng và dấu phẩm chất của đồ rơi; vòng trạng thái trên quái (đóng băng, trói) và vòng sáng Tinh Anh; hạt và vòng phép của bàn rèn; vùng cảnh báo chung của Boss khi chiêu chưa có sprite `warn`; cổng và rào của phó bản phòng thủ; ô nền tạm khi tile chưa có ảnh. Cần thay phần nào thì nói để mình thêm chỗ đặt ảnh cho phần đó.

## Giao diện (skin)

Mặc định giao diện được vẽ bằng code (`scripts/ui/ui_kit.gd`). Muốn dùng ảnh do bạn vẽ: **đặt PNG vào `assets/ui/` với đúng tên trong bảng dưới**, rồi chỉnh viền cắt trong `data/ui_skin.json` cho khớp ảnh. Ảnh nào chưa có thì phần đó vẫn vẽ bằng code như cũ, nên làm dần từng thứ một được. Không cần sửa code.

**Cách làm nhanh nhất:** mở các file trong `art_src/ui_skin/starter/` (đã đúng tên, đúng kích thước và trông giống hệt giao diện hiện tại), vẽ đè lên bằng phần mềm của bạn, lưu thành PNG rồi chép vào `assets/ui/`. `art_src/ui_skin/ui_guide_sheet.png` là bảng xem nhanh: **vạch đỏ là viền cắt 9 mảnh**. Mở project trong Godot một lần để nó nhập ảnh mới. Muốn tạo lại bộ ảnh mẫu thì chạy `python3 art_src/ui_skin/make_starter.py`.

| Ảnh | Dùng cho | Ghi chú |
|---|---|---|
| `panel` | Mọi bảng: nhân vật, túi đồ, cửa hàng, hội thoại, menu, kho, đá dịch chuyển, khung trạng thái, khung mục tiêu | Cắt 9 mảnh. Mẫu 40x40, viền cắt 10 |
| `panel_inner` | Khung phụ bên trong bảng (cột chi tiết tab Thú cưng và Kỹ năng, danh sách đá dịch chuyển) | Cắt 9 mảnh. Mẫu 32x32 |
| `button` | Mọi nút bấm, kể cả tab | Cắt 9 mảnh. Mẫu 32x32, viền cắt 8. **Chỉ cần ảnh này là đủ**: các trạng thái khác game tự làm sáng / tối / xám |
| `button_hover` `button_pressed` `button_disabled` | Nút khi rê chuột / đang bấm / bị khóa | Không bắt buộc. Cùng kích thước và viền cắt với `button` |
| `button_active` | Tab đang mở ở bảng nhân vật | Không bắt buộc. Thiếu thì dùng `button` nhân màu vàng |
| `input` `input_focus` | Ô nhập chữ và số (đặt tên nhân vật, số lượng cất kho) | Cắt 9 mảnh. `input_focus` không bắt buộc |
| `slot` | Nền mọi ô vật phẩm / trang bị | Cắt 9 mảnh. Mẫu 44x44. Viền màu phẩm chất vẫn vẽ đè lên (tắt được, xem dưới) |
| `slot_selected` | Viền ô đang chọn, vẽ đè lên trên | Không bắt buộc. Nên để **ruột trong suốt** |
| `bar_bg` `bar_fill` `bar_frame` | Thanh HP / MP / EXP, thanh mục tiêu, thanh Boss | `bar_bg` cắt 9 mảnh vẽ trước, `bar_fill` là phần đầy (game cắt theo tỉ lệ, không bóp méo), `bar_frame` cắt 9 mảnh vẽ **đè lên** nên ruột phải trong suốt |
| `action_btn` `action_btn_pressed` | Nút tròn đánh / kỹ năng / bình thuốc / cưỡi / thú cưng | Không cắt, kéo cả ảnh vừa nút (mẫu 56x56). `_pressed` là khi đang giữ |
| `joystick_base` `joystick_knob` | Joystick ảo: đế và núm | Không cắt. Mẫu 116x116 và 48x48; đổi cỡ vẽ bằng `base_size` / `knob_size` |
| `title_bg` | Nền màn hình chính | Như trước |

**`data/ui_skin.json`** (mỗi mục chỉ cần khai khi ảnh của bạn khác mẫu):
- `slice`: `[trái, trên, phải, dưới]` tính bằng **pixel của ảnh**. Bốn góc giữ nguyên, bốn cạnh và phần giữa kéo giãn. Không khai thì lấy 1/3 cạnh ngắn của ảnh. Trái + phải phải nhỏ hơn bề ngang ảnh, trên + dưới nhỏ hơn bề cao.
- `padding`: khoảng đệm giữa viền và nội dung (chữ, nút con). Không khai thì bằng `slice`.
- `expand`: cho khung tràn ra ngoài vùng của nó (đổ bóng, hào quang), `tile`: lát ảnh thay vì kéo giãn.
- `slot.quality_border`: `false` nếu khung ô của bạn đã có viền riêng và không muốn game vẽ thêm viền màu phẩm chất (nền ám màu phẩm chất vẫn còn).
- `bar.inset`: `[trái, trên, phải, dưới]`, vùng mà phần đầy `bar_fill` được vẽ bên trong khung. `bar.tint_fill`: `true` thì `bar_fill` là ảnh sáng / xám và game nhân với màu thanh (đỏ HP, xanh MP, vàng EXP) nên một ảnh dùng cho mọi thanh; `false` thì dùng đúng màu bạn vẽ.
- `action_btn.tint`: `true` thì pha màu riêng của từng nút (đánh, kỹ năng...) vào ảnh nút.
- `colors.button_text`, `colors.button_text_disabled`: màu chữ trên nút.

**Lưu ý:**
- Muốn dời / đổi cỡ / ẩn các khung và nút HUD thì dùng *🖥 Thiết kế HUD* trong map editor (mục *Thiết kế HUD*), không cần sửa code.
- Giao diện chạy ở độ phân giải **960x540** rồi phóng ra cửa sổ. Vẽ ảnh đúng cỡ này (không vẽ 2x) thì ảnh vừa mắt nhất.
- Project đang đặt lọc ảnh là *Nearest* (hợp pixel art). Nếu bạn vẽ ảnh mịn / HD, đổi *Project Settings → Rendering → Textures → Canvas Textures → Default Texture Filter* sang *Linear*.
- Chưa dùng ảnh cho: tooltip vật phẩm (viền theo màu phẩm chất), thanh Boss, bảng kết quả phó bản, cảnh gục, khung xem nhân vật, ô kỹ năng trong cây kỹ năng và thẻ nhiệm vụ; các phần này vẫn vẽ bằng code.
- Gõ sai tên file thì game lặng lẽ bỏ qua; `python3 tools/validate.py .` sẽ báo tên lạ, ảnh có viền cắt quá lớn và khoá sai trong `ui_skin.json`.
- Chưa chạy thử trong Godot: cần đặt thử vài ảnh rồi xem lại độ vừa khít của khung, viền cắt và padding.

## Thiết kế HUD

Vị trí, kích thước và việc ẩn / hiện của các thành phần HUD (khung trạng thái, khung mục tiêu, thanh Boss, góc trên phải, nhật ký, chữ báo lớn, nút Đánh, 5 nút kỹ năng, 2 nút bình, nút Lướt, vùng joystick) **không còn nằm cứng trong code**. Bạn kéo thả trong map editor, nó ghi ra `data/hud_layout.json`. Có **hai bố cục riêng**: `pc` (máy tính) và `touch` (cảm ứng).

**Dùng trong editor:** nút **🖥 Thiết kế HUD** trên thanh trên.
- Cột trái là danh sách 18 thành phần (nhóm theo thông tin / góc phải / chữ / nút điều khiển). Dấu ● là đã chỉnh, biểu tượng mắt là ẩn / hiện.
- Giữa là khung xem trước giống màn hình thật. **Kéo thả** thành phần để dời. Phím mũi tên dịch 1px, giữ Shift dịch 10px, giữ Alt để tắt bắt lưới. `Ctrl+Z` / `Ctrl+Y` hoàn tác / làm lại.
- Phía dưới khung là biểu mẫu: **điểm neo** (lưới 3x3), khoảng cách từ mép, **tỉ lệ**, rộng / cao (khung trạng thái và nhật ký), ẩn / hiện. Với joystick thì chỉnh vùng cảm ứng (% màn hình) và bán kính cần.
- *Tỉ lệ màn hình* cho xem ở 16:9, 18:9, 20:9, 16:10, 4:3. Các màn hình rộng hơn 16:9 kéo giãn chiều ngang, nên thành phần neo vào góc sẽ bám theo góc. Khung nét đứt là vùng 960x540 gốc.
- Tab *Máy tính* / *Cảm ứng* chỉnh riêng từng bố cục. Nút **⇄ Chép cả bố cục sang…** copy bố cục đang xem sang bố cục kia, hoặc chép riêng một thành phần.
- Cột phải liệt kê **cảnh báo**: thành phần bị cắt ngoài màn hình ở tỉ lệ phổ biến, chồng lên nhau, nút cảm ứng nhỏ hơn 40px, nút nằm trong vùng joystick, ẩn nút Đánh ở bố cục cảm ứng. Cảnh báo không chặn lưu.
- *Áp dụng* đưa thay đổi vào editor, *Áp dụng & lưu* ghi luôn `data/hud_layout.json` (bản cũ để ở `.bak`). Chỉ phần **khác mặc định** mới được ghi, nên mở rồi áp dụng mà không sửa gì thì file không đổi.

**Cách tính vị trí.** Mỗi thành phần có `anchor` (`tl tc tr ml c mr bl bc br`), `x`, `y`, `scale`. `x` và `y` là khoảng cách từ mép màn hình tới **cùng mép đó của thành phần**, dương là đi vào trong (với neo ở giữa: dương là sang phải / xuống). Tỉ lệ co giãn quanh điểm neo. Ví dụ nút Đánh `{"anchor": "br", "x": 38, "y": 38}` cách mép phải và mép dưới 38px.

**`data/hud_layout.json`** (chỉ ghi phần khác mặc định, mọi khoá đều tùy chọn):

```json
{
  "version": 1,
  "pc":    { "attack": { "x": 60, "y": 60, "scale": 1.2 }, "dash": { "visible": false } },
  "touch": { "log": { "w": 300, "h": 100 }, "joystick": { "rect": [0, 0.5, 0.4, 1], "radius": 70 } }
}
```

| Khoá | Ý nghĩa |
|---|---|
| `anchor`, `x`, `y` | điểm neo và khoảng cách như trên (đổi `anchor` thì nên ghi cả `x`, `y`) |
| `scale` | 0.3 đến 3 |
| `visible` | `false` để ẩn. Khung trạng thái và nút Menu **không ẩn được** (cảm ứng không có phím tắt thay thế) |
| `w`, `h` | chỉ cho khung trạng thái và nhật ký. `0` là tự co theo nội dung |
| `rect`, `radius` | chỉ cho `joystick`: vùng cảm ứng `[trái, trên, phải, dưới]` theo tỉ lệ 0 đến 1, bán kính cần 20 đến 200 |

Mặc định (`data/hud_elements.json`) khớp đúng bố cục cũ, nên chưa chỉnh gì thì giao diện không đổi. Danh mục này cũng là nơi editor lấy tên, nhóm, cỡ mẫu để vẽ; chỉ sửa khi bạn thêm thành phần mới trong code.

**Chọn bố cục khi chạy.** `config.json` → `hud_layout_mode`: `"auto"` (mặc định: cảm ứng nếu thiết bị có màn hình cảm ứng hoặc `force_touch_ui` là `true`, ngược lại máy tính), `"pc"` hoặc `"touch"` để ép một bố cục. Việc bật / tắt joystick vẫn là cài đặt của người chơi trong Menu.

**Lưu ý:**
- Kích thước trong khung xem trước (`mock`) là **ước lượng**, vì khung trạng thái, mục tiêu, vàng / Gem và dòng thông tin tự co theo chữ. Con số `x`, `y` thì chính xác.
- Thanh máu mục tiêu tự dịch xuống khi thanh Boss đang hiện (như trước), theo cả tỉ lệ bạn đặt cho thanh Boss.
- Nút kỹ năng chỉ hiện khi ô phím đó đang có kỹ năng, nút Lướt chỉ hiện khi lớp có kỹ năng di chuyển. `visible: false` ẩn hẳn, còn `true` thì vẫn theo hai điều kiện này.
- Cấp kỹ năng (ô vuông góc nút) và dòng MP dưới nút kỹ năng đã bị gỡ khỏi HUD. Dòng `Lv…` dưới nút vẫn hiện khi nhân vật chưa đủ cấp mở kỹ năng.
- Vùng góc dưới bên trái dành cho joystick (khi bật) sẽ không nhận click chọn mục tiêu / đi tới. Chỉnh `rect` nếu vùng này che mất nút của bạn.
- `python3 tools/validate.py .` kiểm tra id lạ, kiểu số, khoảng giá trị, ẩn thành phần không được ẩn, và id HUD dùng trong code mà danh mục thiếu.
- Chưa chạy thử trong Godot: nên mở game ở tỉ lệ khác 16:9 (đổi kích thước cửa sổ) để kiểm tra các điểm neo.

## Thiết kế Bảng UI

Vị trí, tỉ lệ của các bảng (nhân vật, cửa hàng, kho đồ, đá dịch chuyển, cường hóa, đục lỗ và khảm đá, cánh, hộp hội thoại, menu), cùng **tên, thứ tự, ẩn / hiện các tab** và **vị trí, cỡ các khối bên trong từng tab** của bảng nhân vật, chỉnh trong map editor và lưu ra `data/ui_layout.json`. Giống phần *Thiết kế HUD*: bố cục máy tính và cảm ứng chỉnh riêng, chỉ phần khác mặc định mới được ghi.

**Dùng trong editor:** nút **🪟 Thiết kế Bảng UI** trên thanh trên.
- Cột trái liệt kê 9 bảng. Dưới *Bảng nhân vật* có 5 mục con là các tab (Thông tin, Hành trang, Kỹ năng, Thú cưng, Nhiệm vụ & Phím tắt). Dấu ● là đã chỉnh.
- **Chọn một bảng:** khung xem trước hiện cả màn hình (HUD vẽ mờ phía sau để biết bảng che chỗ nào). **Kéo thả** bảng để dời, biểu mẫu bên dưới có điểm neo 3x3, khoảng cách từ mép, tỉ lệ. Riêng bảng nhân vật còn chỉnh **vùng nội dung** (rộng x cao) và bảng tab: đổi tên, đổi thứ tự (mũi tên), ẩn / hiện.
- **Chọn một tab:** khung xem trước phóng to bảng và vẽ các khối trong tab. Kéo thả khối để dời, kéo **mép phải, mép dưới hoặc góc dưới phải** của khối đang chọn để đổi cỡ. Biểu mẫu có x, y, rộng, cao, ẩn / hiện và nút đặt lại.
- Phím mũi tên dịch 1px (Shift: 10px), giữ Alt để tắt bắt lưới, `Ctrl+Z` / `Ctrl+Y` hoàn tác / làm lại.
- Tab *Máy tính* / *Cảm ứng* chỉnh riêng từng bố cục, có nút **⇄ Chép cả bố cục sang…** và **↺ Đặt lại bố cục này**.
- Cột phải liệt kê **cảnh báo** (không chặn lưu): bảng bị cắt ngoài màn hình ở tỉ lệ 4:3, 16:9, 20:9, ẩn hết tab, ẩn khối chứa chức năng cần thiết, khối vượt ra ngoài vùng nội dung, khối nhỏ hơn mức tối thiểu, khối chồng lên nhau.
- *Áp dụng* đưa thay đổi vào editor, *Áp dụng & lưu* ghi luôn `data/ui_layout.json` (bản cũ để ở `.bak`).

**Cách tính vị trí.**
- **Bảng:** dùng đúng quy tắc của HUD (`anchor`, `x`, `y`, `scale`; xem mục *Thiết kế HUD*). Mặc định các bảng ở giữa màn hình, hộp hội thoại ở giữa cách mép dưới 24px.
- **Khối trong tab:** `x`, `y` tính từ **góc trên trái vùng nội dung**, `w`, `h` là rộng và cao. `w` hoặc `h` bằng `0` là khối tự theo nội dung (cao bằng danh sách, ô lưới...). Khối đã khai cả `w` và `h` thì **bị cắt** ở mép khối.
- **Vùng nội dung** của bảng nhân vật mặc định 690 x 440 (khoảng 200 đến 1400 rộng, 150 đến 900 cao).

**`data/ui_layout.json`** (chỉ ghi phần khác mặc định, mọi khoá đều tùy chọn):

```json
{
  "version": 1,
  "pc": {
	"character": {
	  "anchor": "tl", "x": 20, "y": 20, "scale": 0.9,
	  "content": [760, 440],
	  "order": ["info", "skills", "bag", "pets", "quests"],
	  "tabs": { "pets": { "name": "Đồng hành" }, "quests": { "visible": false } },
	  "blocks": { "bag.item": { "x": 340, "y": 20 }, "info.stats": { "w": 500, "h": 440 } }
	},
	"menu": { "scale": 1.2 }
  },
  "touch": { "dialogue": { "y": 40 } }
}
```

| Khoá (bảng) | Ý nghĩa |
|---|---|
| `anchor`, `x`, `y` | điểm neo và khoảng cách như HUD |
| `scale` | 0.3 đến 3 |
| `content` | `[rộng, cao]` vùng nội dung, chỉ bảng nhân vật |
| `tabs` | `{ID tab: {"name": "...", "visible": true/false}}`, chỉ bảng nhân vật |
| `order` | thứ tự hiển thị các tab, danh sách ID tab. Tab nào bỏ sót xếp cuối theo thứ tự cũ |
| `blocks` | `{ID khối: {"x", "y", "w", "h", "visible"}}` |

**11 khối của bảng nhân vật:**

| Tab | Khối |
|---|---|
| `info` | `info.char` (nhân vật + danh hiệu), `info.equip` (ô trang bị), `info.stats` (chỉ số, điểm cộng) |
| `bag` | `bag.grid` (túi đồ), `bag.item` (chi tiết vật phẩm) |
| `skills` | `skills.tree` (cây kỹ năng), `skills.detail` (chi tiết, ô phím) |
| `pets` | `pets.list`, `pets.detail` |
| `quests` | `quests.list` (nhiệm vụ), `quests.guide` (bảng phím tắt) |

**Chọn bố cục khi chạy:** dùng chung với HUD, theo `config.json` → `hud_layout_mode` (`auto`, `pc` hoặc `touch`).

**Thêm một khối hoặc bảng mới (cho người sửa code):** khai nó trong `data/ui_panels.json` (`panels` hoặc `blocks`, kèm giá trị mặc định, cỡ `min` và cỡ mẫu `mock` để editor vẽ), rồi trong script gọi `UiLayout.place_panel(bảng, "id")` hoặc `UiLayout.add_block(cha, "id", control)`. `validate.py` báo nếu id trong code mà danh mục thiếu, hoặc danh mục có mà code không dùng.

**Lưu ý:**
- Vùng nội dung mặc định của bảng nhân vật **cao 440** (trước là 392). Tab Thông tin vốn cao khoảng 430px nên bản cũ bị tràn.
- Trang *Nhiệm vụ & Phím tắt* không còn đường kẻ dọc giữa hai khối, vì giờ chúng là hai khối độc lập.
- Vị trí mặc định của các khối là **tính tay** (chiều cao một dòng chữ khoảng 18px), có thể lệch vài px so với bản vẽ cũ. Kích thước trong khung xem trước (`mock`) cũng chỉ là ước lượng.
- **Chưa chỉnh được bên trong:** các tab của Menu, nội dung cửa hàng, kho, đá dịch chuyển, cường hóa, khảm đá, cánh (chỉ đặt vị trí và tỉ lệ cả bảng) và bảng GM (luôn ở giữa).
- Khối đã khai cả `w`, `h` thì cắt phần thừa. Nếu chữ hay danh sách dài hơn khối thì bị cắt chứ không tràn ra.
- Bảng đã đặt `scale` khác 1 chưa kiểm tra với tooltip của ô đồ.
- `python3 tools/validate.py .` kiểm tra id lạ, kiểu số, khoảng giá trị, tab / khối khai sai bảng, ẩn khối cần thiết, và id dùng trong code mà danh mục thiếu.
- Chưa chạy thử trong Godot.

## Hoạt ảnh kỹ năng

Mặc định hiệu ứng kỹ năng là hình tạm vẽ bằng code (vòng sáng, tia, nhát chém). Muốn dùng hoạt ảnh do bạn vẽ: **mỗi kỹ năng một thư mục** `assets/effects/skills/<id kỹ năng>/`, bên trong là các file ảnh đặt đúng tên giai đoạn (bảng dưới). Giai đoạn nào có ảnh thì thay hình tạm của giai đoạn đó, giai đoạn nào chưa có vẫn dùng hình tạm, nên vẽ dần từng thứ một được. Chỉ áp dụng cho kỹ năng **tấn công** của người chơi (chưa có cho quái, thú cưng và kỹ năng buff / hồi).

**Định dạng ảnh:** một **dải khung xếp ngang** (hoặc lưới), mỗi khung là **hình vuông có cạnh bằng chiều cao ảnh**. Ví dụ ảnh 384x64 là 6 khung 64x64, ảnh 1024x128 là 8 khung 128x128. Với kiểu này **không cần khai gì thêm**: bỏ file vào đúng chỗ là chạy (14 khung hình mỗi giây). Vẽ nhân vật / hình **quay sang phải** (hình xoay theo hướng đánh khi cần) và nền trong suốt.

**Cách làm nhanh:**
1. Mở `art_src/skill_fx/template_frames.png` (khung vẽ có đánh số, 8 khung 64x64, vạch xanh là tâm) hoặc xem các mẫu trong `art_src/skill_fx/examples/` (xem chúng chạy ở `examples_preview.gif`).
2. Vẽ, lưu PNG, chép vào `assets/effects/skills/<id>/<giai đoạn>.png` (id là khoá trong `data/skills.json`, ví dụ `fire_sword`). Chép nguyên thư mục `examples/` vào `assets/effects/skills/` để thử ngay trên Hỏa kiếm, Băng tiễn, Băng tảng, Mũi tên bạc.
3. Muốn xem ảnh chạy trước khi vào game: mở `tools/fx_preview.html` bằng trình duyệt, kéo ảnh vào. Công cụ cho chỉnh số khung, tốc độ, nền, cộng sáng, và tự sinh đoạn khai báo dán vào `skills.json`.
4. Mở project trong Godot một lần để nó nhập ảnh. `python3 tools/validate.py .` báo gõ sai tên giai đoạn, thư mục sai id kỹ năng, ảnh không chia hết cho khung, giai đoạn không dùng cho loại kỹ năng đó.

| Giai đoạn | Phát khi nào, ở đâu | Thay hình tạm | Dùng cho loại kỹ năng |
|---|---|---|---|
| `cast` | Lúc tung, bám theo người chơi | (mới, không có hình tạm) | mọi kỹ năng tấn công |
| `slash` | Nhát chém lên mục tiêu, xoay theo hướng đánh | nhát chém cong | `target_hit`, `dash`, `chain_dash` |
| `projectile` | Đạn đang bay, lặp liên tục, xoay theo hướng bay | chấm / vệt đạn | `projectile` |
| `hit` | Lên **mỗi kẻ địch** trúng đòn | tia văng khi trúng | mọi kỹ năng tấn công |
| `beam` | Tia / vệt lướt: kéo giãn theo chiều dài, bắt đầu từ người đánh | tia sáng | `beam`, `dash`, `chain_dash`, `volley` |
| `warn` | Vùng cảnh báo trước khi rơi (khi có `delay`), vừa đường kính vùng, nằm dưới nhân vật | vòng cảnh báo | `aoe_self`, `aoe_target` |
| `area` | Vùng nổ hoặc vùng phép, vừa đường kính vùng; với `area` phát một lần ở nhịp đầu | vòng nổ / vòng mở đầu | `aoe_self`, `aoe_target`, `area` |
| `tick` | Mỗi nhịp của kỹ năng vùng (mưa lửa, mưa băng, mưa tên...) | toàn bộ hình tạm theo `fx` | `area` |
| `warn_line` | Vùng cảnh báo hình dải trước khi gai mọc, kéo giãn theo chiều dài đường gai | dải cảnh báo | `spike_line` |
| `body` | Thân của vật thể kỹ năng gọi ra: cổ thụ, tinh cầu, hố hút, lưỡi bay. Lặp liên tục suốt thời gian tồn tại | hình vẽ bằng code theo `look` | `turret`, `orbit`, `vortex`, `boomerang` |

Có `hit` thì hiệu ứng tia văng bằng code của kỹ năng đó được tắt, có `tick` thì hình tạm theo `fx` (mưa lửa, mưa băng...) được tắt, có `area` thì vòng sáng mở đầu bằng code được tắt.

**Tuỳ chỉnh (không bắt buộc):** khai khối `anim` trong `data/skills.json`, mỗi giai đoạn một object, chỉ cần ghi những gì khác mặc định:

```json
"fire_sword": {
  "kind": "target_hit",
  "anim": {
	"slash": { "frames": 6, "fps": 18, "scale": 1.25, "offset": [10, -4] },
	"hit":   { "blend": "add" },
	"cast":  { "follow": false, "duration": 0.4 }
  }
}
```

| Khoá | Ý nghĩa (mặc định) |
|---|---|
| `sheet` | Dùng ảnh khác thay vì `effects/skills/<id>/<giai đoạn>`, tính từ `assets/`, không có đuôi (ví dụ `"effects/shared/slash_a"`); nhiều kỹ năng dùng chung một ảnh |
| `frame_w`, `frame_h` | Kích thước một khung (vuông, cạnh = chiều cao ảnh) |
| `frames` | Số khung dùng (hết số khung có trong ảnh; có thể bớt khung cuối) |
| `fps` | Số khung mỗi giây (14) |
| `loop` | Lặp (chỉ `projectile` mặc định lặp); giai đoạn khác lặp thì dừng sau `duration`, không khai thì sau 1 giây |
| `duration` | Phát bao nhiêu giây (số khung / fps) |
| `scale` | Phóng to: nhân với kích thước ảnh, hoặc nhân với đường kính vùng khi `fit` bật (1.0) |
| `fit` | `true`: hình tự vừa đường kính vùng (mặc định cho `area`, `warn`) hoặc độ dày tia = `width` của kỹ năng; `false`: giữ kích thước ảnh |
| `offset` | Lệch `[x, y]` px so với điểm phát, không xoay theo hướng ([0, 0]) |
| `anchor` | Điểm gắn ảnh: `center` (giữa), `left` (đầu trái, mặc định cho `beam`), `bottom` (đáy giữa, cho cột lửa / cột băng mọc từ đất) |
| `rotate` | Xoay theo hướng đánh / bay (bật cho `slash`, `projectile`, `beam`) |
| `mirror` | Khi không xoay, lật ngang khi hướng sang trái (tắt) |
| `blend` | `"add"` cộng sáng (hợp lửa, điện, phép sáng), `"mix"` bình thường (mặc định) |
| `tint` | Nhân với màu `color` của kỹ năng, để vẽ ảnh trắng / xám dùng cho nhiều kỹ năng (tắt) |
| `layer` | `"above"` trên nhân vật (mặc định), `"floor"` dưới nhân vật (mặc định cho `warn`) |
| `follow` | Bám theo người chơi (bật cho `cast`) |
| `where`, `count` | Chỉ cho `tick`: `random` (mặc định, `count` điểm ngẫu nhiên trong vùng, mặc định 3), `targets` (giữa mỗi kẻ địch trúng), `feet` (chân mỗi kẻ địch) |

**Gợi ý khi vẽ:**
- Vẽ ở kích thước thật trong game (khung hình 960x540, nhân vật cao khoảng 48px): hình `hit` 48x48, nhát chém 64x64, vùng nổ 128x128 hoặc 256x256 (hình tự co theo bán kính kỹ năng).
- Vẽ tia (`beam`) bằng khung **vuông** (ví dụ 32x32) với tia nằm ngang ở giữa, hết khung từ trái sang phải: game kéo giãn khung đó theo chiều dài tia. Độ dày mặc định là chiều cao khung; bật `fit` để dày đúng `width` của kỹ năng.
- Đạn (`projectile`) vẽ quay sang phải, tâm ảnh là điểm va chạm.
- Ngọn lửa, điện, ánh sáng: thêm `"blend": "add"`; nền trong suốt vẫn cần có.
- Chưa chạy thử trong Godot: nên thử một kỹ năng trước (ví dụ chép `examples/fire_sword/`), xem hình có vừa vị trí và kích thước chưa rồi chỉnh `scale` / `offset`.

## Hoạt ảnh thực thể

Quái, Boss, thú cưng, NPC đồng hành, NPC đứng yên và thú cưỡi đều có thể có **hoạt ảnh theo trạng thái** do bạn vẽ, cộng với **hiệu ứng chiêu** của chúng. Cả hai đều theo quy tắc *có file thì dùng, không có thì giữ như cũ*: vẽ tới đâu chạy tới đó.

### Sheet trạng thái (thân nhân vật)

Sprite chính (`"sprite": {"path": ...}` trong `monsters.json`, `npcs.json`, `pets.json`, `mounts.json`) vẫn là sheet cũ: cột 0 đứng yên, các cột đầu là chu kỳ đi bộ. Muốn có thêm hoạt ảnh, đặt các sheet **cạnh sheet chính**, tên `<path>_<trạng thái>.png`. Ví dụ sprite `monsters/wolf` thì `monsters/wolf_attack.png`, `monsters/wolf_die.png`.

**Xếp sheet giống sheet chính:** mỗi **hàng** là một hướng (xuống, trái, phải, lên), mỗi **cột** là một khung; khung cùng kích thước với `frame_w` x `frame_h` của sprite. Sheet chỉ có **một hàng** thì dùng cho mọi hướng, vẽ nhìn sang phải, game lật cho hướng trái. Số khung mặc định là số cột của ảnh.

| Trạng thái | Phát khi nào | Kiểu |
|---|---|---|
| `idle` | Đứng yên (thay cột 0 của sheet chính) | lặp |
| `walk` | Di chuyển (thay chu kỳ đi bộ của sheet chính) | lặp |
| `talk` | NPC đang nói chuyện với bạn | lặp |
| `attack` | Đòn đánh thường, hoặc chiêu tấn công không có sheet riêng | một lần |
| `cast` | Niệm / gồng chiêu (quái giữ khung cuối trong lúc gồng), chiêu hỗ trợ của thú | một lần |
| `hurt` | Trúng đòn (không ngắt `attack` / `cast` đang phát) | một lần |
| `die` | Quái gục: phát hết, giữ xác `hold` giây (0,8) rồi mờ dần mới biến mất | một lần |
| `dash` | Quái lao tới (chiêu `charge`) | lặp trong lúc lao |
| `<id chiêu>` | Hoạt ảnh **riêng** của một chiêu, ưu tiên hơn `attack` / `cast` (ví dụ `monsters/wolf_pounce.png`) | một lần |
| `<id chiêu>_cast`, `<id chiêu>_dash` | Gồng / lao riêng của chiêu quái (ưu tiên hơn `cast` / `dash`) | |
| `open`, `active` | NPC rương đồ khi bảng Kho đồ đang mở (một lần) / đá dịch chuyển đã chạm (lặp) | |

**Trạng thái nào có sheet thì dùng, thiếu thì quay về sheet chính**, nên có thể chỉ vẽ `attack` và `die` mà thôi. Nếu chưa có sheet chính nhưng có `idle` / `walk` thì dùng chúng. `anims` trong khối `sprite` chỉnh từng trạng thái, chỉ cần ghi những gì khác mặc định:

```json
"wolf": {
  "sprite": {
	"path": "monsters/wolf", "frame_w": 32, "frame_h": 32, "walk_frames": 4, "fps": 8,
	"anims": {
	  "attack": { "frames": 5, "fps": 14, "hit_frame": 2 },
	  "die":    { "hold": 1.2 },
	  "pounce": { "frame_w": 64, "frame_h": 48 }
	}
  }
}
```

| Khoá (`anims.<trạng thái>`) | Ý nghĩa (mặc định) |
|---|---|
| `sheet` | Dùng ảnh khác thay vì `<path>_<trạng thái>`, tính từ `assets/`, không có đuôi; nhiều quái dùng chung một ảnh được |
| `frames` | Số khung dùng (số cột của ảnh) |
| `fps` | Số khung mỗi giây (idle / talk 6, walk lấy `fps` của sprite, attack 12, cast 10, hurt 12, die 10, chiêu riêng 12) |
| `hit_frame` | Khung (đếm từ 0) mà đòn **thật sự trúng**. Khác 0 thì sát thương, hiệu ứng trúng và đạn chờ tới khung đó; để 0 thì trúng ngay lúc bắt đầu đánh |
| `frame_w`, `frame_h` | Khung riêng của trạng thái này (ví dụ đòn vung rộng 64x48 trong khi đứng đi là 32x32); luôn căn giữa-đáy tại chân |
| `loop` | Lặp (idle, walk, talk, dash, active mặc định lặp) |
| `scale`, `foot_offset` | Phóng to / dịch dọc, mặc định theo sprite |
| `dir_rows`, `flip_left` | Hàng theo hướng (mặc định `[0, 1, 2, 3]`); sheet một hàng có lật hướng trái không (`true`) |
| `hold` | Chỉ `die`: giây giữ xác sau khi gục xong (0,8), mờ dần trong 0,4 giây cuối |

**Ai phát trạng thái nào:**
- **Quái / Boss:** đánh thường phát `attack` (đòn trúng ở `hit_frame`, người chơi chạy thoát trong lúc vung thì đòn trượt); trúng đòn phát `hurt`; gục phát `die`. Chiêu của Boss: gồng chiêu phát `<id>_cast` rồi `cast` (giữ khung cuối suốt thời gian cảnh báo), ra đòn phát `<id>` rồi `attack`, `charge` phát `<id>_dash` / `dash` trong lúc lao. Chiêu có `hit_frame` thì chờ tới khung đó mới gây sát thương (thêm một pha ngắn sau khi hết gồng).
- **Thú cưng và NPC đồng hành:** đánh thường phát `attack`; chiêu `strike` phát `<id>` rồi `attack`; `bolt`, `nova` và chiêu hỗ trợ (`heal`, `mana`, `buff`) phát `<id>` rồi `cast`. NPC đồng hành dùng chính sprite của NPC trong `npcs.json`, nên một bộ sheet dùng cho cả lúc đứng yên ở làng lẫn lúc đi theo đánh quái.
- **NPC đứng yên:** `idle` lặp, `talk` khi bảng hội thoại đang mở với NPC đó. Thêm `"face_player": true` vào khối `sprite` để NPC quay về phía bạn khi bạn đứng trong `face_range` px (160); mặc định luôn nhìn xuống. Rương đồ phát `open`, đá dịch chuyển phát `active` (khi đã chạm).
- **Thú cưỡi:** `idle` / `walk` thay hình đứng và đi; `hurt` khi người cưỡi trúng đòn. Lớp phủ `sprite_front` cũng có sheet trạng thái riêng theo cùng quy tắc (`<path>_walk`...). Đánh thường hoặc dùng kỹ năng thì người chơi tự xuống thú nên thú cưỡi không có `attack` / `cast`.
- **Người chơi** vẫn dùng bộ ghép lớp (Paperdoll), không thuộc mục này.

### Hiệu ứng chiêu của quái, Boss, thú cưng, NPC

Dùng đúng cơ chế sprite sheet của *Hoạt ảnh kỹ năng* (dải khung xếp ngang, mặc định khung vuông cạnh = chiều cao ảnh, khối `anim` chỉnh), mỗi loại một thư mục gốc:

| Thư mục | Của ai | Khối `anim` khai ở |
|---|---|---|
| `assets/effects/monster_skills/<id chiêu>/<giai đoạn>.png` | chiêu Boss / Tinh Anh / Thủ lĩnh | `data/monster_skills.json` |
| `assets/effects/pet_skills/<id chiêu>/<giai đoạn>.png` | chiêu thú cưng | chiêu trong `skills` của `data/pets.json` |
| `assets/effects/npc_skills/<id chiêu>/<giai đoạn>.png` | chiêu NPC đồng hành | chiêu trong `bond.recruit.skills` của `data/npcs.json` |
| `assets/effects/attacks/<id quái / thú / NPC>/<giai đoạn>.png` | **đòn đánh thường** | khối của quái trong `monsters.json`, hoặc `attack` của thú / `bond.recruit.attack` của NPC |
| `assets/effects/status/<id>/cast.png` | **hồi phục và hồi sinh** (`potion_hp`, `potion_mp`, `heal`, `mana`, `revive`) | `config.json` → `status_fx`, xem mục *Hiệu ứng hồi phục và hồi sinh* |

Id chiêu của thú cưng và đồng hành nên khác nhau giữa các con (thư mục dùng chung theo id); `validate.py` cảnh báo nếu trùng.

| Giai đoạn | Phát khi nào | Dùng cho |
|---|---|---|
| `cast` | Bám theo người ra chiêu lúc gồng (quái) / lúc bắt đầu (thú, NPC) | mọi chiêu |
| `warn` | Vùng cảnh báo hình tròn trên đất suốt thời gian gồng (các khung giãn đều hết thời gian đó) | quái `aoe_self`, `aoe_target` |
| `warn_line` | Dải cảnh báo của đòn lao, xoay theo hướng lao, kéo dài theo `length`, dày theo `width` | quái `charge` |
| `area` | Vùng nổ lúc ra đòn, vừa đường kính vùng | quái `aoe_self`, `aoe_target`, `summon`, `buff`; thú / NPC `nova`, `heal`, `mana`, `buff` (tại chủ) |
| `projectile` | Đạn đang bay (lặp), xoay theo hướng bay | quái `projectile` |
| `beam` | Vệt kéo giãn từ người ra chiêu: vệt lao của `charge`, tia `bolt`, đòn đánh thường tầm xa | quái `charge`; thú / NPC `bolt`; `attacks` |
| `slash` | Nhát chém lên mục tiêu, xoay theo hướng đánh | thú / NPC `strike`; `attacks` (cận chiến) |
| `hit` | Lên mục tiêu mỗi lần trúng | mọi chiêu tấn công và đòn đánh thường |

Khoá `anim` dùng như ở kỹ năng người chơi (xem bảng khoá ở mục *Hoạt ảnh kỹ năng*), thêm hai khoá:
- `stretch`: nếu giai đoạn có thời gian cố định (cảnh báo = thời gian gồng) thì giãn các khung đều ra hết thời gian đó (bật cho `warn`, `warn_line`).
- `zone`: chỉ cho `warn`, `warn_line`: vùng đỏ vẽ bằng code còn lại bao nhiêu khi đã có sprite cảnh báo. `"edge"` (mặc định) chỉ còn viền mảnh để người chơi vẫn thấy ranh giới trúng đòn, `"full"` giữ cả vùng tô đầy, `"hide"` ẩn hẳn (hoạt ảnh tự thể hiện vùng nguy hiểm; chỉ nên dùng khi hình đã đủ rõ).

Không có sheet thì dùng hình tạm bằng code như cũ (vòng sáng, tia, nhát chém); có sheet cho giai đoạn nào thì thay đúng giai đoạn đó.

### Cách làm nhanh

1. Mở `art_src/entity_anim/template_4dir_32x48.png` (hoặc `64x64`, `1row_48x48`): khung có đánh số, vạch vàng là chân, vạch xanh là tâm. Xem bộ mẫu con thú trong `art_src/entity_anim/examples/monsters/` (chạy ở `examples_preview.gif`).
2. Vẽ, lưu PNG, đặt cạnh sprite chính với đúng tên `<path>_<trạng thái>.png`. Khối `sprite` phải có `frame_w` / `frame_h`, không thì game coi mỗi ảnh là một khung.
3. Xem ảnh chạy trước khi vào game: mở `tools/anim_preview.html` bằng trình duyệt, kéo ảnh vào. Công cụ đoán loại sheet theo tên file, hiện 4 hướng cùng lúc kèm vạch chân, báo ảnh không chia hết cho khung, và sinh đoạn `anims` để dán.
4. Hiệu ứng chiêu: chép thư mục `art_src/entity_anim/examples/effects/` vào `assets/effects/` để thử ngay trên `king_slam`, `king_spit`, `chief_charge`, `bite`, `rend`, `guard_whirl`, `guard_slash` và đòn đánh thường của sói.
5. Mở project trong Godot một lần để nhập ảnh. `python3 tools/validate.py .` báo gõ sai tên trạng thái (ví dụ `wolf_atack.png`), `hit_frame` ≥ số khung, ảnh không chia hết cho khung, thiếu `frame_w` / `frame_h`, thư mục sai id chiêu, giai đoạn không hợp với loại chiêu.

**Gợi ý khi vẽ:**
- Mọi trạng thái của một thực thể dùng cùng cỡ khung và cùng gốc chân (đáy giữa khung) để không bị nhảy vị trí khi đổi trạng thái. Đòn vung rộng thì đặt `frame_w` / `frame_h` riêng cho trạng thái đó.
- Hoạt ảnh gục nên có vài khung cuối đứng yên (xác nằm lại), game giữ khung cuối `hold` giây rồi mờ dần.
- Muốn đòn trúng đúng lúc vung kiếm / vồ: đặt `hit_frame` là khung có đòn chạm mục tiêu. Hoạt ảnh ngắn quá 1 khung thì để mặc định 0.
- Chưa chạy thử trong Godot: thử một con quái trước (ví dụ chép bộ `wolf` vào `assets/monsters/`, thêm `frame_w`, `frame_h`, `anims` như trên), xem hình có vừa vị trí chưa rồi nhân ra các con khác.

**Giới hạn:** người chơi chưa dùng cơ chế này (xem *Diện mạo nhân vật*); quái đang bị đóng băng vẫn chạy hoạt ảnh đứng; thú cưng không có `die` / `hurt` vì bất tử; hoạt ảnh chiêu của quái triệu hồi dùng id chiêu và sprite của chính nó.

## Thêm nội dung

Tất cả làm bằng cách sửa JSON, không cần động tới code:

- **Vật phẩm mới**: dễ nhất là *🎒 Sửa Vật phẩm* trong `map_editor.html` (mục *Trình sửa Vật phẩm / Trang bị*). Hoặc thêm tay khối vào `items.json` (`type` là `consumable`, `equip`, `material`, `gift`, `companion` hoặc `chest`). Trang bị cần `slot`, `quality`, `main` (khoảng chỉ số chính, ví dụ `{"hp": [20, 30]}`), `req_level`, có thể giới hạn `classes` (xem mục *Trang bị và phẩm chất*).
- **Quái mới**: thêm vào `monsters.json`, rồi đặt một `spawner` trong map: `{"monster": "id", "pos": [x, y], "radius": 4, "max": 3}` (tọa độ tính theo ô). Boss, quái Tinh Anh và Thủ lĩnh xem mục *Boss, quái Tinh Anh và Thủ lĩnh*.
- **Map mới**: dùng *Trình soạn bản đồ* (mục bên dưới), hoặc copy một file trong `data/maps/`. `grid` là các dòng ký tự, mỗi ký tự khai báo trong `tiles` (`solid: true` là ô chặn). Nối map bằng `portals` (`rect` là `[x, y, rộng, cao]` theo ô, `to` là id map đích, `spawn` là tên điểm xuất hiện bên map đích). Tên file map chính là id map.
- **NPC / nhiệm vụ**: dễ nhất là dùng **Trình sửa NPC** trong `map_editor.html` (nút *👤 Sửa NPC*). Hoặc sửa tay: thêm NPC vào `npcs.json` rồi đặt vào `npcs` của map. Nhiệm vụ cần `giver` trùng id NPC giao, và NPC đó phải liệt kê id nhiệm vụ trong mảng `quests`. Mục tiêu `kill` dùng `target` (id quái), mục tiêu `collect` dùng `item` (id vật phẩm).
- **Kỹ năng mới**: dễ nhất là *✨ Sửa Kỹ năng* trong `map_editor.html` (mục *Trình sửa Kỹ năng*): chọn loại, thông số, lớp, cách học, hiệu ứng.
- **Lớp / kỹ năng mới (sửa tay)**: thêm vào `classes.json` / `skills.json`. Loại kỹ năng (`kind`) gồm các loại tấn công (xem mục *Kỹ năng, điểm kỹ năng và chỉ số*), `buff`, `heal` và `passive` (bị động: luôn có hiệu lực khi đủ cấp, khai báo `"stats": {"hp_pct": 5}`); thông số của từng loại xem các kỹ năng mẫu.
- **Cây kỹ năng**: trường `"parent": "<id kỹ năng>"` trong `skills.json` nối một kỹ năng vào nhánh của kỹ năng khác (bỏ trống = kỹ năng gốc). Tab *Kỹ năng* tự xếp cây theo trường này. Parent phải cùng lớp và mở khóa ở cấp thấp hơn hoặc bằng kỹ năng con. Chỉ 5 kỹ năng chủ động đầu của mỗi lớp có phím 1–5 / nút trên HUD, nên kỹ năng bị động phải đặt **sau** 5 kỹ năng đó trong danh sách `skills` của lớp.

Sau khi sửa dữ liệu, kiểm tra nhanh tham chiếu chéo (NPC, quest, vật phẩm, map, cổng có tồn tại không) bằng `tools/validate.py`:

```
python3 tools/validate.py .
```

## Bảng GM (cheat để thử game)

Bấm **F1** hoặc nút **GM** (chữ đỏ, góc trên bên phải) để mở. Bảng có 4 tab:

| Tab | Làm được gì |
|---|---|
| Nhân vật | Đặt cấp / +1 / +10 / cấp tối đa; cộng EXP, vàng, Gem; nhận mọi thú cưng & thú cưỡi, tăng cấp thú cưng; cộng điểm chỉ số và điểm kỹ năng; đặt lại điểm đã cộng; đưa mọi kỹ năng tấn công lên cấp tối đa; hồi đầy HP / MP |
| Vật phẩm | Danh sách mọi vật phẩm (lọc theo loại, tìm theo tên hoặc id, màu theo phẩm chất; bấm đúp để nhận); nhận cả bộ trang bị của một phẩm chất cho lớp hiện tại; dọn sạch túi đồ |
| Quái & Map | Sinh quái / Boss / bản Tinh Anh / bản Thủ lĩnh quanh người; **Gọi bù nhìn tập luyện** / **Xoá bù nhìn tập luyện**; **Gọi Boss ngẫu nhiên tới map này** / **Xoá Boss ngẫu nhiên**; đặt hoặc xoá bộ đếm Tinh Anh của map; hạ toàn bộ quái trong map; hồi sinh Boss ngay; dịch chuyển tới bất kỳ map nào; nút **Mở mọi đá dịch chuyển** (coi như đã chạm mọi đá) |
| Chế độ thử | Bất tử, MP vô hạn, không hồi chiêu, giết 1 đòn, quái đứng yên, Tinh Anh luôn xuất hiện, Thủ lĩnh luôn xuất hiện; hệ số sát thương (đến x1000), tốc độ, EXP và vàng, tỉ lệ rơi đồ |

Tab *Chế độ thử* có thêm mục **Cảnh gục**: chọn một cảnh rồi bấm *Xem thử cảnh gục* để xem ngay mà không chết thật (không tính lượt xem, không phạt), hoặc *Gục ngay* để chết thật.

Tab *Chế độ thử* còn có mục **Môi trường**: ép giờ trong ngày (ô nhập + nút Sáng / Trưa / Chiều / Đêm), ép thời tiết (mưa, tuyết, bão, đom đóm, tàn lửa...), đổi chất lượng đồ họa và bật / tắt bóng đổ để xem thử ngay; nút *Môi trường về theo map* hủy hết. Không lưu vào file save.

Chế độ thử không lưu vào file save, và HUD hiện một dòng đỏ ("GM: ...") khi đang bật để bạn không quên tắt. Quái GM sinh ra vẫn cho EXP, vàng, đồ rơi và tính nhiệm vụ như quái thường; riêng Boss sinh bằng GM không đặt giờ chờ hồi sinh.

**Trước khi phát hành:** đặt `"gm_enabled": false` trong `data/config.json`. Khi tắt, nút GM / phím F1 biến mất và mọi cờ cheat đều vô hiệu (`Game.cheat()` luôn trả về mặc định). `tools/validate.py` nhắc bạn khi cờ này còn bật. Hành động GM nằm trong `scripts/systems/gm.gd`, giao diện trong `scripts/ui/gm_panel.gd`; muốn thêm một cờ chế độ thử mới thì thêm vào `GM.FLAG_NAMES` và đọc nó bằng `Game.cheat("tên")` ở chỗ cần tác dụng.

### Bù nhìn tập luyện

Quái có `"dummy": true` trong `data/monsters.json` (hiện có `training_dummy` — **Bù nhìn tập luyện**) dùng để thử kỹ năng, cơ chế và số liệu sát thương:

- **Bất tử**: không mất máu, không chết, không cho EXP / vàng / đồ, không bị hất lùi hay hút đi. Đòn "giết 1 đòn" (GM) và hiệu ứng đột tử không áp dụng lên nó, nên số đo luôn là sát thương thật.
- **Không AI**: đứng yên, không đuổi, không đánh, không về chỗ sinh. Vẫn nhận đủ trạng thái (làm chậm, trói, choáng, đóng băng, cháy, bỏng lạnh, trúng độc) và sát thương theo thời gian trôi như quái thật.
- **Hiện số liệu ngay trên đầu**: bảng số liệu chỉ hiện khi vừa nhận sát thương và tồn tại 5 giây (`DUMMY_SHOW_SECONDS` trong `monster.gd`): sát thương của đòn trực tiếp gần nhất (có `!` nếu chí mạng), DoT mỗi giây kèm số hiệu ứng đang chạy và tổng DoT, cùng tổng sát thương / số đòn / số nhịp DoT.
- **Đặt sẵn ở làng**: khối `spawners` của `data/maps/village.json` có một bù nhìn ở ô `[16, 12]`. Bảng GM (tab *Quái & Map*) có nút **Gọi bù nhìn tập luyện** (sinh quanh người, theo ô *Số lượng*) và **Xoá bù nhìn tập luyện**.
- Ở map an toàn (làng), Auto đánh / Auto kỹ năng vốn bị chặn; có bù nhìn trong bán kính 320 px thì Auto vẫn luyện được.
- Hình vẽ bằng code trong `Monster._draw_dummy_body()`; muốn dùng ảnh riêng thì thêm `"sprite": {"path": "monsters/..."}` cho `training_dummy` như quái khác.
- Khung mục tiêu của HUD ẩn thanh máu khi nhắm bù nhìn (vì nó bất tử); số liệu đã hiện trên đầu.

## Kỹ năng, điểm kỹ năng và chỉ số

**Điểm kỹ năng.** Mỗi cấp nhân vật +1 điểm (`config.json` → `points_per_level`). Vào tab *Kỹ năng*, chọn một kỹ năng đã mở rồi bấm *Nâng cấp* để tăng cấp kỹ năng từ 1 lên tối đa 10 (`max_skill_level`). Mỗi cấp tăng 12% sát thương gốc của chiêu (`skill_level_scale` trong `stat_rules.json`). Nút kỹ năng trên HUD không hiện cấp kỹ năng, xem cấp trong tab *Kỹ năng*. Cấp kỹ năng tính thêm cả "Kỹ năng tấn công +N" từ vũ khí, nên có thể vượt 10.

**Hiệu ứng đặc biệt cấp 10.** Khi cấp kỹ năng đạt `special_level` (10), khối `special` của kỹ năng trong `skills.json` có hiệu lực. Các khoá hỗ trợ:

| Khoá | Tác dụng |
|---|---|
| `lifesteal`, `manaleech` | tỉ lệ sát thương gây ra → hồi HP / MP |
| `force_crit` | chắc chắn chí mạng |
| `crit_add`, `crit_dmg_add` | cộng thêm tỉ lệ chí mạng / sát thương chí mạng (0.5 = +50%) cho riêng chiêu này |
| `weaken_chance`, `weaken_pct`, `weaken_dur` | tỉ lệ làm quái giảm `weaken_pct` sát thương gây ra trong `weaken_dur` giây |
| `burn_chance`, `burn_hp_pct`, `burn_dur` | tỉ lệ gây **cháy**: mất HP bằng `burn_hp_pct` (mặc định 0.10 = 10%) HP tối đa của người tung mỗi giây trong `burn_dur` giây; kèm `weaken_pct` + `weaken_dur` thì giảm luôn sát thương quái gây ra |
| `dot_chance`, `dot_pct`, `dot_dur` | tỉ lệ gây DoT theo % HP tối đa của quái: mất `dot_pct`% HP tối đa mỗi giây |
| `freeze_chance`, `freeze_dur`, `chill_mp_pct`, `chill_dur` | tỉ lệ đóng băng; kèm **bỏng lạnh** mất HP bằng `chill_mp_pct` (1.0 = 100%) MP tối đa của người tung mỗi giây trong `chill_dur` giây |
| `kill_normal`, `kill_elite`, `kill_boss` | tỉ lệ đột tử theo hạng quái |
| `mark_delay`, `mark_mult`, `mark_force_crit`, `mark_crit_dmg_add` | đánh dấu mục tiêu, sau `mark_delay` giây bung gai gây `mark_mult` lần sát thương |

Các hiệu ứng theo xác suất được tung **một lần cho mỗi kẻ địch trong mỗi lần dùng kỹ năng** (lần trúng đầu tiên), nên chiêu đánh nhiều nhịp không "quay số" lại ở mỗi nhịp. Boss, Thủ lĩnh và Tinh Anh chịu đóng băng / trói / giảm sát thương ngắn hơn và mất % HP chậm hơn (`config.json` → `status`).

**Loại kỹ năng tấn công** (`kind`): `target_hit`, `projectile`, `aoe_self`, `aoe_target`, `beam` (tia thẳng), `dash` (lướt xuyên mục tiêu), `chain_dash` (lướt qua từng mục tiêu), `area` (vùng nhiều nhịp: `center` là `self` hoặc `target`, `ticks`, `interval`, `max_targets`, `fx` chọn hình ảnh, có thể kèm `root_dur`, `dot_pct`/`dot_dur`, `slow`), `volley` (bắn từng mục tiêu một). Thông số từng loại xem `scripts/entities/skill_exec.gd` và các kỹ năng mẫu; mọi kỹ năng được thực thi trong file đó. `damage_mult` là hệ số sát thương **mỗi lần trúng**. Còn 11 loại nâng cao (`spike_line`, `lightning_strike`, `chain_lightning`, `turret`, `meteor`, `shockwave`, `cone`, `orbit`, `vortex`, `boomerang`, `leap`) và các trạng thái dùng chung được mô tả ở mục *Kỹ năng nâng cao* ngay bên dưới.

### Kỹ năng nâng cao

Ngoài các loại cơ bản ở trên, `skills.json` còn có **11 loại tấn công nâng cao** để bạn ghép ra nhiều kiểu chiêu mà không cần sửa code. Trong *✨ Sửa Kỹ năng* chọn loại ở tab *Thông tin*, hoặc tạo kỹ năng từ một **mẫu nhanh** (ô *Loại* có nhóm "Mẫu: ..."): Cổ thụ phóng gai độc, Cổ thụ bắn tia sáng, Tinh thể băng bắn mảnh băng, Trụ lửa bắn cầu lửa nổ lan, Thiên thạch khổng lồ, Mưa thiên thạch, Mưa sét, Gai đất gây choáng, Sóng băng làm chậm, Hố đen hút mạnh. Các khoá bỏ trống thì game dùng mặc định ghi trong bảng. Mọi loại đều có `unlock_level`, `mp`, `cooldown`, `damage_mult` và `color` như kỹ năng khác. `damage_mult` là hệ số sát thương **mỗi lần trúng**.

| `kind` | Chiêu | Khoá riêng (mặc định) |
|---|---|---|
| `spike_line` | Phóng một đường thẳng về phía mục tiêu, gai nhọn trồi lên lần lượt dọc đường | `length` (260) dài, `spikes` (7) số gai, `spike_radius` (28) bán kính mỗi gai, `delay` (0.3) giây cảnh báo, `interval` (0.07) giây giữa hai gai, `rehit` (tắt): bật thì một kẻ địch có thể trúng nhiều gai |
| `lightning_strike` | Sét giáng xuống các kẻ địch gần nhất quanh người | `radius` (240) bán kính tìm mục tiêu, `max_targets` (4), `bolts` (1) tia mỗi tên, `delay` (0.5) cảnh báo, `interval` (0.12) giữa các tia, `strike_radius` (40) bán kính nổ mỗi tia, `track` (bật): sét đuổi theo mục tiêu đang chạy |
| `chain_lightning` | Sét đánh mục tiêu đầu rồi nảy sang kẻ địch gần đó | `range` (220), `jumps` (4) số lần nảy, `jump_range` (150), `decay` (0.85) sát thương còn lại sau mỗi lần nảy, `interval` (0.1) |
| `turret` | Gọi cổ thụ / tinh thể / trụ đá / tượng đứng yên, tự bắn vào kẻ địch gần nhất | `place`, `distance`, `range` (xem bên dưới), `duration` (10), `look`, `radius` (220) tầm bắn, `interval` (1.0), `max_targets` (3), `shot`, `shot_speed` (450), `blast` (không nổ lan), `status_gap` (2) |
| `meteor` | Thiên thạch rơi xuống mục tiêu, nổ vùng | `range` (240), `radius` (110) bán kính nổ, `delay` (0.9) thời gian rơi cũng là cảnh báo, `count` (1) số quả, `spread` (110) bán kính rải khi nhiều quả, `fall_gap` (0.25) |
| `shockwave` | Vòng sóng lan từ người ra, trúng mỗi kẻ địch một lần mỗi vòng | `radius` (200), `speed` (420), `rings` (1), `interval` (0.25), `thickness` (44) |
| `cone` | Chém quạt trước mặt | `range` (120), `angle` (100) độ, tối đa 360, `hits` (1), `interval` (0.12) |
| `orbit` | Các tinh cầu xoay quanh người, chạm kẻ địch là gây sát thương | `count` (3), `orbit_radius` (70), `duration` (8), `rot_speed` (3.2) rad/giây, `orb_radius` (22), `tick` (0.5), `status_gap` (2) |
| `vortex` | Hố hút kéo kẻ địch về tâm và gây sát thương theo nhịp | `place`, `distance`, `range`, `radius` (120), `duration` (5), `pull` (90) lực hút, 0 là không hút, `tick` (0.5), `status_gap` (2) |
| `boomerang` | Ném lưỡi bay ra rồi quay về, trúng mỗi kẻ địch một lần lúc đi, một lần lúc về | `range` (220), `speed` (360), `hit_radius` (26) |
| `leap` | Nhảy bổ tới mục tiêu rồi nổ vùng chỗ tiếp đất | `range` (200), `radius` (90), `jump_time` (0.35) |

**Trạng thái dùng được cho mọi loại tấn công** (không chỉ loại nâng cao), điền thẳng vào khối kỹ năng. Trong editor chúng nằm ở mục *Trạng thái gây lên kẻ địch* của tab *Thông số*:

| Khoá | Tác dụng |
|---|---|
| `slow`, `slow_duration` | làm chậm kẻ địch (0.3 = chậm 30%) trong `slow_duration` giây (2) |
| `root_dur` | trói chân (giây) |
| `stun_dur` | gây choáng (giây), kẻ địch đứng yên, không đánh |
| `paralyze_dur` | gây tê liệt (giây): giảm 50% phòng thủ và tốc độ, mỗi lần ra đòn có 50% không ra được đòn. Chỉnh riêng bằng `paralyze_def`, `paralyze_speed`, `paralyze_miss` (0–1, mặc định 0.5) |
| `dot_pct`, `dot_dur` | mất `dot_pct`% HP tối đa mỗi giây trong `dot_dur` giây (DoT theo % HP tối đa của quái) |
| `poison_def_pct`, `poison_dur` | **trúng độc**: mất HP bằng `poison_def_pct` (1.0 = 100%) giáp của người tung mỗi giây trong `poison_dur` giây (5) |
| `knockback` | hất lùi (px), hướng đẩy từ người đánh hoặc tâm chiêu ra xa |

Boss, Thủ lĩnh và Tinh Anh chịu choáng, trói và làm chậm yếu hơn quái thường, giống các hiệu ứng khống chế khác. Với chiêu đánh nhiều lần (đường gai, sét nhiều tia, vật thể gọi ra), trạng thái chỉ gây **một lần cho mỗi kẻ địch** trong mỗi lần tung, riêng vật thể gây lại sau `status_gap` giây.

**Vật thể kỹ năng gọi ra** (`turret`, `orbit`, `vortex`, `boomerang`) tồn tại độc lập sau khi tung. Dùng lại cùng kỹ năng thì vật thể cũ biến mất và được thay bằng vật thể mới (riêng `boomerang` thì không).
- `place` (`turret`, `vortex`): `front` đặt trước mặt người chơi cách `distance` px, `self` đặt dưới chân, `target` đặt tại mục tiêu gần nhất trong tầm `range` (không có mục tiêu thì kỹ năng không tung và không tốn MP).
- `look` (`turret`): `tree` cổ thụ, `crystal` tinh thể, `totem` trụ đá, `statue` tượng. Chưa có ảnh thì game vẽ bằng code.
- `shot` (`turret`): `thorn` gai độc, `bolt` cầu năng lượng, `fire` cầu lửa, `ice` mảnh băng, `arrow` mũi tên, `beam` tia sáng trúng ngay không bay. `blast` đặt bán kính px thì đạn nổ lan quanh điểm trúng.

**Hoạt ảnh của các loại mới.** Hai giai đoạn mới `warn_line` và `body` (xem bảng ở mục *Hoạt ảnh kỹ năng*). Mỗi loại dùng các giai đoạn sau, không vẽ giai đoạn nào thì giai đoạn đó dùng hình tạm bằng code:
- `spike_line`: `warn_line` (dải cảnh báo), `area` (mỗi gai, vừa đường kính `spike_radius`).
- `lightning_strike`: `warn` (vòng cảnh báo), `beam` (tia sét kéo từ trên trời xuống mục tiêu), `area` (vụ nổ chỗ sét đánh).
- `chain_lightning`: `beam` (đoạn sét nối hai mục tiêu).
- `turret`: `body` (thân cổ thụ, mặc định gắn ở đáy giữa ảnh), `projectile` (đạn), `beam` (kiểu `shot` là `beam`), `area` (vòng triệu hồi 90px lúc đặt trụ, cũng là hình nổ lan mỗi lần đạn nổ khi có `blast`, nên vẽ ảnh dùng được cho cả hai).
- `meteor`: `warn` (vòng cảnh báo), `projectile` (thiên thạch rơi), `area` (vụ nổ).
- `shockwave`: `area` (vòng sóng, các khung phát đều trong thời gian sóng lan).
- `cone`: `slash` (nhát quạt, xoay theo hướng đánh).
- `orbit`, `boomerang`: `body` (mỗi tinh cầu / lưỡi bay), thêm `"rotate": true` trong `anim.body` để ảnh tự xoay.
- `vortex`: `body` (hố hút, vừa đường kính `radius`), `area` (vòng mở đầu, phát một lần khi hố xuất hiện).
- `leap`: `beam` (vệt nhảy), `area` (vụ nổ chỗ tiếp đất).

Trong tab *Hiệu ứng* của *✨ Sửa Kỹ năng*, mỗi giai đoạn có gợi ý riêng theo loại kỹ năng đang chọn. `tools/validate.py` kiểm các khoá trên (kiểu số, giá trị `place` / `look` / `shot` hợp lệ, `decay` trong (0, 2] (dưới 1 là yếu dần sau mỗi lần nảy), `angle` tối đa 360), cảnh báo khi gai hay tinh cầu quá nhiều, khi dùng khoá trạng thái trên kỹ năng không tấn công, và khi giai đoạn hoạt ảnh không hợp với loại kỹ năng.

**Mẫu có sẵn** (12 kỹ năng, đều là kỹ năng chỉ học được: học qua NPC `captain` hoặc `sage`, hoặc bấm *Học tất cả* trong bảng GM (F1)):
- Đấu sĩ, học từ Đội trưởng Rex: `earth_spikes` (Gai đất, `spike_line` gây choáng), `war_leap` (Nhảy bổ, `leap`), `blade_fan` (Chém quạt, `cone`), `shock_stomp` (Dậm đất, `shockwave` 2 vòng).
- Pháp sư, học từ Pháp sư Mira: `thunder_call` (Triệu sét, `lightning_strike`), `chain_thunder` (Sét lan, `chain_lightning`), `meteor_crash` (Thiên thạch, `meteor` 6x sát thương kèm choáng và thiêu đốt), `gravity_well` (Hố trọng lực, `vortex`), `arcane_orbs` (Tinh cầu phép, `orbit`).
- Cung thủ, học từ Đội trưởng Rex: `elder_tree` (Cổ thụ gai độc, `turret` bắn `thorn` kèm độc), `radiant_tree` (Cổ thụ ánh sáng, `turret` bắn `beam`), `wind_chakram` (Vòng gió, `boomerang`).

Lưu ý khi chạy thật: các kỹ năng loại này mới chạy thử bằng đọc code và kiểm tra tĩnh, chưa chạy trong Godot. Hình tạm vẽ bằng code, độ lớn nhìn có thể cần chỉnh bằng `radius` hoặc `anim.*.scale`. Đường gai dừng khi gặp tường.

**Học kỹ năng (sách, NPC dạy).** Mặc định mọi kỹ năng nằm trong danh sách `skills` của lớp trong `classes.json` thì tự mở khi đạt `unlock_level`. Thêm khối `learn` vào kỹ năng trong `skills.json` để biến nó thành kỹ năng **chỉ học được**: nó **không** nằm trong danh sách của lớp, không tự mở, và chỉ xuất hiện trong cây kỹ năng sau khi học.

```json
"heavy_blow": { "...": "...", "classes": ["warrior"],
  "learn": { "level": 8, "npcs": ["captain"], "gold": 300, "gems": 0,
			 "items": [{"id": "iron_ore", "count": 5}] } }
```

| Khoá | Ý nghĩa |
|---|---|
| `learn` | có khối này = kỹ năng chỉ học được. `{}` (rỗng) = chỉ học bằng sách |
| `learn.npcs` | các NPC dạy kỹ năng này; NPC đó tự có lựa chọn **Học kỹ năng** trong hội thoại |
| `learn.level` | cấp nhân vật tối thiểu để học (bỏ trống = `unlock_level`) |
| `learn.gold`, `learn.gems`, `learn.items` | chi phí khi học **từ NPC** (sách thì không tốn thêm) |
| `classes` | chỉ các lớp này học được (bỏ trống = mọi lớp); chỉ có nghĩa khi có `learn` |

- **Sách kỹ năng:** vật phẩm `"type": "skillbook"` với `"skillbook": {"skill": "<id>"}`. Bấm *Học* trong túi đồ để học, sách bị tiêu. Không học được (sai lớp, thiếu cấp, đã biết) thì sách **không bị mất**. Sách không cần dạng trang bị, nên mua ở NPC, rơi từ quái, làm quà nhiệm vụ hay bỏ trong rương báu đều được.
- **NPC dạy:** không cần khai thêm gì ở NPC, chỉ cần id NPC có trong `learn.npcs` của một kỹ năng. Bảng dạy liệt kê các kỹ năng NPC đó dạy, kèm cấp yêu cầu, lớp và chi phí; nút bị khóa kèm lý do nếu thiếu cấp / tiền / vật phẩm.
- **Lưu game:** kỹ năng đã học nằm ở `learned_skills` trong file save; save cũ vẫn đọc được.
- **Thanh kỹ năng (phím 1-5):** có 5 ô. Kỹ năng chủ động của lớp (cả kỹ năng đã học) tự xếp vào ô trống; kỹ năng **bị động không chiếm ô**. Muốn đổi, chọn kỹ năng trong cây rồi bấm *Ô phím* 1-5, hai kỹ năng đổi chỗ cho nhau. Cách xếp lưu ở `skill_bar`.
- **Thử nhanh:** bảng GM (F1) có hàng *Kỹ năng học được*: *Học tất cả* và *Quên hết*.
- **Mẫu có sẵn:** `heavy_blow` (Đấu sĩ, học từ NPC `captain`, 300 vàng), `ice_lance` (Pháp sư, chỉ học bằng sách `book_ice_lance`), `iron_will` (bị động, mọi lớp, học từ NPC `sage` hoặc sách `book_iron_will` bán ở thương nhân).
- `tools/validate.py` báo lỗi khi id lớp / NPC / vật phẩm sai, chi phí không hợp lệ; cảnh báo khi kỹ năng chỉ học được mà không có cách học nào, sách chưa có nguồn, hoặc `classes` / sách gắn cho kỹ năng tự mở.

**Điểm chỉ số.** Mỗi cấp +5 điểm; cộng ở tab *Thông tin* (nút +1 / +5). Giá trị mỗi điểm nằm trong `config.json` → `attributes` (**đây là số tạm, bạn chỉnh theo ý**):

| Chỉ số | Mỗi điểm |
|---|---|
| Sức mạnh | +0.6 Tấn công, +0.25% sát thương chí mạng (vô hiệu với Pháp sư) |
| Nhanh nhẹn | +0.5 Giáp, +0.06% né đòn |
| Thể lực | +6 HP, +0.08% giảm sát thương |
| Tinh thần | +4 MP, +0.1% sát thương gây ra (Pháp sư: thêm +0.6 Tấn công, khai báo bằng `attr_bonus` trong `classes.json`) |

Lớp có thể vô hiệu một chỉ số bằng `"attr_off": ["str"]`. Các chỉ số này vẫn chịu giới hạn tối đa (chí mạng, né đòn, giảm sát thương) trong `stat_rules.json`. Hiện chưa có tính năng đặt lại điểm.

## Trang bị và phẩm chất

**Loại trang bị** (trường `slot` trong `items.json`) và chỉ số của từng loại. Dòng đầu là **chỉ số chính** (luôn có, roll trong khoảng `main` của món), các dòng sau là **dòng thưởng** theo phẩm chất:

| `slot` | Ô mặc | Chỉ số chính | Dòng thưởng 1 (từ Vàng) | Dòng thưởng 2 (từ Cam) |
|---|---|---|---|---|
| `weapon` | Vũ khí (mỗi lớp có vũ khí riêng qua `classes`) | Tấn công | Chí mạng % | Kỹ năng tấn công +1 (chỉ từ Cam trở đi) |
| `helmet` | Mũ | Sát thương % | HP % | Chí mạng % |
| `armor` | Áo giáp | Giáp | Giảm sát thương % | Kháng hiệu ứng % |
| `pants` | Quần | HP | Hồi HP % / giây | Giáp % |
| `boots` | Giày | Mana | Hồi Mana % / giây | Né đòn % |
| `gloves` | Găng tay | Ngẫu nhiên: Sát thương % / HP và Mana % / Giáp % / EXP và Vàng % | Theo dòng chính: Sát thương chí mạng / Hồi HP và Mana / Giảm sát thương / Né đòn | Giáp |
| `disguise` | **Ngụy trang** (đổi toàn bộ ngoại hình, xem *Diện mạo nhân vật*) | Không có (chỉ ngoại hình; thêm `main` nếu muốn có chỉ số) | Không có | Không có |
| `wings` | **Cánh** (6 loại, chế tạo ở Thợ Cánh, xem mục *Cánh*) | Một chỉ số chính cố định theo loại và cấp cánh (không roll ngẫu nhiên) | Không có | Không có |
| `ring` | **Nhẫn 1 và Nhẫn 2** (ô trống trước, hết chỗ thì thay Nhẫn 1) | Như găng tay | Như găng tay | Ngẫu nhiên: Chí mạng / Sát thương chí mạng / Giảm sát thương / Kháng hiệu ứng / Né đòn (luật gốc là Giáp, đổi sang ngẫu nhiên từ phẩm `random_from_rank`, hiện là 3 nên ở Cam luôn ngẫu nhiên) |
| `necklace` | Dây chuyền | Mana % | Kỹ năng bị động +1 | Ngẫu nhiên: HP % / Giáp % / Chí mạng / Sát thương chí mạng / Né đòn / Giảm sát thương / EXP và Vàng / Kháng hiệu ứng |

Lấy phẩm Trắng làm gốc: mỗi bậc phẩm chất cao hơn tăng **15% cả chỉ số chính lẫn chỉ số phụ** (Trắng ×1.0, Lam ×1.15, Vàng ×1.3, Tím ×1.45, Cam ×1.6, Đỏ ×1.75, sửa ở `bonus_scale` trong `stat_rules.json`). **Dòng thưởng chỉ có từ phẩm Vàng trở lên**: Trắng và Lam chỉ có chỉ số chính; Vàng và Tím có dòng thưởng 1; Cam và Đỏ có thêm dòng thưởng 2 (`bonus_unlock_rank` hiện là `[2, 4]`, hạng 0 = Trắng … 5 = Đỏ); dòng "+1 cấp kỹ năng" luôn là +1. **Cường hóa nhân cả chỉ số chính lẫn chỉ số phụ** theo cấp cường hóa (`+10%` mỗi cấp, `forge.enhance.bonus_per_level`).

**Toàn bộ luật này nằm trong dữ liệu, không nằm trong code**:
- `items.json` → `"main": {"hp": [20, 30]}`: khoảng chỉ số chính. Ghi nhiều khoá (như găng, nhẫn) thì mỗi lần roll chọn ngẫu nhiên một khoá.
- `stat_rules.json` → `stats`: tên hiển thị, đơn vị, số chữ số lẻ và khoảng giá trị gốc (`bonus`) của từng chỉ số; `slots`: dòng thưởng của từng loại trang bị (`stat` cố định, `by_main` phụ thuộc dòng chính, `random_pool` ngẫu nhiên, `random_from_rank` đổi sang ngẫu nhiên từ hạng nào); `bonus_unlock_rank`, `bonus_scale`: dòng thưởng mở ở phẩm chất nào và nhân bao nhiêu; `caps`: giới hạn tối đa (chí mạng 60%, né đòn 40%, giảm sát thương 50%, kháng hiệu ứng 75%).
- `items.json` → `"bonus": [...]`: **dòng phụ riêng cho từng món** (xem ngay bên dưới). Món không có khoá này dùng luật chung của ô trang bị trong `stat_rules.json`.
- Chỉ số được hỗ trợ: `atk`, `def`, `hp`, `mp` (cộng thẳng), `hp_pct`, `mp_pct`, `def_pct`, `hpmp_pct` (HP và Mana %), `dmg_pct`, `crit`, `crit_dmg`, `dmg_reduce`, `effect_resist`, `dodge`, `hp_regen`, `mp_regen`, `regen_pct` (hồi HP và Mana), `expgold_pct`, `passive_lv`, `attack_skill_lv`.
- Tác dụng trong trận: sát thương % nhân vào mọi đòn; chí mạng / sát thương chí mạng cộng vào mặc định trong `config.json`; né đòn khiến đòn đánh trượt; giảm sát thương trừ vào sát thương nhận; kháng hiệu ứng giảm mức và thời gian bị làm chậm; hồi HP / Mana là % tối đa **mỗi 5 giây** (`regen_interval` trong `config.json`; game hồi đều mỗi giây bằng 1/5 phần đó, nên chỉ số trên trang bị ghi "%/5 giây") cộng vào mức gốc `hp_regen_pct` (hiện 2.0) / `mp_regen_pct` (hiện 5.0) trong `config.json`. Đổi `regen_interval` thì sửa luôn đơn vị `%/5 giây` của `hp_regen`, `mp_regen`, `regen_pct` trong `stat_rules.json` và nhãn "Hồi HP / 5 giây" trong `character_info_tab.gd` (validator nhắc nếu lệch); EXP và Vàng nhân vào phần thưởng khi hạ quái; mỗi cấp kỹ năng tấn công tăng 12% sát thương gốc của chiêu (`skill_level_scale`), mỗi cấp bị động tăng 50% hiệu quả kỹ năng bị động (`passive_level_scale`).

**Dòng phụ riêng cho từng món (`bonus`).** Mặc định số dòng phụ và loại chỉ số phụ do *ô trang bị + phẩm chất* quyết định. Muốn một món có chỉ số phụ khác (ví dụ một cây kiếm huyền thoại luôn có Sát thương chí mạng), thêm trường `bonus` vào khối món đó: nó **thay hoàn toàn** luật chung cho món này. Mỗi phần tử là một dòng:

```json
"bonus": [
  {"stat": "crit_dmg"},
  {"stat": "crit", "range": [3, 5], "min_rank": 2},
  {"pool": ["dodge", "hp_pct", "dmg_reduce"], "min_rank": 3}
]
```

- `stat`: một chỉ số cố định. `pool`: danh sách chỉ số, mỗi lần nhận món game chọn ngẫu nhiên một cái (không trùng với dòng chính và các dòng đã chọn). Mỗi dòng cần đúng một trong hai.
- `range` (không bắt buộc): `[nhỏ, lớn]` là **giá trị gốc (phẩm Trắng)**; món phẩm cao hơn nhân theo `bonus_scale` như mọi dòng khác (Trắng ×1.0, mỗi bậc +15%). Không ghi thì dùng khoảng mặc định của chỉ số (`stats.<chỉ số>.bonus` trong `stat_rules.json`) nhân `bonus_scale` của phẩm chất.
- `min_rank` (không bắt buộc, mặc định 0): hạng phẩm chất tối thiểu để dòng này xuất hiện (Trắng 0, Lam 1, Vàng 2, Tím 3, Cam 4, Đỏ 5), nên cùng một món vẫn có thể "mở dòng" theo phẩm chất.
- `"bonus": []` nghĩa là món này **không có** dòng phụ nào. Bỏ hẳn khoá `bonus` thì quay về luật chung của ô trang bị.
- Số dòng không giới hạn ở 2. Cường hóa nhân cả dòng phụ lẫn dòng chính theo cấp cường hóa. Hàng xem trước trong cửa hàng và bảng thông tin hiện đúng chữ theo dòng này.
- Dùng được cho mọi ô trang bị có roll (không áp dụng cho Cánh). Save cũ vẫn mở được: món đã roll giữ nguyên các dòng đã lưu. Nếu sau đó bạn bớt dòng phụ của món thì dòng thừa bị cắt khi tải; thêm dòng phụ mới thì chỉ món nhận từ nay về sau mới có dòng đó.

**Phẩm chất** (trường `quality`, định nghĩa trong `qualities.json`):

| Phẩm chất | id | Màu | Cấp yêu cầu mẫu | Ghi chú |
|---|---|---|---|---|
| Trắng | `white` | `#f2f2f2` | 1 | Đồ cơ bản, bán ở cửa hàng, quái cấp thấp rơi |
| Lam | `blue` | `#4da3ff` | 4 | Bán ở cửa hàng, quái rơi tỉ lệ thấp |
| Vàng | `yellow` | `#ffd23f` | 8 | Quái rơi hiếm, cửa hàng chỉ bán vài món |
| Tím | `purple` | `#b76cff` | 15 | Rất hiếm, chỉ rơi từ quái mạnh |
| Cam | `orange` | `#ff8a1f` | 25 | Cực hiếm, có cột sáng khi rơi |
| Đỏ | `red` | `#ff3b3b` | 35 | Tối thượng: chỉ số chính cao hơn Cam khoảng 30%, hệ số dòng phụ ×4.6, cột sáng rộng và thêm vòng ngoài. **Chưa có nguồn nhận nào**: bạn tự quyết (xem bên dưới) |

Phẩm chất của một món trang bị **không còn cố định theo id** khi quái / Boss rơi ra: mỗi lần rơi, phẩm chất được roll ngẫu nhiên từ **Trắng tới Cam** theo trọng số `drop_quality` trong `config.json` (mặc định Trắng 45, Lam 30, Vàng 15, Tím 8, Cam 2), phẩm chất đã roll được lưu riêng trên món đồ (khoá `"q"` trong instance) và quyết định hệ số dòng thưởng, số dòng thưởng, màu viền, màu tên, cột sáng khi rơi. **Phẩm Đỏ không bao giờ rơi từ quái / Boss.** Cùng một cây kiếm sắt rơi ra có thể là Trắng, Lam, Vàng, Tím hay Cam. Giá trị chỉ số vẫn roll ngẫu nhiên mỗi lần nhận và lưu cùng món (lưu game, tháo ra mặc vào giữ nguyên). Cửa hàng, rương thưởng, nhiệm vụ, bảng GM và trang bị khởi đầu dùng phẩm chất mặc định ghi ở `quality` trong `items.json` (món không có `"q"` riêng). Bộ mẫu có 60 món trang bị = 10 dòng sản phẩm (3 vũ khí theo lớp, mũ, áo, găng, quần, giày, dây chuyền, nhẫn) × 6 phẩm chất, khoảng chỉ số chính tăng dần theo bậc. Cửa hàng hiện khoảng sẽ roll (ví dụ "HP +20 ~ 30"). Giá bán lại bằng 1/4 giá mua, không phụ thuộc kết quả roll.

**Phẩm Đỏ (`red`, hạng 5).** Có sẵn 10 món mẫu "Chí Tôn" (`sword_supreme`, `bow_supreme`, `staff_supreme`, `helm_supreme`, `armor_supreme`, `gloves_supreme`, `pants_supreme`, `boots_supreme`, `necklace_supreme`, `ring_supreme`; cấp yêu cầu 35) làm điểm xuất phát: bạn **tự sửa hoặc thay** chúng bằng *🎒 Sửa Vật phẩm* (đổi tên, chỉ số chính, chỉ số phụ riêng bằng `bonus`, mô tả, giá...). Hiện **chưa có nguồn nhận nào**: không bán ở cửa hàng, **không rơi từ quái / Boss** (bảng `drop_quality` chỉ có Trắng → Cam nên phẩm Đỏ không bao giờ roll ra khi quái rơi), chỉ lấy được bằng bảng GM (*Bộ trang bị* chọn Đỏ). Phẩm Đỏ sẽ nhận qua cách khác sau. Hình tạm của nhân vật (khi chưa có ảnh) vẽ Đỏ giống Cam; muốn khác thì ghi `look` riêng cho món.

Đổi tên hoặc màu phẩm chất: sửa `qualities.json`. Thêm bậc thứ 7: thêm một khối với `rank` kế tiếp (ví dụ `"gold": {"name": "Vàng kim", "color": "#ffe680", "rank": 6}`), thêm hệ số cho nó trong `stat_rules.json` → `bonus_scale`, rồi thêm món có `"quality": "gold"`; `tools/validate.py` báo thiếu hệ số hoặc thiếu món của bậc mới. Muốn một món trang bị có phẩm chất, ghi `"quality": "<id>"`; thuốc và nguyên liệu để trống thì hiện viền thường.

Save cũ vẫn mở được: trang bị lưu theo kiểu cũ (chỉ có id) sẽ được roll chỉ số lần đầu khi tải; món đã roll mà có nhiều dòng thưởng hơn luật hiện tại cho phép (ví dụ đồ Lam đã có dòng thưởng) sẽ bị cắt bớt dòng thừa khi tải; ô `accessory` của bản trước được xếp lại thành Nhẫn 1 hoặc Dây chuyền theo loại vật phẩm; món nào không còn chỗ thì bỏ vào túi đồ.

Sau khi sửa `items.json`, chạy `python3 tools/validate.py .`: nó báo phẩm chất lạ, ô trang bị sai, chỉ số không có trong `stat_rules.json`, khoảng `main` sai, `stat_rules.json` tham chiếu lỗi, và món bậc cao mà khoảng chỉ số chính không cao hơn bậc thấp cùng loại. Nó cũng kiểm tra dòng phụ riêng (`bonus`: thiếu `stat` / `pool`, chỉ số lạ, `range` sai, `min_rank` sai, nhóm rỗng, chỉ số chưa có khoảng mặc định mà không ghi `range`), `desc` / `no_sell` sai kiểu, và cây kỹ năng (parent không tồn tại, vòng lặp, khác lớp, parent mở khóa sau con).

## Diện mạo nhân vật (đầu / thân / chân, Ngụy trang)

Trang bị đổi **hình dáng thật** của nhân vật, ngoài game lẫn trong tab Thông tin. Cơ thể chia thành 3 **bộ phận**, mỗi bộ phận là một lớp hình riêng, trang bị ở ô tương ứng thay riêng lớp đó:

| Bộ phận | Ô trang bị thay nó | Ví dụ |
|---|---|---|
| Đầu (`head`) | Mũ (`helmet`) | mũ vải, mũ sắt, mũ phù thủy |
| Thân (`body`) | Áo giáp (`armor`) | áo vải, giáp, áo nữ |
| Chân (`legs`) | Quần (`pants`) | quần, giáp chân, váy |
| **Toàn bộ** | **Ngụy trang** (`disguise`, ô riêng thứ 10) | Slime, Hiệp sĩ bạc, Sói con: thay cả ba bộ phận và bỏ qua mũ / áo / quần đang mặc (chỉ số của chúng vẫn tính) |

Chưa mặc món nào thì nhân vật mặc **đồ mặc định của lớp**. Danh sách bộ phận nằm ở `data/appearance.json` -> `parts`, thêm bộ phận mới (găng, giày, áo choàng...) chỉ cần thêm một dòng cùng ảnh tương ứng.

**Giới tính và pháp sư nữ.** Mỗi lớp có `"gender": "male" | "female"` (`classes.json`). **Pháp sư là nữ**: mặc áo nữ (cổ nơ, tay bồng), **váy** thay quần và **đội mũ phù thủy**, kể cả khi mặc đồ chung như `helm_cloth` / `pants_leather` (lớp ép kiểu đồ bằng `look.kinds`, màu và phẩm chất vẫn theo món). Món đồ có thể giới hạn giới tính bằng `"gender": "female"` (tương tự `classes`: lớp khác không mặc được, tooltip báo đỏ).

```json
"mage": {
  "gender": "female",
  "look": {
	"skin": "#f6d6c0", "hair": "#8a5ac8", "hair_style": "long",
	"kinds": {"head": "wizard", "body": "blouse", "legs": "skirt"},
	"default": {"head": {"kind": "wizard", "color": "#4b3a7a"}, "body": {"kind": "blouse", "color": "#efe3ff"}, "legs": {"kind": "skirt", "color": "#4b3a7a"}}
  }
}
```

**Khi chưa có ảnh** game vẽ nhân vật nhỏ bằng code, đúng loại đồ và màu của món (đổi theo 6 bậc phẩm chất: mũ vải, mũ da, mũ giáp có sừng, mào lửa...; Đỏ dùng chung kiểu vẽ của Cam, muốn khác thì ghi `look` riêng cho món). Loại đồ: đầu `none` `cap` `helm` `wizard` `beast`; thân `shirt` `leather` `plate` `robe` `blouse`; chân `pants` `greaves` `skirt`. Mặc định lấy theo giới tính và phẩm chất (`appearance.json` -> `auto_kinds`), lớp ép bằng `look.kinds`, một món ghi đè riêng bằng `"look": {"kind": "helm", "color": "#..."}` (kind có thể là `{"mage": "...", "female": "..."}`).

**Khi bạn làm ảnh** (không cần khai báo, chỉ đặt tên file; tất cả cùng kích thước khung và bố cục hàng / cột với `sprite` của lớp để chồng khít):

| Ảnh | Đặt ở | Tên |
|---|---|---|
| Bộ phận mặc định của lớp (đồ mặc khi chưa có trang bị) | `assets/characters/` | `<path của sprite>_head`, `_body`, `_legs`, ví dụ `mage_head`, `mage_body`, `mage_legs` (hoặc chỉ định bằng `look.parts`) |
| Ảnh của một món trang bị | `assets/characters/gear/` | `<id món>`, thử trước bản riêng: `<id>_<lớp>` rồi `<id>_<male/female>`, ví dụ `helm_iron_mage` (mũ sắt kiểu phù thủy), `armor_dragon_female`. Mũ / áo / quần chỉ cần vẽ **đúng bộ phận đó** (nền trong suốt chỗ còn lại) |
| Ảnh Ngụy trang | `assets/characters/gear/` | `<id món>`, cả người trong một sheet; khung khác kích thước thì khai `"look": {"sprite": {"frame_w": 48, "frame_h": 64}}` |

Món nào chưa có ảnh thì bộ phận đó giữ ảnh mặc định của lớp. Thứ tự vẽ: chân, thân, đầu. `"look": {"mode": "overlay"}` vẽ ảnh món **đè lên** ảnh mặc định (ví dụ mũ chỉ là cái nón, không kèm đầu) thay vì thay hẳn. Nếu lớp vẫn dùng một sprite nguyên khối (chưa tách bộ phận) thì ảnh của món được vẽ đè lên sprite đó; riêng Ngụy trang luôn thay cả người.

**Ngụy trang mẫu** (bán ở Thương nhân, có trong GM -> Vật phẩm -> *Ngụy trang*): `disguise_slime` (Slime), `disguise_knight` (Hiệp sĩ bạc), `disguise_wolf` (Sói con). Thêm Ngụy trang mới: một mục trong `items.json` với `"slot": "disguise"` và `look.placeholder` (`"kind": "blob"` hoặc `"parts"` ghép đầu / thân / chân tuỳ ý); bỏ trống `main` thì chỉ đổi ngoại hình (không cường hóa / khảm đá được).

`python3 tools/validate.py .` kiểm tra giới tính, loại đồ, màu và các trường `look` ở trên.

## Boss, quái Tinh Anh và Thủ lĩnh

**Quái Tinh Anh** (elite): mỗi lần hạ một quái *thường* ngoài khu an toàn, game tung xúc xắc; trúng thì một bản Tinh Anh của chính loại quái đó trồi lên ngay chỗ xác (đứng yên khoảng 1 giây rồi lao vào đánh). Nó trâu và mạnh hơn, to hơn, có vòng sáng vàng dưới chân, dùng 2 đến 3 kỹ năng, rơi nhiều vàng / kinh nghiệm và đồ hiếm hơn. Sau 3 phút mà không còn giao chiến thì nó tự biến mất. Hạ Tinh Anh vẫn tính vào nhiệm vụ hạ quái cùng loại, và Tinh Anh không sinh thêm Tinh Anh.

Chỉnh toàn cục ở khối `elite` trong `config.json`:

| Trường | Ý nghĩa | Mẫu |
|---|---|---|
| `chance` | tỉ lệ sinh Tinh Anh mỗi lần hạ quái thường | 0.04 (4%) |
| `max_alive` | số Tinh Anh tối đa cùng lúc trên một map | 2 |
| `hp_mult` `atk_mult` `def_mult` `speed_mult` | nhân chỉ số gốc của quái | 4 / 1.5 / 1.4 / 1.1 |
| `exp_mult` `gold_mult` `drop_mult` | nhân kinh nghiệm, vàng, tỉ lệ rơi đồ (tối đa 100%) | 5 / 4 / 3 |
| `level_bonus` `size_mult` | cộng cấp, phóng to | 2 / 1.35 |
| `despawn_seconds` `emerge_seconds` | thời gian tồn tại nếu không bị đánh, thời gian trồi lên | 180 / 1.2 |

Từng quái thường có thể có khối `elite` riêng trong `monsters.json` để ghi đè bất kỳ trường nào ở trên, cộng thêm `name` (tên bản Tinh Anh), `skills` (danh sách id trong `monster_skills.json`) và `drops` (đồ rơi riêng của bản Tinh Anh, ví dụ gói đồ hạng cao hơn). `"elite": false` để quái đó không bao giờ có bản Tinh Anh.

**Quái Thủ lĩnh** (chieftain): game đếm số quái Tinh Anh bạn đã hạ **theo từng map** (lưu trong file save). Khi đã hạ đủ `kills_required` con, mỗi lần hạ thêm một Tinh Anh sẽ có một tỉ lệ nhỏ để xác nó biến thành **Thủ lĩnh cùng loài** (trồi lên chậm khoảng 2 giây, có vòng sáng tím và đốm sáng xoay dưới chân). Tỉ lệ bắt đầu ở `chance` rồi tăng `chance_per_kill` cho mỗi Tinh Anh vượt mức, tối đa `max_chance`, nên hạ càng nhiều càng dễ gặp nhưng vẫn là chuyện may rủi. Thủ lĩnh xuất hiện thì bộ đếm của map về 0, và mỗi lúc chỉ có một con (`max_alive`).

Thủ lĩnh mạnh gần bằng Boss: máu ×14, sát thương ×2, to ×1.75, 4 đến 5 kỹ năng riêng của từng loài (kể cả gọi quân), nổi cuồng khi dưới 30% máu, kháng làm chậm, chịu khống chế ngắn hơn (`status.chieftain_cc_scale` / `chieftain_dot_scale`, mẫu 0.4, nằm giữa Tinh Anh và Boss), miễn nhiễm đòn "đột tử" của kỹ năng người chơi (`kill_normal` / `kill_elite` / `kill_boss`, vì không có `kill_chieftain`), và dùng thanh máu lớn như Boss. Phần thưởng nằm giữa Tinh Anh và Boss: bảng `rank_drops.chieftain` (Gem, vật liệu, đá khảm) cộng thêm `drops` / `pools` trong khối `chieftain` của từng quái. Sau 5 phút mà không còn giao chiến thì nó tự biến mất. Hạ Thủ lĩnh vẫn tính vào nhiệm vụ hạ quái cùng loại.

**Ngoại hình khác loài gốc**: mỗi loài có tên riêng (Tộc Trưởng Slime Độc, Sói Chúa Bầy Đêm, Đại Tướng Goblin, Tướng Xương Hắc Ám), màu `color` (hình tạm khi chưa có sprite), `tint` (nhuộm màu sprite gốc), to hơn và đội vương miện vàng trên đầu. Khi bạn vẽ hình riêng, thêm `"sprite": {"path": "monsters/wolf_chieftain", "frame_w": ..., "frame_h": ...}` vào khối `chieftain` của quái đó: hình riêng được dùng nguyên (không tự phóng to hay nhuộm).

Chỉnh toàn cục ở khối `chieftain` trong `config.json`:

| Trường | Ý nghĩa | Mẫu |
|---|---|---|
| `kills_required` | số Tinh Anh phải hạ trong map (từ lần Thủ lĩnh gần nhất) trước khi bắt đầu có tỉ lệ | 10 |
| `chance` `chance_per_kill` `max_chance` | tỉ lệ ra Thủ lĩnh ngay khi đủ số, mỗi Tinh Anh vượt mức cộng thêm, tối đa | 0.08 / 0.01 / 0.3 |
| `max_alive` | số Thủ lĩnh tối đa cùng lúc trên một map | 1 |
| `hp_mult` `atk_mult` `def_mult` `speed_mult` | nhân chỉ số gốc của quái | 14 / 2 / 1.8 / 1.15 |
| `exp_mult` `gold_mult` `drop_mult` | nhân kinh nghiệm, vàng, tỉ lệ rơi đồ (tối đa 100%) | 20 / 14 / 5 |
| `level_bonus` `size_mult` | cộng cấp, phóng to | 4 / 1.75 |
| `enrage_hp` `enrage_atk` `enrage_speed` | như Boss | 0.3 / 0.25 / 0.15 |
| `despawn_seconds` `emerge_seconds` | thời gian tồn tại nếu không bị đánh, thời gian trồi lên | 300 / 2 |

Từng quái thường có khối `chieftain` riêng trong `monsters.json` để ghi đè các trường trên, cộng thêm `name`, `color`, `tint`, `sprite`, `skills` (id trong `monster_skills.json`, nên có đòn gọi quân và đòn diện rộng), `drops`, `pools` (như Boss), `def_bonus` (cộng thẳng vào giáp, hữu ích với quái giáp 0) và `chance_mult` (nhân tỉ lệ ra Thủ lĩnh của riêng loài đó, `0.5` = hiếm gấp đôi). `"chieftain": false` để quái đó không bao giờ có Thủ lĩnh (vẫn được tính vào bộ đếm). Tên `Thủ Lĩnh Goblin` là Boss của Rừng Sâu, còn Thủ lĩnh sinh từ Goblin tên `Đại Tướng Goblin` để khỏi nhầm.

**Boss**: thêm vào `monsters.json` với `"rank": "boss"`, rồi đặt một `spawner` có `"max": 1` trong map (`radius` để 0 là Boss đứng đúng chỗ đó). Ngoài các trường quái thường, Boss có:

| Trường | Ý nghĩa |
|---|---|
| `skills` | danh sách id kỹ năng trong `monster_skills.json` (bắt buộc) |
| `skill_gap` | `[nhỏ nhất, lớn nhất]` giây nghỉ giữa hai kỹ năng |
| `enrage_hp`, `enrage_atk`, `enrage_speed` | dưới mức máu này (0.3 = 30%) thì nổi cuồng: tăng sát thương, tốc độ, ra chiêu dồn dập hơn. `0` = không nổi cuồng |
| `slow_resist` | kháng làm chậm (0.5 = giảm nửa hiệu lực) |
| `pools` | nhóm đồ đảm bảo: `{"chance": 1.0, "items": [...]}` trúng thì rơi **đúng 1 món** chọn ngẫu nhiên trong nhóm |
| `respawn` | giây hồi sinh. Tính theo **giờ thật** và lưu trong file save, nên thoát game hay chuyển map rồi quay lại không làm Boss xuất hiện sớm |

Khi Boss đánh nhau với bạn, thanh máu của nó hiện ở giữa phía trên màn hình kèm tên kỹ năng đang tung. Boss bị kéo ra quá `leash_range` thì bỏ cuộc, quay về và hồi đầy máu.

**Kỹ năng Boss / Tinh Anh** (`monster_skills.json`): mỗi đòn có một khoảng **báo hiệu** (`windup`): quái đứng yên và hiện vùng đỏ trên đất, vùng tô đầy dần, hết giờ mới gây sát thương, ai đã bước ra khỏi vùng thì không bị trúng. Sau đòn quái đứng thở `recover` giây, đó là lúc phản công.

| `kind` | Hiệu ứng | Trường chính |
|---|---|---|
| `aoe_self` | vòng nổ quanh quái | `radius` `damage_mult` |
| `aoe_target` | nổ tại chỗ người chơi đang đứng, có thể nhiều điểm | `radius` `damage_mult` `count` `spread` |
| `charge` | báo trước một dải thẳng rồi lao theo dải đó | `length` `width` `dash_speed` `damage_mult` |
| `projectile` | bắn đạn hình quạt (`"pattern": "fan"`) hoặc vòng tròn (`"ring"`) | `count` `spread_deg` `speed` `range` `damage_mult` |
| `summon` | gọi quái thường đến hỗ trợ, tan khi Boss chết | `monster` `count` `max_alive` |
| `buff` | tự tăng `stat` (atk / def / speed) thêm `amount` trong `duration` giây | `stat` `amount` `duration` |

Trường dùng chung: `name` (hiện trên đầu và trên thanh Boss), `windup`, `recover`, `cooldown`, `cast_range` / `min_range` (khoảng cách tới người chơi để được dùng), `hp_below` (chỉ dùng khi máu quái dưới mức này, ví dụ 0.5 cho đòn gọi quân), `weight` (độ ưu tiên khi bốc ngẫu nhiên), `color`, `slow` / `slow_duration` (làm chậm người chơi khi trúng). Muốn thêm một loại đòn hoàn toàn mới, thêm một nhánh vào `_begin()` và `_resolve()` trong `scripts/entities/monster_skills.gd`.

Bộ mẫu có 3 Boss: **Vua Slime** (Đồng Cỏ, cấp 6), **Thủ Lĩnh Goblin** (Rừng Sâu, cấp 10), **Chúa Xương** (Nghĩa Địa, cấp 15), 4 bản Tinh Anh (Slime Khổng Lồ, Sói Đầu Đàn, Goblin Đột Kích, Hiệp Sĩ Xương) và 4 Thủ lĩnh (Tộc Trưởng Slime Độc, Sói Chúa Bầy Đêm, Đại Tướng Goblin, Tướng Xương Hắc Ám). Mọi con số của Thủ lĩnh (tỉ lệ, số Tinh Anh cần hạ, chỉ số, đồ rơi) là giá trị tạm để bạn chỉnh sau khi chơi thử. `tools/validate.py` kiểm tra kỹ năng, đồ rơi, vị trí đặt Boss, khối `elite` và khối `chieftain`.

Hoạt ảnh đánh, gồng chiêu, gục của quái / Boss và hiệu ứng chiêu bằng sprite sheet (cảnh báo, vùng nổ, đạn, vệt lao): xem mục *Hoạt ảnh thực thể*.

## Gem, cường hóa và khảm đá

Toàn bộ số liệu nằm trong `data/forge.json` (luật cường hóa, đục lỗ, đá) và `data/config.json` → `rank_drops` (đồ rơi theo hạng quái). Luật chạy trong `scripts/systems/forge.gd`, giao diện trong `scripts/ui/enhance_panel.gd` và `socket_panel.gd` (chung khung `forge_stage_panel.gd`, xem mục *Giao diện bàn rèn và cửa hàng* bên dưới).

**Gem** là tiền tệ lưu riêng (`PlayerData.gems`, hiện dưới số vàng trên HUD), không chiếm ô túi. Gem rơi dưới đất như vàng. Tỉ lệ rơi theo hạng quái trong `rank_drops`: quái thường 0.3%, Tinh Anh 15%, Boss 85%; nhiệm vụ thưởng bằng `"reward": {"gems": 5}`. Gem dùng để mua cỏ may mắn (vật phẩm có `"gem_price"` trong `items.json`, shop tự hiện giá bằng Gem) và để đục lỗ. Quái do kỹ năng triệu hồi không rơi các đồ này.

**Thợ rèn - cường hóa** (NPC có `"services": ["enhance"]`):
- Tối đa +10. Mỗi lần tốn Tinh thạch + Đá cường hóa + vàng (bảng `enhance.costs`), cả hai vật liệu rơi từ quái. Mỗi cấp cộng `bonus_per_level` (10%) vào các dòng chỉ số **chính** của món đồ.
- Tỉ lệ thành công `enhance.rates` giảm dần 100% → 1%. Từ cấp `downgrade_from_level` (4) trở đi, hụt thì rớt 1 cấp.
- Cỏ 3 lá cộng 10 điểm % tỉ lệ; cỏ 4 lá cộng 15 điểm % và không rớt cấp khi hụt (`enhance.clovers`, mua bằng Gem ở thương nhân).

**Pháp sư - đục lỗ và khảm đá** (NPC có `"services": ["socket"]`):
- Đục tối đa 5 lỗ, mỗi lần tốn Đục huyền bí (Boss rơi) + vàng + Gem; tỉ lệ `socket.rates` giảm dần 50% → 0.1%. Hụt thì mất nguyên liệu, món đồ giữ nguyên.
- 6 loại đá, mỗi loại cấp 1-5 (vật phẩm `stone_<loại>_<cấp>`): Lục bảo (+% HP, giảm sát thương), Thạch anh tím (+% sát thương chí mạng), Lưu ly (+% MP, +% sát thương), Kim cương (+% né đòn), Ngọc ánh sáng và Ngọc bóng tối (mỗi đòn đánh kèm 100-5000 sát thương chuẩn, bỏ qua giáp, chỉ khảm vào vũ khí). Khảm đá luôn thành công; khảm đè lên lỗ đã có đá thì viên cũ bị phá huỷ.
- Đá rơi từ quái theo `rank_drops.<hạng>.stones` (trọng số theo cấp đá); Boss rơi đá cấp cao hơn.

Muốn thêm loại đá: thêm khối vào `socket.stones` (mỗi chỉ số một mảng 5 giá trị tăng dần) và 5 vật phẩm `stone_<loại>_1..5` có `"stone": {"kind": ..., "level": ...}`. Muốn một NPC mới làm dịch vụ, thêm `"services"` vào NPC đó. `tools/validate.py` kiểm tra toàn bộ phần này. Trong bảng GM (tab Nhân vật) có nút **Bộ thử cường hóa / khảm đá**.

**Lưu ý cân bằng**: nếu bỏ qua cỏ 4 lá thì từ +4 trở lên chỉ số hụt nhiều hơn thắng nên gần như không thể lên +10 (chạy mô phỏng: trung bình khoảng 30 lần thử, ~145 Tinh thạch, ~115 Đá cường hóa, ~350.000 vàng khi dùng cỏ 4 lá cho mọi lần). Đó là ý đồ để Gem có giá trị, nhưng hãy chỉnh `rates` / `costs` nếu thấy quá khắt khe.

## Giao diện bàn rèn và cửa hàng

**Cường hóa** (Thợ rèn) và **Đục lỗ & khảm đá** (Pháp sư) dùng chung một giao diện "bàn rèn":
- **Bên trái:** lưới ô 6 cột liệt kê trang bị đang mặc và trong túi (góc xanh = đang mặc). Bấm một ô để chọn, đưa trỏ chuột vào ô để xem đủ chỉ số.
- **Bên phải:** trang bị được chọn nằm **ở giữa** bàn rèn, nguyên liệu xếp **vòng quanh**. Mỗi ô nguyên liệu có viền xanh khi đủ và đỏ khi thiếu, kèm số `có / cần`.
  - *Cường hóa:* Tinh thạch (trái), Đá cường hóa (phải), vàng (dưới), Cỏ 3 lá / Cỏ 4 lá (phía trên, bấm để dùng hoặc bỏ). Bên dưới là chỉ số chính trước và sau khi nâng, tỉ lệ thành công và rủi ro rớt cấp.
  - *Đục lỗ & khảm đá:* các lỗ xếp vòng quanh trang bị (tối đa `socket.max_sockets`), lỗ đã khảm viền màu theo đá, ô "Lỗ mới" nhấp nháy là lỗ kế tiếp sẽ đục. Bên dưới, cột trái là nguyên liệu đục lỗ và nút *Đục lỗ*, cột phải là lưới đá khảm trong túi: bấm một lỗ, bấm một viên đá, rồi *Khảm*. Khảm đè lên lỗ đã có đá thì viên cũ bị phá huỷ (có cảnh báo).
- **Hoạt ảnh:** khi bấm nút, nguyên liệu bay vào trang bị, bàn rèn sáng lên rồi lộ kết quả (thành công: sóng sáng, tia và hạt; thất bại: vết nứt, mảnh vỡ đỏ, trang bị rung). Bấm chuột vào lúc đang chạy để bỏ qua. Trong lúc chạy, bảng giữ nguyên trạng thái cũ và chặn thao tác, kết quả và dòng nhật ký hiện khi xong.
- **Tràn ra màn hình:** lớp hiệu ứng (sóng sáng, tia, hạt, lông vũ) không bị khung bàn rèn cắt, nên lan ra cả màn hình. Chữ kết quả luôn nằm trong khung bàn rèn và không bị cắt cụt khi dài.
- **Cấu hình:** `data/config.json` → `forge_anim` = `{"enabled": true, "speed": 1.0}`. `enabled: false` để làm ngay không hoạt ảnh. `speed` từ 0.3 tới 4, càng lớn càng nhanh. Luật cường hóa, đục lỗ và khảm đá không đổi.
- **Thợ Cánh:** cũng dùng bàn rèn này, xem mục *Thợ Cánh* ngay dưới đây.

**Thợ Cánh** dùng cùng khung bàn rèn, có hai nút chế độ phía trên bàn:
- **Ô vàng:** ô nguyên liệu chỉ hiện khi chi phí lớn hơn 0. Dữ liệu mẫu để chế tạo 5000 vàng và cường hóa 300 → 10000 vàng theo từng cấp. Muốn bỏ phí vàng thì đặt `"gold": 0` hoặc xoá khoá `gold` trong `wings.json` (ô vàng sẽ tự ẩn).
- **Chế tạo:** ô giữa là bản xem trước (mờ) của loại cánh đang chọn. Nguyên liệu (lông xanh, vàng, tím, cam, xương cánh, vàng) nằm rải như một **chòm sao** nối nhau bằng các đường sáng. Hàng nút bên dưới chọn 1 trong 6 loại cánh, rồi bấm **Chế tạo**. Chỉ hiện ô của nguyên liệu có chi phí lớn hơn 0 (loại có khối `craft` riêng trong `wings.json` dùng chi phí của nó).
- **Cường hóa:** giống bảng Cường hóa. Cánh ở giữa (huy hiệu cấp), nguyên liệu của bước nâng xếp quanh. Bên dưới là chỉ số trước và sau, tỉ lệ thành công và nút **Cường hóa cánh**. Bấm một chiếc cánh ở danh sách bên trái cũng tự chuyển sang chế độ này, bấm *Chế tạo* để quay lại.
- **Hoạt ảnh chế tạo:** nguyên liệu bay về ô kết quả, chòm sao sáng dần, chiếc cánh hiện rõ, sóng sáng và tia bắn ra, **lông vũ rơi xuống**, chữ "Chế tạo xong!". **Hoạt ảnh cường hóa cánh:** nạp nguyên liệu, vòng phép xoay, thành công thì hiện "Cấp N" cùng lông vũ, hụt thì "HỤT" với vết nứt (cánh không rớt cấp). Bấm chuột lên bàn để bỏ qua; tắt bằng `forge_anim.enabled`.

### Bố cục bàn rèn và ảnh nền

Vị trí các ô trên bàn rèn nằm trong **`data/forge_ui.json`**, chỉnh bằng nút **🔨 Thiết kế Bàn rèn** trên thanh trên của map editor. Có 4 bàn (`enhance` Cường hóa, `socket` Đục lỗ & khảm đá, `wing_craft` Chế tạo cánh, `wing_enhance` Cường hóa cánh), mỗi bàn là một khung **480x256**:
```json
"wing_craft": {
 "background": "", "style": "stars", "accent": "#8fd0ff",
 "slot": 50, "center": [80, 128], "center_size": 84,
 "links": [["center", "bone"], ["bone", "blue"], ["blue", "yellow"]],
 "slots": {"bone": [170, 70], "blue": [250, 128], "yellow": [320, 60]}
}
```
- **`slots`**: toạ độ **tâm ô vuông** của từng nguyên liệu (khoá: `enhance` có `shard stone gold clover1 clover2`, `socket` có `hole1..hole5`, hai bàn cánh có `blue yellow purple orange bone gold`). Khoá nào thiếu thì game xếp ô đó trên vòng mặc định. **`center`**: ô giữa (trang bị, hoặc chiếc cánh kết quả).
- **`links`**: `"spokes"` (ô giữa nối tới mọi ô, kiểu cũ) hoặc danh sách cặp khoá để **nối thành chòm sao** (`"center"` là ô giữa). Đặt `[]` để không vẽ đường nối. Chỉ vẽ đường khi cả hai ô đều có mặt (ví dụ nguyên liệu không cần dùng thì ô không hiện).
- **`style`**: `altar` (vầng sáng và vòng phép quanh ô giữa) hoặc `stars` (sao nhấp nháy tại các ô, đường nối sáng như chòm sao). **`accent`**: màu nhấn. **`slot`**, **`center_size`**: cạnh ô nguyên liệu (36 đến 90) và ô giữa (40 đến 140).
- **Ảnh nền tự vẽ:** vẽ ảnh **480x256** (hoặc **960x512**, tỉ lệ 15:8) rồi lưu thành `assets/ui/forge_bg_<tên bàn>.png`, ví dụ `assets/ui/forge_bg_wing_craft.png`. Game tự dùng, không cần khai gì. Muốn tên khác thì ghi đường dẫn (không có đuôi) vào `background`. Ảnh được kéo vừa khung. Khi có ảnh, game tắt vầng sáng và vòng phép mặc định để không đè lên hình của bạn. Đường nối và sao vẫn vẽ lên trên ảnh.
- **Trong map editor:** kéo thả để dời ô, mũi tên dịch 1px (Shift: 10px), bắt lưới 1 đến 16px. Có "Nối chòm sao" (bấm ô này rồi ô kia để nối hoặc gỡ), các mẫu đường nối (nan hoa, chòm sao mẫu, một nét theo ô gần nhất, chuỗi, xóa hết), ô nhập màu, kiểu, cỡ ô, chọn ảnh nền trong `assets/ui/` (cần nối thư mục dự án) kèm trạng thái "đã thấy ảnh, kích thước...". Nút **⬇ Xuất khung vẽ (PNG)** tải về ảnh 960x512 có vạch từng ô và đường nối để bạn vẽ nền theo đó. Cảnh báo (không chặn lưu): ô chồng nhau, bị cắt ngoài khung, đường nối sai khoá, không thấy ảnh nền, ảnh nền sai tỉ lệ. *Áp dụng & lưu* ghi `data/forge_ui.json` (bản cũ để ở `.bak`).
- `validate.py` kiểm tra file này cùng các luật trên.

**Cửa hàng** dạng lưới ô giống Kho đồ:
- **Bên trái:** hàng NPC bán (`npcs.json` → `shop`), giá nằm ở góc ô (vàng, hoặc xanh lam với món mua bằng Gem). Ô mờ đi khi chưa đủ tiền. **Bên phải:** túi đồ để bán.
- **Bấm một ô** để chọn: tên, chỉ số rút gọn, giá và nút **Mua** (hoặc **Bán**) hiện bên dưới. Đưa trỏ chuột vào ô để xem đủ chỉ số.
- **Vật phẩm xếp chồng** (tiêu thụ, nguyên liệu... tức không phải trang bị và `stack` > 1) có thêm ô **Số lượng**, nút **Tối đa** và nút **Mua số lượng lớn** (**Bán số lượng lớn** ở túi đồ). Enter trong ô số lượng cũng thực hiện. Số tối đa khi mua bị giới hạn bởi vàng, Gem và chỗ trống trong túi. Dòng giá hiện tổng tiền theo số lượng, và báo lý do khi không mua được.
- Trang bị và đồ không xếp chồng chỉ có nút Mua / Bán từng cái. Đồ có `no_sell` hiện "Không bán được".
- Vị trí và tỉ lệ của cả bảng (cửa hàng, cường hóa, đục lỗ, Thợ Cánh) chỉnh trong *🪟 Thiết kế Bảng UI*. Vị trí các ô bên trong **bàn rèn** của bốn bảng rèn chỉnh trong *🔨 Thiết kế Bàn rèn* (xem dưới); bố cục bên trong cửa hàng thì cố định.

## Cánh

Cánh là một ô trang bị riêng (`wings`, hiện **Cánh** trong tab Thông tin) với **6 loại**, mỗi loại cộng đúng **một chỉ số chính**. Số liệu nằm hết trong `data/wings.json`, luật chạy trong `scripts/systems/wings.gd`, giao diện trong `scripts/ui/wing_panel.gd`.

| Loại | Vật phẩm | Chỉ số (cấp 0 → cấp 10) |
|---|---|---|
| Cánh Sức Mạnh | `wing_str` | Sức mạnh +8 → +58 |
| Cánh Nhanh Nhẹn | `wing_agi` | Nhanh nhẹn +8 → +58 |
| Cánh Thể Lực | `wing_vit` | Thể lực +8 → +58 |
| Cánh Tinh Thần | `wing_int` | Tinh thần +8 → +58 |
| Cánh Chí Mạng | `wing_crit` | Chí mạng +2% → +14% |
| Cánh Né Đòn | `wing_dodge` | Né đòn +2% → +12% |

Bốn chỉ số đầu được tính như **điểm cộng chỉ số** (bảng Thông tin hiện dạng `12 (+18)`): Sức mạnh / Nhanh nhẹn / Thể lực / Tinh thần theo `config.json` → `attributes` (nên Cánh Sức Mạnh vô hiệu với lớp không dùng Sức mạnh, như Pháp sư). Chí mạng và Né đòn là % chịu giới hạn trong `stat_rules.json` → `caps`. Giá trị = `base + per_level x cấp cánh` (`wings.json` → `types`).

**Nguyên liệu và nơi rơi** (tỉ lệ nằm trong `config.json`, chỉnh tự do):

| Nguyên liệu | Cần để chế tạo | Rơi từ | Tỉ lệ mặc định |
|---|---|---|---|
| Lông xanh | 80 | mọi quái (Tinh Anh / Thủ lĩnh / Boss cũng rơi thêm) | quái thường 5%, Tinh Anh 15%, Thủ lĩnh 30%, Boss 50% |
| Lông vàng | 60 | Tinh Anh | 35% (1-2 lông) |
| Lông tím | 40 | Thủ lĩnh | 70% (2-3 lông) |
| Lông cam | 20 | Boss (cực thấp) và mọi quái trong phó bản (thấp) | Boss 0,5%, quái phó bản 1% (`dungeon_drops`) |
| Xương cánh | 100 | mỗi lần cường hóa trang bị ở Thợ rèn | 50% (`bone_chance`, 1 xương) |

Lông xanh / vàng / tím / cam rơi qua `rank_drops` như mọi vật phẩm khác, riêng lông cam trong phó bản thêm khối `dungeon_drops` (mọi quái chết trong phó bản phòng thủ, trừ quái triệu hồi). Xương cánh xử lý ngay trong `Forge.enhance`, hiện thêm dòng "Nhận được Xương cánh" trong kết quả.

**Thợ Cánh Aria** (NPC có `"services": ["wings"]`, đứng ở làng):
- Chế độ **Chế tạo**: chọn 1 trong 6 loại, trả đủ nguyên liệu (`craft`, kể cả `gold`) là nhận một chiếc cánh cấp 0 trong túi (giao diện chòm sao, xem mục *Bố cục bàn rèn và ảnh nền*).
- Chế độ **Cường hóa**: bấm một chiếc cánh (đang mặc hoặc trong túi), nâng từng cấp tới **cấp 10**; mỗi cấp có bảng nguyên liệu riêng (`enhance.steps`, càng lên cao càng tốn lông tím / cam) và tỉ lệ (`enhance.rates`, mặc định 100%; nếu hạ thấp thì hụt chỉ mất nguyên liệu, **cánh không rớt cấp**). Tổng để lên cấp 10: 400 lông xanh, 195 vàng, 81 tím, 25 cam, 208 xương (ngoài phần chế tạo).
- Cánh không đi qua Thợ rèn / Pháp sư (không rèn, không đục lỗ được).
- Cánh, lông và xương cánh có `"no_sell": true` trong `items.json` nên **không bán được** ở cửa hàng (tránh lỡ tay bán mất cánh đã cường hóa); đổi cờ này nếu muốn cho bán. Cờ `no_sell` dùng được cho mọi vật phẩm.

**Hình dáng.** Cánh vẽ **sau lưng** nhân vật (khi quay lưng thì vẽ đè lên thân), vỗ nhẹ khi đứng và nhanh hơn khi chạy. Chưa có ảnh thì khung tự vẽ tạm bằng code: màu thân theo loại cánh, màu viền / số lông theo **bậc** (`tiers`: cấp 0-2 lông xanh, 3-5 vàng, 6-8 tím, 9-10 cam). Có ảnh thì thả `assets/characters/wings/<id vật phẩm>.png` (ví dụ `wing_str.png`): một cặp cánh dang rộng, căn giữa theo thân, phóng bằng `image_scale`.

**Chỉnh số liệu.** Đổi lượng nguyên liệu ở `craft` / `enhance.steps`, chỉ số ở `types.<loại>.base` / `per_level`, số cấp ở `enhance.max_level`, tỉ lệ xương ở `bone_chance` / `bone_count`; mỗi loại cánh có thể có khối `craft` riêng để chế tạo đắt / rẻ hơn. Thêm loại cánh mới: thêm một khối vào `types` và một vật phẩm trang bị `"slot": "wings"` có `"wing": "<id loại>"`. Muốn Thợ Cánh ở NPC khác thì thêm `"services": ["wings"]` (hoặc tick **Chế tạo & cường hóa Cánh** trong Trình sửa NPC). `tools/validate.py` kiểm tra toàn bộ phần này. Trong bảng GM có nút **Bộ thử Cánh** (nhận đủ lông + xương để chế tạo và cường hóa tối đa) và danh mục vật phẩm **Cánh**.

**Lưu ý cân bằng.** Với mặc định (giả sử ~600 quái / giờ), mô phỏng cho thấy gom đủ lông xanh + vàng + tím để chế tạo mất khoảng 16 giờ chơi, chưa tính xương (100 xương = khoảng 200 lần cường hóa trang bị) và lông cam (khoảng 10 lượt phó bản). Lên cấp 10 còn lâu hơn nhiều. Hãy hạ `craft` / `steps` hoặc tăng tỉ lệ rơi nếu thấy quá nặng.

## Đá dịch chuyển

**Đá dịch chuyển** là một NPC đặc biệt (NPC có khối `"teleport"` trong `data/npcs.json`). Bấm vào đá (hoặc đứng gần rồi bấm nút tương tác) thì game **ghi nhớ khu vực đó** rồi mở thẳng bảng **Đá Dịch Chuyển**, không qua hội thoại. Bảng liệt kê **mọi khu vực có đá mà bạn từng chạm vào** (kèm tên, cấp quái, phí); bấm *Dịch chuyển* để đi, bạn xuất hiện ngay cạnh viên đá của khu vực đó. Khu vực chưa chạm đá thì chưa hiện, cuối bảng chỉ báo "còn N đá chưa khám phá".

Dữ liệu mẫu: một NPC `teleport_stone` (**Đá Dịch Chuyển**) đã được đặt ở Làng, Đồng Cỏ, Rừng Sâu và Nghĩa Địa.

**Đặt thêm đá.** Một NPC "đá" dùng chung được cho nhiều map: thêm `{"id": "teleport_stone", "pos": [x, y]}` vào danh sách `npcs` của map (trong trình soạn bản đồ: công cụ NPC, chọn *Đá Dịch Chuyển*, bấm lên map). Muốn đá có tên / màu / hình riêng thì tạo NPC khác trong *Sửa NPC → Cơ bản* và tích **NPC này là đá dịch chuyển**.

```json
"teleport_stone": {
  "name": "Đá Dịch Chuyển",
  "color": "#7fd6ff",
  "teleport": { "area": "Cổng Làng", "fee": 0, "order": 1 }
}
```

| Trường của `teleport` | Ý nghĩa |
|---|---|
| `area` | Tên khu vực hiện trong bảng. Bỏ trống thì dùng tên map. |
| `fee` | Phí riêng (số nguyên, vàng) khi dịch chuyển **tới** viên đá này; `0` = miễn phí. Bỏ trống thì tính theo cấp. |
| `order` | Thứ tự trong bảng (số nhỏ đứng trước). Bỏ trống thì xếp theo cấp quái trung bình của map, khu an toàn lên đầu. |

**Quy tắc.**
- Khoá ghi nhớ là **id map** (lưu trong save, trường `teleports`). Mỗi map chỉ viên đá **đầu tiên** trong danh sách `npcs` của map làm điểm đến; đặt hai viên thì `validate.py` và trình soạn bản đồ cảnh báo.
- **Phí** = `config.json → teleport.fee_base + fee_per_level × cấp nhân vật` (mặc định 10 + 3 × cấp: cấp 1 tốn 13 vàng, cấp 50 tốn 160). Không đủ vàng thì nút bị khoá và nhật ký báo thiếu vàng.
- **Hạ cánh:** ô trống gần đá nhất (ưu tiên phía dưới đá, trong bán kính 3 ô). `validate.py` báo lỗi nếu quanh đá không có ô trống.
- **Không dùng được** ở map phó bản (khối `"defense"`) hoặc khi đang trong lượt phó bản; đặt đá ở map phó bản là lỗi dữ liệu.
- Đá có sprite riêng thì dùng sprite đó (`"sprite": {"path": "npcs/..."}` như NPC thường); chưa có thì game vẽ cột đá khắc ký tự: **tối** khi bạn chưa chạm, **sáng và có đốm sáng bay** khi đã ghi nhớ.
- Khối `teleport` làm NPC bỏ qua `shop`, `services`, `quests`, `dungeon`, `bond`, `greeting` (đá mở thẳng bảng); `validate.py` cảnh báo nếu bạn khai báo chúng.
- Cổng (`portals`) cũng dùng được điểm xuất hiện đặc biệt `"spawn": "@stone"` để đưa người chơi tới cạnh đá của map đích (map đích phải có đá).
- Mở khoá mọi đá để thử: bảng GM (F1) → tab *Quái & Map* → **Mở mọi đá dịch chuyển**.

## Rương đồ

**Rương đồ** là một NPC đặc biệt (NPC có khối `"storage"` trong `data/npcs.json`). Bấm vào rương (hoặc đứng gần rồi bấm nút tương tác) mở thẳng bảng **Kho đồ**, không qua hội thoại: túi đồ bên trái, **kho riêng (mặc định 50 ô)** bên phải. Bấm một vật phẩm để chọn, nhập **Số lượng** cần chuyển (mặc định cả chồng; nút *Tất cả* điền số tối đa) rồi bấm *Cất vào kho* / *Lấy ra túi* (hoặc Enter trong ô số lượng, hoặc bấm lần nữa vào ô đang chọn) để chuyển sang bên kia. Số lượng được giữ khi còn lại một phần trong chồng, nên chuyển nhiều lần cùng số lượng rất tiện; trang bị và vật phẩm không xếp chồng luôn chuyển nguyên món. *Xếp gọn kho* gộp chồng và sắp xếp (trang bị trước, phẩm chất cao trước). Đưa trỏ chuột vào ô để xem đủ chỉ số.

Dữ liệu mẫu: NPC `storage_chest` (**Rương Đồ**) đặt ở Làng, cạnh Đá Dịch Chuyển. Chưa có sprite thì game vẽ rương gỗ có đai (màu đai lấy theo `color` của NPC), nắp mở và ánh sáng lọt ra khi bảng Kho đồ đang mở.

```json
"storage_chest": {
  "name": "Rương Đồ",
  "color": "#e0b040",
  "storage": { "id": "main", "slots": 50, "title": "Rương Đồ" }
}
```

| Trường của `storage` | Ý nghĩa |
|---|---|
| `id` | Id kho (chữ không dấu, số, `_`, `-`). Mọi rương **cùng id dùng chung một kho**: mặc định `main`, nên rương ở làng nào cũng thấy đồ của bạn. Đặt id khác thì rương đó có kho riêng. |
| `slots` | Số ô (1 - 400). Bỏ trống thì dùng `config.json → storage.slots` (50). Hai rương cùng id mà khác số ô thì kho dùng số lớn nhất. |
| `title` | Tiêu đề bảng. Bỏ trống thì dùng tên NPC. |

**Quy tắc.**
- Kho nằm trong file save (trường `storage`: id kho -> mảng ô), save cũ chưa có thì kho trống. Đồ cất giữ **nguyên chỉ số, cấp cường hóa và lỗ khảm**; rút số ô sau này không làm mất đồ đang nằm ở ô cũ.
- Đồ trong kho **không tính vào túi đồ**: không dùng được, không tính cho nhiệm vụ thu thập, không bị bán nhầm. Cất / lấy xong thì nhiệm vụ thu thập được tính lại.
- Trang bị và vật phẩm không xếp chồng được chuyển nguyên món; vật phẩm xếp chồng dồn vào chồng cùng loại còn chỗ trước. Hết chỗ thì báo "Kho đã đầy" / "Túi đồ đã đầy" và không mất gì; chỉ chuyển được một phần thì nhật ký ghi số lượng đã chuyển.
- Không có phí và không giới hạn số lần cất / lấy; kho chỉ chứa vật phẩm (vàng và Gem không cất được).
- NPC thường (có hội thoại) muốn mở kho thì thêm `"storage"` vào `"services"`: hội thoại có nút **Kho đồ (rương đồ)**, dùng kho `main` với số ô mặc định.
- Khối `storage` làm NPC bỏ qua `shop`, `services`, `quests`, `dungeon`, `bond`, `greeting`, và không được đi kèm `teleport`; `validate.py` cảnh báo hoặc báo lỗi.
- Đặt rương: trong trình soạn bản đồ, công cụ NPC, chọn *Rương Đồ*, bấm lên map. Muốn tạo rương mới: *Sửa NPC → Cơ bản*, tích **NPC này là rương đồ** (có ô số ô, id kho, tên bảng); trên bản đồ rương hiện hình rương nhỏ.
- Chưa chạy thử trong Godot: cần chơi thử, nhất là bảng Kho đồ (kích thước, cuộn lưới, tooltip) rồi chỉnh.

## Hiệu ứng vật phẩm tiêu thụ và điểm đói

Vật phẩm `type: "consumable"` có khối `effect` trong `items.json`. Một vật phẩm có thể có nhiều hiệu ứng cùng lúc. Trong map editor: *🎒 Sửa Vật phẩm* → chọn vật phẩm tiêu hao → tab *Công dụng*. Tooltip xem trước hiện đúng như trong game.

```json
"effect": { "hp": 40, "hunger": 50 }
"effect": { "buff": { "kind": "exp", "amount": 1.0, "duration": 1800 } }
"effect": { "buff": [ {"kind": "damage", "amount": 0.3, "duration": 300}, {"kind": "guard", "amount": 0.2, "duration": 300} ] }
"effect": { "revive": { "hp": 0.5, "mp": 0.5, "invincible": 3 } }
```

| Khóa | Ý nghĩa |
|---|---|
| `hp`, `mp` | Hồi ngay, số nguyên. |
| `hunger` | Hồi điểm đói, số nguyên. |
| `cooldown` | Thời gian hồi (giây) sau khi dùng đồ hồi HP / MP, xem *Thời gian hồi của bình thuốc* bên dưới. Bỏ trống = mặc định ở `config.json` → `potion_cooldown`. `0` = không hồi chiêu. |
| `buff.kind = "exp"` | Nhân thêm kinh nghiệm nhận từ quái. `amount: 1.0` là x2, `0.5` là x1,5. |
| `buff.kind = "damage"` | Tăng sát thương gây ra. `0.3` là +30%. |
| `buff.kind = "guard"` | Giảm sát thương nhận vào. `0.3` là -30%. Phải nhỏ hơn 1, game giới hạn tối đa 90%. |
| `buff.kind = "luck"` | May mắn: tăng tỉ lệ rơi đồ xịn từ quái. `0.5` là x1,5 tỉ lệ. Chỉ áp cho đồ từ phẩm chất `luck_min_rank` trở lên. Với trang bị rơi từ quái, may mắn nhân trọng số các phẩm chất từ `luck_min_rank` trở lên trong bảng `drop_quality` (tức đẩy phẩm chất roll được lên cao hơn). |
| `buff.duration` | Thời gian hiệu lực, tính bằng giây. |
| `revive` | Vật phẩm hồi sinh. `true` hoặc khối `hp`, `mp` (tỉ lệ 0-1 của mức tối đa), `invincible` (giây bất tử sau khi hồi sinh). |

**Quy tắc buff**
- Mỗi loại buff chỉ có một cái tại một lúc. Uống buff cùng loại với mức bằng thì cộng dồn thời gian. Mức mạnh hơn thì thay buff cũ. Mức yếu hơn thì bị từ chối và vật phẩm không bị mất.
- Thời gian còn lại được lưu trong file save (`item_buffs`). Thời gian chỉ chạy khi nhân vật còn sống.
- **Icon buff:** mỗi buff đang có hiện thành một ô icon ngay dưới khung trạng thái, xếp theo thứ tự EXP, sát thương, giáp, may mắn. Ô hiện icon của vật phẩm đã dùng (`icon` trong `items.json`; chưa có ảnh thì hình thoi tạm), viền màu theo loại buff, nhãn nhỏ góc trên trái (`x2`, `+30%`, `-30%`, `+50%`), thanh và chữ thời gian còn lại (`28:10`). 10 giây cuối ô nhấp nháy. Đưa trỏ chuột vào ô để xem tên vật phẩm, mô tả và thời gian còn lại. Hàng icon cùng tỉ lệ với khung trạng thái và tự chuyển lên phía trên khung nếu khung nằm sát mép dưới màn hình. Hết buff thì ô biến mất. Bảng *Nhân vật* vẫn liệt kê chi tiết.
- May mắn chỉ ảnh hưởng `drops` và `pools` của quái. Đồ rơi theo hạng (`rank_drops`), rương báu và phần thưởng nhiệm vụ không bị ảnh hưởng. Với trang bị rơi từ quái, may mắn nhân trọng số phẩm chất cao trong bảng `drop_quality` (xem mục *Trang bị và phẩm chất*).

**Hồi sinh**
- Vật phẩm hồi sinh chỉ dùng được lúc nhân vật gục. Bấm dùng khi còn sống thì game báo và không mất vật phẩm.
- **Thứ tự khi gục:** nhân vật ngã xuống và chạy hết hoạt ảnh gục (xem mục *Cảnh gục*) trước, rồi mới hiện hộp "Bạn đã gục ngã! Dùng ... để hồi sinh ngay tại đây?". Hộp khóa nút trong 0,6 giây đầu để khỏi bấm nhầm khi đang đánh, rồi đếm ngược `item_effects.revive_prompt_seconds` giây (mặc định 12, hết giờ là không dùng).
- **Đồng ý:** hồi sinh ngay tại chỗ gục, cảnh gục tắt, không mất vàng và không về điểm hồi sinh.
- **Không dùng hoặc hết giờ:** cảnh gục chạy tiếp (tiêu đề, thoại) rồi mất vàng và về điểm hồi sinh như thường.
- **Phó bản, hoặc khi tắt cảnh gục:** nhân vật ngã quỵ khoảng 1,3 giây (`REVIVE_PRELUDE` trong `player.gd`) rồi mới hỏi.
- Tab *Auto* trong Menu có mục *Hồi sinh*: bật "Tự dùng vật phẩm hồi sinh" thì game dùng ngay, không hỏi.
- Giá trị `hp`, `mp`, `invincible` bỏ trống thì lấy từ `config.json` → `item_effects`.

**Điểm đói**
- Thanh cam "Đói" nằm trong khung trạng thái, đỏ khi xuống thấp hơn `hunger.warn_below`. Bắt đầu đầy.
- Mất điểm đói: mỗi đòn đánh thường `per_attack` điểm, mỗi lần tung kỹ năng tấn công `per_skill` điểm.
- **Về 0:** không đánh thường, không dùng kỹ năng tấn công, Auto tự đánh cũng dừng. Kỹ năng hồi máu, buff, thú cưng và di chuyển vẫn dùng được. Game báo nhắc mỗi vài giây.
- Hồi điểm đói: ăn vật phẩm có `hunger`, hoặc nghỉ ngơi (đứng yên không đánh quá `rest_delay` giây thì hồi `rest_regen` điểm mỗi giây).
- Tắt cả hệ thống bằng `hunger.enabled: false`. Save cũ không có điểm đói sẽ bắt đầu ở mức đầy.

**Cấu hình** trong `config.json`:

```json
"hunger": { "enabled": true, "max": 100, "per_attack": 0.1, "per_skill": 0.4, "rest_regen": 0.5, "rest_delay": 3.0, "warn_below": 20 },
"item_effects": { "luck_min_rank": 2, "revive_hp": 0.5, "revive_mp": 0.5, "revive_invincible": 3.0, "revive_prompt_seconds": 12 },
"potion_cooldown": { "hp": 4.0, "mp": 4.0 }
```

`luck_min_rank` là hạng phẩm chất thấp nhất được tính là "đồ xịn" (2 là Vàng trở lên, xem `rank` trong `qualities.json`).

**Vật phẩm mẫu** (bán ở thương nhân Bo): Bánh mì, Thịt nướng, Tiệc lớn (hồi đói), Thuốc Thông Tuệ (EXP x2, 30 phút), Thuốc Cuồng Nộ (+30% sát thương, 5 phút), Thuốc Thiết Bì (-30% sát thương nhận, 5 phút), Thuốc May Mắn (+50% tỉ lệ đồ xịn, 10 phút), Bùa Hồi Sinh.

`tools/validate.py` và map editor kiểm tra cùng bộ luật: khóa lạ, số không dương, `guard` từ 100% trở lên, loại buff không có thật, cấu hình `hunger` và `item_effects`, và cảnh báo nếu game chưa có vật phẩm hồi sinh nào.

**Thời gian hồi của bình thuốc**
- Dùng đồ hồi HP thì mọi đồ hồi HP bị khoá trong `potion_cooldown.hp` giây (mặc định 4). Đồ hồi MP có nhóm riêng `potion_cooldown.mp`, nên uống bình máu xong vẫn uống được bình mana ngay. Đồ hồi cả HP và MP thuộc cả hai nhóm và dùng được khi cả hai nhóm đều đã hồi xong.
- Hồi chiêu áp cho **mọi** cách dùng: nút bình trên HUD, phím **Z** / **X**, nút *Dùng* trong túi đồ và Auto. Đang hồi thì vật phẩm không bị mất, game ghi "... đang hồi, còn 2.3 giây". Auto tự bỏ qua cho tới khi hết hồi, không báo gì.
- Hai nút bình trên HUD hiện vòng đếm ngược và số giây còn lại ở giữa nút, giống nút kỹ năng.
- Tooltip vật phẩm có dòng "Hồi chiêu: 4 giây". Cấp riêng cho từng vật phẩm bằng `effect.cooldown` (ví dụ bình cao cấp hồi nhanh hơn: `"cooldown": 2`). Trong map editor là ô *Hồi chiêu (giây)* ở tab *Công dụng*; ô trống hiện giá trị mặc định đang áp dụng.
- **Đồ ăn** (có `hunger`) mặc định không hồi chiêu, để ăn không bị chặn vì vừa uống bình. Muốn đồ ăn có hồi chiêu thì khai `effect.cooldown` riêng.
- Thời gian hồi không lưu vào file save, vào lại game thì dùng được ngay. `config.json` → `auto.potion_interval` (khoảng cách tối thiểu giữa hai lần Auto uống) vẫn còn, nhưng với mặc định 4 giây thì hồi chiêu mới là giới hạn thực tế.

## Hiệu ứng hồi phục và hồi sinh

Khi nhân vật được hồi phục, game phát một hoạt ảnh quanh nhân vật (lớp `HealFx`, `scripts/entities/heal_fx.gd`). Có 5 loại, mỗi loại một `id`:

| id | Phát khi | Hình tạm vẽ bằng code |
|---|---|---|
| `potion_hp` | dùng bình hoặc đồ ăn hồi HP (kèm chữ nổi `+số`) | vòng sáng dưới chân, cột sáng mờ, dấu cộng xanh bay lên |
| `potion_mp` | dùng bình hồi MP (kèm chữ nổi `+số MP`) | như trên nhưng màu xanh dương, dấu cộng thay bằng sao bốn cánh |
| `heal` | kỹ năng hồi máu (`kind: "heal"`), và thú cưng hoặc NPC đồng hành hồi máu cho bạn | to hơn bình: hai vòng sóng, hạt xoáy quanh người, trái tim nổi lên trên đầu |
| `mana` | thú cưng hoặc NPC đồng hành hồi mana cho bạn | như `heal` nhưng màu xanh dương, trái tim thay bằng sao |
| `revive` | được hồi sinh: vật phẩm hồi sinh, hồi sinh tại chỗ trong phó bản, hoặc hồi sinh ở điểm hồi sinh sau khi gục | chớp trắng, trụ sáng vàng rọi từ trên cao xuống, hai vòng sóng, tia toả và hạt vàng bay lên (1,8 giây) |

Hiệu ứng bám theo nhân vật (đang chạy hoặc lướt vẫn đi theo). Hồi sinh ở điểm hồi sinh phát chậm khoảng 0,45 giây sau khi màn hình mới hiện ra để bạn kịp thấy.

**Dùng hình của bạn** (thay hình tạm): vẽ sprite sheet đặt vào `assets/effects/status/<id>/cast.png`, ví dụ `assets/effects/status/potion_hp/cast.png`. Cách làm giống hoạt ảnh kỹ năng (xem mục *Hoạt ảnh kỹ năng*): dải khung xếp ngang, mỗi khung vuông cạnh bằng chiều cao ảnh, nền trong suốt, mặc định 14 khung/giây. Vẽ căn giữa quanh **thân** nhân vật (hình chạy ngay tâm người). Loại nào có ảnh thì hình tạm của loại đó tắt, các loại còn lại giữ nguyên.
- Trụ sáng hoặc hiệu ứng cao hơn thân người: vẽ khung lớn rồi chỉnh `offset` (dịch lên) và `scale` trong `config.json` → `status_fx`.
- **Riêng kỹ năng hồi máu** còn có thể có ảnh riêng: `assets/effects/skills/<id kỹ năng>/cast.png` (trong map editor: *Sửa Kỹ năng* → tab *Hiệu ứng*). Ảnh riêng của kỹ năng được ưu tiên hơn `assets/effects/status/heal/cast.png`.

**Cấu hình** trong `config.json`:

```json
"status_fx": {
  "enabled": true,
  "potion_hp": { "color": "#62e684" },
  "heal": { "color": "#8affb0", "anim": { "cast": { "frames": 8, "fps": 16, "scale": 1.2, "offset": [0, -10], "blend": "add" } } },
  "revive": { "color": "#ffe08a" }
}
```
- `enabled: false` tắt toàn bộ hiệu ứng hồi phục và hồi sinh.
- `color`: màu của hình tạm. Kỹ năng hồi máu dùng màu `color` của chính kỹ năng đó (trong `skills.json`) thay cho màu `heal` này.
- `anim.cast`: cùng các khoá với `anim` của kỹ năng (`frames`, `frame_w`, `frame_h`, `fps`, `scale`, `offset`, `blend`, `sheet`...). Chỉ có giai đoạn `cast`.
- `validate.py` báo màu sai, khoá lạ, ảnh không chia hết cho khung và thư mục `assets/effects/status/` có tên sai id.

**Kỹ năng mẫu:** `healing_light` (Ánh sáng chữa lành, Pháp sư, hồi 35% HP, học từ Pháp sư Mira với 250 vàng, mở ở cấp 5). Bật *Tự dùng kỹ năng hồi máu* ở tab Auto của Menu để thấy nó tự hồi khi máu xuống dưới 60%.

## Hiệu ứng hoạt ảnh cho trạng thái trên quái

Các trạng thái do kỹ năng người chơi gây lên quái có sprite sheet riêng (`StatusFx`, `scripts/entities/status_fx.gd`). Ảnh là dải khung xếp ngang, khung vuông cạnh = chiều cao ảnh, nền trong suốt; node hiệu ứng là con của quái nên tự bám theo và tự tắt khi trạng thái hết.

| id | Khi nào hiện | File |
|---|---|---|
| `burn` | Cháy (thiêu đốt theo HP người tung) | `assets/effects/status_fx/burn/body.png` |
| `poison` | Trúng độc (theo giáp người tung) | `assets/effects/status_fx/poison/body.png` |
| `chill` | Bỏng lạnh (theo MP người tung) | `assets/effects/status_fx/chill/body.png` |
| `freeze` | Đóng băng | `assets/effects/status_fx/freeze/body.png` |
| `stun` | Choáng | `assets/effects/status_fx/stun/body.png` |
| `root` | Trói chân | `assets/effects/status_fx/root/body.png` |
| `weaken` | Thiêu đốt (giảm sát thương quái gây ra) | `assets/effects/status_fx/weaken/body.png` |
| `slow` | Làm chậm | `assets/effects/status_fx/slow/body.png` |
| `dot` | DoT chung (mất % HP tối đa) | `assets/effects/status_fx/dot/body.png` |
| `mark` | Đánh dấu gai (ấn ký trên đầu quái chờ bung) | `assets/effects/status_fx/mark/body.png` |
| `paralyze` | Tê liệt (điện giật quanh người) | `assets/effects/status_fx/paralyze/body.png` |
| `burst` | Bung gai nhọn (phát một lần khi hết giờ đánh dấu) | `assets/effects/status_fx/burst/burst.png` |

- Sinh / vẽ lại toàn bộ bằng code (art vector, chỉ dùng thư viện chuẩn, không cần Pillow): `python3 art_src/status_fx/make_status_fx.py`. Muốn đổi hình: sửa hàm `fx_*` trong script rồi chạy lại, hoặc tự vẽ PNG cùng kích thước đè lên.
- Chỉnh từng id trong `data/config.json` → `status_anim`: `fps`, `scale`, `offset` `[x, y]` (gốc toạ độ là chân quái), `frames`, `sheet`, `blend` (`mix` / `add`), `tint` + `color`, `duration`.
- Id nào chưa có ảnh thì quái vẽ hình tạm bằng code như cũ (`Monster._draw_ground_fx`); có ảnh rồi thì hình tạm của id đó tự tắt để khỏi chồng hai lớp.
- Xem thử ảnh chạy: mở `tools/anim_preview.html` rồi kéo PNG vào. `tools/validate.py` kiểm tra `status_anim`, tên file và kích thước khung.

## Rương báu

**Rương báu** là vật phẩm loại `"chest"` trong `data/items.json`. Bấm **Mở** (nút Dùng trong túi) thì rương mất đi và bạn nhận ngẫu nhiên phần thưởng từ **bảng rơi** của chính rương đó: từ đồ rác tới trang bị hiếm. Có 3 rương mẫu: **Rương Báu Vàng** (`chest_gold`, 1 lần quay), **Rương Báu Tím** (`chest_purple`, 1 - 2 lần) và **Rương Báu Cam** (`chest_orange`, 2 - 3 lần), cùng 3 món rác mẫu (`junk_rusty_scrap`, `junk_old_rag`, `junk_broken_pot`). Màu viền, màu tên và vòng sáng khi rơi lấy từ `quality` của rương (yellow / purple / orange).

```json
"chest_gold": {
  "name": "Rương Báu Vàng", "type": "chest", "quality": "yellow",
  "icon": "icons/chest_gold", "color": "#ffd23f", "desc": "...",
  "chest": {
	"rolls": [1, 1],
	"loot": [
	  { "item": "junk_old_rag", "weight": 25, "count": [1, 3] },
	  { "item": "potion_hp_small", "weight": 15, "count": [1, 3] },
	  { "gold": [30, 120], "weight": 14 },
	  { "gem": [1, 1], "weight": 3 },
	  { "item": "sword_steel", "weight": 1 }
	]
  },
  "price": 0, "sell": 60, "stack": 99
}
```

| Trường | Ý nghĩa |
|---|---|
| `rolls` | `[nhỏ, lớn]` số lần quay mỗi lần mở (mặc định `[1, 1]`). Mỗi lần quay chọn **đúng 1 dòng** theo trọng số; có thể trúng cùng một dòng nhiều lần. |
| `loot[].weight` | Trọng số (> 0). Tỉ lệ của dòng = `weight` / tổng `weight` của bảng. Muốn đồ rác ra nhiều thì cho trọng số lớn, đồ hiếm thì trọng số nhỏ. |
| `loot[].item` + `count` | Vật phẩm bất kỳ trong `items.json` (kể cả trang bị, trứng thú, đá khảm, cánh...). `count` là `[nhỏ, lớn]` (mặc định 1). Trang bị được roll chỉ số riêng như đồ rơi từ quái. |
| `loot[].gold` / `gem` | Thay cho `item`: nhận vàng hoặc Gem, giá trị ngẫu nhiên trong `[nhỏ, lớn]`. |

**Tự chỉnh trong trình soạn bản đồ:** *🎒 Sửa Vật phẩm* → chọn rương → tab **Công dụng**. Mỗi dòng chọn loại (Vật phẩm / Vàng / Gem), ID vật phẩm (gõ để lọc, hiện tên và phẩm chất bên dưới), số lượng, trọng số và **tỉ lệ % tính sẵn**. Cột phải có bảng *Tỉ lệ mỗi lần quay* gộp theo nhóm (nguyên liệu, tiêu hao, trang bị từng phẩm chất, vàng, Gem) để cân bằng. Tạo rương mới: *＋ Vật phẩm mới* → loại *Rương báu*, hoặc *Nhân bản* một rương có sẵn.

**Quy tắc:**
- **Ô túi:** cần trống đủ ô cho trường hợp xấu nhất (số lần quay lớn nhất × số ô của dòng chiếm nhiều ô nhất), nếu không thì báo "Túi đồ không đủ chỗ" và **giữ nguyên rương**. Nhờ vậy không bao giờ mất đồ và không thể mở đi mở lại để chọn lần ít đồ. Con số này hiện trong bảng thông tin của rương.
- Nhận xong, nhật ký ghi từng món (màu theo phẩm chất). Phần thưởng vào túi ngay lúc bấm Mở; hoạt ảnh (mục dưới) chỉ để trình diễn, đóng game giữa chừng cũng không mất đồ. Tắt hoạt ảnh thì thay bằng chữ nổi trên đầu nhân vật.
- Dòng hỏng (vật phẩm không tồn tại, trọng số <= 0) bị bỏ qua khi quay; bảng không còn dòng hợp lệ thì rương báo "trống rỗng" và không bị mất. `validate.py` và trình soạn vật phẩm báo lỗi các trường hợp này (rương chứa chính nó, khoảng sai, thiếu `quality`...).
- Rương chưa có nguồn nhận: mặc định chỉ lấy được bằng bảng GM (F1 → *Vật phẩm* → lọc *Rương báu*). Muốn rơi từ quái thì thêm vào `drops` / `pools` của quái (*Sửa Quái / Boss*), muốn bán thì thêm vào `shop` của NPC (cần `price` hoặc `gem_price`), hoặc cho làm thưởng nhiệm vụ. Một rương cũng có thể nằm trong bảng rơi của rương khác.
- Chỉnh số liệu rương không cần sửa code: chỉ sửa `data/items.json`.

### Hoạt ảnh mở rương

Bấm **Mở** là một lớp phủ toàn màn hình phát hoạt ảnh (`scripts/ui/chest_anim.gd`), màu theo `quality` của rương (Vàng / Tím / Cam / Đỏ; hạng càng cao càng rung lâu hơn và nổ sáng rực hơn):

1. Màn hình tối lại, rương hiện lên.
2. Rương **rung mạnh dần**, đốm sáng bốc lên, nắp hé ra một khe sáng.
3. Nắp **bật tung**: loá sáng, cột sáng, tia sáng và vòng sóng toả ra.
4. Phần thưởng **bay ra từng món một** (vàng và Gem gộp lại, vật phẩm xếp chồng giống nhau gộp số lượng). Món hiếm nhất ra sau cùng; từ phẩm **Tím** trở lên có vầng sáng và đốm sáng riêng. Trỏ chuột vào món để xem thông tin.
5. Hiện nút **Mở tiếp (còn N)** nếu túi còn rương cùng loại và đủ chỗ (xám đi khi thiếu chỗ), và nút **Đóng**.

**Bấm chuột / Space / Enter / Esc** khi đang chạy = tua nhanh tới kết quả; bấm lần nữa = đóng. Nhật ký ghi từng dòng `+ món` đúng lúc món đó lộ ra (tua nhanh hoặc đóng sớm thì ghi nốt các dòng còn lại). Trong lúc phát, điều khiển nhân vật bị khoá như khi mở các bảng khác.

Chưa có hình thì game **vẽ rương bằng code** (thân gỗ, đai kim loại ám màu phẩm chất, tím trở lên nạm ngọc, cam trở lên có đinh tán). Muốn dùng hình của bạn, đặt vào `assets/` (không cần ghi đuôi file):

| Tệp | Dùng cho |
|---|---|
| `chests/<id rương>_closed` (hoặc `chests/<id rương>`) | Rương đóng. Nếu không có thì dùng icon của vật phẩm (`icon` trong `items.json`), cuối cùng mới vẽ bằng code. |
| `chests/<id rương>_open` | Rương mở, đổi sang hình này lúc nổ. Không có thì giữ hình đóng và chỉ nảy lên kèm cột sáng. |
| `audio/chest_shake`, `chest_open`, `chest_reveal`, `chest_rare` | Âm thanh khi rung, khi bật nắp, khi một món lộ ra, khi một món hiếm (tím trở lên) lộ ra. Thiếu thì im lặng. |

Hình được thu về cao / rộng tối đa 132 px (nhân theo kích cỡ màn hình), nên dùng ảnh vuông hoặc gần vuông. Id rương ví dụ: `chest_gold`, `chest_purple`, `chest_orange` (hoặc id rương bạn tự tạo).

Chỉnh nhịp hoặc tắt trong `data/config.json`:

```json
"chest_anim": { "enabled": true, "speed": 1.0, "shake_time": 1.0, "reveal_gap": 0.32 }
```

| Khoá | Ý nghĩa |
|---|---|
| `enabled` | `false` = tắt hoạt ảnh (nhận thưởng ngay, hiện chữ nổi trên đầu nhân vật như trước). |
| `speed` | Hệ số tốc độ toàn bộ hoạt ảnh (0.25 - 4). `2.0` = nhanh gấp đôi. |
| `shake_time` | Giây rung trước khi bật nắp (0.2 - 5), rương phẩm cao rung lâu hơn: +20% mỗi bậc từ Tím trở lên. |
| `reveal_gap` | Giây giữa hai món lộ ra (0.08 - 2). |
| `sfx` | (Tuỳ chọn) đổi đường dẫn âm thanh, ví dụ `{"open": "audio/my_open"}`; khoá gồm `shake`, `open`, `reveal`, `rare`. |

Giá trị ngoài khoảng sẽ bị cắt về khoảng cho phép; `validate.py` cảnh báo. Có nhiều rương cần mở liền nhau thì dùng nút **Mở tiếp** hoặc tăng `speed`.

## Kỹ năng di chuyển

Mỗi lớp có một kỹ năng di chuyển gắn phím **Shift** (và một nút tròn trên HUD, hiện tên ngắn, MP tốn và vòng hồi chiêu). Khai báo trong khối `"movement"` của từng lớp ở `data/classes.json`; logic ở `player.gd` (`use_movement`).

| Lớp | Kiểu (`kind`) | Hiệu quả mặc định |
|---|---|---|
| Đấu sĩ | `dash` | Lao 105 px trong 0,15 giây, hồi 2,5 giây, không tốn MP |
| Cung thủ | `sprint` | Chạy 240 px trong 0,2 giây (dài hơn lướt của Đấu sĩ hơn 2 lần, nhanh hơn khoảng 1,7 lần), có tàn ảnh và vệt gió, hồi 4 giây |
| Pháp sư | `teleport` | Biến mất và hiện ra cách 190 px, hồi 5 giây, tốn 12 MP |

- **Hướng**: đang giữ phím di chuyển / joystick hướng nào thì đi hướng đó, không thì theo hướng nhân vật đang quay mặt.
- `dash` và `sprint` bị tường chặn như đi bộ. `teleport` dừng lại **trước** vật cản đầu tiên trên đường (không xuyên tường, tránh kẹt vào chỗ không ra được); nếu phía trước chặn sát thì không dùng được và không tốn MP, không hồi chiêu.
- Thông số: `distance` (px), `duration` (giây, chỉ lướt / nước rút), `cooldown` (giây), `mp`, `invuln` (giây bất tử ngắn sau khi dùng, 0 để tắt), `unlock_level` (cấp mở khóa, mặc định 1), `name`, `short` (chữ trên nút), `desc`, `color` (màu hiệu ứng).
- Đang cưỡi thú thì tự xuống thú khi dùng, giống như dùng kỹ năng. Không thể dùng khi đang lướt bằng kỹ năng khác (Iai, Liên trảm).
- Hiệu ứng là hình tạm vẽ bằng code (vòng sáng, tia, tàn ảnh). Tàn ảnh dùng chính sprite nhân vật của bạn với độ mờ giảm dần; muốn đổi hình hiệu ứng, đặt `assets/effects/ring.png` / `hit.png` như các hiệu ứng khác.
- Bảng GM: *MP vô hạn* và *Không hồi chiêu* cũng áp dụng cho kỹ năng này.
- Muốn lớp mới có kỹ năng di chuyển: thêm khối `"movement"` vào lớp đó (không có khối này thì nút ẩn và phím Shift không làm gì).

## Auto và Menu

**Menu (Esc hoặc nút *Menu* ở góc trên bên phải)** có hai tab và nút *Tiếp tục chơi* dùng chung:
- *Chung*: **Cưỡi thú** / **Xuống thú cưỡi** (ghi tên thú và % tốc độ), **Triệu hồi thú cưng** / **Cất thú cưng**, *Rời phó bản* (chỉ khi đang ở phó bản), *Joystick ảo: BẬT / TẮT*, *Lưu game*, *Về màn hình chính*. Bấm cưỡi / triệu hồi thì Menu tự đóng. Hai nút bị khoá kèm lời nhắc nếu chưa có thú. Phím tắt R (cưỡi) và V (triệu hồi) vẫn dùng như cũ; HUD không còn nút CƯỠI và PET.
- *Auto*: các cài đặt bên dưới. Lưu **theo từng nhân vật** (khoá `auto` trong file save, save cũ vẫn đọc được).

**Cài đặt Auto** (`PlayerData.auto`, logic ở `scripts/systems/auto_play.gd`, vòng lặp trong `player.gd`):

| Cài đặt | Tác dụng |
|---|---|
| *Tự đánh quái gần* (`attack`, phím **T**) | Không có mục tiêu thì chọn quái gần nhất trong `aggro_radius` rồi đuổi đánh, hết quái thì chọn tiếp. Quái đang áp sát (`contact_radius`) được ưu tiên hơn việc đi nhặt đồ. Bạn tự di chuyển (phím / joystick) thì Auto đứng yên `pause_after_input` giây; bấm vào mặt đất để đi cũng tạm dừng tự đánh và tự nhặt cho tới khi tới nơi. Không chạy khi đang cưỡi thú, ở khu an toàn hoặc có bảng đang mở. |
| *Tự dùng kỹ năng tấn công* (`skills`) | Khi đang có mục tiêu, tự tung kỹ năng tấn công đã bật (mặc định bật hết) mỗi `skill_tick` giây, mỗi nhịp một kỹ năng, theo thứ tự ô phím. Tốn MP và hồi chiêu như bình thường, thiếu MP thì bỏ qua và không báo vào nhật ký. |
| Danh sách *Kỹ năng tự dùng* (`skill_auto`) | Mỗi kỹ năng chủ động bạn đang biết (kể cả kỹ năng không nằm trên 5 ô phím) có một ô **BẬT / TẮT**. **Buff** (mặc định tắt): tự dùng lại khi hết hiệu lực, chỉ khi có quái gần; **hồi máu** (mặc định tắt): tự dùng khi máu dưới `heal_below`; cả hai chạy độc lập, không cần bật *Tự dùng kỹ năng tấn công*. Kỹ năng tấn công chỉ tự dùng khi đã bật cả ô này lẫn *Tự dùng kỹ năng tấn công*. |
| *Tự nhặt đồ theo phẩm chất* (`pickup`) + chọn **phẩm chất thấp nhất** (`pickup_quality`: Trắng, Lam, Vàng, Tím, Cam, Đỏ) | **Bật**: nhân vật tự đi tới nhặt đồ ở gần (`pickup_radius`) và **chỉ nhặt vật phẩm, trang bị từ phẩm chất đã chọn trở lên**; món thấp hơn nằm lại trên đất (kể cả khi bạn đi ngang qua). Vàng và Gem luôn được nhặt. **Tắt**: nhặt mọi thứ như bình thường (đi lại gần là hút). Túi đầy thì Auto bỏ qua món đó; đi quá `loot_stuck_seconds` giây mà chưa nhặt được (kẹt tường) thì bỏ qua món đó. |
| *Bình HP* / *Bình MP* (`potion_hp`, `potion_mp`, mặc định tắt) + ngưỡng **dưới N%** (`potion_hp_pct` mặc định 50, `potion_mp_pct` mặc định 30; bấm **-** / **+** đổi 5%, trong khoảng 5-95) | Khi HP (hoặc MP) **thấp hơn** mức % bạn đặt, tự uống bình hồi tương ứng đầu tiên trong túi (bình có `effect.hp` hoặc `effect.mp`, giống phím **Z** / **X**). Hai lần uống cùng loại cách nhau ít nhất `potion_interval` giây vì bình không có hồi chiêu. Chạy cả khi đang mở bảng, đang cưỡi thú hoặc ở khu an toàn, không phụ thuộc *Tự đánh*. Hết bình thì báo một lần trong nhật ký (không báo lặp), uống được lại khi bạn có bình. HP và MP bật riêng. |
| *Hồi sinh* (`revive`, mặc định tắt) | Bật thì khi gục, nếu trong túi có vật phẩm hồi sinh, game dùng ngay tại chỗ mà không hỏi. Xem mục *Hiệu ứng vật phẩm tiêu thụ và điểm đói*. |
| *Nhặt cả đồ không có phẩm chất* (`pickup_plain`, mặc định bật) | Nguyên liệu, bình thuốc, quà, đá khảm... không có phẩm chất. Để bật thì chúng luôn được nhặt (đồ nhiệm vụ không bị bỏ sót); tắt thì chúng không được nhặt khi *Tự nhặt đồ* đang bật (vẫn nhặt bình thường khi *Tự nhặt đồ* tắt). |

Khi có Auto đang bật, HUD hiện dòng xanh `AUTO: Đánh · Kỹ năng · Buff · Nhặt · Bình · Hồi sinh` dưới tên map. Thông số chung chỉnh trong `data/config.json` → `"auto"`: `aggro_radius` (300), `contact_radius` (160), `pickup_radius` (260), `heal_below` (0.6), `skill_tick` (0.25), `pause_after_input` (1.5), `loot_stuck_seconds` (5), `potion_interval` (1.0, giây tối thiểu giữa hai lần Auto uống bình cùng loại). `tools/validate.py` kiểm các số này.

**Kỹ năng hồi máu mẫu** để thử hoạt ảnh hồi phục: `healing_light` (xem mục *Hiệu ứng hồi phục và hồi sinh*).

**Kỹ năng buff mẫu** để thử: `battle_cry` (Đấu sĩ, học từ Đội trưởng Rex), `hunters_focus` (Cung thủ, học từ Đội trưởng Rex), `arcane_focus` (Pháp sư, học từ Pháp sư Mira): mỗi kỹ năng +25% sát thương trong 20 giây, 200 vàng, mở cấp 5. Tạo buff / hồi máu mới bằng *✨ Sửa Kỹ năng* (loại *Cường hóa bản thân* hoặc *Hồi máu*).

**Giới hạn.** Auto đi thẳng tới mục tiêu, không tìm đường vòng quanh tường. Chưa tự quay về khi yếu máu, và Auto chỉ uống bình có trong túi (không tự mua thêm).

## Thú cưng và thú cưỡi

Số liệu nằm trong `data/pets.json`, `data/mounts.json` và khối `pets` của `data/config.json`. Công thức ở `scripts/systems/companions.gd`, thú cưng chạy bằng `scripts/entities/pet.gd`, phần cưỡi nằm trong `player.gd`, giao diện là tab *Thú cưng* (`pet_tab.gd`).

**Nhận thú.** Thú là vật phẩm loại `companion` (`"companion": {"kind": "pet" | "mount", "id": ...}`); dùng vật phẩm thì mở khóa thú và vật phẩm biến mất. Thương nhân bán trứng sói, trứng slime, trứng chim lửa (mua bằng Gem), dây cương ngựa và dây cương sói (mua bằng Gem); trứng tiên rơi từ Tinh Anh (1,5%), trứng rồng (4%) và dây cương hươu (3%) rơi từ Boss (khai báo trong `rank_drops` của `config.json`). Muốn thêm nguồn khác, gắn vật phẩm vào bảng rơi của quái hoặc phần thưởng nhiệm vụ.

**Thú cưng** (một con theo mình mỗi lần, phím V hoặc nút trong tab):
- 2 kiểu di chuyển (`"move"`): `ground` đi bộ, bị tường chặn (kẹt quá 1,2 giây hoặc cách chủ quá 480 px thì tự dịch chuyển về cạnh chủ); `fly` bay lơ lửng qua tường và vật cản (`"hover"` là độ cao).
- Mỗi con có một đòn đánh thường (`attack`: `melee` hoặc `ranged`, tầm, hồi chiêu) và **3 chiêu riêng** mở ở cấp thú `unlock_level` 1 / 8 / 18. Chiêu tấn công (`strike`, `bolt`, `nova`) gây sát thương, chiêu hỗ trợ (`heal`, `mana`, `buff`) tự dùng khi chủ cần: máu dưới `hp_below`, mana dưới `mp_below`, hoặc buff khi đang đánh nhau (`"when": "any"` thì buff cả lúc đi đường, như gió tăng tốc của tiên).
- Sát thương = tấn công của chủ × `atk_ratio` × (1 + 6% mỗi cấp thú), có chí mạng. Chiêu hỗ trợ mạnh thêm 2% mỗi cấp thú. Thú cưng không bị đánh, không có thanh máu.
- Thú chỉ ra đòn khi chủ đang có mục tiêu hoặc có quái đang đuổi chủ, và không đánh khi chủ đang cưỡi thú.
- Cấp thú tối đa 30. Thú đang theo nhận 50% kinh nghiệm mỗi lần hạ quái (`exp_share`); đường cong cấp gần bằng nhân vật (`exp_base`, `exp_power`), nên thú lên chậm khoảng gấp đôi.
- Bộ mẫu: **Sói** (đất, cận chiến, tăng tấn công, xoáy quanh mình), **Slime** (đất, hồi máu, tăng giáp, hồi mana), **Chim lửa** (bay, cầu lửa, mưa lửa, tăng tấn công), **Tiên** (bay, hồi máu, gió tăng tốc, hồi mana), **Rồng con** (bay, hơi thở làm chậm, gầm tăng tấn công, hỏa ngục).

**Thú cưỡi** (phím R, hoặc nút *Cưỡi thú* trong Menu): chỉ cộng % tốc độ chạy (`speed_pct`), cần cấp nhân vật `req_level`. Đánh thường hoặc dùng kỹ năng sẽ tự xuống thú; chết cũng xuống. Trạng thái đang cưỡi không lưu vào file save. Người cưỡi **ngồi trên lưng thú** (không đứng): hình vẽ bằng code đổi sang tư thế ngồi (đùi ngang, cẳng chân buông hai bên sườn thú hoặc về phía trước khi nhìn ngang); với sprite của bạn, game chỉ vẽ phần trên của khung nhân vật để giấu chân (xem bên dưới).

**Hình ảnh.** Chưa có hình thì game vẽ hình tạm (hình tròn màu, thú bay có cánh). Có hình thì khai báo `"sprite"` như quái (xem mục *Thêm assets của bạn*) và `"icon"` (đặt trong `assets/icons/`) trong JSON của thú; thú cưỡi cũng có `"sprite"` và các khoá chỉnh tư thế người cưỡi: `"rider_lift"` (độ cao của hông người cưỡi so với mặt đất, pixel; mặc định 6, thú to thì tăng lên), `"rider_crop"` (0 - 0.8, mặc định 0.3: phần dưới của khung sprite nhân vật bị cắt để giấu chân; 0 là vẽ nguyên; chỉ tác dụng với sprite, hình vẽ bằng code tự đổi sang tư thế ngồi) và `"sprite_front"` (tùy chọn, khai báo như `"sprite"`: một lớp ảnh của thú vẽ **sau** người cưỡi để che hông và đùi, giúp người cưỡi như ngồi kẹp trên thú; cùng kích thước khung và hàng hướng với sprite thú). Thú cưỡi vẽ dưới thân người cưỡi, sprite thú cưng tự có độ lơ lửng nếu bay. Hoạt ảnh đứng / đi / đánh / niệm chiêu của thú cưng và thú cưỡi, cùng hiệu ứng chiêu, xem mục *Hoạt ảnh thực thể*.

Muốn thêm thú: thêm khối vào `pets.json` hoặc `mounts.json` rồi một vật phẩm `companion` trỏ tới nó. `tools/validate.py` kiểm tra chiêu, kiểu chiêu, thông số bắt buộc, cấp mở khóa, vật phẩm trỏ tới thú và nguồn nhận.

**Lưu ý cân bằng**: mọi con số là giá trị khởi điểm chưa chơi thử. Sức mạnh thú ở cấp 30 gấp khoảng 2,7 lần cấp 1 (tấn công) và 1,6 lần (hỗ trợ); nếu thú làm game quá dễ thì giảm `atk_ratio` hoặc `power_per_level`.

## Hảo hữu, quà tặng, cảnh riêng và đồng hành

Luật chung nằm trong khối `bond` của `data/config.json`; phần riêng của từng NPC nằm trong khối `"bond"` của NPC đó (`data/npcs.json`). Công thức ở `scripts/systems/bonds.gd`, điểm của người chơi lưu trong `PlayerData` (`bonds`, `scenes_seen`, `allies`), đồng hành chạy bằng `scripts/entities/ally.gd` (kế thừa `Pet`), giao diện nằm trong `dialogue_panel.gd` và tab *Thú cưng* (mục *Đồng hành*). NPC nào **không có** khối `bond` thì hoạt động như cũ.

**Điểm hảo hữu.** Nói chuyện với NPC có hảo hữu thì thấy cấp hiện tại (*Người lạ → Quen biết → Bạn bè → Thân thiết → Tri kỷ*, mốc điểm 0 / 20 / 50 / 100 / 180, tối đa 250) và các lựa chọn:
- **Trò chuyện**: một lần mỗi ngày, +2 điểm (`talk_points`) và NPC nói một câu trong `chat`.
- **Tặng quà**: tối đa 3 món mỗi ngày (`gifts_per_day`). Mỗi vật phẩm có điểm gốc `"gift"` trong `items.json` (loại `gift`: hoa cúc, hoa hồng, hoa huệ, bó hoa, bánh mật ong, rượu vang, dây ruy băng, nước hoa, hộp nhạc). Món nằm trong `likes` của NPC được nhân `like_mult` (×2), món trong `dislikes` bị **trừ** điểm (`dislike_mult`). Món không có `gift` nhưng được NPC thích vẫn tặng được (tính `default_gift`). Quà bán ở thương nhân Bo, hoặc nhận qua GM.
- "Ngày" tính theo ngày thật của máy (`Time.get_date_string_from_system()`).
- Cấp riêng cho từng NPC: thêm `levels` vào khối `bond` (mỗi cấp `{at, title, greeting?}`); `greeting` của cấp thay lời chào mặc định khi hảo hữu đạt cấp đó.
- Câu đáp khi nhận quà: `gift_lines` (`like`, `neutral`, `dislike`, `full`), thiếu thì dùng câu chung trong `config.bond.gift_lines`.

**Cảnh riêng** (`scenes`): mỗi cảnh có `id` (duy nhất trong cả game), `name`, `at` (điểm mở), `quest` (tuỳ chọn: phải xong nhiệm vụ đó), `lines` (danh sách `{who, text}`; `who` là `npc`, `player`, `narrator` hoặc một tên riêng; `{player}` trong `text` được thay bằng tên người chơi) và `reward` (`exp`, `gold`, `gems`, `bond`, `items`, chỉ nhận ở lần xem đầu). Cảnh đã mở xem lại được bất cứ lúc nào; NPC hiện trái tim trên đầu khi có cảnh mới.

**Đồng hành** (`recruit`): khi đủ `at` điểm thì có nút *Mời đi cùng* (trả `cost.gold` một lần). Đồng hành dùng sprite / màu của NPC, đi theo như thú cưng, tự đánh thường (`attack`) và dùng chiêu (`skills`, cùng loại chiêu với thú cưng: `strike`, `bolt`, `nova`, `heal`, `mana`, `buff`). **Cấp đồng hành = cấp hảo hữu + 1**; chiêu có `unlock_level` mở khi đạt cấp đó, và sức mạnh tăng `ally_power_per_level` (15%) mỗi cấp. Có thể mời nhiều NPC nhưng chỉ `max_active_allies` (2) đi cùng lúc; quản lý ở tab *Thú cưng → Đồng hành* (*Triệu tập* / *Chia tay*). Đồng hành không bị đánh, không có thanh máu, và cùng thú cưng hoạt động độc lập.

**Chỉnh bằng công cụ.** Mở `tools/map_editor/map_editor.html` → *👤 Sửa NPC* (xem mục *Trình soạn bản đồ*): mọi trường trên đều có biểu mẫu, kèm bảng điểm tặng quà, xem thử cảnh riêng và bảng cấp đồng hành. Bảng **GM** (F1) có thêm *Hảo hữu tối đa mọi NPC*, *Làm mới lượt hôm nay*, *Xem lại mọi cảnh*, *Nhận quà tặng*, *Mở khóa mọi đồng hành* để thử nhanh.

**Lưu ý.** Chưa chạy thử trong Godot: toàn bộ con số (điểm, giá mời, sức mạnh, chiêu) là giá trị khởi điểm cần chơi thử rồi chỉnh. Đổi ID NPC / cảnh sau khi người chơi đã có dữ liệu lưu sẽ làm mất điểm hảo hữu / trạng thái xem cảnh gắn với ID cũ.

## Avatar hội thoại

Mỗi lời thoại hiện kèm ảnh chân dung của người nói (hộp hội thoại NPC, cảnh riêng, cảnh Boss). Tắt toàn bộ bằng `"dialogue_avatar": false` trong `config.json`.

- **Ảnh của NPC / Boss:** đặt `assets/portraits/<id>.png` (ví dụ `portraits/captain.png`). Muốn dùng ảnh khác, thêm trường `"avatar": "portraits/ten_anh"` vào NPC hoặc quái (đường dẫn tương đối trong `assets/`, không ghi đuôi file, không ghi `res://`). Trong map editor là ô **Avatar hội thoại** ở tab *Cơ bản*, có ô xem trước.
- **Nét mặt:** câu thoại có thể khai `"face": "angry"`; game tìm `<avatar>_angry.png` trước, không có thì dùng ảnh chính. Ô *nét mặt* nằm ngay trong từng câu của trình soạn cảnh. Tên nét mặt chỉ gồm chữ, số, `_`, `-`.
- **Người chơi:** `assets/portraits/player_<id lớp>.png` (ví dụ `player_warrior.png`), không có thì `assets/portraits/player.png`.
- **Chưa có ảnh:** game vẽ một hình bán thân tạm theo màu NPC kèm chữ cái đầu của tên, nên thêm ảnh dần dần được. Ảnh vuông nào cũng dùng được, game cắt giữa theo khung 96x96.
- Câu của *Dẫn truyện* không có avatar.

## Boss ngẫu nhiên

Boss không đứng cố định ở một bãi: thỉnh thoảng game "gieo" một Boss trong số các Boss bật tính năng này, chọn một map đã cài trước, **thông báo cho người chơi**, rồi Boss **đi tuần khắp map** và tấn công khi phát hiện người chơi. Boss có **cảnh mở màn và cảnh kết riêng**, có avatar và lời thoại riêng.

**Khai báo.** Khối `"roaming"` trong `monsters.json` của một quái có `"rank": "boss"` (soạn bằng *👹 Sửa Quái/Boss → tab Ngẫu nhiên*):

| Khoá | Ý nghĩa | Mặc định |
|---|---|---|
| `enabled` | bật / tắt | `true` |
| `maps` | danh sách id map có thể xuất hiện (map an toàn và map phó bản bị bỏ qua) | bắt buộc |
| `weight` | trọng số khi nhiều Boss cùng đủ điều kiện | 1 |
| `chance` | xác suất xuất hiện mỗi khi Boss này được gieo trúng | 0.5 |
| `min_level` | cấp người chơi tối thiểu | 0 |
| `lifetime` | số giây ở lại map nếu không bị hạ (đang giao chiến thì chưa rời) | 900 |
| `cooldown` | số giây chờ sau khi bị hạ hoặc rời đi mới được xuất hiện lại | 1800 |
| `announce`, `announce_color` | câu thông báo (`{boss}`, `{map}`) và màu | "{boss} xuất hiện tại {map}!" |
| `intro` | cảnh mở màn khi Boss phát hiện người chơi (thêm `"first_only": true` để chỉ phát lần đầu) | không có |
| `outro` | cảnh phát sau khi hạ Boss | không có |

Các khoá của quái thường vẫn dùng: `aggro_range` (tầm phát hiện), `leash_range` (xa hơn thì mất dấu và quay về đi tuần), cùng khoá riêng cho Boss tuần tra: `patrol_speed` (hệ số tốc độ khi chưa thấy người chơi, 0.05 – 5, mặc định 0.7), `hunt_bias` (0 – 1, tỉ lệ điểm tuần chọn gần người chơi, mặc định 0.35) và `humanoid: true` (hình tạm vẽ người cầm kiếm khi chưa có sprite).

**Sprite và kỹ năng "giống người chơi".** Boss là một quái bình thường nên dùng đúng định dạng sprite của quái: khối `sprite` với `frame_w`, `frame_h` và các sheet trạng thái (xem mục *Hoạt ảnh thực thể*), tức bố cục 4 hướng giống nhân vật. Kỹ năng lấy từ `monster_skills.json` (tab *Boss* của trình sửa), hiệu ứng chiêu vẽ ở `assets/effects/monster_skills/<id>/`. Bộ mẫu có `wk_dash_slash` (lao chém), `wk_whirl` (xoay chém), `wk_arc_volley` (quạt đạn), `wk_battle_cry` (gồng tăng sát thương).

**Cảnh (`intro`, `outro`).** Một khối: `title`, `subtitle`, `color`, `title_seconds` (0.5 – 10, mặc định 2.2), `flash` (màu chớp sáng), `shake` (0 – 30), `bars` (hai dải đen, mặc định bật), `skippable` (Esc bỏ qua, mặc định bật), `first_only`, và `lines`: danh sách `{"who": "npc" | "player" | "narrator" | "<tên riêng>", "text": "...", "face": "..."}`. `{player}` trong lời thoại là tên người chơi. Cảnh dừng game, bấm Space / Enter / E / chuột để sang câu tiếp.

**Nhịp gieo chung** (`config.json` → `roaming_boss`): `enabled`, `first_roll_seconds` (120: lần gieo đầu sau khi vào game), `roll_seconds` (`[240, 480]`: khoảng giữa hai lần gieo), `max_active` (1: số Boss ngẫu nhiên tồn tại cùng lúc). Game không gieo khi người chơi đang gục hoặc ở phó bản.

**Trạng thái và thông báo.** Lưu theo từng nhân vật (`PlayerData.roaming`, tính theo giờ thật nên thoát game vẫn còn hiệu lực). Khi Boss xuất hiện: biểu ngữ giữa màn hình "BOSS XUẤT HIỆN", dòng nhật ký, và dòng đỏ dưới tên map (`[BOSS] tên · map · còn m:ss`). Máu Boss được nhớ khi người chơi rời map; Boss rời đi mà không giao chiến thì biến mất kèm một dòng nhật ký.

**Thử nhanh.** Bảng GM (F1) → tab *Quái & Map* → **Gọi Boss ngẫu nhiên tới map này** (chọn Boss trong danh sách quái), hoặc **Xoá Boss ngẫu nhiên**. Mẫu: **Hiệp Sĩ Lang Thang** (Đồng Cỏ, Rừng Sâu, Nghĩa Địa, cấp 12).

**Giới hạn.** Boss đi tuần theo đường thẳng giữa các điểm, không tìm đường vòng quanh tường; kẹt thì chọn điểm khác. Mỗi Boss chỉ có một khối `roaming`.

## NPC hóa Boss

NPC có thể biến thành Boss sau khi người chơi chọn thách đấu trong hội thoại. Hạ Boss xong thì NPC **quay lại làm NPC** hoặc **biến mất hẳn**, tuỳ cài đặt.

**Khai báo.** Khối `"boss_form"` trong `npcs.json` (soạn bằng *👤 Sửa NPC → tab Hóa Boss*):

| Khoá | Ý nghĩa | Mặc định |
|---|---|---|
| `monster` | id quái dùng làm Boss; sprite, chỉ số, kỹ năng, đồ rơi lấy từ quái đó (hạng luôn tính là Boss) | bắt buộc |
| `prompt` | chữ trên nút lựa chọn trong hội thoại (`{name}` = tên NPC) | "Khiêu chiến" |
| `ask`, `confirm`, `cancel` | lời hỏi xác nhận, chữ nút đồng ý và từ chối | có sẵn |
| `min_level` | cấp tối thiểu; chưa đủ thì nút bị khóa kèm lý do | 0 |
| `scene` | cảnh hóa thân phát trước khi vào trận | không có |
| `outro` | cảnh phát sau khi hạ Boss | không có |
| `after` | `"return"` quay lại làm NPC, hoặc `"vanish"` biến mất hẳn | `"return"` |
| `return_delay`, `return_text` | giây chờ rồi NPC xuất hiện lại tại chỗ cũ; dòng nhật ký | 3 |
| `vanish_text` | dòng nhật ký khi biến mất | có sẵn |

- **Biến mất hẳn** được ghi vào file save (`PlayerData.npc_gone`, khoá `map:id NPC`), nên vào lại map NPC vẫn không xuất hiện. Nhiệm vụ, cửa hàng và dịch vụ của NPC đó cũng mất theo, nên chỉ hợp với NPC kiểu "kẻ thù cuối". Cùng một id NPC đặt hai lần ở một map thì biến mất cùng lúc.
- **Quay lại:** đánh lại được, không giới hạn số lần.
- Boss hóa thân xuất hiện ngay chỗ NPC đứng, đuổi đánh tới cùng và không bỏ cuộc dù người chơi chạy xa (không theo `leash_range`). Trạng thái hóa thân không được lưu: người chơi rời map, thoát game hoặc gục rồi hồi sinh thì map nạp lại, NPC đứng như ban đầu và chưa tính là đã hạ Boss.
- Không hóa thân được khi đang ở phó bản hoặc đang gục.
- Mẫu: **Kiếm khách Orin** ở Làng (22, 12), thách đấu từ cấp 5, quay lại sau 3 giây.
- Editor và `validate.py` báo lỗi khi `monster` không tồn tại, cảnh có câu trống hoặc `after` sai, và cảnh báo khi quái chưa có kỹ năng, NPC chưa đặt ở map nào, hoặc NPC là đá dịch chuyển / rương đồ.

## Phó bản Thiên Thạch

Phó bản phòng thủ đầu tiên của khung (id `meteor`, map `meteor_ruins`). Mọi số liệu nằm trong `data/dungeons.json` và khối `"defense"` của map; **không cần sửa code**, và có thể sửa hết bằng map editor (xem mục *Trình soạn bản đồ*).

**Luồng chơi.**
1. Nói chuyện với **Đội trưởng** (NPC `captain` ở làng) → chọn *Phó bản: Hố Thiên Thạch*. Hộp thoại hiện số lượt còn lại hôm nay, kỷ lục tầng, số lần thông quan và số Gem đang có.
2. **Lượt vào mỗi ngày** (tính theo ngày thật của máy): `entry.free_per_day` lượt miễn phí (mặc định 1), các lượt thêm tốn Gem theo `entry.gem_costs` (mặc định 20 rồi 40), tối đa `entry.max_per_day` lượt (mặc định 3). Lượt tính ngay lúc vào: thoát giữa chừng vẫn mất lượt và không vào lại được ván cũ. Cần cấp `min_level` (mặc định 8).
3. Vào map: có `prepare_seconds` giây chuẩn bị, rồi **đợt 1** bắt đầu. Mỗi đợt (= một **tầng**) sinh quái dần ở cổng đầu của **một tuyến duy nhất** (xem *Hướng tấn công* bên dưới); quái đi theo tuyến về trung tâm, khi tới gần Thiên Thạch (`engage_range`) thì đập nó. Bạn có thể chặn đánh quái dọc đường. Quái bị bỏ lại hoặc chưa chết sau `wave_timeout_seconds` (mặc định 600) sẽ tan biến để tránh kẹt.
4. Hạ hết quái của đợt → nhận `reward` của tầng, Thiên Thạch hồi `core.heal_between_waves` (% máu tối đa), nghỉ `wave_gap_seconds` giây rồi sang tầng kế. Trò chuyện với Đội trưởng trong phó bản có tuỳ chọn *Bắt đầu đợt kế tiếp ngay* và *Rời phó bản*.
5. **Thiên Thạch hết máu là nổ → thất bại**: quái còn lại tan biến, đợt dở không tính, bạn được tính số tầng đã vượt (lưu kỷ lục). Thông hết 15 tầng → nhận `clear_reward` và tăng số lần thông quan.
6. Người chơi gục không bị phạt vàng và không về làng, hồi sinh tại điểm xuất phát sau `revive_seconds` giây. Thú cưng và đồng hành đi cùng vào phó bản.

**Giao diện trong phó bản (không có bảng trạng thái).** Màn hình không bị che bởi bảng cố định; thông tin hiện bằng:
- **Chữ lớn giữa màn hình** (tự hiện rồi mất): tên và số thứ tự đợt, hướng tấn công, "SẮP TẤN CÔNG!" khi gần tới giờ, "THÔNG QUAN!" / "THIÊN THẠCH ĐÃ NỔ!".
- **Máu Thiên Thạch** nằm ngay trên đầu thiên thạch (tên và `hp / max`, kèm thanh máu).
- **Mũi tên ở mép màn hình** chỉ về cổng sắp / đang tấn công khi cổng nằm ngoài tầm nhìn; cổng trong tầm nhìn có vòng sáng.
- **Khung nhật ký** ghi từng thông báo (hướng tấn công của tầng, cảnh báo còn mấy giây, phần thưởng).
- **Đếm ngược hồi sinh** và **bảng kết quả** khi thông quan hoặc thất bại.
- Bắt đầu đợt kế tiếp ngay và rời phó bản làm qua hội thoại với Đội trưởng; rời phó bản còn có nút trong Menu (Esc).

**Hướng tấn công (mỗi đợt một hướng, báo trước).** Mặc định mỗi tầng chỉ ra quái ở **một tuyến**, chọn **ngẫu nhiên** ngay khi bắt đầu đếm ngược chuẩn bị / nghỉ của tầng đó (và không trùng hướng của tầng ngay trước). Người chơi được báo bằng nhiều cách để kịp sẵn sàng:
- chữ lớn hai dòng giữa màn hình (*"Tầng 3 tấn công từ: Đông"*), tin nhắn trong khung chat, và vòng sáng nổ ra ở cổng của hướng đó;
- bảng HUD phó bản có dòng **SẮP TẤN CÔNG TỪ: …** (nhấp nháy khi đếm ngược), đổi thành **ĐANG TẤN CÔNG TỪ: …** khi đợt bắt đầu; tuyến bị tấn công được đặt trong ngoặc ở hàng đếm quái;
- trên map: cổng và đường của hướng đó sáng và nhấp nháy kèm chữ *SẮP TẤN CÔNG + số giây còn lại* (sau đó *ĐANG TẤN CÔNG*), các tuyến còn lại mờ đi; nếu cổng nằm ngoài màn hình thì có **mũi tên ở mép màn hình** chỉ về phía đó;
- còn `warn_seconds` giây (mặc định 5) thì **báo lần hai** (*SẮP TẤN CÔNG!*) và lúc đợt bắt đầu báo lần ba.
Tên hướng lấy từ tên tuyến trong map (Bắc / Đông / Nam / Tây); tuyến đặt tên chung kiểu "Tuyến 2" sẽ tự thêm hướng la bàn so với Thiên Thạch ("Tuyến 2 (Đông Bắc)").

Chỉnh luật ở khối `attack_lane` của phó bản và trường `lane` của từng đợt (bỏ qua cả hai thì mặc định như trên):

```json
"attack_lane": { "mode": "one", "avoid_repeat": true, "warn_seconds": 5 }
```
- `mode`: `"one"` (mặc định: mỗi tầng một hướng ngẫu nhiên) hoặc `"all"` (kiểu cũ: quái ra ở nhiều cổng cùng lúc, mỗi nhóm theo `groups[].lane`).
- `avoid_repeat` (mặc định `true`): hướng tầng này khác hướng tầng trước (chỉ áp cho tầng chọn ngẫu nhiên, map có từ 2 tuyến).
- `warn_seconds` (mặc định 5, `0` = không báo lần hai): báo lại khi còn ngần này giây. Lần báo đầu luôn có ngay lúc bắt đầu đếm ngược.
- Ghi đè riêng một tầng bằng `"lane"` ở cấp đợt: `"auto"` (theo `attack_lane`, mặc định), `"random"` (một hướng ngẫu nhiên), `"all"` (mọi hướng cùng lúc, nhóm quái dùng `groups[].lane` của chúng), một số (tuyến cố định, ví dụ `"lane": 2`) hoặc danh sách số (ngẫu nhiên trong các tuyến đó, ví dụ `"lane": [0, 2]`).
- `groups[].lane` **chỉ có tác dụng ở đợt nhiều hướng** (`"lane": "all"` của đợt, hoặc `mode: "all"`); ở đợt một hướng, mọi nhóm ra chung tuyến đã chọn. `validate.py` cảnh báo khi một nhóm có `lane` riêng mà bị bỏ qua.

**15 tầng, đợt Boss.** Các tầng còn lại là đợt quái thường. **Tầng 5, 10, 15 là đợt Boss**: 1 Boss + 1 Thủ lĩnh + 2 Tinh Anh, cùng ra từ hướng của tầng đó (muốn kiểu mỗi con một tuyến, đặt `"lane": "all"` cho đợt và `groups[].lane` riêng cho từng nhóm). Mẫu mặc định: Vua Slime (5), Thủ lĩnh Goblin (10), Chúa Xương (15). Mỗi quái được nhân chỉ số theo tầng bằng `scale` (`hp_per_floor`, `atk_per_floor`, `def_per_floor`: tầng n nhân `1 + hệ_số × (n − 1)`).

**Sát thương lên Thiên Thạch.** Mỗi đòn đánh của quái lên Thiên Thạch nhân thêm `core_damage[hạng]` (mặc định thường 1.0, Tinh Anh 1.6, Thủ lĩnh 2.4, Boss 3.5), nên đợt Boss nguy hiểm hơn nhiều so với số lượng quái.

**Cấu trúc `data/dungeons.json`** (mỗi khoá là id phó bản):

```json
"meteor": {
  "name": "Hố Thiên Thạch", "desc": "...", "map": "meteor_ruins", "captain": "captain", "min_level": 8,
  "entry": { "free_per_day": 1, "max_per_day": 3, "gem_costs": [20, 40] },
  "prepare_seconds": 20, "wave_gap_seconds": 12, "revive_seconds": 8, "exit_map": "village",
  "attack_lane": { "mode": "one", "avoid_repeat": true, "warn_seconds": 5 },
  "core": { "name": "Thiên Thạch", "hp": 6000, "radius": 26, "color": "#9fb4ff", "heal_between_waves": 0.15 },
  "core_damage": { "normal": 1.0, "elite": 1.6, "chieftain": 2.4, "boss": 3.5 },
  "engage_range": 120,
  "scale": { "hp_per_floor": 0.08, "atk_per_floor": 0.05, "def_per_floor": 0.03 },
  "waves": [
	{ "name": "Tầng 5 - Vua Slime",
	  "lane": "auto",
	  "groups": [
		{ "monster": "slime_king", "rank": "boss", "count": 1, "interval": 1.5 },
		{ "monster": "slime", "rank": "elite", "count": 2 }
	  ],
	  "reward": { "exp": 600, "gold": 400, "gems": 2, "items": [{ "id": "forge_shard", "count": 3 }] } }
  ],
  "clear_reward": { "exp": 5000, "gold": 3000, "gems": 10, "items": [{ "id": "enhance_stone", "count": 5 }] }
}
```

- `groups[].rank`: `normal`, `elite`, `chieftain` (sinh từ loài quái `monster` bằng bản Tinh Anh / Thủ lĩnh của loài đó, đúng như ngoài map) hoặc `boss` (`monster` phải là Boss trong `monsters.json`).
- `groups[].lane` (chỉ dùng ở đợt nhiều hướng, xem *Hướng tấn công*): `"all"` (xoay vòng qua mọi tuyến), `"random"` (mỗi con một tuyến ngẫu nhiên), một số (chỉ số tuyến, từ 0) hoặc danh sách số (xoay vòng giữa các tuyến đó). `count` là số con, `interval` là giây giữa hai con, `delay` là giây trễ trước khi nhóm bắt đầu.
- `reward` / `clear_reward`: `exp`, `gold`, `gems`, `items[{id, count}]`.
- Tuỳ chọn: `drop_scale` (hệ số tỉ lệ rơi đồ của quái trong phó bản, mặc định 1.0), `wave_timeout_seconds`.
- NPC dẫn vào phó bản có trường `"dungeon": "<id>"` trong `data/npcs.json`.

**Khối `"defense"` trong map** (`data/maps/meteor_ruins.json`, toạ độ theo ô):

```json
"defense": {
  "core": [30, 30],
  "lanes": [
	{ "name": "Bắc", "points": [[30, 2], [30, 12], [30, 27]] },
	{ "name": "Đông", "points": [[57, 30], [47, 30], [33, 30]] }
  ]
}
```

Điểm **đầu** của mỗi tuyến là cổng sinh quái, các điểm sau là đường đi, điểm **cuối** nằm cạnh Thiên Thạch. Số tuyến không cố định ở 4 (map mẫu có 4); thêm / bớt tuyến thì `lane` trong các đợt phải khớp. Map có khối này tự chạy chế độ phòng thủ khi vào bằng phó bản. Vẽ tuyến bằng công cụ *Tuyến đường* trong map editor (nút 🧭 của từng tuyến tự dò đường né ô chặn từ cổng tới Thiên Thạch).

**Đổi hình.** Đặt `assets/dungeon/meteor_core.png` để thay hình Thiên Thạch (tự co theo `core.radius`); không có thì game vẽ hình đá tạm có vết nứt tăng theo máu đã mất. Quái dùng sprite trong `assets/monsters/` như thường.

**Bảng GM** (F1, cần `gm_enabled`) có mục phó bản: vào không tốn lượt, đặt lại lượt hôm nay, bỏ qua đợt / thời gian chờ, hồi đầy máu Thiên Thạch, và cờ *Thiên thạch bất tử*.

**Lưu ý.** Phần này chưa được chạy thử trong Godot (chỉ kiểm tra tĩnh bằng `tools/validate.py` và các bước kiểm tra cú pháp). Mọi số liệu (máu Thiên Thạch, hệ số, thưởng, số quái mỗi đợt) là giá trị khởi điểm, cần chơi thử rồi chỉnh. Lượt vào dựa trên đồng hồ của máy; khi nối online nên chuyển bộ đếm lượt về server.

## Cảnh gục

Khi người chơi bị quái hạ, game phát một **cảnh gục**: hoạt ảnh ngã riêng rồi tới cut scene, sau đó mới hồi sinh như cũ (về `respawn_map`, mất `death_gold_penalty` vàng). Mọi thứ nằm trong `data/death_scenes.json`, **không cần sửa code**, và sửa hết được bằng *💀 Sửa Cảnh gục* trong map editor.

**Diễn biến một cảnh (ngoài phó bản).** Hoạt ảnh ngã (`anim`) → thời gian chậm lại (`slowmo`), camera phóng vào (`zoom`), rung (`shake`), nháy màn hình (`flash`), màn tối dần (`dim`), hai thanh viền điện ảnh (`bars`) → tiêu đề lớn (`title` / `subtitle`) → các câu thoại chạy chữ (`beats`) → mờ dần rồi hồi sinh. **Space / Enter / E / bấm chuột trái** qua câu (các phím di chuyển không làm nhảy câu) (bấm khi chữ đang chạy thì hiện đủ câu), **Esc** bỏ qua cả cảnh (tắt bằng `"skippable": false`).

**Trong phó bản** chỉ phát bản rút gọn: hoạt ảnh ngã + tiêu đề, không chặn trận đấu, không thoại, không làm chậm thời gian, vì phó bản vẫn đang chạy và đồng đội / Thiên Thạch không đợi. Cảnh dành cho phó bản có `"match": {"dungeon": true}`; cảnh thường **không** phát trong phó bản và ngược lại.

**Chọn cảnh.** Mỗi cảnh có khối `match` (đều tuỳ chọn, tất cả điều kiện đã khai báo phải cùng khớp; danh sách nhiều phần tử thì khớp một trong số đó):

| Điều kiện | Ý nghĩa | Điểm |
|---|---|---|
| `monster` | id quái hạ gục (ví dụ `["slime_king"]`) | 100 |
| `rank` | `normal` / `elite` / `chieftain` / `boss` | 10 |
| `map` | id map nơi gục | 1 |
| `dungeon` | `true` = cảnh phó bản | (bắt buộc khớp) |

Nhiều cảnh cùng khớp thì lấy cảnh nhiều điểm nhất (quái cụ thể > hạng > map), cộng `priority × 1000` nếu có; hoà thì lấy cảnh khai báo trước. Cảnh `default` (không `match`) dùng khi không cảnh nào khớp. Không có cảnh nào (hoặc `"enabled": false`) thì game chờ 0,8 giây rồi hồi sinh như trước.

```json
"slime_king": {
  "name": "Bị Vua Slime hạ", "match": {"monster": ["slime_king"]},
  "anim": "collapse", "anim_seconds": 1.6,
  "slowmo": {"scale": 0.3, "seconds": 0.9}, "shake": 8, "zoom": 1.4, "flash": "#7bd88f",
  "dim": {"color": "#000000", "alpha": 0.7},
  "title": "BỊ NUỐT CHỬNG", "title_color": "#8ae58a", "subtitle": "{monster} nuốt bạn vào thân hình nhầy nhụa", "title_seconds": 2.0,
  "beats": [
	{"who": "narrator", "text": "Mọi thứ trở nên nhớp nháp và tối đen..."},
	{"who": "killer", "text": "Lại thêm một kẻ tự cho mình mạnh.", "shake": 4}
  ],
  "first_only": true
}
```

| Trường | Ý nghĩa |
|---|---|
| `anim` | `collapse` ngã quỵ · `knockback` bị hất văng rồi ngã (ngã ra xa kẻ đánh) · `spin` xoay vòng rồi ngã · `fade` tan dần như linh hồn · `shatter` vỡ vụn · `none` đứng yên (dùng với `sprite` riêng) |
| `anim_seconds` | thời lượng hoạt ảnh (0,4–8 giây) |
| `sprite` | hình gục của bạn: `path` (`characters/{class}_death`, `{class}` thay bằng id lớp), `frame_w`, `frame_h`, `frames`, `fps`, `row`, `scale`, `foot_offset`. Phát một lần rồi giữ khung cuối. Không có file thì dùng `anim` hình học áp lên sprite lớp nhân vật |
| `slowmo` / `shake` / `zoom` / `flash` / `dim` / `bars` | làm chậm (hệ số 0,1–1), rung (px), phóng camera (1–3), nháy màu `#rrggbb`, màn tối `{color, alpha}`, thanh viền |
| `title`, `title_color`, `subtitle`, `title_seconds` | dòng chữ lớn giữa màn hình |
| `beats` | các câu thoại: `who` (`narrator` dẫn truyện · `player` người chơi · `killer` kẻ hạ gục · hoặc một tên riêng, kèm `color`), `text`, `seconds` (tự chuyển sau), `shake`, `flash` |
| `first_only` | `true` = lời thoại chỉ chiếu lần đầu (các lần sau chỉ hoạt ảnh + tiêu đề). **Cả 9 cảnh mẫu đang đặt `true`**: muốn lần nào gục cũng có thoại thì đặt `false` (hoặc bỏ tích "Chỉ chiếu thoại lần đầu" trong trình sửa Cảnh gục). Đếm theo **id cảnh** và lưu trong file save, nên đừng đổi id cảnh đã phát hành |
| `sfx` | âm thanh phát lúc gục, đường dẫn trong `assets/audio/` (không đuôi file) |

Văn bản dùng được `{player}` (tên người chơi), `{monster}` (tên kẻ hạ gục), `{level}` (cấp của nó), `{map}` (tên map). Đạn của Boss vẫn tính cho Boss đó (đạn ghi lại chủ của nó); nếu không xác định được kẻ ra đòn cuối (vùng nổ, hiệu ứng theo thời gian) thì dùng quái đã đánh trúng bạn trong 6 giây gần nhất.

**An toàn khi lưu game.** Trong lúc cảnh đang phát, game đóng băng ở trạng thái "đang gục". Nếu bạn tắt game giữa cảnh, file save được ghi như thể đã hồi sinh (đầy máu, mất vàng phạt, về điểm hồi sinh), không bao giờ kẹt ở trạng thái 0 máu.

**Xem thử.** Trong editor: nút *▶ Xem thử toàn cảnh* chạy cả cảnh (hình người chỉ là hình tạm). Trong game: bảng GM (F1) → tab *Chế độ thử* → mục *Cảnh gục* → chọn cảnh → *Xem thử cảnh gục* (không chết thật, không tính lượt xem).

**Lưu ý.** Phần này chưa được chạy thử trong Godot (chỉ kiểm tra tĩnh bằng `tools/validate.py` và kiểm tra cú pháp; trình sửa trong map editor đã chạy thử bằng trình duyệt). Lời thoại và số liệu mẫu chỉ là chữ giữ chỗ, hãy viết lại theo cốt truyện của bạn. Hoạt ảnh gục hình học áp lên sprite hiện có; muốn đẹp hơn hãy làm sprite `{class}_death`. Cảnh thất bại khi Thiên Thạch nổ là chuyện khác (chưa có cut scene riêng).

## Ánh sáng, thời tiết và shader

Giữ nguyên góc nhìn 2D top-down, thêm các lớp môi trường lên trên cảnh: **ánh sáng nền theo giờ**, **đèn**, **bóng dưới chân**, **sương mù**, **mưa / tuyết / bão / đom đóm / tàn lửa** và **hậu kỳ bằng shader**. Tất cả là dữ liệu và code vẽ, không cần ảnh nên chưa có asset vẫn chạy; hình thật của bạn (tile, sprite) cứ thả vào như cũ và chịu ánh sáng như mọi thứ khác.

**Hai tầng dữ liệu.**
- `data/environment.json`: phần dùng chung cho cả game (`quality`, `day_minutes`, `start_hour`, `day_curve`, `light_types`, `shadow_tiles`, `light_occlusion`, `occluder_tiles`, `presets`).
- Khối `"env"` trong từng `data/maps/*.json`: map tự chọn preset và ghi đè từng mục. Thứ tự ghép: mặc định → `default_preset` → `preset` của map → phần map tự khai báo. Map không có `env` thì không có hiệu ứng gì (y như trước).

**Preset có sẵn** (thêm / sửa trong `environment.json`, map editor tự thấy): `clear` (không gì cả), `day_night` (chu kỳ ngày đêm + bóng dưới chân + đèn quanh người), `snow`, `rain`, `storm` (mưa + sét), `mist`, `night_forest` (đêm + đom đóm), `haunted` (nghĩa địa: tối, sương, đèn leo lét), `cave` (rất tối, đèn quanh người rộng), `ash` (tro / tàn lửa, phó bản Thiên Thạch). Muốn map có tuyết chỉ cần `"env": {"preset": "snow"}`.

**Khối `env` của map** (mục nào cũng tùy chọn):

```json
"env": {
  "preset": "day_night",
  "time": "cycle",
  "ambient": "#3c4a7c",
  "fog": {"density": 0.2, "color": "#bcd0c0", "speed": 0.2, "scale": 480, "angle": 20},
  "weather": {"type": "snow", "intensity": 0.7, "wind": 0.25, "sfx": "audio/snow_wind.ogg"},
  "post": {"vignette": 0.3, "blur": 0.4, "bloom": 0.4, "saturation": 0.9, "contrast": 1.0, "brightness": 0.0, "tint": "#ffe0c0", "tint_amount": 0.2},
  "shadows": {"enabled": true, "alpha": 0.3, "color": "#0c1022"},
  "player_light": {"radius": 130, "energy": 0.9, "color": "#ffd9a0", "auto": true},
  "lights": [
	{"type": "lamp", "pos": [4, 5]},
	{"type": "torch", "pos": [10, 12], "radius": 160}
  ]
}
```

| Mục | Ý nghĩa |
|---|---|
| `time` | `"none"`: dùng màu `ambient` cố định · `"cycle"`: theo đồng hồ thật (1 ngày game = `day_minutes` phút thật, bắt đầu lúc `start_hour`, màu theo `day_curve`) · một số 0–24: cố định ở giờ đó |
| `ambient` / `tint` / `min_light` | Màu ánh sáng nền (trắng = sáng bình thường), màu nhân thêm, và độ sáng tối thiểu 0–1 |
| `fog` | Sương trôi: độ dày 0–1, màu, tốc độ, cỡ đám (px), hướng trôi (độ) |
| `weather` | `type`: `none`, `rain`, `snow`, `storm`, `fireflies` (chỉ ra khi trời tối), `embers`, hoặc `random`; `intensity` 0–1, `wind` -1..1, `sfx` là âm thanh lặp theo thời tiết |
| `post` | Shader hậu kỳ: `vignette` tối góc, `blur` mờ rìa, `bloom` phát sáng, `saturation`, `contrast`, `brightness`, phủ màu `tint` / `tint_amount` |
| `shadows` | Bóng dưới chân (cây, bia mộ, nhà, tường và nhân vật): bật / tắt, `alpha` (độ đậm), `color`. Bóng **không** theo mặt trời hay đèn. Các khoá cũ `angle`, `sweep`, `length` không còn tác dụng, `validate.py` sẽ nhắc xoá |
| `player_light` | Quầng sáng quanh người chơi; `auto: true` = sáng ban đêm, gần như tắt ban ngày; `false` = không có |
| `lights` | Danh sách đèn: `type` (xem dưới), `pos` là **ô** `[x, y]` (đặt ở giữa ô), và ghi đè được `color`, `radius` (px), `energy`, `flicker` (nhấp nháy 0–1), `day` (còn bao nhiêu phần sáng giữa trưa), `shadows` (chặn sáng thật, mặc định không dùng, xem *Bóng chặn sáng thật*) |

**Thời tiết ngẫu nhiên.** `"weather": {"type": "random", "random": [{"type": "none", "weight": 6}, {"type": "rain", "weight": 2, "intensity": 0.65}], "period_minutes": 10}`: cứ mỗi `period_minutes` phút chọn một loại theo trọng số. Việc chọn dựa vào đồng hồ thật nên mọi máy cùng thấy một thời tiết (hợp với game online sau này). Map Đồng Cỏ đang dùng cách này (đa số trời quang, thỉnh thoảng mưa).

**Loại đèn** (`light_types`): `torch` (đuốc, nhấp nháy mạnh), `lamp` (đèn đường), `window` (ô cửa sổ nhà), `magic` (ánh phép thuật xanh), `ghost` (ma trơi xanh lục), `fire` (lửa lớn). Mỗi loại có `color`, `radius`, `energy`, `flicker`, `day`. Thêm loại mới chỉ cần thêm một mục vào `light_types`. Khoá `height` của đèn không còn dùng (đèn không còn đổ bóng lên vật khác).

**Bóng dưới chân.** Mọi vật chỉ có **một vệt bóng cố định ngay chân nó**; mặt trời, giờ trong ngày và đèn **không** làm bóng đổi hướng, dài ra hay biến mất:
- *Cây, bia mộ* (`blob`): vệt bầu dục dưới chân ô. `height` của tile chỉ làm vệt to / nhỏ hơn một chút.
- *Nhà, tường* (`block`): một vệt bo tròn dọc chân khối. Các ô liền nhau gộp thành một vệt, nhà nhiều tầng chỉ có vệt ở hàng dưới cùng.
- *Nhân vật, quái, NPC, thú cưng:* luôn có vệt elip dẹt dưới chân. Map bật `shadows` thì vệt này dùng màu và độ đậm của map (độ đậm giới hạn 0.18 - 0.6), không thì đen mờ 0.28.
- Bóng chỉ cần vẽ một lần khi vào map (chia khối 16 x 16 ô), chạy cả ở chất lượng `low`, không tốn gì khi đi lại. Hình vẽ tạm; muốn bóng riêng cho từng sprite thì vẽ luôn vào ảnh.

**Bóng của tile.** Mặc định chọn theo *tên tile*: tên có `tombstone`, `tomb`, `tree` cho vệt bầu dục (`blob`); `house`, `wall` cho vệt dọc chân (`block`) (bảng `shadow_tiles` trong `environment.json`). Một tile riêng của map có thể khai báo `"shadow": 1.5` (cỡ vệt blob), `"shadow": {"height": 1.2, "shape": "block"}` (`blob` hoặc `block`), `"shadow": {"height": 0}` (không bóng), và `"occlude": true / false` (chỉ có nghĩa khi bật `light_occlusion`). Map editor có sẵn hai ô này ở tab *Tile*.

**Bóng chặn sáng thật (tuỳ chọn, mặc định TẮT).** Đặt `"light_occlusion": true` trong `environment.json` thì đèn có `"shadows": true` bị nhà / tường / cây chặn sáng thật (`LightOccluder2D`, chỉ từ chất lượng `medium`). Đây là ánh sáng bị che chứ không phải bóng vẽ, và mỗi đèn kiểu này tốn thêm: giữ **tối đa khoảng 8 đèn** như vậy mỗi map.

**Chất lượng** (`"quality"` trong `environment.json`, đổi tạm trong bảng GM):

| Mức | Có gì |
|---|---|
| `off` | Tắt toàn bộ môi trường (map hiện như cũ) |
| `low` | Ánh sáng nền + đèn, thời tiết ít hạt, sương phẳng, tối góc nhẹ, bóng dưới chân |
| `medium` | Thêm sương bằng shader, chỉnh màu (bão hòa / tương phản / phủ màu), và chặn sáng thật nếu bật `light_occlusion` |
| `high` | Thêm mờ rìa và phát sáng (bloom) |

Hậu kỳ `medium` / `high` đọc ảnh màn hình nên **nặng hơn trên điện thoại**; nếu muốn chạy mượt trên máy yếu thì đặt `"quality": "low"` (hoặc cho người chơi tự chọn mức, hiện mới đổi được qua bảng GM / file).

**Map mẫu.** Làng: ngày đêm + đèn đường + cửa sổ sáng khi tối. Đồng cỏ: ngày đêm + mưa ngẫu nhiên. Rừng: ngày đêm + sương nhẹ + đom đóm + ma trơi. Nghĩa địa: preset `haunted`, đuốc ở cổng, ma trơi quanh các ngôi mộ. Hố Thiên Thạch: preset `ash`, ánh xanh quanh Thiên Thạch và lửa ở cổng sinh quái.

**Trong map editor.**
- Tab *Môi trường* (cột phải): chọn preset, rồi chỉnh giờ / ánh sáng nền, sương mù, thời tiết (kể cả bảng ngẫu nhiên), bóng đổ, hậu kỳ, đèn quanh người, và danh sách đèn. Ô nào map đã ghi đè thì có nút ↺ để trả về giá trị của preset.
- Công cụ *Đèn* (phím `D`): chọn loại ở tab *Đèn* bên trái rồi bấm lên map. Công cụ *Chọn*: kéo đèn để dời, kéo núm trắng trên vòng để đổi bán kính; bảng *Thuộc tính* sửa số liệu.
- Nút **☀ Ánh sáng** ở góc bản đồ: xem trước ánh sáng nền, đèn nhấp nháy, bóng dưới chân cây / nhà, sương, mưa / tuyết / đom đóm / tàn lửa và tối góc; thanh trượt chọn giờ trong ngày. Bóng dưới chân được vẽ giống trong game (không đổi theo giờ); bloom, làm mờ, chặn sáng thật của đèn, bóng nhân vật và shader sương thật chỉ thấy khi chạy game.
- Tab *Kiểm tra* và `tools/validate.py` báo preset không tồn tại, loại đèn lạ, đèn nằm ngoài map, màu sai, giá trị ngoài khoảng cho phép.

**Lưu ý.**
- **Chưa chạy thử trong Godot** (chỉ kiểm tra tĩnh, `tools/validate.py` và xem trước trong map editor). Màu ánh sáng, độ đậm sương, độ đậm bóng, số hạt mưa... là giá trị khởi điểm, cần chơi thử rồi chỉnh; nếu shader báo lỗi biên dịch hãy gửi lại thông báo để sửa.
- Ánh sáng nền (`CanvasModulate`) làm tối cả tên và thanh máu nằm trong thế giới; map rất tối thì đặt `min_light` để chữ còn đọc được. Giao diện (HUD) không bị ảnh hưởng.
- Bóng chỉ là vệt dưới chân (bầu dục hoặc dọc chân khối), không có bóng đổ dài, không tính độ cao hay độ dốc địa hình. Muốn đổi cảm giác bóng: chỉnh `alpha`, `color` của `shadows`, hoặc `height` của tile (cỡ vệt blob).
- Hiệu ứng hậu kỳ bằng shader đọc ảnh màn hình; trên Godot Compatibility vẫn chạy nhưng nặng hơn bản Forward+.

## Trình soạn bản đồ

Ứng dụng riêng để thiết kế map, không cần mở Godot: **mở file `tools/map_editor/map_editor.html` bằng trình duyệt** (Chrome hoặc Edge; không cần cài đặt, chạy offline).

**Bắt đầu.** Bấm *Nối thư mục dự án*, chọn thư mục gốc dự án (nơi có `project.godot`). Editor đọc `data/monsters.json`, `monster_skills.json`, `dungeons.json`, `npcs.json`, `quests.json`, `items.json`, `config.json`, mọi map trong `data/maps/` và ảnh `assets/tiles/*.png`, `assets/npcs/` (nếu có), và lưu thẳng vào `data/maps/<id>.json` (NPC / nhiệm vụ lưu vào `data/npcs.json`, `data/quests.json`; quái và kỹ năng quái vào `data/monsters.json`, `data/monster_skills.json`; phó bản vào `data/dungeons.json`). Trước lần ghi đầu tiên của mỗi map trong một phiên, file cũ được sao thành `<id>.json.bak` (game bỏ qua file này). Không nối được thư mục (Firefox, Safari) thì dùng *Mở file…* để nạp JSON và *Tải JSON* để xuất; chưa nối gì thì editor mở với bản sao dữ liệu mẫu nhúng sẵn. Lần sau, nút *Mở lại* ở thanh trên nối lại thư mục gần nhất.

**Vẽ nền.** Cọ (cỡ 1–9), tẩy, đổ đầy (Ctrl+bấm: thay mọi ô cùng loại), đường thẳng, chữ nhật đặc, khung viền, lấy mẫu tile (Alt+bấm). Tab *Tile* sửa tên, màu, ô chặn và ký tự của tile, thêm / nhân bản / xóa tile, nhập bộ tile từ map khác. Hình hiển thị giống game: có `assets/tiles/<tên>.png` thì dùng ảnh, không thì dùng hình tạm cùng kiểu với game.

**Đặt đối tượng.**
- *Bãi quái / Boss*: chọn quái ở tab *Quái* rồi bấm lên map. Vòng nét đứt là vùng sinh (`radius`); chọn bãi bằng công cụ *Chọn* rồi kéo núm tròn để đổi bán kính. Boss tự đặt `max = 1`.
- *NPC*: chọn ở tab *NPC*, bấm để đặt. Danh sách hiện nhiệm vụ / cửa hàng / dịch vụ / đá dịch chuyển của từng NPC.
- *Cổng dịch chuyển*: kéo một hình chữ nhật, rồi chọn map đích và điểm xuất hiện ở bảng bên phải (gợi ý từ các map đang có). Kéo góc để đổi cỡ. Nút *Tạo điểm … ở map đích* thêm điểm xuất hiện còn thiếu.
- *Điểm xuất hiện*: nơi người chơi hiện ra khi vào map; cổng của map khác trỏ tới tên điểm này. `default` là điểm bắt buộc.
- Công cụ *Chọn* kéo để di chuyển, `Del` để xóa; bảng *Thuộc tính* sửa số liệu chính xác và nhân bản.

**Nhiều map.** Chọn map ở hộp thả xuống (dấu • là chưa lưu, ★ là map khởi đầu), *Map mới* (kích thước, bộ tile, viền), *Nhân bản*, *Xóa map* (xóa luôn file nếu đã nối thư mục), đổi kích thước map (giữ theo góc hoặc giữa, các đối tượng tự dịch theo).

**Kiểm tra lỗi.** Tab *Kiểm tra* chạy liên tục và khớp với `tools/validate.py` (quái / NPC không tồn tại, Boss `max` khác 1, đặt trên ô chặn, cổng ra ngoài biên hoặc trỏ tới map / điểm xuất hiện không có, thiếu `default`), thêm vài cảnh báo riêng: đối tượng nằm trong **vùng người chơi không đi tới được** (nút *Vùng kẹt* tô vàng vùng đó), vùng sinh quái gần như toàn ô chặn, quái chênh cấp quá nhiều so với cấp khuyến nghị của map. Bấm một dòng để nhảy tới đối tượng. Dấu cảnh báo cũng hiện thẳng trên map.

**Trình sửa NPC** (nút *👤 Sửa NPC* trên thanh trên, hoặc ✎ / *Sửa NPC…* ở tab *NPC*). Cửa sổ toàn màn hình, danh sách NPC bên trái, 8 tab ở giữa (tab *Hóa Boss* mô tả ở mục *NPC hóa Boss*; tab *Cơ bản* có ô **Avatar hội thoại**), xem trước và kiểm tra bên phải:
- *Cơ bản*: ID (đổi ID tự cập nhật các map và nhiệm vụ), tên, màu, dịch vụ (cường hóa / khảm đá), ô tích **NPC này là đá dịch chuyển** (tên khu vực, phí riêng, thứ tự trong bảng; trên bản đồ đá hiện hình thoi), **sprite** (đường dẫn, khung, số khung đi bộ, tốc độ, tỉ lệ, lệch chân, thứ tự hàng hướng; nối thư mục dự án thì xem ảnh thật, hoạt hình đi bộ 4 hướng và duyệt `assets/npcs/`), nhân bản / xóa NPC.
- *Thoại*: lời chào (thêm / sửa / đổi thứ tự).
- *Cửa hàng*: bật bán hàng, tìm và thêm vật phẩm (hiện giá vàng / Gem, cảnh báo món chưa có giá).
- *Nhiệm vụ*: tạo / sửa nhiệm vụ của NPC: cấp tối thiểu, nhiệm vụ tiên quyết, mục tiêu hạ quái / thu thập, thưởng (kinh nghiệm, vàng, Gem, vật phẩm), ba đoạn thoại (nhận / đang làm / hoàn thành). Lưu vào `quests.json`.
- *Hảo hữu*: món thích / ghét, bảng điểm khi tặng từng món cho NPC này, câu trò chuyện, câu đáp khi nhận quà, cấp riêng và lời chào theo cấp.
- *Cảnh riêng*: tên, ID, điểm mở, nhiệm vụ yêu cầu, hội thoại từng câu (NPC / người chơi / dẫn truyện / tên riêng), thưởng, nút *▶ Xem thử*.
- *Đồng hành*: bật mời đi cùng, điều kiện và phí, chiến đấu (đánh thường, chỉ số), từng chiêu (form tự đổi theo loại chiêu), lời vào / rời nhóm, bảng sức mạnh và chiêu mở theo cấp.

Cột phải kiểm tra liên tục theo cùng luật của `tools/validate.py` (tham chiếu vật phẩm / quái / nhiệm vụ, ID cảnh trùng, chiêu thiếu thông số, điểm vượt tối đa…); bấm vào một lỗi để nhảy tới tab tương ứng. Mọi thay đổi nằm trên bản sao cho tới khi bấm **Áp dụng** (đưa vào editor) hoặc **Áp dụng & lưu** (ghi `npcs.json`, `quests.json` và các map có NPC bị đổi ID / xóa; file cũ được sao thành `.bak` trước lần ghi đầu). Khi chưa nối thư mục, hai file được tải về để bạn chép đè vào `data/`. Studio không sửa `items.json` (vật phẩm quà tặng mới thêm bằng tay: `"type": "gift"`, `"gift": <điểm>`) và `config.json` (luật `bond`).

**Phó bản: Thiên Thạch và tuyến đường.** Với map phó bản dùng hai công cụ (phím `T` và `U`, hoặc nút trên thanh công cụ):
- *Thiên thạch* (`T`): bấm một ô để đặt Thiên Thạch ở trung tâm (kéo để dời).
- *Tuyến đường* (`U`): bấm lần lượt các ô để vẽ một tuyến, **điểm đầu là cổng sinh quái**, điểm cuối cạnh Thiên Thạch. Bảng *Thuộc tính* đổi tên / màu tuyến, thêm hoặc xóa điểm, kéo điểm để dời; nút 🧭 tự dò đường né ô chặn từ cổng tới Thiên Thạch; nút *4 tuyến mẫu* (hoặc *Biến thành map phòng thủ* + *Tạo nhanh 4 tuyến* ở map thường) đặt Thiên Thạch giữa map và tạo bốn tuyến Bắc / Đông / Nam / Tây từ bốn cạnh rồi tự dò đường.
- Tab *Kiểm tra* báo chưa đặt Thiên Thạch, thiếu tuyến, tuyến thiếu tên / bị trùng tên / ít hơn 2 điểm, điểm nằm trên ô chặn, đoạn đi xuyên ô chặn, điểm cuối quá xa Thiên Thạch, số tuyến khác 4 và map chưa có phó bản nào dùng.

**Trình sửa Quái / Boss** (nút *👹 Sửa Quái/Boss*, hoặc *Sửa quái…* / *＋ Quái mới* ở tab *Quái*). Bố cục giống Trình sửa NPC, 8 tab (thêm *Ngẫu nhiên* cho Boss, mô tả ở mục *Boss ngẫu nhiên*; tab *Cơ bản* có thêm ô **Hình tạm** vẽ người cầm kiếm và **Avatar hội thoại** của Boss):
- *Cơ bản*: tên, loại (quái thường hoặc Boss), màu, kích thước, **sprite** (đường dẫn, khung, số khung đi bộ, tốc độ, tỉ lệ, lệch chân, thứ tự hàng hướng; duyệt `assets/monsters/`), nhân bản / xóa quái.
- *Chỉ số*: cấp, máu, tấn công, phòng thủ, tốc độ, tầm đánh, hồi đánh, tầm phát hiện / bỏ đuổi, EXP, vàng, thời gian hồi sinh.
- *Rơi đồ*: món rơi cố định (tỉ lệ, số lượng) và **bể đồ** (trúng thì rơi 1 món ngẫu nhiên trong danh sách).
- *Boss*: danh sách kỹ năng theo thứ tự ưu tiên, nghỉ giữa chiêu, cuồng nộ (ngưỡng máu, cộng tấn công / tốc độ), kháng làm chậm.
- *Tinh Anh* và *Thủ lĩnh*: bật / tắt bản đó cho loài quái này, tên riêng, màu (Thủ lĩnh còn có màu nhuộm và sprite riêng), từng hệ số (máu, tấn công, phòng thủ, tốc độ, EXP, vàng, tỉ lệ rơi, kích thước; để trống thì dùng hệ số chung ở `config.json`), kỹ năng, đồ rơi và bể đồ riêng.
- *Thư viện kỹ năng*: soạn kỹ năng của quái (`monster_skills.json`) theo loại: nổ quanh mình, giáng vào mục tiêu, lao thẳng, bắn đạn (quạt / vòng), triệu hồi, cường hóa. Mỗi kỹ năng có thời gian chuẩn bị (hiện vùng báo hiệu), hồi phục, hồi chiêu, tầm dùng; biết kỹ năng đang được quái nào dùng. Từ tab *Boss* / *Tinh Anh* / *Thủ lĩnh* có nút *＋ Tạo kỹ năng mới* và thêm ngay.
Cột phải xem trước các hạng (Thường / Tinh Anh / Thủ lĩnh) và **bảng chỉ số đã tính** cho từng hạng, cùng danh sách kiểm tra khớp `tools/validate.py`. ID quái không đổi được sau khi tạo; xóa quái bị từ chối nếu còn được dùng ở bãi quái, đợt phó bản, kỹ năng triệu hồi hay nhiệm vụ. Nút *Áp dụng* / *Áp dụng & lưu* hoạt động như Trình sửa NPC (ghi `monsters.json` và `monster_skills.json`, file cũ sao thành `.bak`).

**Trình sửa Phó bản** (nút *🏰 Sửa Phó bản*, hoặc nút *🏰 Sửa phó bản…* ở bảng thuộc tính của map phòng thủ). 4 tab:
- *Cơ bản*: tên, mô tả, **map phó bản** (chọn trong các map có khối `defense`), **Đội trưởng dẫn vào** (chọn NPC; editor tự ghi `"dungeon"` vào NPC đó), cấp tối thiểu, **lượt vào mỗi ngày** (miễn phí, tối đa, Gem từng lượt thêm), thời gian chuẩn bị / nghỉ giữa đợt / hồi sinh, map thoát, và mục **Hướng tấn công** (cách ra quái, không lặp hướng, cảnh báo lần hai).
- *Thiên thạch*: tên, máu, bán kính, màu, % hồi giữa các đợt, **sát thương nhân theo hạng quái**, tầm đập, hệ số tăng theo tầng.
- *Các đợt (tầng)*: danh sách tầng; mỗi tầng gồm ô **Hướng tấn công** (theo luật phó bản / một hướng ngẫu nhiên / mọi hướng / chọn hướng), các nhóm quái (quái, hạng, số lượng, giãn cách, trễ; cột tuyến chỉ hiện ở đợt nhiều hướng) và thưởng tầng. Mỗi tầng hiện thẳng **tóm tắt** (số quái theo hạng, tổng máu sau khi nhân hệ số tầng, thời gian sinh quái). Nút *Tạo mẫu các đợt…* (nhập số tầng, mặc định 15) tự rải quái thường theo cấp tăng dần và đặt đợt Boss + Thủ lĩnh + 2 Tinh Anh ở tầng 5 / 10 / 15 (cùng ra từ hướng của tầng); thêm, xóa, nhân bản, đổi thứ tự tầng đều được.
- *Phần thưởng*: thưởng thông quan.
Cột phải có **bản đồ thu nhỏ** (Thiên Thạch và các tuyến theo màu), số tầng / đợt Boss, và danh sách kiểm tra (quái / tuyến không tồn tại, hướng tấn công sai, `lane` của nhóm bị bỏ qua, Boss sai hạng, đợt rỗng, đợt Boss thiếu Thủ lĩnh hay đủ 2 Tinh Anh, vật phẩm thưởng không có...). Áp dụng & lưu ghi `dungeons.json` (và `npcs.json` nếu đổi Đội trưởng).

**Trình sửa Vật phẩm / Trang bị** (nút *🎒 Sửa Vật phẩm*). Cột trái là danh sách toàn bộ vật phẩm (lọc theo loại, tìm theo tên hoặc id, xếp theo loại → ô trang bị → phẩm chất), 4 tab:
- *Thông tin*: tên, loại (trang bị / tiêu hao / nguyên liệu / quà tặng / trứng - dây cương / rương báu), với trang bị còn có **ô trang bị**, **phẩm chất**, cấp yêu cầu, lớp được mặc, giới tính; **mô tả** (xuống dòng được), biểu tượng, màu; **giá mua / giá Gem / giá bán / xếp chồng / không bán được**; nhân bản và xóa vật phẩm.
- *Chỉ số* (trang bị): **chỉ số chính** (thêm / bớt, đổi chỉ số, khoảng [nhỏ, lớn]; nhiều chỉ số thì mỗi lần nhận chọn ngẫu nhiên một) và **chỉ số phụ**: mặc định hiện các dòng theo luật của ô + phẩm chất; bấm *Tùy chỉnh riêng cho món này* để chuyển luật đó thành danh sách `bonus` rồi sửa: dòng cố định hoặc ngẫu nhiên trong nhóm, khoảng mặc định hay khoảng riêng, phẩm chất tối thiểu, đổi thứ tự, thêm / xóa; *Về luật chung của ô* để bỏ.
- *Công dụng*: theo loại. Tiêu hao: hồi HP / MP. Quà tặng: điểm hảo hữu. Trứng / dây cương: thú nhận được. Nguyên liệu: có phải đá khảm không (loại đá, cấp 1-5). Cánh: loại cánh. **Rương báu: bảng rơi** (số lần quay, từng dòng vật phẩm / vàng / Gem với số lượng và trọng số, tỉ lệ % tính sẵn; cột phải có bảng tỉ lệ theo nhóm).
- *Nâng cao (JSON)*: các khoá chưa có ô nhập (ví dụ `look` ngoại hình trang bị / Ngụy trang), kèm bản JSON sẽ ghi vào `items.json`.

Cột phải có **bảng thông tin xem trước giống trong game** (màu phẩm chất, dòng chính, dòng phụ, mô tả, giá), **bảng dòng phụ theo từng phẩm chất** và danh sách kiểm tra khớp `tools/validate.py` (phẩm chất / ô / chỉ số lạ, bảng rơi rương sai, khoảng sai, nhóm rỗng, dòng phụ đang bị ẩn vì phẩm chất chưa đủ hạng, giá bán cao hơn giá mua, thiếu mô tả...). ID không đổi được sau khi tạo; xóa vật phẩm bị từ chối nếu còn được dùng ở NPC / cửa hàng, nhiệm vụ, đồ rơi của quái hoặc phó bản, `config.json` hay `wings.json`. Mở rồi *Áp dụng* mà không sửa gì thì `items.json` không đổi một byte (khoá cũ giữ nguyên thứ tự); *Áp dụng & lưu* ghi `items.json` và để bản cũ ở `.bak`. Danh sách món trong Trình sửa NPC / nhiệm vụ cập nhật theo ngay.

**Trình sửa Kỹ năng** (nút *✨ Sửa Kỹ năng*). Cột trái là danh sách kỹ năng người chơi (lọc theo lớp, theo cách học: tự mở / chỉ học được, tìm theo tên hoặc id), 5 tab:
- *Thông tin*: tên, **loại** (chém, bắn đạn, nổ quanh người / mục tiêu, tia thẳng, lướt, lướt chuỗi, vùng nhiều nhịp, loạt tên, cường hóa, hồi máu, **bị động**), mô tả, biểu tượng, màu, nhánh cha; nhân bản và xóa. Đổi loại thì các thông số riêng của loại cũ được dọn và thông số loại mới được thêm sẵn giá trị mặc định.
- *Thông số*: cấp mở khóa, MP, hồi chiêu, hệ số sát thương và các thông số riêng của loại (tầm, bán kính, số tia, độ trễ, làm chậm, số nhịp...). Kỹ năng **bị động** thì sửa bảng chỉ số cộng (thêm / bớt từng chỉ số).
- *Lớp & cách học*: chọn **tự mở** (kỹ năng nằm trong danh sách của những lớp nào, đổi thứ tự trong cây) hoặc **chỉ học được** (lớp học được, cấp tối thiểu, **NPC dạy** chọn từ danh sách NPC, chi phí vàng / Gem / vật phẩm). Bảng **Sách kỹ năng** liệt kê các sách dạy kỹ năng này, có nút *Tạo sách* tự thêm vật phẩm `skillbook` vào `items.json`, và nút xóa sách.
- *Hiệu ứng*: **hiệu ứng đặc biệt cấp 10** (`special`: hút máu, hút mana, chí mạng, giảm sát thương, thiêu đốt, đóng băng, đột tử, đánh dấu... kèm mô tả) và khối `anim` của hoạt ảnh kỹ năng (tốc độ, phóng to, lệch vị trí, cộng sáng...), kiểu hình của kỹ năng vùng.
- *Nâng cao (JSON)*: các khoá chưa có ô nhập, kèm bản JSON sẽ ghi vào `skills.json`.

Cột phải có **bảng mô tả như trong cây kỹ năng**, bảng sát thương theo cấp kỹ năng và danh sách kiểm tra lỗi (khớp `tools/validate.py`: loại sai, thiếu thông số, nhánh cha ở lớp khác hoặc cấp cao hơn, NPC / vật phẩm / lớp không tồn tại, bị động cộng chỉ số sai...). Lưu thì chỉ ghi các file thật sự đổi (`skills.json`, `classes.json`, `items.json`), bản cũ giữ lại thành `.bak`. Xóa kỹ năng bị chặn khi nó còn là nhánh cha của kỹ năng khác, hoặc khi sách dạy nó còn nằm trong cửa hàng / bảng rơi / thưởng nhiệm vụ / rương; nếu không bị chặn thì sách của nó bị xóa theo.

**Trình sửa Cảnh gục** (nút *💀 Sửa Cảnh gục*). 3 tab:
- *Khi nào phát*: tên, **điều kiện** (bị quái cụ thể hạ, bị quái thuộc hạng nào, gục ở map nào, cảnh dành cho phó bản), độ ưu tiên, chỉ chiếu thoại lần đầu, cho phép bỏ qua.
- *Hoạt ảnh*: kiểu gục và thời lượng, sprite gục riêng (đường dẫn, khung, tốc độ), làm chậm, rung, phóng camera, nháy màn hình, màn tối dần, thanh viền, âm thanh.
- *Tiêu đề & thoại*: tiêu đề lớn, dòng phụ, màu, và danh sách câu thoại (người nói, nội dung, tự chuyển, rung, nháy; đổi thứ tự được).

Cột phải có **xem trước hoạt ảnh** chạy lặp, nút *▶ Xem thử toàn cảnh* (chạy cả cảnh có tiêu đề, thoại, thanh viền, làm tối), khung **"Thử: cảnh nào được chọn?"** (chọn quái / hạng / map / phó bản để biết game sẽ phát cảnh nào) và danh sách kiểm tra (quái / map không tồn tại, màu sai, khoảng giá trị sai, câu thoại trống, thiếu cảnh `default`, điều kiện trùng). Áp dụng & lưu ghi `death_scenes.json`.

**Phím tắt.** `V` chọn, `B` cọ, `E` tẩy, `G` đổ đầy, `L` đường, `R` chữ nhật, `F` khung, `I` lấy mẫu, `M` bãi quái, `N` NPC, `P` cổng, `O` điểm xuất hiện, `D` đèn (môi trường), `T` Thiên Thạch, `U` tuyến đường, `[` `]` cỡ cọ, `Ctrl+Z` / `Ctrl+Y` hoàn tác / làm lại, `Ctrl+S` lưu, `Ctrl+Shift+S` lưu tất cả. Giữ `Space` hoặc kéo chuột giữa / phải để kéo bản đồ, lăn chuột để phóng to / thu nhỏ.

**Giới hạn hiện tại.** Mỗi map là một lớp nền một ký tự một ô (đúng như game đang đọc), chưa có nhiều lớp. Quái Tinh Anh và Thủ lĩnh không đặt ở đây vì game tự sinh từ quái thường. Trên bản đồ, quái và NPC vẫn là chấm màu theo `color` (sprite chỉ xem được trong Trình sửa NPC). Quái, Boss, kỹ năng quái sửa trong Trình sửa Quái / Boss; phó bản trong Trình sửa Phó bản; cảnh gục trong Trình sửa Cảnh gục; NPC và nhiệm vụ trong Trình sửa NPC. Trình sửa Phó bản chưa sửa `config.json` (hệ số `elite` / `chieftain` chung) và `items.json`. Nếu sửa `data/` và muốn bản nhúng sẵn trong file HTML cập nhật theo, chạy `python3 tools/map_editor/embed_data.py`.

## Hướng phát triển tiếp

- **Chỉnh kích thước giao diện**: bố cục bảng nhân vật mặc định vùng nội dung 690×440 (chỉnh trong *Thiết kế Bảng UI* hoặc `data/ui_layout.json`), chưa thử trên màn hình thật nên có thể cần chỉnh một vài con số.
- **Chạy thử và chỉnh cân bằng**: số liệu quái, kinh nghiệm, giá cả trong JSON mới là giá trị khởi điểm, cần chơi thử để chỉnh.
- **Cân bằng chỉ số trang bị**: các khoảng `main` và `bonus` trong JSON là giá trị khởi điểm. Hãy chơi thử để chỉnh, đặc biệt là chí mạng, né đòn và EXP/Vàng % (cộng dồn từ 9 ô trang bị có thể rất mạnh, `caps` chỉ chặn một số chỉ số).
- **Cân bằng Boss**: sát thương Boss / Thủ lĩnh / Tinh Anh mới tính trên giấy (chưa tính trang bị), cần chơi thử rồi chỉnh `atk`, `hp`, `damage_mult` trong JSON.
- **Cân bằng phó bản**: máu Thiên Thạch, `core_damage`, `scale`, số quái từng đợt và thưởng mới tính trên giấy. Gem thưởng (2 / 3 / 5 ở đợt Boss, 10 khi thông quan) so với giá 20 / 40 Gem mỗi lượt thêm nên cân lại theo nguồn Gem của game.
- **Cảnh gục**: lời thoại và số liệu mẫu là chữ giữ chỗ; cần viết lại và chơi thử để chỉnh thời gian làm chậm / rung cho vừa tay. Chưa có cut scene riêng khi Thiên Thạch nổ (thất bại phó bản).
- **Chưa có**: bản đồ nhỏ, thú cưỡi có chiêu riêng, nuôi / tiến hóa thú, chợ giữa người chơi, nâng cấp kỹ năng bằng điểm (cây kỹ năng hiện chỉ để xem, kỹ năng tự mở theo cấp), chế tạo.
- **Nối online**: cần server (ví dụ Node.js + WebSocket hoặc dùng `MultiplayerAPI` của Godot) giữ dữ liệu người chơi và quái; client chỉ gửi lệnh và nhận trạng thái. Phần `PlayerData` và `Game` là nơi cần tách ra trước.
