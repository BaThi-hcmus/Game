# Báo Cáo Đánh Giá & Kế Hoạch Refactor Ải Đầm Lầy (Visual Art Audit v3)

**Ngày kiểm tra:** 2026-12-29  
**Cách kiểm tra:** Chạy trực tiếp Godot 4.3 (`GL Compatibility`, `Mesa Intel UHD Graphics 620`) trên `res://scenes/map/world.tscn`, di chuyển Tướng vào vùng Đầm Lầy (`SwampTerrain.WORLD_CENTER (180, 0, 75)`) và chụp 4 góc thực tế:
- Toàn cảnh đầm lầy (`cam_dist = 105m` tại `(180, 0, 55)`)
- Trung tâm đầm lầy & Gò Thợ Rèn (`cam_dist = 62m` tại `(180, 0, 75)`)
- Cầu & Bến thuyền phía Bắc đầm (`cam_dist = 52m` tại `(180, 0, -25)`)
- Cận cảnh mặt nước, cá sấu & thảm thực vật (`cam_dist = 30m` tại `(165, 0, 72)`)

**Ảnh mẫu đối chiếu trong `refs/`:**
- [swamp.webp](file:///home/ba-thi/Documents/Game/refs/swamp.webp) — Đầm lầy ngập nước quy mô lớn, mặt nước rộng phản chiếu bầu trời xen vùng nước đục có mảng rong rêu/bèo nổi loang lổ tự nhiên, nhiều hòn đảo nổi ở giữa và ven bờ với cây cối um tùm nhiều tầng lá, cỏ xanh ven bờ chuyển tiếp mềm xuống nước.

---

## 1. Tổng Quan Nhanh (Hiện Trạng So Với `refs/swamp.webp`)

Qua ảnh chụp thực tế trong game, ải Đầm Lầy hiện tại **chưa đạt chất lượng thị giác** và **lệch rất xa** so với không khí của `refs/swamp.webp`:
- **Lộ lưới ô vuông 3×3m cực kỳ thô:** Gò Thợ Rèn ở giữa đầm và các vũng nước cắt thành các bậc thang hình chữ nhật/chữ L sắc cạnh.
- **Mặt nước giả tạo, thiếu rong rêu & phản chiếu:** `SwampWaterMesh` vẫn đang dùng `StandardMaterial3D` màu xanh phẳng `#2f4438` với hoa văn `sin/cos` `64×64` cũ (trong khi hồ/sông ngoài thành đã lên `water_medieval.gdshader`), không có độ đục nâu-rêu, không có mảng rong rêu/bèo nổi, không phản chiếu bầu trời.
- **Quy mô đầm lầy quá chật hẹp:** Đầm lầy chỉ là bồn trũng bán kính `~52m` ép sát mép phải bản đồ (`x_max = 280`), không tạo được cảm giác mênh mông của một vùng đầm ngập nước lớn.
- **Cảnh quan rời rạc, trơ trụi:** Giữa đầm chỉ có 1 gò đất phẳng trơ trọi, vài cây chết khô (`dead_tree.glb`), cụm tre (`bamboo_cluster.glb`) đứng thưa như cắm tăm, và vách đá phía Đông lộ khối đa giác tam giác sáng-tối gắt.
- **Sương mù quá dày:** `fog_density = 0.012` phủ màn xanh xám đặc lên toàn bộ tiền cảnh, làm cảnh bị đục và mất chiều sâu tương phản.

---

## 2. Đối Chiếu Chi Tiết Từng Hạng Mục Với `refs/swamp.webp`

### 2.1. Quy mô Đầm lầy & Mở rộng Bản đồ
*Tham chiếu: `refs/swamp.webp`, `config/world.json`, `core/terrain_gen.gd`, `core/swamp_terrain.gd`*

- **Hiện trạng trong game:**
  - Bản đồ chính giới hạn trong `x ∈ [-200, 280], z ∈ [-220, 220]` (`480 × 440 m` trong [world.json](file:///home/ba-thi/Documents/Game/config/world.json#L3)).
  - Đầm lầy nằm tại `WORLD_CENTER (180, 0, 75)` với bán kính hiệu dụng `swamp_eff_d < 52.0` trong [terrain_gen.gd](file:///home/ba-thi/Documents/Game/core/terrain_gen.gd#L209) — tức đường kính chỉ ~100 m, sát dãy núi biên phía Đông (`x = 280`) và phía Nam (`z = 220`).
- **Cần sửa theo `refs/swamp.webp`:**
  - Mở rộng biên bản đồ về phía Đông và phía Nam trong `config/world.json` (gợi ý: `x_max` từ `280` → `420` hoặc `440`, `z_max` từ `220` → `300`), đồng bộ `map_bounds` cho `TerrainView` và shader.
  - Dời tâm đầm lầy ra xa hơn (ví dụ `WORLD_CENTER ~(260, 0, 105)`) và tăng quy mô vùng đầm lên **bán kính `110–135 m`** (gấp ~2.5 lần hiện tại) để mặt nước mở rộng trải dài thành kênh rạch bao quanh nhiều hòn đảo, đúng chất đầm lầy mênh mông trong `refs/swamp.webp`.

### 2.2. Lưới địa hình, Đường bờ & Các vũng nước
*Tham chiếu: `refs/swamp.webp`, `scenes/map/terrain_view.gd`, `core/terrain_gen.gd`*

- **Hiện trạng trong game:**
  - Ở ảnh chụp cận cảnh và trung cảnh, Gò Thợ Rèn và mép nước đầm lầy lộ rõ **răng cưa ô vuông `3m × 3m`**.
  - Nguyên nhân trực tiếp nằm ở [terrain_view.gd](file:///home/ba-thi/Documents/Game/scenes/map/terrain_view.gd#L541-L543): biến `in_swamp` đang **tắt subdivision bờ nước** (`if (not in_swamp) and ...`), khiến lưới trong đầm giữ nguyên bước `3m` thô cứng.
  - Ngoài ra, công thức `var target_swamp_h := -0.65 if pool_n < -0.25 else -0.15` trong [terrain_gen.gd](file:///home/ba-thi/Documents/Game/core/terrain_gen.gd#L216) nhảy bậc đột ngột giữa `-0.15` và `-0.65`, tạo các vệt nước hình chữ L góc cạnh.
- **Cần sửa:**
  - Bỏ điều kiện loại trừ `not in_swamp` khi chia nhỏ lưới giao tuyến `WATER_Y`, để bờ các đảo và bờ đầm lầy được làm mượt như hồ/sông ngoài thành.
  - Thay hàm nhảy bậc `pool_n < -0.25` bằng chuyển tiếp `smoothstep` liên tục (ví dụ độ sâu lòng đầm biến thiên mượt từ bờ nông `0.0m` xuống `-0.35m` vùng bùn ngập và `-1.2m` ở kênh nước sâu) để đường bờ cong hữu cơ tự nhiên.

### 2.3. Mặt nước đầm lầy, Độ đục & Thảm rong rêu / bèo nổi
*Tham chiếu: `refs/swamp.webp`, `scenes/map/terrain_view.gd`, `assets/shaders/water_medieval.gdshader`*

- **Hiện trạng trong game:**
  - [terrain_view.gd](file:///home/ba-thi/Documents/Game/scenes/map/terrain_view.gd#L820-L833) vẫn dựng `SwampWaterMesh` bằng `StandardMaterial3D` đơn sắc `#2f4438` với texture `64×64` tính `sin/cos` lặp lại.
  - Nhìn trong game giống mặt nhựa xanh xám phẳng lì, hoàn toàn không có rong rêu hay độ sâu.
- **Cần sửa theo `refs/swamp.webp`:**
  - Nâng cấp `SwampWaterMesh` lên shader chuyên biệt (hoặc mở rộng `water_medieval.gdshader` có cờ `is_swamp`) vẫn giữ nguyên tên node `"SwampWaterMesh"` để tương thích hợp đồng hệ thống:
    1. **Hai sắc thái nước rõ rệt:** Vùng nước sâu thoáng rộng mang tông **xanh lam-xám đục phản chiếu bầu trời** (tăng Fresnel sky sheen), còn vùng nước nông quanh đảo/bờ chuyển sang **nâu-rêu đục** (bùn phù sa lơ lửng).
    2. **Lớp rong rêu & bèo tấm nổi (Algae / Duckweed Mats):** Pha trộn theo noise đa tầng (`macro ~14m` + `mid ~3.5m` + `fine ~0.6m`) tập trung dày hơn ở vùng nước nông (`depth < 0.45`) và rìa đảo — tạo thành các mảng xanh rêu non (`#5e7a34`, `#718738`) xen xanh úa (`#7b843b`) nổi trên mặt nước đục tối (`#1f2c33`), giống hệt tiền cảnh của `refs/swamp.webp`.
    3. **Bóng phản chiếu mềm:** Bổ sung phản chiếu bóng cây/trời theo góc nhìn (`Fresnel`) và gợn sóng rất nhẹ trên vùng nước thoáng (không dùng hoa văn `sin/cos` lưới).

### 2.4. Hệ thống Hòn Đảo Nổi & Cây Cối Um Tùm
*Tham chiếu: `refs/swamp.webp`, `scenes/stages/swamp/swamp_region.gd`, `scenes/map/prop_scatter_manager.gd`*

- **Hiện trạng trong game:**
  - Giữa đầm chỉ có duy nhất 1 gò đất nhỏ (`MOUND` bán kính `9m`), bề mặt trơ trụi.
  - Rừng tre (`bamboo_cluster.glb`) mọc thẳng đứng thưa thớt ở phía Tây; vài cây khô (`dead_tree.glb`) đứng lẻ loi giữa bùn; các bụi lau sậy (`reed_clump.glb`) rải thưa thớt như cắm tăm.
- **Cần sửa theo `refs/swamp.webp`:**
  - **Tạo quần đảo đầm lầy (5–8 đảo lớn nhỏ):**
    - Giữ **Đảo Trung Tâm** (nơi Thợ rèn đứng) nhưng nắn dáng hữu cơ bất đối xứng, có thảm cỏ xanh rêu và cụm cây bụi rìa đảo.
    - Thêm **các đảo phụ nhỏ & gò đất nổi** rải khắp lòng đầm (đảo rừng rậm che tầm nhìn thay/bổ trợ vùng ẩn nấp, đảo đá rêu, dải cồn cỏ nổi sát mặt nước như phần giữa-phải của `refs/swamp.webp`).
  - **Phủ cây cối um tùm nhiều tầng trên đảo & ven đầm:**
    - Bổ sung model cây tán rộng rậm rạp (cây đầm lầy/cây rậm tán xanh đậm `#2c4424`, `#3a552b`) kết hợp bụi cây thấp và thảm cỏ rậm mọc thành **cụm dày đặc** phủ kín các đảo, thay thế cảm giác trơ trụi của `dead_tree.glb` (chỉ giữ lại số ít cây khô làm điểm nhấn).
    - Gom `reed_clump` và cỏ ven bờ thành **vành đai lau sậy dày** ôm sát chân các đảo và mép nước, tạo đường chuyển tiếp mềm giữa đất đảo và mặt nước rong rêu.
    - Cải thiện cụm `bamboo_cluster`: tăng mật độ lõi cụm, thêm bụi thấp dưới gốc để không bị trơ thân tre.

### 2.5. Vách đá Đông, Khí quyển Sương mù & Chi tiết Lộn xộn Khác
*Tham chiếu: `refs/swamp.webp`, `scenes/stages/swamp/swamp_region.gd`*

1. **Vách đá phía Đông (`swamp_overview.png` bên phải):**
   - Khối đồi/vách đá hiện lộ tam giác lưới phẳng sáng-tối rất thô. Cần làm mượt lưới đồi đá hoặc thay bằng cụm đá rêu phân tầng (`cliff_layered`) + phủ cây bụi xanh trên đỉnh để hòa vào cảnh rừng đầm lầy.
2. **Sương mù đầm lầy quá đặc (`swamp_region.gd:488`):**
   - `fog_density = 0.012` và `ambient_light_color = #5d7468` đang làm cả khung hình bị phủ màn sương xám đục mờ mịt.
   - Trong `refs/swamp.webp`, tiền cảnh và trung cảnh **rất trong trẻo**, màu xanh của rêu/cỏ/tán cây và màu nước đậm tách bạch rõ; sương chỉ nhẹ ở dải rừng chân trời xa. Cần giảm `fog_density` xuống khoảng `0.0028–0.0040`, đổi màu fog sang xanh lam-xám dịu (`#7b8e94`) và tăng nhẹ tương phản ánh nắng dịu để tiền cảnh sắc nét hơn.
3. **Đạo cụ & UI:**
   - Sửa lại đống xác thú (`carcass_pile.glb`) tránh trắng bệch lạc tông; làm cầu gỗ/bến thuyền (`dock_platform`) chắc chắn, đồng bộ tông gỗ ẩm trung cổ.
   - Sửa lỗi font hiển thị ô vuông hex Unicode trên thanh trạng thái đầm lầy (`[hex] Im lặng chết chóc...` trong `swamp_closeup.png`).

---

## 3. Kế Hoạch Refactor Ải Đầm Lầy (Roadmap P0 → P2)

| Ưu tiên | Hạng mục | File liên quan | Việc cần làm cụ thể & Tiêu chí đạt |
|---|---|---|---|
| **P0** | **Mở rộng Map & Quy mô Đầm lầy** | `config/world.json`, `core/terrain_gen.gd`, `core/swamp_terrain.gd`, `scenes/map/terrain_view.gd` | Mở rộng `x_max` (lên ~`420`) và `z_max` (lên ~`300`), dời `WORLD_CENTER` và tăng bán kính bồn đầm lầy lên `~115–135m` với nhiều kênh nước và 5–8 hòn đảo lớn nhỏ. Cập nhật `SwampTerrain` & `StrategicMap` khớp tọa độ mới. |
| **P0** | **Xóa bậc thang 3×3m & Làm mượt lòng đầm** | `scenes/map/terrain_view.gd`, `core/terrain_gen.gd` | Bỏ `not in_swamp` ở bước chia nhỏ lưới bờ nước (`terrain_view.gd:541`); thay nhảy bậc `pool_n < -0.25` bằng `smoothstep` độ sâu liên tục để bờ đảo và bờ đầm cong mềm hoàn toàn. |
| **P0** | **Shader Mặt nước đầm lầy đục + Rong rêu** | `scenes/map/terrain_view.gd`, `assets/shaders/water_medieval.gdshader` (hoặc `swamp_water.gdshader`) | Thay `StandardMaterial3D` `sin/cos` 64×64 của `SwampWaterMesh` bằng shader dùng `depth_map` + Fresnel phản chiếu bầu trời + **lớp rong rêu/bèo tấm nổi** tập trung ở vùng nông và ven đảo như `refs/swamp.webp`. |
| **P1** | **Phủ rừng cây um tùm lên các Đảo & Ven bờ** | `scenes/stages/swamp/swamp_region.gd`, `scenes/map/prop_scatter_manager.gd`, `public/game_models/...` | Đặt cụm cây tán rộng rậm rạp nhiều tầng, bụi cây thấp và thảm cỏ/lau sậy dày ôm sát mép các đảo; giảm `dead_tree` đơn lẻ; xử lý lại khối đá Đông hết lộ tam giác low-poly. |
| **P1** | **Chỉnh Sương mù, Ánh sáng & Sửa lỗi UI** | `scenes/stages/swamp/swamp_region.gd` | Giảm `fog_density` (`0.012` → `~0.0032`) cho tiền cảnh trong trẻo có chiều sâu; bỏ emoji lỗi ô vuông trên banner trạng thái đầm lầy; giữ nguyên `./run_tests_strict.sh` pass 100% và FPS ổn định trên `GL Compatibility`. |

---

## 4. Ràng Buộc Kiểm Thử Khi Triển Khai

- Giữ nguyên node `SwampWaterMesh` (tên node) và `WorldEnvironment` để không phá vỡ các bài test tích hợp hiện có.
- Đảm bảo toàn bộ logic gameplay (tốc độ bùn `MUD`, ẩn nấp `BAMBOO`, khoảng cách cầu/bến thuyền/gò thợ rèn/đập gỗ/xác thú, AI cá sấu) được cập nhật đồng bộ nếu dời `WORLD_CENTER` hoặc mở rộng vùng đầm.
- Sau mỗi bước refactor phải chụp lại ảnh đúng 4 góc đầm lầy để đối chiếu với `refs/swamp.webp` và chạy `./run_tests_strict.sh` đạt 100% pass, `0 SCRIPT ERROR`.
