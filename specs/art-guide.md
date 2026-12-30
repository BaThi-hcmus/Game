# ART_GUIDE: Đặc Tả Refactor Đồ Họa Trung Cổ (Godot 4.3 · `gl_compatibility`)

Tài liệu này là đặc tả kỹ thuật chi tiết từng bước để coding agent nâng cấp toàn bộ phần hiển thị 3D của dự án **Army Adventure** theo phong cách trung cổ trầm thực tế của 4 ảnh mẫu trong thư mục `refs/`.

Cách dùng:
- Có thể giao cho agent chạy tuần tự từng mục (**Prompt 0** → **Bước 1** → ... → **Bước 6**), mỗi lần kèm mục **Luật chung & Ràng buộc Kiến trúc**, sau mỗi bước chạy **Prompt rà soát**.
- Các con số trong tài liệu là mốc khởi đầu đã cân chỉnh theo hệ tọa độ thực của dự án (`1 ô BaseGrid = 2×2m`, `1 Plot = 20×20m`, map `-200..280 × -220..220m`); cần tinh chỉnh thêm bằng mắt khi so với ảnh trong `refs/`.

---

## Danh mục ảnh tham chiếu trong `refs/` (Đã chuẩn hóa tên file)

| File ảnh | Nội dung & Vai trò tham chiếu chính |
|---|---|
| `refs/cong_go.png` | **Chuẩn tông màu ban ngày chủ đạo (Xanh rêu trầm pha cỏ úa)**, góc camera sa bàn trung cảnh, hàng rào cọc gỗ so le, cổng gỗ mái dốc có 2 tháp canh gỗ kẹp hai bên, nhà tầng đá + khung gỗ trát vữa mái sẫm, đường đất mòn và vách đá. |
| `refs/ngay_toan_canh.png` | **Chuẩn bố cục đại cảnh & địa hình**: thành nằm trên cao nguyên vách đá phân tầng ngang, rừng thông nhiều tầng mọc dày thành cụm, hồ nước bờ cong tự nhiên (mép nông nhạt, giữa sâu sẫm), ruộng luống ngoài thành, sân đất trơ quanh công trình. *(Lưu ý: Không lấy màu cỏ cam mùa thu của ảnh này; màu cỏ ban ngày lấy theo `refs/cong_go.png`).* |
| `refs/dem_trai_linh.png` | **Chuẩn ánh sáng ban đêm tĩnh & doanh trại**: nền đêm xanh xám lạnh vẫn đọc rõ địa hình/lều/lính, hàng chục đống lửa trại & đuốc tỏa vùng sáng cam ấm lên mặt đất và mặt bên vải lều, hồ nước đêm xanh đen sâu. |
| `refs/dem_tran_danh.png` | **Chuẩn ban đêm chiến trường**: tương phản giữa trăng xanh lạnh trên gờ vách đá/bãi cỏ với các đốm lửa cháy, đuốc và mưa tên lửa ấm rực trên chiến trường. |
| `refs/hien_tai.png` | Ảnh chụp hiện trạng game trước khi refactor (để đối chiếu mức độ cải thiện qua từng bước). |

---

## Luật chung & Ràng buộc Kiến trúc (BẮT BUỘC tuân thủ ở mọi bước)

```text
Tuân thủ tuyệt đối specs/art-guide.md. Dự án dùng Godot 4.3, GDScript, renderer gl_compatibility, hướng tới mobile & GPU tích hợp (Intel UHD 620).

1. Đọc kỹ ảnh mẫu liên quan trong refs/ trước khi viết code. Không mở được ảnh thì báo ngay, tuyệt đối không đoán nội dung ảnh.
2. CHỈ SỬA TẦNG HIỂN THỊ:
   - Không thay đổi luật gameplay, máu/sát thương, AI tìm đường, lưới xây dựng (BaseGrid), mở rộng đất (TerritorySystem), va chạm vật lý, hay định dạng lưu file JSON (SaveData).
   - Giữ nguyên các hàm toán học lõi của core/terrain_gen.gd (height_at, quantized_height_at, walkable_height_at, surface_at) và core/day_night.gd (sun_elevation_deg, light_energy, night_factor, CYCLE_SECONDS = 600.0).
   - Giữ nguyên kiến trúc 0 StaticBody3D trên địa hình (nhân vật bám mặt đất qua RAM TerrainGen).
3. KHÔNG HARDCODE THÔNG SỐ HÌNH ẢNH:
   - Toàn bộ bảng màu, góc camera/FOV/zoom, góc và năng lượng nắng/trăng, thông số fog, tốc độ chu kỳ ngày đêm, mật độ rải đồ vật phải đặt trong Resource: core/art_theme_resource.gd (lưu instance mặc định tại config/medieval_art_theme.tres) có @export để chỉnh trực tiếp trên Inspector.
4. LƯU Ý ĐẶC THÙ CỦA PROJECT HIỆN TẠI:
   - Renderer đang khóa ở gl_compatibility: KHÔNG phụ thuộc Volumetric Fog hay full-screen HDR Glow nặng; ưu tiên nướng độ bão hòa trầm vào bảng màu/shader, dùng depth fog cơ bản và quầng sáng giả (decal/quad cộng màu) cho nguồn lửa.
   - Toàn bộ model .glb hiện có trong assets/models/ được sinh từ khối hộp KHÔNG CÓ tọa độ UV (TEXCOORD_0): mọi shader vật liệu cho tường, nhà, vách đá bắt buộc dùng tọa độ World-space hoặc Local Triplanar (POSITION + NORMAL), không đọc UV mặc định của mesh.
   - Tương thích vùng Đầm lầy (scenes/stages/swamp/swamp_region.gd): Node WorldEnvironment phải giữ đúng tên "WorldEnvironment", TerrainView phải giữ nguyên node "SwampWaterMesh" (StandardMaterial3D màu #2f4438, opaque, cuộn UV 0.02/s) để không làm hỏng màn chơi đầm lầy.
5. KIỂM THỬ & BÁO CÁO SAU MỖI BƯỚC:
   - Chạy bộ test nghiêm ngặt: ./run_tests_strict.sh (phải đạt 100% pass và 0 SCRIPT ERROR). Chỉ được sửa đúng các dòng assert hiển thị cũ trong test khi bước đó cho phép rõ.
   - Báo cáo số liệu trước và sau khi sửa: FPS, Draw Calls (RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Số tam giác (RENDER_TOTAL_PRIMITIVES_IN_FRAME).
   - Giải thích ngắn gọn các thay đổi và cập nhật vào file ARCHITECTURE.md ở thư mục gốc dự án.
   - Trung thực về thị giác: Không tự nhận là "đã giống hệt ảnh mẫu". Luôn nêu rõ những điểm nào đã đạt và điểm nào còn khác biệt so với ảnh trong refs/.
```

---

## Bảng màu chuẩn (Theo tông Xanh rêu trầm của `refs/cong_go.png` & Đêm của `refs/dem_*`)

| Thành phần | Mã màu Hex chuẩn | Ghi chú sử dụng |
|---|---|---|
| **Cỏ xanh rêu chủ đạo (Ngày)** | `#556035` / `#5f6b35` | Màu nền chủ đạo, độ bão hòa thấp, tuyệt đối tránh xanh lá tươi neon |
| **Cỏ khô / Cỏ úa pha trộn** | `#7a6a32` và `#866030` | Loang theo mảng noise lớn (`~22m`) ở sườn đồi và rìa đường |
| **Đất ẩm & Đường mòn** | `#4a3c2e` (khô `#5a4632`, ướt `#382e24`) | Lòng đường mòn, sân đất trơ quanh công trình và bờ nước |
| **Đá tường thành & Đá hộc** | `#726b63`, mạch tối `#56514a` | Kết hợp rêu chân tường `#414c2b` ở độ cao `Y < 0.85m` |
| **Đá vách núi phân tầng** | `#5e5a52`, tầng tối `#3f3c3a` | Áp theo độ dốc lớn và trên các mảnh `.glb` vách đá |
| **Gỗ cọc rào & Khung xà** | `#5c402a`, gỗ già/ẩm `#3b291c` | Hàng rào palisade, cổng gỗ, tháp canh, xà nhà |
| **Vữa tường nhà trung cổ** | `#8c7b68` (sáng `#a3917c`, tối `#6b5d4f`) | Tầng 2 nhà khung gỗ (`house_small`, `town_hall`, xưởng) |
| **Mái nhà (Đá phiến / Ván cũ)** | `#4a3b33` / `#3d332e` | Thay thế hoàn toàn các mái xanh dương/đỏ tươi hiện tại |
| **Tán rừng thông** | `#2e3b27` / `#3b472f` | Xanh rêu sẫm trầm, tách biệt nhẹ với màu cỏ nền |
| **Nước sông & hồ (Ngày)** | Giữa sâu `#2f5556`, mép nông `#6b654d` | Chuyển màu mượt theo độ sâu lòng hồ |
| **Nước sông & hồ (Đêm)** | Giữa sâu `#122236`, mép nông `#24323d` | Phản chiếu ánh trăng/lửa nhẹ theo góc nhìn |
| **Ánh nắng & Ambient (Ngày)** | Nắng `#ffd9a8`, Ambient `#5b6978`, Fog `#6d787d` | Nắng ấm chiếu xiên đối lập với vùng tối ambient xanh xám lạnh |
| **Hoàng hôn / Bình minh** | Nắng `#e8864c`, Ambient `#473942`, Fog `#5c4d4e` | Pha chuyển tiếp mượt trong chu kỳ thời gian liên tục |
| **Ánh trăng & Ambient (Đêm)** | Trăng `#8fa8d8`, Ambient `#1d2b3a`, Fog `#162230` | Vẫn đọc rõ hình khối lính, đường đi và vách đá trong đêm |
| **Lửa trại, Đuốc & Quầng đất** | Lõi `#ffb45a`, Quầng đất `#e07a2b` | Nổi bật ấm rực trên nền đêm xanh lạnh |

---

## Prompt 0: Đọc ảnh, Phân tích & Khởi tạo Khung Cấu hình (Chưa đổi hình ảnh game)

```text
Đọc specs/art-guide.md và mở xem TỪNG ảnh trong refs/ (cong_go.png, ngay_toan_canh.png, dem_trai_linh.png, dem_tran_danh.png, hien_tai.png).
1. Với mỗi ảnh mẫu, mô tả ngắn gọn để xác nhận đã đọc đúng ảnh: góc camera, hướng và màu ánh sáng, độ dài bóng, bảng màu hex thực tế, vật liệu, mật độ đồ vật, sương và nguồn sáng đêm.
2. Lập bảng so sánh với refs/hien_tai.png, xếp hạng theo mức ảnh hưởng đến thị giác.
3. Tạo mới 2 file nền tảng (chưa làm thay đổi giao diện hiện tại):
   - core/art_theme_resource.gd (class_name ArtThemeResource extends Resource) chứa đầy đủ các nhóm biến @export cho: Camera, Bảng màu chung, Khí quyển 4 pha (Dawn/Day/Dusk/Night), Mặt đất & Splatmap, Vật liệu Triplanar, Mật độ MultiMesh Scatter, Nguồn sáng Đêm; lưu file mặc định tại config/medieval_art_theme.tres.
   - ARCHITECTURE.md ở thư mục gốc dự án ghi lại sơ đồ kiến trúc hiển thị và bảng theo dõi hiệu năng (Baseline).
4. Chạy ./run_tests_strict.sh để xác nhận baseline 100% xanh.
```

---

## Bước 1: Camera Sa bàn (`FOV 32°`), Ánh sáng, Filmic Tonemap & Cân bằng Culling

### Yêu cầu kỹ thuật chi tiết
1. **Camera Sa bàn (`scenes/general/general.tscn`, `scenes/general/general.gd`):**
   - Đọc thông số từ `ArtThemeResource` (`config/medieval_art_theme.tres`).
   - Đặt `Camera3D.fov = 32.0` (trong khoảng `30..35`), `far = 350.0`.
   - Đặt góc chúi mặc định `cam_pitch = deg_to_rad(-45.0)`, giới hạn kéo chuột dọc `clampf` trong `[deg_to_rad(-52.0), deg_to_rad(-38.0)]` để **không bao giờ lộ đường chân trời hay mép cắt bản đồ**.
   - Lùi khoảng cách mặc định `cam_dist = 62.0`, mở rộng dải lăn chuột zoom lên `26.0 .. 105.0` (bước zoom `3.5`) để tạo đúng cảm giác nhìn xuống bàn sa bàn nhưng vẫn zoom gần xem Tướng chiến đấu được.
   - Giữ nguyên 100% thao tác xoay chuột orbit quanh `General`, di chuyển WASD theo hướng `cam_yaw`, và kiểm tra lại mọi hàm `project_ray_origin` / `project_ray_normal` trong `scenes/map/world.gd` đảm bảo độ dài tia raycast `>= 260.0` để click chọn công trình/ô đất chính xác ở mức zoom xa nhất (`105m`).
2. **Ánh sáng & `WorldEnvironment` (`scenes/map/world.gd`, tạo `scenes/map/atmosphere_controller.gd`):**
   - Tạo `AtmosphereController` quản lý `DirectionalLight3D` và `WorldEnvironment` (giữ đúng tên node `"WorldEnvironment"`).
   - Thiết lập trạng thái Ban ngày chuẩn (khi `DayNight.t = 0.35..0.5`):
     - `DirectionalLight3D`: nắng cao `32°` (`rotation_degrees.x = -32.0`), chiếu xiên chéo so với góc nhìn mặc định (`rotation_degrees.y = -38.0`), màu `#ffd9a8`, `light_energy = 1.15`, `directional_shadow_mode = SHADOW_PARALLEL_2_SPLITS`, `directional_shadow_split_1 = 0.35`.
     - Trong `project.godot`, nâng `lights_and_shadows/directional_shadow/soft_shadow_filter_quality = 2` để mép bóng đổ mềm tự nhiên.
     - `Environment`:
       - `tonemap_mode = Environment.TONE_MAPPER_FILMIC`, `tonemap_exposure = 1.0`, `tonemap_white = 1.15`.
       - `background_mode = Environment.BG_SKY` (giữ `ProceduralSkyMaterial` màu trời u xám nhạt `#7b8a94` / chân trời `#6d787d` để tương thích hợp đồng khôi phục của `SwampRegion`).
       - `ambient_light_source = Environment.AMBIENT_SOURCE_COLOR`, `ambient_light_color = Color("#5b6978")`, `ambient_light_energy = 0.34`, `reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED` (tách rõ mặt sáng ấm và mặt tối lạnh của nhà, đồng thời triệt tiêu hoàn toàn chi phí bake sky radiance cubemap).
       - `fog_enabled = true`, `fog_light_color = Color("#6d787d")`, `fog_density = 0.0018`, `fog_sky_affect = 0.25` (chỉ phủ sương xám xanh mỏng ở xa).
3. **Đồng bộ Culling & Shadow cho khoảng cách Camera Sa bàn + Cập nhật `test_m37`:**
   - Vì `cam_dist` tăng lên `62m..105m`, cập nhật `apply_graphics_preset` và `_configure_prop_culling` trong `scenes/map/world.gd`:
     - Preset `"high"`: `scaling_3d_scale = 1.0`, `directional_shadow_max_distance = 135.0`, `fog_enabled = true`, `_set_small_deco_state(true, 135.0)`.
     - Preset `"medium"`: `scaling_3d_scale = 0.80`, `directional_shadow_max_distance = 110.0`, `fog_enabled = true`, `_set_small_deco_state(true, 110.0)`.
     - Preset `"low"`: `scaling_3d_scale = 0.65`, `shadow_enabled = false`, `fog_enabled = false`, `_set_small_deco_state(false, 0.0)`.
     - Các prop lớn (cây, đá lớn, trại quái, cổng boss): `visibility_range_end = 190.0..240.0`.
   - Cập nhật 4 dòng assert khoảng cách cũ trong `tests/unit/test_m37_performance_optimizations.gd` (dòng `312`, `326`, `394`, `410`) từ ngưỡng `60.0` / `58.0` / `42.0` sang ngưỡng camera sa bàn mới (`<= 140.0`, High `135.0`, Medium `110.0`).
   - Kiểm tra sự phối hợp với `scenes/stages/swamp/swamp_region.gd` để khi đi vào và bước ra khỏi đầm lầy, `test_e2e_swamp_comprehensive.gd` vẫn xanh 100%.

### Tiêu chí nghiệm thu (Đạt khi)
- Không lộ đường chân trời ở mọi mức zoom; cảm giác sa bàn trung cổ rõ rệt.
- Không có vùng nào cháy trắng; mặt đón nắng ấm (`#ffd9a8`) và mặt khuất bóng xanh xám lạnh (`#5b6978`) của công trình tách biệt rõ.
- Bóng đổ và cây cỏ hiển thị đầy đủ ở góc zoom mặc định (`62m`) và xa (`105m`).
- `./run_tests_strict.sh` pass 100% (thêm unit test kiểm tra `Camera3D.fov`, dải zoom và `AtmosphereController`).

---

## Bước 2: Mặt đất Lưới mượt, Shader 4 lớp World-space, Splatmap Đường mòn & Ẩn Viền vàng

### Yêu cầu kỹ thuật chi tiết
1. **Chuyển `TerrainView` từ Voxel Bậc thang sang Lưới Đỉnh Liên tục Mượt (`scenes/map/terrain_view.gd`):**
   - **Không sửa `core/terrain_gen.gd`**.
   - Trong `TerrainView._build_chunk`, thay thuật toán Voxel Greedy Box (vốn tạo các bậc thang vuông `0.5m` kiểu Minecraft) bằng **Continuous Smooth Heightmap Grid**:
     - Giữ nguyên cấu trúc chia `10×10 = 100` chunk (`CHUNK_SIZE = 40`, phạm vi `-200..280 × -220..220` hoặc theo tham số `build`), hỗ trợ đầy đủ `rebuild_chunks_in_rect` khi người chơi mua ô lãnh thổ mới.
     - Với mỗi chunk, lấy độ cao thực `tgen.cached_height_at(wx, wz)` tại lưới đỉnh liên tục bước `step = 2` (đảm bảo các đỉnh biên giữa 2 chunk liền kề trùng khít tuyệt đối `100%` không hở khe nứt, tổng số tam giác toàn map `~48,400 < 56,000` để thỏa mãn `test_ac89`).
     - Tính vector pháp tuyến mượt (smooth vertex normal) từ đạo hàm trung tâm của `cached_height_at(x ± 1.0, z ± 1.0)` để ánh sáng nắng chiều lướt êm trên sườn đồi và bờ sông, xóa sạch mọi cạnh gãy ô vuông.
     - Mỗi chunk chỉ xuất ra **1 surface duy nhất** dùng chung `1 ShaderMaterial` (`assets/shaders/terrain_medieval.gdshader`), giảm số draw call địa hình xuống tối thiểu.
2. **Shader Mặt đất 4 lớp World-space (`assets/shaders/terrain_medieval.gdshader`):**
   - Viết `shader_type spatial;` tương thích hoàn toàn `gl_compatibility` (truyền `varying vec3 v_world_pos` và `varying float v_slope` từ `vertex()` sang `fragment()`).
   - Trộn 4 lớp vật liệu bằng tọa độ thế giới `v_world_pos.xz` (không phụ thuộc UV ô lưới):
     1. **Cỏ xanh rêu** (`#556035`) làm nền.
     2. **Cỏ khô / Cỏ úa** (`#7a6a32` & `#866030`) trộn bằng mảng noise lớn tỉ lệ `~22.0m` kết hợp nhiễu hạt nhỏ `~2.0m`.
     3. **Đất trơ / Đường mòn** (`#4a3c2e` / `#3b3024`) lấy từ kênh `R` của Splatmap kết hợp biên bờ nước (`v_world_pos.y < -0.15`).
     4. **Đá vách sườn dốc** (`#5e5a52` / `#45423d`) tự động phủ mượt khi độ nghiêng lớn (`1.0 - NORMAL.y > 0.22`, có vân phân tầng theo `v_world_pos.y`).
   - Cộng thêm lớp hạt chi tiết vi mô (`~0.45m`, tự động fade mờ ở khoảng cách xa camera `> 75m` để không bị nhiễu hạt shimmering) và đặt `ROUGHNESS = 0.92`.
3. **Đường mòn nham nhở, Đất trơ quanh nhà & Ruộng luống bằng Dynamic Splatmap (`256×256`):**
   - Tạo một `Image` `256×256` (`FORMAT_RGB8`) phủ toàn bộ khung bản đồ `[-200..280, -220..220]` và nạp thành `ImageTexture` truyền vào uniform `splat_map` của `terrain_medieval.gdshader`:
     - **Kênh R (Đất trơ & Đường mòn):**
       - Vẽ các tuyến đường chính từ `config/world.json` (`paths`) rộng `4–6m` (`2–3 ô`).
       - Tự động vẽ nhánh đường đất rộng `2–3 ô` nối từ mỗi cổng thành (`gate_wood`, `gate_stone`) và tâm trại `CAMP_CENTER` tới cửa của từng công trình đã xây trong `construction.buildings` (trừ các ô tường `wall_*`).
       - Phủ quầng đất trơ bị giẫm đạp quanh chân mọi công trình (bán kính vượt ra ngoài footprint `2.5–4.0m`) và bãi đất tập kết quân quanh `CAMP_CENTER` (bán kính `9.0m`).
       - Trong fragment shader, cộng noise tần số trung bình (`~3.5m` và `~1.2m`) vào giá trị kênh `R` trước khi `smoothstep` để **mép đường mòn và sân đất trơ lởm chởm, nham nhở tự nhiên** đúng như `refs/cong_go.png` và `refs/ngay_toan_canh.png`.
     - **Kênh G (Ruộng luống ngoài thành):** Đánh dấu vài thửa ruộng hình chữ nhật hơi lệch góc ở vùng đất bằng phẳng bên ngoài lãnh thổ thành (ví dụ phía Tây/Nam cách thành `35–85m`, tránh sông/đầm lầy/trại quái); trong shader tạo sọc luống cày đất nâu sẫm xen cỏ mầm (`sin` theo hướng luống + noise) tốn `0` tam giác.
   - Khi người chơi đặt nhà mới, nâng cấp, di chuyển, phá dỡ hoặc mua thêm Plot lãnh thổ, chỉ vẽ cập nhật lại `Image` và gọi `splat_tex.update(splat_img)` (chỉ tốn `< 0.5ms`).
4. **Ẩn viền vàng lãnh thổ & vòng tròn trại (`scenes/map/world.gd`):**
   - Mặc định đặt `_owned_border_holder.visible = false` và ẩn node `camp_zone_ring.glb` để mặt đất liền mạch tự nhiên, tuyệt đối không còn vạch kẻ vàng vuông vức khi chơi bình thường.
   - Chỉ bật `_owned_border_holder.visible = true` (với độ trong suốt dịu `alpha = 0.38`, màu vàng đồng trầm `#b89644`) khi người chơi đang ở một trong 3 chế độ thao tác lưới: đang chọn đặt công trình (`_placing_type != ""`), chế độ Chỉnh sửa (`_edit_mode`), hoặc chế độ Mở rộng lãnh thổ (`_territory_mode`).
5. **Bảo toàn hợp đồng mặt nước hiện có:** Giữ nguyên node `_water_node` (`LocalizedWaterMesh`) và `_swamp_water_node` (`SwampWaterMesh`) hoạt động bình thường để toàn bộ `test_m40` và `test_e2e_swamp` tiếp tục xanh (mặt nước hồ/sông sẽ được nâng cấp sâu ở Bước 5).

### Tiêu chí nghiệm thu (Đạt khi)
- Zoom xa hay gần đều không thấy bất kỳ ô vuông, bậc thang vuông hay hoa văn gạch lát lặp lại nào trên mặt đất.
- Đường mòn nối từ cổng tới các nhà có mép nham nhở tự nhiên; quanh công trình và nơi lính đứng là sân đất trơ.
- Không còn viền vàng lãnh thổ hay vòng tròn xanh quanh trại khi đang quan sát/chiến đấu bình thường.
- `./run_tests_strict.sh` pass 100% (bao gồm `test_ac89`: `chunk_count() == 100` và `total_triangles < 56000`).

---

## Bước 3: Tường đá Triplanar, Hàng rào Cọc gỗ nhọn & Cổng gỗ 2 Tháp canh

### Yêu cầu kỹ thuật chi tiết
1. **Shader Vật liệu Triplanar Trung cổ (`assets/shaders/triplanar_medieval.gdshader`):**
   - Vì các `.glb` không có UV, viết shader spatial dùng **Triplanar Mapping** (chiếu 3 trục theo `NORMAL` trong không gian thế giới hoặc cục bộ) hỗ trợ nhiều chế độ qua uniform (`mode`: Đá tường, Gỗ vỏ cây, Vữa trát, Mái ngói/ván):
     - Sinh vân khối đá hộc xen mạch vữa xám nâu (`#726b63` / `#56514a`), độ nhám cao (`ROUGHNESS = 0.9`).
     - Tích hợp **Ground Contact AO & Rêu chân tường**: dựa vào chiều cao so với mặt đất tại chân tường (`local_y` hoặc `world_y - ground_y`), làm tối dần vùng `0.0 .. 0.9m` và pha lớp rêu ẩm (`#414c2b`) bám lốm đốm bằng noise ở chân tường.
     - Chống răng cưa/nhấp nháy (shimmering) khi nhìn từ camera xa bằng cách giảm dần biên độ hạt noise tần số cao theo khoảng cách camera (`smoothstep(45.0, 95.0, cam_dist_to_pixel)`).
2. **Tường đá (`wall_stone` Lv1 & `PlotWallLv3` trong `scenes/map/world.gd`):**
   - Loại bỏ hoàn toàn hiện tượng sọc trắng-xám "ô cờ, chấm trắng" trên mặt đường đi đỉnh tường đá Lv3 (hiện do các submesh `stone`, `stone2`, `stone3`, `floor2` trong `wall_lv3_*.glb` mang màu phẳng lệch nhau).
   - Trong `_canonicalize_wall_lv3_material` và `_get_baked_wall_4_mesh` / `_get_baked_wall_junction_mesh` cho `wall_stone`: chuyển sang dùng chung các instance `ShaderMaterial` của `triplanar_medieval.gdshader` (tối đa 2 biến thể: thân đá tường và mặt sàn đá sẫm đồng bộ), đảm bảo lỗ châu mai rõ khối và góc nối/ngã ba có trụ tháp chắc chắn.
   - **Bắt buộc bảo toàn kiến trúc Batching & Test:**
     - `PlotWallLv3_*` vẫn gộp toàn bộ tường đá Lv3 trong từng plot `20×20m` thành `1 MeshInstance3D` có `<= 4` surface, giữ nguyên meta `"merged_tile_count"`, `0 MeshInstance3D` con trên từng holder riêng lẻ, và loại bỏ/gộp lại đúng khi tường sập/sửa (`test_opt03`).
     - Tường Lv1 vẫn giữ node con `"MergedWallMesh"` (`test_ac90`), va chạm chặn quái và máu tường không đổi.
3. **Hàng rào Cọc gỗ nhọn (`wall_wood`) & Cổng gỗ 2 Tháp canh (`gate_wood`):**
   - Mở chiếu trực tiếp `refs/cong_go.png` trước khi dựng hình.
   - Viết một script sinh model Python gọn sạch (ví dụ `public/game_models/gen_medieval_fort.py`) hoặc bộ dựng `ArrayMesh` tiền xử lý để nâng cấp:
     - `assets/models/wall_wood_post.glb`: Thay cọc hộp vuông đơn điệu bằng cụm cọc gỗ tròn/đa giác vát nhọn đầu, **độ cao thấp so le nhau (`2.1m .. 2.65m`) và hơi nghiêng lệch nhẹ tự nhiên**, có thanh giằng ngang phía trong, áp vật liệu gỗ sẫm có thớ dọc (`#5c402a` / `#3b291c`, chân cọc ám đất tối).
     - `assets/models/gate_wood.glb`: Nâng cấp thành **cổng gỗ trung cổ có mái che dốc lợp ván sẫm và 2 tháp canh khung gỗ cao kẹp sát hai bên cổng** (có sàn gác, lan can gỗ và mái chóp dốc) theo đúng tinh thần `refs/cong_go.png`, nhưng vẫn nằm gọn hợp lý trên footprint `2×1` ô của `BaseGrid` (tương thích hoàn toàn với cơ chế co giãn `gate_scale`, đóng/mở cổng và tìm đường qua cổng `test_m47_gate_resize.gd`, `test_m48_wall_gate_routing.gd`).

### Tiêu chí nghiệm thu (Đạt khi)
- Tường đá xám nâu có vân đá triplanar, chân tường sẫm màu và có rêu, mất hoàn toàn vệt ô cờ trắng xám trên đỉnh tường; xoay/zoom xa không bị nhấp nháy hạt.
- Hàng rào gỗ vòng ngoài có đầu nhọn cao thấp so le; cổng gỗ có mái dốc và 2 tháp canh gỗ hai bên giống phong cách `refs/cong_go.png`.
- Máu tường, nâng cấp Lv1→Lv3, phá hủy/sửa chữa, đóng/mở cổng và `./run_tests_strict.sh` pass 100%.

---

## Bước 4: Công trình Trung cổ, Rừng thông 3 biến thể & Rải đồ vật `MultiMesh` theo ô

### Yêu cầu kỹ thuật chi tiết
1. **Re-skin Toàn bộ Công trình sang Kiến trúc Đá – Khung gỗ – Mái sẫm (`scenes/map/medieval_material_library.gd`):**
   - Trong `refs/hien_tai.png`, các công trình đang có mái màu xanh dương tươi, xanh lá tươi và đỏ tươi rất lệch tông.
   - Tạo `MedievalMaterialLibrary` tự động quét và thay thế vật liệu (theo tên material gốc trong `.glb` như `roof*`, `blue*`, `stone*`, `wall*`, `wood*`, `iron*`, hoặc theo sắc độ `albedo_color` gốc) khi nạp các công trình (`town_hall_lv1..3`, `house_small`, `warehouse`, `sawmill`, `stoneworks`, `smelter`, `forge`, `armory`, `shelter`, `builder_hut`, `watchtower_lv1..3`, `bridge_stone`):
     - **Tầng đế / Móng đá:** Triplanar đá hộc xám nâu (`#6e675f`) có AO chân đế.
     - **Tường tầng trên:** Vữa trát nhám ngà trầm (`#8c7b68`) kết hợp hệ cột/xà gỗ nâu đen (`#3b291c`).
     - **Mái dốc:** Chuyển toàn bộ mái xanh/đỏ/lục tươi sang màu ván gỗ mục / đá phiến sẫm (`#4a3b33` và biến thể hơi ám rêu `#453d34`), có vân ngói/ván dọc theo dốc mái.
   - Nếu model `house_small.glb` hoặc các xưởng quá vuông phẳng, có thể bổ sung chi tiết khung xà gỗ nổi (half-timbered beams) và ống khói đá nhỏ qua script generator Python mà vẫn giữ nguyên kích thước bao (bounding box).
2. **Rừng thông nhiều tầng 3 biến thể (`tree_pine_v1..v3.glb`):**
   - Sinh 3 biến thể model cây thông trung cổ nhiều tầng tán (`4–6` tầng lá xòe thấp dần, đường kính tán không đều, cành hơi rủ, thân vỏ nâu đen `#38281d`, lá xanh thông trầm `#2e3b27` / `#3a462e` có độ chênh sáng giữa tầng ngọn và tầng gốc).
   - Cập nhật cả `assets/models/resource_tree.glb` / `tree_pine.glb` để 16 cây gỗ tài nguyên của tiều phu hòa nhập hoàn toàn vào thẩm mỹ rừng mới (nhưng vẫn giữ nguyên vị trí `ResourceLayout` và trạng thái gốc cây `resource_tree_depleted.glb` khi bị đốn).
   - Trồng rừng thông thành **từng cụm rừng rậm tự nhiên** (dùng noise gom cụm thay vì rải đều ngẫu nhiên) ở mạn Bắc, Tây-Bắc và Đông-Bắc ngoài thành, mỗi cây xoay `0..360°` và co giãn `0.80 .. 1.38` ngẫu nhiên theo seed cố định.
3. **Rải đồ vật chi tiết bằng `MultiMeshInstance3D` chia theo ô Plot (`scenes/map/prop_scatter_manager.gd`):**
   - Thay thế cách sinh hàng chục `Node3D` rời rạc bằng hệ thống `MultiMeshInstance3D` chia theo từng ô Plot `20×20m` (mỗi loại mesh có 1 `MultiMeshInstance3D` trên mỗi khu vực để GPU vẽ bằng 1 instanced draw call nhưng vẫn frustum-cull và `visibility_range_end` gọn theo vùng):
     - **Trong & sát thành (quanh công trình, dọc chân tường trong/ngoài):** Bụi cỏ dại (`deco_grass`, `deco_bush`), thùng gỗ (`barrel`), kiện gỗ (`crate`), đống củi (`deco_log`), xe kéo (`cart`), bó rơm (`hay_bale`), lều quân (`camp_tent`), giá vũ khí (`weapon_rack`). Mật độ **dày ở sát mép tường và góc nhà, chừa sạch lòng đường mòn và cổng ra vào**.
     - **Ngoài thành & ven rừng:** Bụi cỏ khô/xanh, cụm đá nhỏ (`rock_cluster`, `pebbles`), gốc cây mục (`deco_stump`), khóm cây thấp dọc bìa rừng và quanh thửa ruộng luống.
   - **Cơ chế tự động ẩn khi người chơi xây dựng:**
     - Mỗi instance lưu ánh xạ `cell: Vector2i` (`BaseGrid.world_to_cell(pos)`).
     - Ngay khi người chơi đặt công trình, kéo tường, di chuyển nhà hoặc khi ô đó trở thành đường đi chính, `PropScatterManager.refresh_cells(cells)` đặt transform của các instance thuộc những ô đó (cộng biên lân cận nếu là xe kéo/lều lớn) về `Basis.scaled(Vector3.ZERO)` (ẩn tức thì trong `O(k)` mà không phải cấp phát lại buffer). Khi người chơi phá dỡ công trình, khôi phục lại cỏ bụi tự nhiên phù hợp.
   - Kết nối với `World.apply_graphics_preset`: Ở mức `"low"`, ẩn các `MultiMeshInstance3D` cỏ/đá nhỏ (`_small_deco_props` vẫn được duy trì hợp lệ để `test_m37` pass 100%).

### Tiêu chí nghiệm thu (Đạt khi)
- Toàn bộ nhà cửa trong thành mang kiến trúc đá – khung gỗ – mái sẫm đồng bộ, không còn mái màu xanh/đỏ nhựa tươi.
- Không còn khoảng đất trống lớn trơn một màu quanh công trình hay dọc chân tường; rừng thông mọc thành mảng dày có chiều sâu.
- Đặt công trình hoặc kéo tường đến đâu, cỏ bụi và thùng/xe kéo trong ô đó tự biến mất sạch sẽ, không mọc xuyên sàn nhà.
- FPS và Draw Calls ổn định nhờ `MultiMeshInstance3D`; `./run_tests_strict.sh` pass 100%.

---

## Bước 5: Cao nguyên, Vách đá phân tầng & Hồ nước tự nhiên (Làm trên `scenes/art_test.tscn` TRƯỚC)

### Yêu cầu kỹ thuật chi tiết
1. **Dựng Scene thử nghiệm độc lập (`scenes/art_test.tscn` + `scenes/art_test.gd`):**
   - **BẮT BUỘC làm và kiểm chứng trên `scenes/art_test.tscn` trước, CHƯA sửa địa hình của `scenes/map/world.tscn` ở bước này.**
   - Trong `art_test.tscn`, tái tạo một bố cục cao nguyên mẫu lấy cảm hứng trực tiếp từ `refs/ngay_toan_canh.png` và `refs/cong_go.png`:
     - Một tòa thành trung cổ (tường đá vòng trong, vòng rào cọc gỗ + cổng gỗ 2 tháp ở vòng ngoài, vài ngôi nhà, rừng thông phía sau) nằm trên **đỉnh cao nguyên cao `+9m .. +12m`**, bao quanh 3 mặt bởi sườn dốc dựng đứng và **chỉ có duy nhất 1 con đường dốc thoải dẫn lên cổng gỗ**.
     - Dưới chân vách đá là thung lũng thấp có một hồ nước lớn bờ cong tự nhiên và một ao nhỏ trên cao nguyên.
2. **Vách đá dựng đứng có vân tầng ngang (`assets/models/cliff_layered_v1..v4.glb`):**
   - Sinh 4 mảnh `.glb` vách đá đa diện vát góc (khối đá nhô ra thụt vào tự nhiên, có các bậc gờ đá chạy ngang theo tầng địa chất, không dùng khối hộp phẳng).
   - Áp shader triplanar đá vách (`#5e5a52` / `#3f3c3a`) có **vân trầm tích chạy ngang theo tọa độ `Y` bị uốn nhẹ bằng noise 3D**, khe nứt tối và lớp cỏ/rêu mỏng tự động phủ trên các mặt gờ nằm ngang (`NORMAL.y > 0.68`).
   - Viết hàm tự động rải & ghép các mảnh vách đá dọc theo các đường đồng mức có độ dốc lớn (`slope_deg > 34°`), xoay Y nhẹ theo hướng pháp tuyến sườn dốc, lật/scale ngẫu nhiên (`0.85 .. 1.35`) để che kín toàn bộ sườn lưới dốc mà không thấy sự lặp lại và tuyệt đối không còn bất kỳ mép bậc thang vuông nào.
3. **Hồ nước bờ cong tự nhiên, đậm ở giữa – nhạt ở mép & Lau sậy ven bờ:**
   - Lòng hồ dùng hàm độ cao kết hợp Simplex noise đa tần để đường giao cắt giữa lưới địa hình mượt (Bước 2) và mặt nước `WATER_Y` tạo thành **đường bờ hồ uốn lượn mềm mại tự nhiên**, kèm dải bờ bùn/đất ẩm sẫm màu sát mép nước.
   - Mặt nước dùng `StandardMaterial3D` tối ưu cho `gl_compatibility` (hoặc shader nước nhẹ không dùng screen-depth texture đắt đỏ):
     - Giữ `transparency = BaseMaterial3D.TRANSPARENCY_DISABLED` (0 alpha overdraw, tương thích `test_opt02`), `roughness = 0.20`, `metallic = 0.06`, bật `vertex_color_use_as_albedo = true` kết hợp normal/ripple map gợn sóng nhỏ chuyển động chậm.
     - Tại mỗi đỉnh của lưới mặt nước, tính độ sâu `depth = WATER_Y - terrain_height` và gán màu đỉnh nội suy mượt từ **màu nước nông đục ven bờ (`#6b654d`)** sang **màu nước sâu giữa hồ (`#2f5556` ban ngày / `#122236` ban đêm)**.
   - Rải bằng `MultiMeshInstance3D` các khóm lau sậy (`assets/models/reeds.glb`), cỏ bờ nước và đá cuội (`river_rock.glb`) mọc thành từng cụm không đều dọc theo vùng nước nông ven hồ.
4. **Đề xuất phương án đưa vào Map thật (`scenes/map/world.tscn`) — CHỜ DUYỆT:**
   - Sau khi `scenes/art_test.tscn` đạt chất lượng thị giác, chụp ảnh màn hình `art_test`, chạy `./run_tests_strict.sh` để chắc chắn không ảnh hưởng phần còn lại, rồi trình bày rõ **2 phương án tích hợp vào `world.tscn`** để người dùng chọn (tuyệt đối không tự ý sửa địa hình `world.tscn` khi chưa được duyệt):
     - *Phương án A (An toàn 100% logic & test cũ):* Giữ cao độ `Y = 0.0` cho vùng thành & các ô `TerritorySystem`, nhưng hạ sâu lòng thung lũng sông phía Nam, hồ nước và viền ngoài bản đồ, đồng thời ốp hệ thống vách đá phân tầng dọc bờ vực sông, sườn cao nguyên Boss Lair và vành đai bao quanh vùng mở rộng đất (giữ thông suốt cả 4 hướng `RaidDirector` và đường đi của thợ khai thác, không chạm vào `test_ac29`/`test_ac88`).
     - *Phương án B (Cao nguyên 1–2 đường dốc sát ảnh mẫu):* Nâng toàn bộ thềm thành lên cao nguyên và định tuyến lại điểm hội quân/đường dốc cho `RaidDirector` + mỏ tài nguyên (liệt kê rõ những file core/test nào sẽ cần mở khóa nếu chọn phương án này).

### Tiêu chí nghiệm thu (Đạt khi)
- Chạy `scenes/art_test.tscn` thấy rõ tòa thành uy nghi trên cao nguyên vách đá phân tầng ngang, một đường dốc dẫn lên cổng gỗ, hồ nước bờ cong tự nhiên có viền đất/lau sậy và chuyển màu nông-sâu mượt, không còn bất kỳ mép bậc thang vuông nào.
- Có bản đề xuất tích hợp vào map thật rõ ràng chờ duyệt; `./run_tests_strict.sh` vẫn pass 100%.

---

## Bước 6: Chu kỳ Thời gian Liên tục (Ngày – Hoàng hôn – Đêm – Bình minh) & Ánh lửa Ban đêm

### Yêu cầu kỹ thuật chi tiết
1. **Chu kỳ Ngày / Đêm Trôi Liên Tục Mượt Mà (`core/day_night.gd`, `scenes/map/atmosphere_controller.gd`, `scenes/map/world.gd`):**
   - Xem kỹ 2 ảnh `refs/dem_trai_linh.png` và `refs/dem_tran_danh.png` trước khi chỉnh thông số.
   - Kích hoạt chu kỳ thời gian trôi liên tục dựa trên `DayNight` (`CYCLE_SECONDS = 600.0`, có `day_night_speed_scale` trong `ArtThemeResource` mặc định `1.0` và có phím tắt/nút nhỏ trên HUD để tua nhanh hoặc chuyển thử qua lại Ngày/Hoàng hôn/Đêm khi kiểm tra).
   - **Bảo toàn `core/day_night.gd`:** Giữ nguyên công thức `sun_elevation_deg`, `light_energy`, `night_factor` để `tests/unit/test_m16_m21_systems.gd` (`test_ac31_1_to_4_day_night`) pass 100%.
   - Trong `AtmosphereController`, nội suy mượt liên tục mỗi frame theo `DayNight.t` qua 4 mốc khóa trong `ArtThemeResource`:
     - **Ban ngày (`t ≈ 0.40..0.60`):** Nắng ấm `#ffd9a8` cao `32..38°`, energy `1.15`; ambient `#5b6978` energy `0.34`; fog `#6d787d`; màu nước `#2f5556`.
     - **Hoàng hôn / Bình minh (`t ≈ 0.23..0.28` và `0.72..0.77`):** Nắng cam chiều `#e8864c` hạ thấp `12..18°` kéo bóng đổ dài, energy `0.75`; ambient `#473942` energy `0.30`; fog `#5c4d4e`.
     - **Ban đêm (`night_factor >= 0.85`, xem `refs/dem_*`):** `DirectionalLight3D` đóng vai trò **Ánh trăng** màu xanh lạnh `#8fa8d8`, góc chiếu cao `38°` (giữ bóng trăng rất dịu), `light_energy = 0.28`; `ambient_light_color = Color("#1d2b3a")`, `ambient_light_energy = 0.40`; `fog_light_color = Color("#162230")` — **đảm bảo vẫn nhìn rõ hình dáng lính, con đường mòn, vách đá và bờ hồ trong đêm**, không bị tối đen đặc; đồng thời cập nhật `albedo_color` của mặt nước sang tông đêm `#14233a`.
   - **Tối ưu hiệu năng tuyệt đối cho `gl_compatibility` (UHD 620 / Mobile):**
     - Bắt buộc giữ `ambient_light_source = Environment.AMBIENT_SOURCE_COLOR` và `reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED`.
     - **KHÔNG cập nhật `ProceduralSkyMaterial` (`_sky_mat`) ở tần số 60Hz!** Chỉ cập nhật màu `_sky_mat` khi `absf(_day_night.t - _last_sky_update_t) >= 0.025` (khoảng 15 giây/lần) để GPU không bao giờ phải bake lại sky radiance cubemap mỗi frame.
     - Khi Tướng đang ở trong `SwampRegion`, tạm nhường quyền cho bầu không khí đầm lầy; ngay khi rời đầm lầy thì khôi phục đúng `BG_SKY`, `fog_density = 0.0018` và pha ánh sáng hiện tại (đảm bảo `test_e2e_swamp_comprehensive.gd` luôn xanh).
   - **Cập nhật `test_opt02` trong `tests/unit/test_m40_uhd620_fps_overhaul.gd`:** Thay 2 dòng assert khóa cứng góc nắng cũ (dòng `65–66`) bằng kiểm thử hợp đồng mới: gọi `_step_sky_and_clouds(0.016)` không làm re-bake `_sky_mat` và `ambient_light_source == AMBIENT_SOURCE_COLOR`, trong khi gọi `_step_sky_and_clouds(150.0)` làm tiến triển chu kỳ `DayNight.t` và đổi góc/màu ánh sáng mượt mà giữa Ngày và Đêm.
2. **Hệ thống Lửa trại, Đuốc, Quầng sáng giả & Pool Đèn `OmniLight3D` (`scenes/map/night_fire_manager.gd`):**
   - Tự động đăng ký các điểm nguồn lửa trên bản đồ:
     - Đống lửa doanh trại (`camp_fire`), trụ đèn dọc đường (`lantern_post` / `torch_post`), đuốc gắn hai bên các cổng thành (`gate_wood`, `gate_stone`), trên tháp canh (`watchtower`), trạm gác (`guard_post`), và lửa trại ở các doanh trại quái (`enemy_camp`) / công trình đang hư hại nặng.
     - Khi giao tranh vào ban đêm (`night_factor > 0.35`), gắn thêm đầu lửa phát sáng màu cam `#ffb45a` cho các mũi tên trong `_arrow_pool` để tái hiện hiệu ứng tên lửa bay trong đêm như `refs/dem_tran_danh.png`.
   - Cường độ sáng của toàn bộ hệ thống lửa tự động nhân với `fire_intensity = smoothstep(0.15, 0.70, DayNight.night_factor(t))` kèm hiệu ứng bập bùng nhẹ (`flicker` bằng tổng 2 sóng `sin` lệch tần số).
   - Cấu tạo mỗi điểm lửa (siêu nhẹ cho mobile):
     1. **Lõi lửa Emissive + Halo:** Vật liệu `StandardMaterial3D` bật `emission_enabled = true` (`#ffb45a`) kèm 1 tấm quad billboard nhỏ `BLEND_MODE_ADD` tạo quầng hào quang mềm quanh ngọn lửa (thay thế cho full-screen HDR Glow đắt đỏ trên `gl_compatibility`).
     2. **Quầng sáng giả trên mặt đất (`assets/shaders/fire_glow_decal.gdshader`):** Một mesh phẳng nhỏ (`5×5m` đến `9×9m`, nâng cao hơn mặt đất `0.06m` theo độ dốc địa hình tại điểm đặt) dùng shader `BLEND_MODE_ADD`, ` shading_mode = unshaded`, suy giảm radial mềm màu cam hổ phách (`#ff9638` → trong suốt) để tạo vùng đất rực ấm quanh lửa trại như `refs/dem_trai_linh.png` mà **tốn 0 đèn động**.
     3. **Pool giới hạn tối đa 4–6 đèn `OmniLight3D` thật:** Khởi tạo sẵn một pool cố định `4` đến `6` node `OmniLight3D` (`shadow_enabled = false`, `omni_range = 8.5`, `omni_attenuation = 1.4`, `light_color = Color("#ffa64d")`). Mỗi `0.2s`, chọn ra tối đa `4–6` nguồn lửa đang nằm gần tâm nhìn của camera nhất để gắn đèn thật chiếu sáng mặt bên của lính, Tướng và vải lều trại — tuyệt đối không tạo `OmniLight3D` tràn lan gây cắt đèn trên chunk địa hình `40×40m`.
     4. **Hạt lửa & Khói nhẹ:** Dùng `CPUParticles3D` số lượng thấp (`6–10` hạt tàn lửa nhỏ bay lên + `4–6` hạt khói mờ cho lửa trại lớn), chỉ bật khi nguồn lửa nằm trong bán kính `75m` quanh camera và tự động tắt hoàn toàn khi `graphics_preset == "low"`.

### Tiêu chí nghiệm thu (Đạt khi)
- Thời gian trong game trôi mượt qua Ngày → Hoàng hôn → Đêm → Bình minh mà không bị khựng khung hình (0 sky cubemap stutter).
- Vào ban đêm vẫn nhìn rõ đội hình lính, con đường, mặt hồ và vách đá; các vùng lửa trại, cổng thành và đuốc tỏa ánh cam ấm nổi bật trên nền đêm xanh lạnh, lính/lều đứng gần lửa nhận ánh sáng ấm một bên như `refs/dem_trai_linh.png`.
- Mũi tên bắn ban đêm có đốm lửa ấm như `refs/dem_tran_danh.png`.
- Số đèn `OmniLight3D` đang bật đồng thời không bao giờ vượt quá giới hạn pool (`<= 6`); `./run_tests_strict.sh` pass 100%.

---

## Prompt Rà soát & Chấm điểm (Chạy sau mỗi bước)

```text
Chụp ảnh màn hình game hiện tại lưu đè vào refs/hien_tai.png (hoặc đọc ảnh chụp mới nhất nếu tôi vừa cập nhật) và mở đối chiếu trực tiếp với ảnh mẫu tương ứng trong refs/ (cong_go.png, ngay_toan_canh.png, dem_trai_linh.png, dem_tran_danh.png).
1. Chấm điểm khách quan trên thang 1-10 cho 5 hạng mục:
   - Ánh sáng & Bóng đổ
   - Bảng màu & Độ tương phản
   - Chất liệu bề mặt (đất, đá, gỗ, mái, nước)
   - Mật độ & Bố cục chi tiết (cây, cỏ, đồ vật, đường mòn)
   - Địa hình & Cảm giác sa bàn
2. Kèm bảng số liệu thực đo: FPS, Draw Calls, Số tam giác, và kết quả chạy ./run_tests_strict.sh.
3. Nêu thẳng 3 khác biệt thị giác lớn nhất còn lại so với ảnh mẫu và nguyên nhân kỹ thuật của từng khác biệt.
4. CHỈ thực hiện sửa duy nhất khác biệt số 1 (khác biệt có tác động lớn nhất), chạy lại ./run_tests_strict.sh rồi báo cáo lại.
```
