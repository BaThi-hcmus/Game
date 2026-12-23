# Game quân đội phiêu lưu: Đặc tả Bản 4 “Thế giới sống động và Thành trì hoàn chỉnh”

Tài liệu này bổ sung cho Bản 2 (`vision-document.md`) và Bản 3 (`stronghold-spec.md`), không thay thế. Chỗ nào tài liệu này ghi khác hai bản kia hoặc khác code hiện tại thì làm theo tài liệu này (xem mục 2). Mã use case tiếp nối Bản 3, bắt đầu từ **UC28**. Mốc tiếp nối từ **M14**.

## 0. Quyết định thiết kế đã tự chọn

Các mục dưới đây chưa được chủ dự án duyệt. Đổi mục nào thì sửa các use case liên quan trước khi code.

| Mã | Quyết định | Lý do |
| --- | --- | --- |
| QĐ1 | Phong cách: thảo nguyên xanh xen đồi đá. Bãi 3 và hang trùm tối màu hơn, nhiều cây chết và đá | Dễ nhìn ở vùng trại, tăng cảm giác “đi xa là nguy hiểm” |
| QĐ2 | Một ngày đêm = 600 giây thực. Ban đêm vẫn đủ sáng để chơi (ánh sáng không dưới 0,15) | Đẹp mà không phá luật chơi |
| QĐ3 | Cây và đá trang trí không có va chạm. Chỉ cây tài nguyên, công trình, tường, địa hình có va chạm | Không làm hỏng đường đi của quân |
| QĐ4 | Tiều phu và thợ mỏ đi xuyên công trình, không bị tấn công | Tránh phải làm tìm đường cho dân công |
| QĐ5 | Chuyến đi “có hoạt động” để tính tập kích chỉ gồm: hạ ít nhất 1 quái hoặc mở ít nhất 1 rương. Tài nguyên do thợ tự thu không tính | Thợ chạy liên tục sẽ làm điều kiện luôn đúng |
| QĐ6 | Thời gian nâng cấp, sửa chữa bằng thời gian xây của loại công trình đó (Nhà chính theo bảng ở Bản 3) | Bản 3 chỉ ghi thời gian xây |
| QĐ7 | Quái trong đợt tập kích không rơi vàng | Không cho cày vàng bằng cách chờ tập kích |
| QĐ8 | Trong đợt tập kích: tuyển lính được, xây công trình không được, xưởng và thợ đứng yên | Tuyển lính giúp phòng thủ, xây thì Bản 3 đã cấm |
| QĐ9 | Hồ làm chậm ×0,6, không chặn đường | Không phải làm tìm đường vòng nước |
| QĐ10 | Địa hình dốc nhưng mọi tuyến chính (thành → bãi, rương, hang trùm) phải đi được với độ dốc ≤ 30° | Đi tự do bằng WASD, không có bản đồ dẫn đường |
| QĐ11 | Bản đồ chữ nhật 280 × 220 m: x từ −140 đến 140, z từ −160 đến 60, tâm thành ở (0, 0). Viền 10 m ngoài cùng là núi chắn | Đủ chỗ cho 3 bãi, hang trùm xa dần |

## 1. Vòng chơi sau Bản 4

Đi trên địa hình đồi, hồ, đường mòn → đánh quái, mở rương → thuê dân công tự khai thác → chế biến ở xưởng → xây tường, cổng, tháp theo ô → rèn vũ khí và giáp → giữ thành khi báo động tập kích → đi xa hơn → hạ trùm. Có menu, tạm dừng, thắng thua, lưu tải, hướng dẫn mở đầu.

**Chưa làm:** nhiều bản đồ, thời tiết (mưa, tuyết), mùa, sửa địa hình khi chơi, dân làng có nhu cầu (ăn, ngủ), quái công thành bằng máy, chơi online, màn cài đặt đồ họa.

## 2. Thay đổi so với Bản 2, Bản 3 và code hiện tại

| Hiện trạng hoặc điều khoản cũ | Thay đổi |
| --- | --- |
| Vùng trại tròn bán kính 8 m (code dùng `CAMP_RADIUS`) | Dùng **vùng thành** hình vuông 40×40 m, x và z từ −20 đến 20, như Bản 3 |
| Bãi 1 đặt ở (0, −32), cách mép thành 12 m | Dời xa: mọi điểm gốc quái cách mép vùng thành ít nhất 20 m (đúng Bản 3). Vị trí mới ở `config/world.json` |
| Lệnh 4 “Thu thập” (UC17 Bản 3) | Bỏ phím 4. Thay bằng tiều phu và thợ mỏ tự động (UC38). `Command.HARVEST`, `core/harvest.gd` và test M8 giữ nguyên, không gắn phím |
| “Nhà máy gỗ”, “Kho quặng & đá” | Bỏ. Nơi giao tài nguyên là **Xưởng cưa** (gỗ) và **Xưởng đá** (đá, quặng). Chưa có xưởng thì giao về Nhà chính |
| Nền bằng `ground_tile.glb` lát phẳng | Thay bằng địa hình sinh bằng code (UC29). Lấy màu cỏ cơ sở từ material của `ground_tile.glb` |
| Tường gỗ là 4 cọc rời đặt trong một ô | Tường tự nối bằng trụ và nhánh (UC35) |
| Công trình đặt lệch tâm (chỉ cổng có chỉnh) | Mọi công trình đặt theo tâm footprint (UC34) |
| Tháp canh hard-code 12 sát thương, tầm 14 m | Đọc theo cấp từ config (UC37) |
| Bảng mua sắm mở ở mọi nơi | Chỉ mở trong vùng thành. Tab Thành trì chuyển sang chế độ xây dựng (UC34) |
| UC10 Bản 2: đang giao chiến thì không mở bảng | Trong đợt tập kích vẫn tuyển lính được (QĐ8). Giao chiến ngoài thành thì vẫn không mở vì ở ngoài vùng thành |
| UC24 Bản 3: “có hạ quái hoặc thu được tài nguyên” | Theo QĐ5 |
| Chỉ số lính và quái viết cứng trong `soldier.gd`, `enemy.gd` | Đọc từ `config/balance.json` (UC28) |
| `world.gd` dài hơn 700 dòng, chứa mọi thứ | Tách module (UC28) |
| Menu, tạm dừng, màn thắng thua chưa nối vào scene | Nối vào (UC42) |

Test cũ nào mâu thuẫn với bảng trên được phép sửa. Test khác phải giữ nguyên và vẫn pass.

## 3. Quy tắc chung

### 3.1 Trục, đơn vị, lớp va chạm

- 1 đơn vị = 1 m. Trục Y hướng lên. Hướng Bắc là −Z, Đông là +X, Nam là +Z, Tây là −X.
- API mặt đất duy nhất: `World.ground_y(x, z) -> float`, trả đúng `TerrainGen.height_at(x, z)`. Mọi thứ không phải `CharacterBody3D` (thợ, rương, điểm tài nguyên, công trình, mũi tên rơi) đặt y theo hàm này.
- Lớp va chạm: 1 = địa hình và tường núi biên, 2 = tướng, 4 = lính, 8 = quái, 16 = công trình. Tướng, lính, quái đều đụng lớp 1 và 16. Tướng không đụng lớp 4 (đã có từ trước).

### 3.2 Vùng thành và lưới (nhắc lại từ Bản 3, có bổ sung)

- Vùng thành: `core/city_zone.gd` với `contains(p) -> bool`, `distance_to_edge(p) -> float` (0 nếu ở trong), `clamp(p, margin) -> Vector3` (giữ p trong hình vuông mở rộng thêm `margin`).
- Tâm ô (i, j) = (−19 + 2i, 0, −19 + 2j). Mỗi ô 2×2 m. Ô (0,0) ở góc tây bắc.
- **Tâm footprint** (mục UC34): vị trí đặt mô hình = trung điểm của các ô mà công trình chiếm. Hàm `BaseGrid.footprint_center(type, cell, rot) -> Vector3`.
- Công trình đổ nát vẫn chiếm ô nhưng không cản đường đi.

### 3.3 Hiệu năng

Máy phát triển: Intel UHD 620. Ghi cấu hình thật và số đo FPS vào `docs/performance.md`.

| Mục | Trần |
| --- | --- |
| FPS ở 1920×1080 | từ 60 (đo bằng lớp phủ F3 ở mục 8) |
| Số đoạn địa hình (chunk 20×20 m) | 154, cắt theo camera |
| Số instance trang trí (MultiMesh) | 6000 |
| Đèn | 1 ánh sáng mặt trời + tối đa 4 `OmniLight3D` đang bật |
| Hạt đang sống | 200 |
| Bóng đổ | một `DirectionalLight3D`, độ phân giải 2048, khoảng cách 70 m, 2 tầng |
| Cấm dùng | SDFGI, SSR, volumetric fog, SSAO, GPUParticles3D |

Nếu chưa đạt 60 FPS thì giảm theo thứ tự: bóng đổ, mật độ cỏ, mật độ cây, `scaling_3d_scale` về 0,8. Ghi lại vào `docs/performance.md`.

### 3.4 Quy ước code

- Áp dụng B1 của Bản 2 và mục 4 của Bản 3. Mỗi file `.gd` không dài quá 400 dòng, trừ test.
- Luật chơi, sinh địa hình, sinh điểm, đồng hồ đều nằm trong `core/` và nhận `delta` hoặc `seed` từ ngoài. Scene chỉ vẽ và nghe signal.
- Số liệu nằm trong `config/*.json`. Không viết cứng số trong code (trừ hằng số toán học).

## 4. Giao việc cho AI

Mỗi lần giao **một use case**, kèm mục 0–4 tài liệu này, B1–B2 của Bản 2 và phần liên quan của Bản 3. Test của mốc được viết trước, AI viết code không được sửa test. Gặp chỗ đặc tả không nói đến hoặc test mâu thuẫn spec thì dừng và hỏi.

Cấu hình mới (cùng thư mục `config/`): `world.json`, `buildings.json`, `equipment.json`, `raids.json`, `workshop.json`, `workers.json`, `environment.json`. Mỗi file có test đọc được và test “đổi số trong file thì hành vi đổi theo”.

| File trong `core/` | Hàm chính |
| --- | --- |
| `city_zone.gd` | `contains`, `distance_to_edge`, `clamp` |
| `terrain_gen.gd` | `TerrainGen.new(cfg, seed)`; `height_at(x,z)`, `slope_deg_at(x,z)`, `surface_at(x,z) -> int`, `speed_factor_at(x,z)`, `is_buildable(x,z)`, `path_weight(x,z)`. `enum Surface {GRASS, ROCK, DIRT, SAND, WATER}` |
| `scatter.gd` | `points(seed, rect, density_per_100m2, terrain, exclusions) -> Array[Vector3]` |
| `resource_layout.gd` | `generate(seed, terrain, cfg) -> Array[Dictionary]` (kiểu, vị trí) |
| `day_night.gd` | `advance(delta)`, `sun_elevation_deg(t)`, `light_energy(t)`, `night_factor(t)` |
| `build_rules.gd` | `can_start(...) -> int` (mã `BuildError`), `reason_text(code, detail) -> String` |
| `base_grid.gd` (mở rộng) | `footprint_center`, `cell_of_world`, `line_cells(a, b)`, `wall_links(cell) -> int`, `find_path_breaking(from, to) -> Dictionary` |
| `construction.gd` (mở rộng) | `damage(id, n)`, `progress(id)`, `is_operational(id)`, `count_of(type)`, `max_count(type)` |
| `gate.gd` | `should_open(allies_dist: Array, enemies_dist: Array) -> bool` |
| `tower.gd` | `stats(level)`, `pick_target(pos, range, enemies) -> int` |
| `worker.gd` | `Worker.step(delta, view) -> void` (máy trạng thái thuần) |
| `raid.gd` (mở rộng) | `composition(wave)`, `spawn_points(direction, total, rng)`, `reward(wave)` |
| `raid_ai.gd` | `decide(raider, allies, grid, hall_cell) -> Dictionary` |
| `objectives.gd` | `on_event(name, data)`, `current() -> Dictionary` |
| `game_state.gd` | `to_dict()`, `from_dict(d)` |

## 5. Mốc thực hiện

Mỗi mốc chỉ bắt đầu khi mốc trước đạt nghiệm thu và mọi test cũ vẫn pass.

| Mốc | Nội dung | Use case | Nghiệm thu |
| --- | --- | --- | --- |
| M14 | Nền tảng, tách `world.gd`, đưa số liệu vào config, vùng thành vuông | UC28 | Toàn bộ test cũ pass, `world.gd` ≤ 250 dòng |
| M15 | Địa hình, nước, đường, nhân vật bám đất, camera không chui đất | UC29, UC30 | Đi từ thành tới hang trùm qua đồi, hồ, đường mòn |
| M16 | Trời, ngày đêm, trang trí, âm thanh môi trường | UC31–UC33 | Cảnh toàn cảnh đạt 60 FPS |
| M17 | Chế độ xây dựng, tường và cổng tự nối | UC34, UC35 | Dựng vòng tường có cổng, kéo tường liền mạch |
| M18 | Vòng đời công trình, tháp canh, dân công | UC36–UC38 | Thuê thợ, cây đổ, xây xong có giàn giáo rồi công trình |
| M19 | Xưởng và rèn trong game | UC39 | Chuỗi gỗ → ván → vũ khí chạy trong game |
| M20 | Tập kích | UC40 | Trận 30 lính, 8 tháp, 30 quái đạt 60 FPS |
| M21 | Lưu bản đầy đủ, menu, tạm dừng, thắng thua, hướng dẫn | UC41–UC43 | Người mới xây được thành mà không cần giải thích |

## 6. Use case

### UC28: Nền tảng và tái cấu trúc (M14)

- **Mục tiêu:** làm nền cho các phần sau. **Không làm:** đổi luật chơi.
- **File:** `scenes/map/`, `scenes/camp/`, `scenes/enemies/`, `scenes/soldiers/`, `scenes/ui/`, `config/`, `core/city_zone.gd`.
- **Cấu trúc đích:**
  - `scenes/map/world.gd` chỉ dựng scene và nối signal.
  - `scenes/map/terrain_view.gd`, `environment_view.gd`, `scatter_view.gd`.
  - `scenes/camp/base_view.gd` (hiển thị công trình), `build_mode.gd`, `worker_manager.gd`, `tower_manager.gd`, `workshop_manager.gd`.
  - `scenes/enemies/enemy_manager.gd`, `raid_director.gd`, `raider.gd`.
  - `scenes/soldiers/army_view.gd`.
  - `scenes/ui/hud.gd`, `shop_panel.gd`, `workshop_panel.gd`, `building_panel.gd`, `raid_banner.gd`, `objective_panel.gd`, `main_menu.gd`, `pause_menu.gd`.
- **Luồng chính:** tách code, chuyển số liệu lính và quái từ `soldier.gd`, `enemy.gd` sang `balance.json`. Thay `CAMP_RADIUS` bằng `CityZone`. Dời bãi quái theo `config/world.json` mặc định ở mục 7.
- **AC28.1:** Given repo, Then `scenes/map/world.gd` không quá 250 dòng.
- **AC28.2:** Given sửa sát thương bộ binh trong `balance.json` từ 10 lên 20, Then đòn đánh của bộ binh cấp 1 vào quái hệ Bộ gây 20.
- **AC28.3:** Given `world.json`, Then mọi điểm gốc quái (kể cả vòng rải quanh tâm bãi) cách mép vùng thành từ 20 m.
- **AC28.4:** Given điểm (19,9, 0, 0), Then `contains` đúng. Given (20,1, 0, 0), Then sai. `distance_to_edge((30,0,0))` bằng 10.
- **AC28.5:** Given tướng bước từ ngoài vào vùng thành, Then chạy đúng một lần luồng “về thành” (UC09), không phụ thuộc bán kính 8 m.
- **AC28.6:** Given chạy lệnh test, Then toàn bộ test cũ vẫn pass và tổng thời gian dưới 60 giây.

### UC29: Địa hình (M15)

- **Mục tiêu:** mặt đất có đồi, dốc, hồ, đường mòn, vùng khác nhau. **Không làm:** sửa địa hình khi chơi, hang động, nhiều tầng.
- **File:** `core/terrain_gen.gd`, `core/resource_layout.gd`, `scenes/map/terrain_view.gd`, `assets/shaders/terrain.gdshader`, `config/world.json`.
- **Quy tắc độ cao:**
  - Độ cao nền = 6 m × fBm 4 tầng (giá trị khoảng −1…1) từ seed trong `world.json`.
  - Trong vùng thành, độ cao đúng 0. Ngoài mép thành, độ cao tăng dần: nhân hệ số `smoothstep(0, 24, khoảng cách tới mép thành)`.
  - Bãi quái: san phẳng bán kính 12 m quanh tâm bãi (bằng độ cao tại tâm), chuyển tiếp 10 m. Rương: san phẳng 3 m, chuyển tiếp 5 m.
  - Hang trùm: bục cao +3 m bán kính 16 m, dốc lên rộng 14 m.
  - Viền bản đồ: 10 m ngoài cùng nâng lên ít nhất 10 m, kèm tường va chạm vô hình để không ai ra khỏi bản đồ.
  - Hồ: mặt nước ở y = −0,5, lòng hồ lõm theo `depth`. Hồ cách thành, bãi quái, rương ít nhất 30 m.
- **Bề mặt:** `surface_at` trả `WATER` khi độ cao < −0,8; `ROCK` khi dốc > 35°; `DIRT` trên đường mòn (rộng 3 m); `SAND` trong 2 m quanh nước; còn lại `GRASS`. `speed_factor_at` = 0,6 ở `WATER`, các nơi khác 1,0. `is_buildable` đúng khi không phải `WATER`, không phải `ROCK` và dốc ≤ 15°.
- **Đường đi bắt buộc:** thành → bãi 1, 2, 3, hang trùm, rương 1, rương 2 đều đi được trên lưới 2 m với mọi điểm dốc ≤ 30°, không qua `WATER`. Đường mòn có dốc ≤ 20°.
- **Điểm tài nguyên** (quy tắc đặt, chạy bằng `resource_layout.generate`): 30 cây ngoài mép thành 4–30 m; 16 mỏ đá trong 30 m quanh tâm bãi 1 và 2 và cách tâm bãi ít nhất 14 m; 10 mỏ sắt tương tự quanh bãi 3 và hang trùm. Không ở `WATER`, dốc ≤ 20°, các điểm cách nhau ≥ 3 m, cách rương ≥ 3 m. Trữ lượng như UC18 của Bản 3.
- **Hiển thị:** `TerrainView` dựng `ArrayMesh` theo chunk 20×20 m, lưới 1 m, `COLOR` đỉnh mang trọng số bề mặt. Một `HeightMapShape3D` duy nhất cho va chạm (lớp 1). Shader pha màu cỏ, đá, đất, cát theo `COLOR` và độ dốc, cộng thêm nhiễu màu để không đơn điệu. Nước là mặt phẳng nửa trong suốt từng hồ, có sóng gợn nhẹ theo thời gian.
- **Vùng khác nhau (QĐ1):** bãi 3 và hang trùm có màu đất sẫm hơn; tăng mật độ cây chết và đá ở UC32.
- **AC29.1:** Given cùng seed, Then `height_at` của 100 điểm cố định giống hệt nhau giữa hai lần tạo. Given seed khác, Then ít nhất một điểm khác.
- **AC29.2:** Given mọi điểm lưới 2 m trong vùng thành, Then `|height_at| ≤ 0,001`.
- **AC29.3:** Given điểm cách tâm bãi quái không quá 12 m, Then độ cao lệch tâm không quá 0,05.
- **AC29.4:** Given điểm cách tâm hang trùm không quá 16 m, Then độ cao 3 ± 0,1.
- **AC29.5:** Given `world.json` mặc định, Then có đường đi từ thành tới mọi đích đã nêu với mọi điểm dốc ≤ 30° và không qua nước.
- **AC29.6:** Given điểm giữa hồ, Then `surface_at` là `WATER`, `speed_factor_at` là 0,6, `is_buildable` sai. Given tâm vùng thành, Then `is_buildable` đúng.
- **AC29.7:** Given lấy mẫu mỗi 1 m dọc mọi đường mòn, Then dốc ≤ 20°.
- **AC29.8:** Given `resource_layout.generate` cùng seed, Then đúng 30 cây, 16 mỏ đá, 10 mỏ sắt, mọi quy tắc đặt đều đúng, và hai lần gọi cho cùng kết quả.
- **AC29.9:** Given địa hình dốc 25°, When tướng đứng yên 2 giây, Then dịch chuyển dưới 0,05 m (không trượt).
- **AC29.10 (tay):** đi từ thành đến hang trùm thấy đồi, hồ, đường mòn rõ; không có lỗ hay khe hở giữa các chunk.

### UC30: Nhân vật bám đất và camera (M15)

- **Mục tiêu:** mọi thứ đứng đúng trên địa hình. **Không làm:** nhảy, leo vách.
- **File:** `scenes/general/`, `scenes/soldiers/`, `scenes/enemies/`, `scenes/camp/worker_manager.gd`.
- **Luồng chính:** `CharacterBody3D` có trọng lực (20 m/s²), `floor_snap_length` 0,6 m, `floor_max_angle` 40°. Thợ và vật không phải `CharacterBody3D` lấy y từ `ground_y`. Tốc độ ngang nhân với `speed_factor_at` tại vị trí. Camera luôn cao hơn mặt đất tại vị trí camera ít nhất 1 m (đẩy lên nếu thấp hơn).
- **Ngoại lệ:** đứng trong nước thì phát hiệu ứng tóe nước (UC33) và tiếng lội.
- **AC30.1:** Given tướng thả ở y = 8 trên bục cao 3 m, When qua 2 giây, Then `|y − height_at| ≤ 0,1`.
- **AC30.2:** Given lính và quái thả từ trên cao, Then cùng điều kiện như AC30.1.
- **AC30.3:** Given tướng đi trong hồ 1 giây ở 6 m/s, Then đi được 3,6 ± 0,2 m.
- **AC30.4:** Given camera đặt dưới mặt đất, Then sau một khung hình `camera.y ≥ ground_y + 1`.
- **AC30.5:** Given thợ di chuyển, Then mỗi khung hình `|y − height_at| ≤ 0,05`.

### UC31: Bầu trời, ánh sáng và ngày đêm (M16)

- **Mục tiêu:** cảnh có không khí, ngày và đêm khác nhau. **Không làm:** thời tiết, ảnh hưởng đến luật chơi.
- **File:** `core/day_night.gd`, `scenes/map/environment_view.gd`, `config/environment.json`.
- **Luật:** `t` thuộc [0, 1): 0 = nửa đêm, 0,25 = bình minh, 0,5 = trưa, 0,75 = hoàng hôn. Game mới bắt đầu ở t = 0,35. `advance(delta)` tăng `t` thêm `delta / 600` rồi lấy phần dư theo 1.
  - `sun_elevation_deg(t) = 90 × sin(2π × (t − 0,25))`.
  - `light_energy(t) = 0,15 + 1,05 × max(0, sin(độ cao mặt trời))`.
  - `night_factor(t)` = 1 khi độ cao mặt trời ≤ −6°, = 0 khi ≥ 6°, nội suy tuyến tính ở giữa.
- **Hiển thị:** `WorldEnvironment` dùng `ProceduralSkyMaterial` có màu theo giờ (bảng khóa màu trong `environment.json`), sương mù theo khoảng cách (mật độ mặc định 0,0035), tonemap Filmic, glow nhẹ. Mặt trời là `DirectionalLight3D` quay theo `sun_elevation_deg`. Lửa trại và đuốc bật `OmniLight3D` (tầm 10 m) khi `night_factor > 0,5`.
- **Ngoại lệ:** khi tạm dừng game thì đồng hồ đứng. `t` được lưu trong file lưu (UC41).
- **AC31.1:** `sun_elevation_deg(0,5)` = 90, `(0,25)` = 0, `(0)` = −90 (sai số 0,01).
- **AC31.2:** Given lấy mẫu 1000 giá trị `t`, Then `light_energy ≥ 0,15`.
- **AC31.3:** `night_factor(0)` = 1, `night_factor(0,5)` = 0.
- **AC31.4:** Given `t` bất kỳ, When `advance(600)`, Then `t` trở về giá trị cũ (sai số 1e-6).
- **AC31.5:** Given `get_tree().paused`, When qua 5 giây, Then `t` không đổi.
- **AC31.6 (tay):** hoàng hôn và ban đêm nhìn đẹp, vẫn thấy rõ quân và quái, đạt 60 FPS.

### UC32: Trang trí thế giới (M16)

- **Mục tiêu:** lấp đầy thế giới bằng cây, đá, cỏ. **Không làm:** cây trang trí có thể chặt, va chạm cho đồ trang trí (QĐ3).
- **File:** `core/scatter.gd`, `scenes/map/scatter_view.gd`, `config/world.json` (mục `scatter`).
- **Luật:** dùng `MultiMeshInstance3D` theo chunk 40×40 m, `visibility_range_end` 90 m cho cây và đá, 45 m cho cỏ.
  - Cây (`tree.glb`): 0,9 cây trên 100 m² trong vùng rừng (chọn bằng nhiễu), 0,15 ngoài rừng.
  - Đá (`rock.glb`): 0,1 trên 100 m², 0,5 ở vùng ROCK hoặc đồi đá.
  - Cỏ, hoa, bụi: 8 trên 100 m² trên bề mặt GRASS. Dùng model ở mục 7 nếu có; chưa có thì tạm tạo mesh hai mặt phẳng chéo bằng code.
  - Bãi 3 và hang trùm: thay một phần cây thường bằng cây chết, thêm đá lớn.
  - Mỗi điểm xoay ngẫu nhiên quanh trục Y, tỷ lệ 0,8–1,3.
- **Vùng loại trừ:** vùng thành mở rộng 6 m, bán kính 14 m quanh tâm mỗi bãi, 3 m quanh rương, 2 m quanh điểm tài nguyên, đường mòn (rộng 3 m cộng thêm 1 m), `WATER`, dốc > 25°.
- **Gió:** tán cây lay nhẹ theo thời gian (shader hoặc dữ liệu từng instance). Nếu model không cho phép thì bỏ qua, ghi vào `docs/performance.md`.
- **AC32.1:** Given cùng seed, Then `Scatter.points` trả cùng danh sách điểm.
- **AC32.2:** Given mọi điểm, Then không điểm nào nằm trong vùng loại trừ.
- **AC32.3:** Given ô thử 100×100 m trong vùng rừng, Then số cây trong khoảng ±20% giá trị kỳ vọng.
- **AC32.4:** Given mọi điểm, Then y = `height_at` ± 0,01 và không phải `WATER`.
- **AC32.5:** Given toàn bản đồ, Then tổng số instance không quá 6000.
- **AC32.6 (tay):** nhìn toàn cảnh từ camera cao không thấy các mảng trống lặp lại, đạt 60 FPS.

### UC33: Âm thanh và hiệu ứng thế giới (M16)

- **Mục tiêu:** thế giới có tiếng và có chuyển động nhỏ. **Không làm:** nhạc động theo trận (chỉ cần nhạc nền theo ngày đêm, nếu có file).
- **File:** `scenes/ui/sound_fx.gd`, `scenes/map/environment_view.gd`, `assets/audio/`.
- **Luật:**
  - Tiếng bước chân theo bề mặt: `step_key(surface) -> String`: GRASS → `step_grass`, DIRT → `step_dirt`, ROCK → `step_rock`, SAND → `step_dirt`, WATER → `splash`. Áp dụng cho tướng, lính, quái đang di chuyển và ở gần camera.
  - Âm nền: gió luôn có; chim chỉ ban ngày (`night_factor < 0,3`); dế chỉ ban đêm (`night_factor > 0,7`). `ambient_layers(night_factor) -> Dictionary` trả âm lượng từng lớp.
  - Tiếng búa khi xây (mỗi 2 giây trong 8 m), tiếng chặt cây, tiếng đào đá, tiếng cổng mở đóng, tiếng công trình đổ.
  - Hạt: khói lửa trại, bụi khi xây xong và khi công trình sập, tóe nước khi lội, tia lửa nhỏ khi tháp bắn trúng. Dùng `CPUParticles3D`.
  - Chưa có file âm thanh thì tổng hợp bằng code như hiện nay; chưa có nhạc thì bỏ qua.
- **AC33.1:** `step_key` trả đúng chuỗi cho cả 5 bề mặt.
- **AC33.2:** `ambient_layers(0)` có chim = 0, dế > 0. `ambient_layers(1)` có chim > 0, dế = 0 (với `night_factor` 0 hoặc 1 tương ứng).
- **AC33.3:** Given trận 30 lính đấu 30 quái, Then tổng số hạt đang sống không quá 200.
- **AC33.4 (tay):** nghe được tiếng khác nhau khi đi trên cỏ, đất, đá và khi lội nước.

### UC34: Chế độ xây dựng (M17)

- **Mục tiêu:** đặt công trình đúng ô, khớp nhau, thấy trước kết quả. **Không làm:** xây ngoài vùng thành, hoàn tác (như Bản 3).
- **File:** `core/build_rules.gd`, `core/base_grid.gd`, `core/construction.gd`, `scenes/camp/build_mode.gd`, `scenes/ui/shop_panel.gd`.
- **Giao diện:** `enum BuildError {OK, OUT_OF_GRID, OVERLAP, BLOCKS_EXIT, ON_UNIT, MAX_COUNT, NEED_HALL_LEVEL, NEED_PREREQ, NOT_ENOUGH, RAID_ACTIVE, NOT_BUILDABLE}`. `reason_text` trả câu tiếng Việt, ví dụ “Thiếu 10 ván”, “Cần Nhà chính cấp 2”, “Không thể chặn đường ra”.
- **Vị trí và xoay:**
  - Ô neo là ô tây bắc của footprint. Chuột trỏ vào ô nào thì ô đó là ô **trung tâm** của footprint; neo tính ngược lại.
  - Mô hình đặt tại `footprint_center` (đúng y = 0 trong thành).
  - Xoay 90° đổi (rộng, cao) thành (cao, rộng), xoay quanh tâm footprint. Cổng chiếm 2×1 hoặc 1×2.
- **Luồng chính:** bấm V trong thành, hoặc chọn mục ở tab Thành trì của cửa hàng. Tướng đứng yên (WASD không đi mà kéo camera, camera nâng cao với góc nhìn chéo từ trên), hiện lưới ô trên vùng thành. Bóng công trình theo chuột, xanh khi đặt được, đỏ kèm chữ lý do. R xoay. Chuột trái đặt. Chuột phải hoặc Esc thoát (Esc lúc này không mở menu tạm dừng).
- **Kéo liên tiếp:** với tường, giữ chuột trái và kéo. Chọn trục có độ lệch ô lớn hơn (hòa thì chọn trục ngang), xem trước cả dãy ô. Thả chuột thì đặt: ô nào đặt được thì đặt, dừng ở ô đầu tiên sai; nếu thiếu tài nguyên thì đặt đến ô cuối cùng trả đủ. Chỉ lưu một lần khi thả chuột (UC26 Bản 3).
- **Điều kiện đặt** (bổ sung cho UC19 và UC20 Bản 3): footprint nằm trong lưới, không chồng công trình, không chồng đơn vị (tướng, lính, thợ, quái trong footprint mở rộng 0,5 m), không làm mất đường ra khỏi lưới từ cạnh Nhà chính (cổng tính là đi được), đủ số lượng cho phép, đủ cấp Nhà chính, đủ công trình tiên quyết, đủ tài nguyên. Không xây khi đợt tập kích đang diễn ra (`ACTIVE`); đang đếm ngược (`WARNING`) thì xây bình thường.
- **Số lượng và tiên quyết** (như bảng ở UC20 Bản 3): tường tổng 40/80/120 theo cấp Nhà chính, cổng ≤ 4, tháp 4/6/8, nhà kho ≤ 3, mỗi xưởng và lò ≤ 1. Lò luyện cần xưởng cưa và xưởng đá. Lò rèn và xưởng giáp cần lò luyện. Tường đá và cổng đá cần Nhà chính cấp 2.
- **AC34.1:** `footprint_center`: tường tại ô (0,0) bằng (−19, 0, −19). Cổng 2×1 xoay 0° tại (3,5) bằng (−12, 0, −9). Cùng cổng xoay 90° bằng (−13, 0, −8). Xưởng 3×3 tại (2,2) bằng (−13, 0, −13).
- **AC34.2:** Given tường ở ô (2,5) và (5,5), When đặt cổng 2×1 xoay 0° tại (3,5), Then đặt được và mép cổng trùng mép tường: mép phải của tường (2,5) (x = −14) bằng mép trái cổng, mép trái của tường (5,5) (x = −10) bằng mép phải cổng (sai số 0,01 m).
- **AC34.3:** Given kéo từ ô (2,2) đến (7,3), Then `line_cells` trả đúng 6 ô (2..7, 2).
- **AC34.4:** Given kho 12 gỗ, When kéo 6 ô tường gỗ (5G mỗi ô), Then đặt 2 ô, trừ 10 gỗ.
- **AC34.5:** Given có lính đứng trong footprint, When đặt tháp, Then lỗi `ON_UNIT`, không trừ tài nguyên.
- **AC34.6:** Given Nhà chính cấp 1 và đã có 40 ô tường, When đặt thêm, Then lỗi `MAX_COUNT`, không trừ tài nguyên.
- **AC34.7:** Given thiếu 10 ván, Then `reason_text` trả “Thiếu 10 ván” (AC27.1 Bản 3).
- **AC34.8:** Given trạng thái tập kích `ACTIVE`, Then đặt báo `RAID_ACTIVE`. Given `WARNING`, Then đặt được.
- **AC34.9:** Given đang ở chế độ xây dựng, When giữ W 1 giây, Then vị trí tướng không đổi. Esc chỉ thoát chế độ, không mở menu tạm dừng.
- **AC34.10 (tay):** bóng xanh/đỏ và chữ lý do rõ ràng, kéo tường mượt.

### UC35: Tường và cổng tự nối (M17)

- **Mục tiêu:** tường trông liền mạch, có góc, chữ T. **Không làm:** tường cong, lính đứng trên tường.
- **File:** `core/base_grid.gd`, `core/gate.gd`, `scenes/camp/wall_view.gd`, `scenes/camp/base_view.gd`.
- **Liên kết:** `wall_links(cell)` trả mặt nạ bit: Bắc = 1, Đông = 2, Nam = 4, Tây = 8. Một ô tường liên kết với ô kề nếu ô kề là tường (gỗ hay đá đều được), hoặc là một ô của cổng và hướng nối trùng với trục dài của cổng (cổng chỉ nối ở hai đầu).
- **Hiển thị:** mỗi ô tường có một trụ (`*_post`) ở tâm ô và một nhánh (`*_arm`, dài 1 m từ tâm ra cạnh theo −Z, quay 0°/−90°/180°/90° cho Bắc/Đông/Nam/Tây) cho mỗi liên kết. Mỗi nhánh phải có ít nhất 2 thân gỗ (hoặc 2 khối đá) để một ô tường thẳng liên tục có ít nhất 4 thân. Ô lẻ (không liên kết) hiển thị trụ và hai nhánh ngang Đông–Tây để không giống một cây cọc. Nhánh dùng vật liệu của chính ô đó (hai bên khác vật liệu thì mỗi nửa một kiểu).
- **Cập nhật:** khi đặt hoặc phá một ô tường, hiển thị của ô đó và 4 ô kề cập nhật trong cùng khung hình.
- **Va chạm:** mỗi ô tường là một hộp 2×3×2 m (khớp lưới tìm đường); đổ nát thì tắt va chạm.
- **Cổng:** rộng 4 m theo trục dài, có hoạt họa `open` và `closed`. Hàm `should_open(allies_dist, enemies_dist)` đúng khi có ít nhất một quân ta trong 4 m và không có quái nào trong 4 m. Cổng chỉ bật hoặc tắt `CollisionShape3D` của chính nó, cổng đóng cản mọi người (tướng, lính, quái).
- **AC35.1:** `wall_links`: hàng ngang 3 ô cho đầu trái = 2, giữa = 10, đầu phải = 8. Góc chữ L ở (5,5) có tường ở (6,5) và (5,6) cho 6. Chữ T (Bắc, Đông, Tây) cho 11. Dấu cộng cho 15. Ô đơn lẻ cho 0.
- **AC35.2:** Given tường ở (2,5), cổng 2×1 xoay 0° ở (3,5)–(4,5), tường ở (3,4), Then `wall_links((2,5))` có bit Đông, `wall_links((3,4))` không có bit Nam.
- **AC35.3:** Given đặt tường mới cạnh hai tường cũ, Then danh sách ô cần vẽ lại gồm đúng ô mới và các ô kề đã có tường.
- **AC35.4:** `should_open`: quân ta ở 3 m, quái ở 3 m → sai. Quân ta ở 3 m, không quái → đúng. Quân ta ở 5 m, không quái → sai.
- **AC35.5:** Given cổng đóng, When tướng đi vào cổng 2 giây, Then không xuyên qua. Given cổng mở, Then đi qua được.
- **AC35.6 (tay):** vòng tường có góc và chữ T liền mạch, không trụ lẻ lộ ra, không khe hở lớn ở chỗ nối cổng.

### UC36: Vòng đời công trình trong màn chơi (M18)

- **Mục tiêu:** thấy rõ việc xây, nâng cấp, hỏng, sửa, phá. **Không làm:** di chuyển công trình, hoàn tác.
- **File:** `core/construction.gd`, `scenes/camp/base_view.gd`, `scenes/camp/building_node.gd`, `scenes/ui/building_panel.gd`.
- **Xây:** đặt xong thì hiện `construction_site.glb` co giãn theo diện tích, thanh tiến độ trên đầu, tiếng búa. Xong thì mô hình thật xuất hiện (phóng từ 0,2 lên 1 trong 0,2 giây), bụi, âm báo. Tường và cổng xong ngay.
- **Nâng cấp và sửa:** hiện lại giàn giáo mờ trong lúc thực hiện, công trình không hoạt động (theo Bản 3, QĐ6). Nhà chính đổi mô hình `town_hall_lv1..3`. Xưởng, tháp đổi mô hình theo cấp nếu có (`watchtower_lv1..3`), không có thì giữ mô hình và hiện số sao.
- **Hỏng:** thanh máu hiện khi máu dưới 100%. Máu về 0 thì thành đống đổ nát (`rubble.glb` co giãn theo diện tích): không cản đường, không hoạt động, vẫn chiếm ô. Nhà chính không thành đống đổ nát mà phát signal `town_hall_destroyed`.
- **Chọn và thao tác:** chuột trái lên công trình (khi không ở chế độ xây dựng và không mở bảng) thì viền sáng và hiện bảng: tên, cấp, máu, nút Nâng cấp (hiện giá và thiếu gì), Sửa (50% giá cấp hiện tại, làm tròn lên), Phá dỡ (hoàn 50% làm tròn xuống, cho phép vượt sức chứa). Nhà chính không có nút Phá dỡ.
- **AC36.1:** Given xưởng cưa đang xây 30 giây, When qua 15 giây, Then `progress` bằng 0,5.
- **AC36.2:** Given Nhà chính cấp 1 và đủ tài nguyên, When nâng lên cấp 2 rồi qua 60 giây, Then cấp 2, `max_hp` 2500, máu đầy.
- **AC36.3:** Given tường bị đánh về 0 máu, Then `ruined` đúng, không hoạt động, ô còn bị chiếm (không đặt đè được), và đi qua được trong lưới tìm đường.
- **AC36.4:** Given tường gỗ đổ nát và kho 3 gỗ, When sửa, Then máu đầy, `ruined` sai, trừ 3 gỗ (AC25.1 Bản 3).
- **AC36.5:** Given tháp canh cấp 2 đã trả 40 gỗ, 30 đá, 30 ván, 30 đá khối, When phá dỡ, Then kho nhận 20 gỗ, 15 đá, 15 ván, 15 đá khối.
- **AC36.6:** Given Nhà chính, When phá dỡ, Then bị từ chối. When máu về 0, Then phát `town_hall_destroyed`, không bị xóa.
- **AC36.7 (tay):** thấy rõ giàn giáo, tiến độ, hiệu ứng khi xong và khi sập.

### UC37: Tháp canh (M18)

- **Mục tiêu:** tháp thực sự phòng thủ theo cấp. **Không làm:** lính đứng trên tháp.
- **File:** `core/tower.gd`, `scenes/camp/tower_manager.gd`, `config/buildings.json`.
- **Luật:** tháp bắn quái gần nhất trong tầm, hòa thì chọn mã nhỏ hơn. Không có hệ (hệ số khắc 1,0). Mũi tên chỉ là hình ảnh, bay từ đỉnh tháp (dùng `arrow.glb`) và có âm bắn. Công trình đổ nát hoặc đang xây, nâng cấp thì không bắn.

| Cấp | Sát thương | Tầm (m) | Nhịp (giây) |
| --- | --- | --- | --- |
| 1 | 12 | 14 | 1,5 |
| 2 | 18 | 15 | 1,5 |
| 3 | 26 | 16 | 1,5 |

- **AC37.1:** Given quái 80 máu trong tầm tháp cấp 1, When bắn một lần, Then còn 68 (AC23.1 Bản 3).
- **AC37.2:** Given hai quái cách tháp bằng nhau, Then chọn quái có mã nhỏ hơn.
- **AC37.3:** Given quái cách 14,01 m với tháp cấp 1, Then không bắn. Cách 13,99 m thì bắn.
- **AC37.4:** Given tháp cấp 3, Then tầm 16 và sát thương 26.
- **AC37.5:** Given tháp đổ nát, Then không bắn.
- **AC37.6:** Given quái luôn trong tầm, When qua 5,9 giây, Then tháp bắn đúng 4 phát.

### UC38: Dân công: Tiều phu và Thợ mỏ (M18)

- **Mục tiêu:** dân công tự khai thác và mang về xưởng. **Không làm:** bị tấn công, chọn từng thợ, chia việc thủ công.
- **File:** `core/worker.gd`, `scenes/camp/worker_manager.gd`, `config/workers.json`.
- **Thuê:** tab Khai thác của cửa hàng. Tiều phu 30 vàng, thợ mỏ 35 vàng, mỗi loại tối đa 10. Dùng `woodcutter.glb` và `miner.glb`. Thuê được ngay (không cần xây trạm trung gian).
- **Máy trạng thái:** `IDLE → GO_NODE → WORK → GO_DROP → DROP → GO_NODE`.
  - **Chọn điểm:** điểm còn hàng gần **thợ** nhất, mỗi điểm tối đa 3 thợ. Thợ mỏ chọn đá hay quặng tùy loại nào trong kho đang ít hơn (hòa thì đá).
  - **WORK:** tiều phu 2,0 giây, thợ mỏ 2,5 giây cho mỗi lượt, mang 5 đơn vị (lượt cuối lấy phần còn lại). Cây rung lắc khi bị chặt, đá rung nhẹ khi bị đào. Thợ cầm công cụ vung theo nhịp. Mang trên vai mô hình `item_wood`, `item_stone`, `item_iron_ore`.
  - **Nơi giao:** tiều phu giao ở Xưởng cưa gần nhất, thợ mỏ giao ở Xưởng đá gần nhất; chưa có xưởng thì giao ở Nhà chính. Hàng vào thẳng kho (không phải hàng tạm). Kho đầy thì thợ đứng chờ, không mất hàng.
  - **Hết điểm:** điểm cạn thì cây đổ hoặc đá thu nhỏ rồi biến mất, tái sinh sau 15 giây. Không còn điểm nào thì thợ đợi ở nơi giao và thử lại mỗi 3 giây.
  - **Hoạt họa:** nhún khi đi, vung công cụ khi làm việc, quay đầu theo hướng đi (như UC30).
- **Ngoại lệ:** khi tập kích `ACTIVE` mọi thợ đứng yên. Số thợ được lưu (UC41).
- **AC38.1:** Given máy trạng thái thuần và đồng hồ ảo, Then chuyển đúng thứ tự `GO_NODE → WORK → GO_DROP → DROP`.
- **AC38.2:** Given cây 40 gỗ, When tiều phu chặt 8 lượt, Then kho nhận 40 gỗ và cây cạn.
- **AC38.3:** Given kho gỗ đầy (200), When thợ tới nơi giao, Then thợ chờ, kho giữ 200, thợ vẫn mang 5. When kho còn chỗ, Then thả hàng.
- **AC38.4:** Given 4 tiều phu và chỉ một cây gần nhất, Then 3 thợ vào cây đó, thợ thứ 4 sang cây khác.
- **AC38.5:** Given hai cây cách thợ 5 m và 10 m, Then thợ chọn cây 5 m.
- **AC38.6:** Given chưa có xưởng cưa, Then tiều phu giao ở Nhà chính. Given xây xưởng cưa, Then chuyển sang xưởng.
- **AC38.7:** Given đã có 10 tiều phu, When thuê thêm, Then từ chối, không trừ vàng.
- **AC38.8:** Given tập kích `ACTIVE`, When qua 5 giây, Then mọi thợ không di chuyển.
- **AC38.9 (tay):** thấy thợ đi, chặt, vác, giao hàng; cây đổ và mọc lại.

### UC39: Xưởng và rèn trong game (M19)

- **Mục tiêu:** dùng được chuỗi sản xuất và trang bị. **Không làm:** phân công thợ cho xưởng.
- **File:** `core/workshop.gd`, `core/equipment.gd`, `core/army.gd`, `core/unit_state.gd`, `scenes/camp/workshop_manager.gd`, `scenes/ui/workshop_panel.gd`, `config/workshop.json`, `config/equipment.json`.
- **Luồng chính:**
  - Tướng đứng trong 4 m tính từ mép công trình thì hiện gợi ý “Nhấn E”. E mở bảng, Esc đóng.
  - Xưởng cưa, xưởng đá, lò luyện: bảng sản xuất như UC21 Bản 3, mỗi công trình một hàng chờ riêng, tối đa 20, thanh tiến độ, nút xếp 1/5/tối đa, nút hủy.
  - Lò rèn: bảng vũ khí cho từng loại lính (bộ binh, cung thủ, kỵ binh). Xưởng giáp: bảng giáp. Mỗi dòng hiện cấp hiện tại, cấp kế, giá, còn thiếu gì.
  - Sản xuất chạy mỗi khung hình trừ khi: game tạm dừng, đợt tập kích `ACTIVE`, công trình đổ nát hoặc đang xây hoặc nâng cấp. Chạy cả khi tướng ở ngoài thành.
  - Trang bị áp dụng ngay cho lính đang có (máu đầy) và lính tuyển sau. `Army` giữ cấp vũ khí và giáp theo loại; sát thương và máu tối đa theo công thức mục 3.2 Bản 3.
- **AC39.1:** Given tướng cách mép xưởng 3,9 m, Then gợi ý hiện. Cách 4,1 m thì ẩn.
- **AC39.2:** Given xếp 5 ván, When đi qua `WorkshopManager` thêm 8 giây (xưởng cấp 1), Then có 2 ván.
- **AC39.3:** Given xưởng đổ nát, Then tiến độ không đổi. Sửa xong thì chạy tiếp, hàng chờ giữ nguyên (AC25.2 Bản 3).
- **AC39.4:** Given tập kích `ACTIVE` 30 giây, Then tiến độ xưởng không đổi. Hết đợt thì chạy tiếp.
- **AC39.5:** Given kho 10 thỏi sắt, 10 ván, vàng 50, lò rèn cấp 1, When rèn vũ khí cấp 1 cho bộ binh, Then trừ đúng, và bộ binh cấp 1 đánh quái hệ Bộ gây 11.
- **AC39.6:** Given giáp cấp 2, bộ binh cấp 2, Then mọi bộ binh hiện có và tuyển sau có máu tối đa 144.
- **AC39.7:** Given nút bị khóa vì thiếu, Then chữ hiện đúng thứ thiếu (ví dụ “Thiếu 10 ván”).
- **AC39.8:** Given lò rèn cấp 1, When nâng vũ khí lên cấp 2, Then từ chối, chữ “Cần Lò rèn cấp 2”.
- **AC39.9 (tay):** chuỗi chặt gỗ → ván → rèn vũ khí chạy mượt, bảng dễ hiểu.

### UC40: Đợt tập kích (M20)

- **Mục tiêu:** tạo áp lực phải phòng thủ. **Không làm:** trùm trong đợt, tập kích khi tướng ở ngoài thành.
- **File:** `core/raid.gd`, `core/raid_ai.gd`, `core/city_zone.gd`, `scenes/enemies/raid_director.gd`, `scenes/enemies/raider.gd`, `scenes/ui/raid_banner.gd`, `config/raids.json`.
- **Kích hoạt (cập nhật UC24 Bản 3, QĐ5):** mỗi lần tướng ra khỏi vùng thành rồi quay lại, nếu trong chuyến có hạ ít nhất 1 quái hoặc mở ít nhất 1 rương thì bộ đếm tăng 1. Đủ 3 và Nhà chính từ cấp 2 thì báo động (`WARNING`): đếm ngược 90 giây, chọn hướng tấn công (Bắc, Đông, Nam, Tây) bằng random có seed.
- **Trong `WARNING`:** banner trên đầu màn hình “Tập kích từ phía … còn … giây, Enter để bắt đầu ngay”, mũi tên chỉ hướng ở rìa màn hình (góc = hướng tấn công trừ góc xoay camera), vòng đỏ trên mặt đất ở điểm quái xuất hiện. Tướng phải ở trong vùng thành mở rộng 2 m (`CityZone.clamp`). Xây công trình, tuyển lính, xưởng đều hoạt động bình thường.
- **Trong `ACTIVE`:** quái xuất hiện cách mép lưới 12–18 m về phía tấn công, rải đều theo chiều ngang trong 30 m. Bảng quái theo đợt (số đợt 4 trở lên dùng chung hàng cuối): 8/0, 10/4, 14/8, 18/12 (cận chiến/đánh xa). Quái dùng chỉ số quái thường (cấp 1), không rơi vàng (QĐ7). Xây công trình, xưởng, thợ đều đứng yên (QĐ8, UC38).
- **AI quái (`raid_ai.decide`, cập nhật mỗi 0,5 giây):**
  1. Có quân ta (tướng, lính) trong 6 m thì đánh đơn vị gần nhất (hòa thì mã nhỏ hơn).
  2. Không có thì đi tới Nhà chính theo `find_path_breaking`.
  3. Nếu đường tới Nhà chính bị chặn hoàn toàn thì phá công trình nằm trên đường rẻ nhất: chi phí mỗi ô trống bằng 1, mỗi ô công trình bằng 1 + máu còn lại / 20. Cổng đóng tính như công trình (quái luôn thấy cổng đóng vì có quái trong 4 m). Công trình đổ nát đi qua được.
  4. Quái đánh xa tấn công tường, cổng, tháp trong tầm 9 m trước khi tới nơi.
  - Quái đánh công trình gây sát thương gốc, hệ số khắc 1,0. Tầm đo từ tâm quái đến mép footprint.
- **Thắng:** mọi quái của đợt gục. Thưởng `min(200, 50 × số thứ tự đợt)` vàng vào vàng giữ, số đợt tăng 1, bộ đếm về 0, hiện banner “Thắng”.
- **Thua:** Nhà chính hết máu (`town_hall_destroyed`) hoặc tướng gục. Mất 20% (làm tròn xuống) mỗi tài nguyên trong kho, không mất vàng. Quái biến mất. Số đợt giữ nguyên, bộ đếm về 0, hiện banner “Thất bại”.
- **Sau đợt (thắng hay thua):** tướng và lính đầy máu, công trình còn máu được sửa đầy miễn phí, công trình đổ nát vẫn đổ nát.
- **Ngoại lệ:** thoát giữa đợt thì tải lại ở trạng thái `WARNING` đếm ngược 90 giây. Enter chỉ có tác dụng ở trạng thái `WARNING`.
- **AC40.1:** Given Nhà chính cấp 2 và bộ đếm 2, When tướng về thành sau chuyến có hạ quái, Then `WARNING`, đếm ngược 90, hướng thuộc {Bắc, Đông, Nam, Tây} (AC24.1).
- **AC40.2:** Given chuyến ra ngoài không hạ quái, không mở rương, Then bộ đếm không đổi (AC24.2).
- **AC40.3:** Given cùng seed, Then cùng hướng tấn công và cùng danh sách điểm xuất hiện (AC24.4).
- **AC40.4:** `composition` trả (8,0), (10,4), (14,8), (18,12) cho đợt 1–4 và (18,12) cho đợt 9.
- **AC40.5:** Given hướng Bắc, 12 quái, Then mọi điểm có z từ −38 đến −32, x từ −15 đến 15, số điểm bằng 12.
- **AC40.6:** `reward`: đợt 1 → 50, đợt 3 → 150, đợt 4 → 200, đợt 9 → 200.
- **AC40.7:** Given kho 101 gỗ, When thua, Then còn 81. Vàng giữ không đổi (AC24.3).
- **AC40.8:** Given vòng tường đều quanh Nhà chính, có một ô tường gỗ (chi phí 16), phần còn lại tường đá (chi phí 46) và một cổng gỗ (chi phí 41), Then `find_path_breaking` chọn ô tường gỗ.
- **AC40.9:** Given vòng như AC40.8 nhưng không còn ô tường gỗ, Then chọn cổng gỗ.
- **AC40.10:** Given lính ta trong 6 m, Then quái chọn đánh lính (không chọn công trình). Given không có quân ta, Then quái đi tới Nhà chính.
- **AC40.11:** Given tướng ở (50, 0, 0) trong lúc tập kích, Then `clamp` đưa về (22, 0, 0).
- **AC40.12:** Given `WARNING`, When Enter, Then `ACTIVE` ngay. Given `IDLE` hoặc `ACTIVE`, When Enter, Then không đổi.
- **AC40.13:** Given hết đợt, Then công trình còn máu đầy, công trình đổ nát vẫn đổ nát.
- **AC40.14:** Given thoát trong `ACTIVE` rồi tải, Then `WARNING` với đếm ngược 90 giây.
- **AC40.15 (tay):** trận 30 lính, 8 tháp, 30 quái đạt 60 FPS.

### UC41: Lưu và tải bản đầy đủ (M21)

- **Mục tiêu:** lưu đủ thành, thợ, xưởng, trang bị, giờ trong ngày. **Không làm:** nhiều ô lưu, lưu đám mây.
- **File:** `core/save_data.gd`, `core/game_state.gd`, `scenes/map/world.gd`.
- **Dữ liệu:** giữ `version: 2` như Bản 3. Trường **bắt buộc** như Bản 3 (thiếu thì báo lỗi như UC13). Trường **tùy chọn** thêm vào, thiếu thì dùng mặc định, không báo lỗi:

| Trường tùy chọn | Mặc định |
| --- | --- |
| `workers` (`woodcutter`, `miner`) | 0 và 0 |
| `time_of_day` | 0,35 |
| `tutorial_step` | 0 |
| `buildings[].hp` | máu tối đa của cấp |
| `buildings[].recipe` | công thức mặc định của loại công trình |

- **Tự lưu:** như Bản 3, thêm: thuê thợ. Các lần lưu cách nhau dưới 1 giây thì gộp thành một.
- **Khi tải:** dựng lại công trình ngay (không hiệu ứng xây), máu, hàng chờ, thợ, trang bị, kho, giờ trong ngày. Tướng và quân ở trong thành.
- **AC41.1:** Given trạng thái có 3 tường, xưởng cưa có hàng chờ 3 và tiến độ 1,5 giây, 4 tiều phu, vũ khí bộ binh cấp 2, When `to_dict` rồi `from_dict` rồi `to_dict`, Then hai kết quả giống hệt nhau.
- **AC41.2:** Given file thiếu `workers`, Then tải thành công với 0 thợ. Given file thiếu `gold`, Then báo lỗi và giữ nguyên file.
- **AC41.3:** Given ba lần lưu trong 0,5 giây (đồng hồ ảo), Then chỉ ghi file một lần.
- **AC41.4:** Given file chứa chữ rác, Then không crash, file không đổi (AC13.2).
- **AC41.5:** Given về thành, thoát rồi tiếp tục, Then kho và công trình giữ nguyên.

### UC42: Menu, tạm dừng, thắng thua nối vào màn chơi (M21)

- **Mục tiêu:** trả phần Bản 2 chưa nối vào scene (UC01, UC12, UC14, UC16). **Không làm:** màn cài đặt.
- **File:** `scenes/ui/main_menu.gd`, `scenes/ui/pause_menu.gd`, `scenes/map/world.gd`.
- **Luồng chính:**
  - Scene khởi đầu là menu: Chơi mới, Tiếp tục, Thoát; xác nhận khi Chơi mới đè file lưu (UC01).
  - Esc mở bảng Tiếp tục / Về menu / Thoát. Còn vàng hoặc tài nguyên tạm thì Về menu và Thoát phải hỏi xác nhận (UC16). Esc trong chế độ xây dựng chỉ thoát chế độ.
  - Tạm dừng đứng mọi thứ: chuyển động, đồng hồ trận, ngày đêm, xưởng, thợ, tập kích, mọc lại cây, hạt.
  - Tướng gục: hiện “Thất bại” 3 giây, đưa tướng và quân về thành đầy máu, quái hồi (UC12). Tướng và trùm cùng gục trong một khung hình thì tính là thua.
  - Hạ trùm: `boss_killed()` rồi màn Chiến thắng với Chơi tiếp và Về menu (UC14). 500 vàng chỉ cộng một lần.
- **AC42.1:** Given `get_tree().paused`, When qua 5 giây, Then `t` ngày đêm, tiến độ xưởng, bộ đếm tập kích và thợ đều không đổi.
- **AC42.2:** Given máu tướng về 0, Then trong 0,1 giây có signal `defeated`, vàng tạm bằng 0, tướng ở trong vùng thành với máu đầy.
- **AC42.3:** Given hạ trùm hai lần liên tiếp, Then `victory` phát một lần và 500 vàng cộng một lần.
- **AC42.4:** Given đang ở chế độ xây dựng, When nhấn Esc, Then thoát chế độ xây dựng và không tạm dừng.
- **AC42.5:** Given có file lưu 350 vàng, When Tiếp tục, Then 350 vàng giữ, 0 vàng tạm (AC01.2).

### UC43: Hướng dẫn mở đầu (M21)

- **Mục tiêu:** người mới biết làm gì tiếp theo. **Không làm:** đoạn phim, khóa tính năng.
- **File:** `core/objectives.gd`, `scenes/ui/objective_panel.gd`.
- **Luồng chính:** bảng mục tiêu ở góc phải trên, hiện bước hiện tại. Các bước theo thứ tự:
  1. Mở cửa hàng và thuê một tiều phu.
  2. Có ít nhất 60 gỗ trong kho và xây xưởng cưa.
  3. Xây một đoạn tường dài ít nhất 6 ô và một cổng.
  4. Xây một tháp canh.
  5. Nhấn 1 và hạ một quái ở bãi 1.
  6. Mang vàng về thành và tuyển thêm lính.
  7. Chuẩn bị tập kích (hiện khi bộ đếm đạt 2).
  8. Hạ trùm.
- **Ngoại lệ:** khi vào một bước, kiểm tra điều kiện hiện tại: nếu đã thỏa thì hoàn thành ngay. Bước hoàn thành có âm báo. Bước được lưu (UC41).
- **AC43.1:** Given sự kiện của bước 3 xảy ra khi đang ở bước 1, Then bước vẫn là 1.
- **AC43.2:** Given đã có 6 ô tường và 1 cổng, When vào bước 3, Then hoàn thành ngay và sang bước 4.
- **AC43.3:** Given lưu ở bước 5 rồi tải, Then vẫn ở bước 5.
- **AC43.4 (tay):** người mới chơi xây được thành và giữ được tập kích đầu tiên mà không cần ai giải thích.

## 7. Dữ liệu, mô hình và âm thanh

### 7.1 `config/world.json` mặc định (chỉnh nếu AC29.5 hoặc AC28.3 không đạt)

```json
{
  "seed": 20261223,
  "map": {"x_min": -140, "x_max": 140, "z_min": -160, "z_max": 60, "border": 10},
  "city": {"half_size": 20},
  "camps": {
    "camp_1": {"center": [0, -48]},
    "camp_2": {"center": [-50, -75]},
    "camp_3": {"center": [50, -85]},
    "boss_lair": {"center": [0, -120], "plateau_height": 3, "plateau_radius": 16, "ramp": 14}
  },
  "chests": {"chest_1": [-30, -40], "chest_2": [65, -60]},
  "lakes": [
    {"center": [-75, -30], "radius": 18, "depth": 2.5},
    {"center": [80, -110], "radius": 14, "depth": 2.5}
  ],
  "paths": [
    [[0, -20], [0, -45]],
    [[0, -48], [-25, -62], [-50, -75]],
    [[0, -48], [25, -68], [50, -85]],
    [[0, -48], [0, -90], [0, -120]]
  ],
  "scatter": {"tree_forest": 0.9, "tree_open": 0.15, "rock": 0.1, "rock_hills": 0.5, "grass": 8.0}
}
```

### 7.2 Mô hình cần bổ sung (do chủ dự án cung cấp, chưa có thì AI dùng mesh sinh bằng code)

| File (`assets/models/`) | Dùng cho |
| --- | --- |
| `deco_grass`, `deco_flowers`, `deco_bush` | Cỏ, hoa, bụi (UC32) |
| `deco_log`, `deco_stump` | Thân cây đổ, gốc cây |
| `tree_pine`, `tree_dead` | Biến thể cây; cây chết ở bãi 3 và hang trùm |
| `rock_big` | Đá lớn ở vùng đồi đá |
| `wall_wood_arm`, `wall_stone_arm` (cập nhật) | Mỗi nhánh có ít nhất 2 thân gỗ hoặc 2 khối đá (UC35) |
| `gate_wood`, `gate_stone` (cập nhật) | Hoạt họa `open`, `closed`; không kèm va chạm |

### 7.3 Âm thanh (`assets/audio/`, tùy chọn)

`step_grass`, `step_dirt`, `step_rock`, `splash`, `hammer`, `chop`, `mine`, `gate_open`, `gate_close`, `collapse`, `ambient_wind`, `ambient_birds`, `ambient_crickets`, `music_day`, `music_night`. Chưa có file thì tổng hợp bằng code hoặc bỏ qua, không được lỗi.

## 8. Công cụ đo hiệu năng

- Lớp phủ F3 (`scenes/dev/perf_overlay.gd`) hiện: FPS, số draw call (`RENDER_TOTAL_DRAW_CALLS_IN_FRAME`), số đối tượng, số hạt, số instance trang trí.
- `docs/performance.md` ghi: cấu hình máy, số đo trước và sau mỗi mốc M16, M18, M20, các lần giảm chất lượng đã áp dụng.

## 9. Thứ tự gợi ý khi giao cho Gemini

1. **M14 (UC28)** phải xong trước vì mọi mốc sau dựa vào cấu trúc mới.
2. **M15 → M16** cho thế giới đẹp ngay (thay đổi cảm nhận nhiều nhất).
3. **M17 → M18 → M19** hoàn thiện việc xây và sản xuất.
4. **M20** tập kích, **M21** hoàn thiện vòng chơi.

Cuối mỗi mốc: chạy toàn bộ test, ghi FPS vào `docs/performance.md`, rồi bạn đọc diff, chơi thử và commit. Khi mốc đã xong thì cập nhật bảng “Thay đổi” ở mục 2 cho khớp với những gì đã làm.
