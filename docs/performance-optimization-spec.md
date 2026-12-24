# Đặc Tả Tối Ưu Hóa Hiệu Năng Toàn Diện (`performance-optimization-spec.md`)

Tài liệu này đặc tả chi tiết **7 phương án tối ưu hóa hiệu năng (CPU, GPU, Vật lý & Đọc/Ghi Đĩa)** dựa trên kết quả kiểm toán trực tiếp mã nguồn dự án Godot 4.3 hiện tại. Mục tiêu là loại bỏ hoàn toàn hiện tượng giật khựng (micro-stutter) và nâng cao FPS ổn định ngay cả khi thành trì mở rộng lớn, có hơn 30 thợ làm việc và 40–60 quân giao chiến cùng lúc, **mà không làm mất bất kỳ chi tiết hình ảnh hay luật chơi nào**.

---

## Tổng Quan 7 Nút Thắt & Mức Cải Thiện Dự Kiến

| Mã | Phương án tối ưu | Thành phần tác động | Nút thắt hiện tại | Kỳ vọng cải thiện |
| :-: | :--- | :---: | :--- | :--- |
| **PA-01** | Gom & Trì hoãn Lưu Tự Động (*Debounced Auto-Save*) | Disk I/O & CPU | Ghi file JSON toàn thành trì xuống ổ cứng mỗi `0.5–1s` khi thợ nộp/chế tài nguyên | **Xóa 100% giật cục (frame spike)** khi đông thợ |
| **PA-02** | Chụp Ảnh Tĩnh 1 Lần cho 36 Ô 3D Cửa Hàng (*Baked Shop Thumbnails*) | GPU & VRAM | Nuôi thường trực ~36 `SubViewport` (`own_world_3d = true` + Đèn + Camera + `.glb`) | **Giải phóng 36 World3D**, mở Shop mượt tức thì |
| **PA-03** | Cache `AnimationPlayer` `O(1)` & Chặn Gọi Thừa | CPU (SceneTree) | Gọi đệ quy `find_child("AnimationPlayer", true)` ~130 lần/frame (`~7.800` lần/giây) | **Giảm ~95% chi phí tìm node** mỗi frame |
| **PA-04** | Gộp Lưới Địa Hình (*2D Greedy Meshing* theo Chunk `40×40m`) & Cache Độ Cao RAM | GPU & Physics | Vẽ rời `30.000` ô = `>60.000` tam giác + tính lại Simplex Noise hàng ngàn lần/frame | **Giảm 85–90% đa giác đất**, vật lý nhanh gấp ~10 lần |
| **PA-05** | Gộp Mesh Cột Tường, Tối Ưu Bóng Đổ Mặt Trời & Ẩn Cỏ Hoa Xa | GPU (Draw Calls & Shadows) | Mỗi ô tường = 4 node riêng (`320` node/80 tường); bóng đổ 4 tầng phủ `200m` cả cỏ/mây | **Tăng ~35–50% FPS GPU**, giảm 75% draw call tường |
| **PA-06** | Ngủ Đông Quái Xa (*AI & Animation Distance LOD*) & Giảm Nhịp Tìm Đường | CPU & Physics | ~60 quái ở 4 trại xa (`100–170m`) vẫn chạy `move_and_slide`, `test_move` & xương `60 Hz` | **Giảm ~65% tải vật lý quái** khi ở trong thành |
| **PA-07** | Object Pooling Hiệu Ứng Chiến Đấu & Menu Chỉnh Đồ Họa (`Mượt / Vừa / Cao`) | CPU, GC & GPU | Liên tục `new()` / `queue_free()` hàng chục `Label3D`, `CPUParticles3D`, `arrow.glb`/giây | Hỗn chiến 50 quân không tụt FPS; hỗ trợ cả máy yếu |
| **PA-08** | Điều Phối Nhân Công Tối Thiểu Theo Kho & Nghỉ Ngơi Trong Trại | Gameplay, CPU & GPU | Kho đầy vẫn cử toàn bộ thợ đi chặt/đào gây tràn kho, tốn tài nguyên & render vô ích | Chống lãng phí cây/mỏ, giảm tải AI/render khi kho đầy |

---

## Đặc Tả Kỹ Thuật Chi Tiết Từng Phương Án

---

### Phương Án 1 (`PA-01`): Debounce & Flush An Toàn Cho `_auto_save()`

#### 1.1. Nguyên nhân gây lag hiện tại
- Trong `scenes/map/world.gd` (`_on_authenticated()`):
  ```gdscript
  stockpile.changed.connect(_auto_save)
  economy.gold_changed.connect(func(_b, _p): _auto_save())
  ```
- Khi người chơi có ~9 Tiều phu, ~9 Thợ mỏ, 3–4 Thợ xưởng và 12 Thợ xây đang sửa thành (trừ vật liệu theo từng mốc 5%), tín hiệu `stockpile.changed` và `gold_changed` phát ra **liên tục mỗi 0.3 – 1.0 giây**.
- Mỗi lần phát, `_auto_save()` duyệt toàn bộ danh sách công trình, quân đội, trạm gác, serialize sang chuỗi JSON lớn và mở `FileAccess.WRITE` ghi đồng bộ xuống ổ đĩa trên luồng chính (Main Thread), gây khựng khung hình rõ rệt.

#### 1.2. Thiết kế giải pháp
1. **Cơ chế Cờ Bẩn & Bộ Đếm Gom Nhóm (`_save_dirty` + `_save_cooldown_sec`):**
   - Tách thành 2 hàm rõ ràng trong `scenes/map/world.gd`:
     - `request_auto_save()` (hàm mặc định khi nối với `stockpile.changed`, `economy.gold_changed`, thợ sửa thành...): chỉ bật `_save_dirty = true` (`O(1)`, tốn `0 ms`).
     - `flush_auto_save_now()` (ghi xuống đĩa ngay lập tức và đặt `_save_dirty = false`, `_save_timer = 0.0`).
2. **Nhịp ghi đĩa định kỳ & Bảo toàn dữ liệu 100%:**
   - Trong `_physics_process(delta)`: nếu `_save_dirty == true`, cộng dồn `_save_timer += delta`. Khi `_save_timer >= 8.0` giây → gọi `flush_auto_save_now()`.
   - **Bắt buộc gọi `flush_auto_save_now()` ngay lập tức** ở các sự kiện quan trọng để không bao giờ mất tiến độ dù tắt máy đột ngột:
     - Khi nhận sự kiện đóng cửa sổ `NOTIFICATION_WM_CLOSE_REQUEST` và trong `_exit_tree()` (trước khi giải phóng các hệ thống).
     - Ngay khi kết thúc đợt công thành (`_conclude_active_raid`), mua mở rộng đất, hoặc đăng xuất/thoát.
   - Giữ hàm `_auto_save(immediate: bool = false)` mặc định gọi `request_auto_save()`, truyền `immediate = true` ở các mốc quan trọng (và cho phép unit test gọi `flush_auto_save_now()` trực tiếp).

---

### Phương Án 2 (`PA-02`): Chụp Ảnh Tĩnh 1 Lần (*Bake-Once*) Cho 36 Ô Preview 3D Trong Cửa Hàng

#### 2.1. Nguyên nhân gây lag hiện tại
- Trong `scenes/ui/hud.gd` (`_add_btn()`): mỗi thẻ vật phẩm trong 5 tab Cửa hàng tạo ra 1 `SubViewportContainer` + 1 `SubViewport` (`own_world_3d = true`, kích thước `76×76`) chứa `Camera3D` + `DirectionalLight3D` + 1 bản sao đầy đủ của model `.glb` (có cả `AnimationPlayer` và nhiều `MeshInstance3D`).
- Tổng cộng có **~36 thế giới 3D độc lập** trên pipeline Forward+ nằm thường trực trong VRAM. Mỗi khi mở Shop (hoặc chuyển tab), engine phải cập nhật hàng loạt `SubViewport` 3D cùng lúc.

#### 2.2. Thiết kế giải pháp
1. **Cache Ảnh Tĩnh Theo `model_name` (`static var _thumb_cache: Dictionary = {}`):**
   - Nhiều nút trong Shop dùng chung cùng 1 `model_name` (ví dụ `soldier_infantry`, `forge`, `armory`, `item_plank`, `item_stone_block`, `item_iron_ingot` xuất hiện 2–3 lần!). Dùng cache giúp chỉ phải chụp **~22 model duy nhất** thay vì 36 lần.
2. **Quy trình Chụp 1 Frame rồi Giải Phóng (`Bake & Free`):**
   - Thay `SubViewportContainer` trong mỗi thẻ Shop bằng một `TextureRect` gọn nhẹ (`custom_minimum_size = Vector2(76, 76)`, `expand_mode = EXPAND_IGNORE_SIZE`, `stretch_mode = STRETCH_KEEP_ASPECT_CENTERED`).
   - Với mỗi `model_name` chưa có trong `_thumb_cache`:
     - Tạo 1 `SubViewport` ẩn tạm thời (`render_target_update_mode = SubViewport.UPDATE_ONCE`, `transparent_bg = true`, `own_world_3d = true`, `size = Vector2i(96, 96)`).
     - Chờ `await RenderingServer.frame_post_draw` (2 frame sau khi vào cây scene, bỏ qua nếu đang chạy `--headless` dummy renderer trong unit test để không lỗi `mesh_get_surface_count`!).
     - Trích xuất `var img := sv.get_texture().get_image()` → tạo `var tex := ImageTexture.create_from_image(img)` → lưu vào `_thumb_cache[model_name] = tex` và gán cho mọi `TextureRect` dùng `model_name` đó.
     - **Lập tức `sv.queue_free()`** để xóa hoàn toàn `SubViewport`, `World3D`, `Camera3D`, `DirectionalLight3D` và bản sao `.glb` khỏi RAM & VRAM!
   - *Bonus:* Đồng thời làm biến mất luôn cả loạt cảnh báo `ERROR: Parameter "m" is null` của dummy renderer khi chạy test headless!

---

### Phương Án 3 (`PA-03`): Cache `AnimationPlayer` `O(1)` Trong `CombatFX`

#### 3.1. Nguyên nhân gây lag hiện tại
- Trong `scenes/ui/combat_fx.gd`:
  ```gdscript
  var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
  ```
- Hàm này được gọi mỗi physics frame cho Tướng, toàn bộ Lính, toàn bộ Quái ở 4 trại, Quái công thành và toàn bộ Thợ (`~130 nhân vật × 60 FPS = ~7.800 lần duyệt cây đệ quy so khớp chuỗi mỗi giây`), cộng thêm 2 chỗ gọi `find_child("AnimationPlayer")` trực tiếp trong `world.gd` (`_step_gates`, `_step_builders`).

#### 3.2. Thiết kế giải pháp
1. **Hàm truy xuất có Cache Metadata `CombatFX.get_anim_player(node: Node) -> AnimationPlayer`:**
   - Nếu `node.has_meta("_cached_ap")`:
     - Lấy `var cached = node.get_meta("_cached_ap")`. Nếu `cached == null` (đã xác nhận model tĩnh không có `AnimationPlayer`) hoặc `is_instance_valid(cached)` → trả về ngay trong **`O(1)`** (không duyệt con!).
   - Lần đầu tiên chưa có meta: tìm `find_child("AnimationPlayer", true, false)`, lưu kết quả (kể cả `null`) vào `node.set_meta("_cached_ap", ap)`, đồng thời thiết lập sẵn `loop_mode = Animation.LOOP_LINEAR` một lần duy nhất cho các clip `["idle", "idle-loop", "walk", "walk-loop", "carry_walk", "work"]` thay vì kiểm tra `get_animation()` mỗi frame.
2. **Cache tên clip đã ánh xạ trên từng node (`_last_req_anim`):**
   - Nếu `not force` và `node.get_meta("_cur_anim", "") == anim_name` và `ap.is_playing()` → thoát ngay lập tức ở dòng đầu tiên!
   - Thay toàn bộ các chỗ gọi `find_child("AnimationPlayer", ...)` trong `world.gd` sang `CombatFX.get_anim_player(...)`.

---

### Phương Án 4 (`PA-04`): Gộp Lưới Địa Hình (*2D Greedy Meshing* + Chia Chunk `40×40m`) & Bảng Cache Độ Cao `_ground_y`

#### 4.1. Nguyên nhân gây lag hiện tại
1. **Quá nhiều tam giác thừa trong `TerrainView` (`scenes/map/terrain_view.gd`):**
   - Bản đồ `[-200..200] × [-220..80]` với bước `2m` có `200 × 150 = 30.000` cột đất → sinh ra **> 65.000 tam giác** trong 1 `ArrayMesh` duy nhất và 1 `ConcavePolygonShape3D` 65.000 tam giác.
   - Khu vực thành trì phẳng (`y = 0.0`) và các vùng đồng cỏ bằng phẳng đang bị chia vụn thành hàng ngàn ô vuông nhỏ không cần thiết; do nằm chung trong 1 `MeshInstance3D` toàn map nên GPU không thể Frustum Cull phần địa hình sau lưng camera.
2. **Tính toán lại độ cao địa hình lặp đi lặp lại (`_ground_y`):**
   - Mỗi frame, hàng trăm nhân vật, thợ và hàm tìm đường gọi `_ground_y(x, z)` → gọi `TerrainGen.height_at(x, z)` (tính Simplex Noise 4 octaves, khoảng cách tới vùng lãnh thổ, hàm `sin` dòng sông, 4 trại quái, 2 hồ nước và núi biên giới).

#### 4.2. Thiết kế giải pháp
1. **Bảng Cache Độ Cao Lưới Tĩnh Trong RAM (`TerrainGen` Height & Surface Grid Cache):**
   - Trong `TerrainGen`, xây dựng mảng phẳng `PackedFloat32Array` và `PackedByteArray` cho lưới tọa độ `[-204..204] × [-224..84]` với bước `1.0 m` (`409 × 309 = 126.381` điểm — chỉ tốn **~600 KB RAM**!).
   - Khi gọi `quantized_height_at(x, z)` (hoặc `_ground_y(x, z)` trong `world.gd`), chỉ cần quy đổi chỉ số mảng `ix = int(round(x)) + 204`, `iz = int(round(z)) + 224` và đọc trực tiếp trong **`O(1)`** (nhanh hơn tính Simplex Noise ~40 lần!).
   - Khi người chơi mua thêm ô lãnh thổ mới (`set_owned_plots`), chỉ tính lại vùng ảnh hưởng (`plot_rect.grow(26.0)` cho vùng blend sườn dốc) trong `< 2 ms`!
2. **Chia Địa Hình Thành Lưới Chunk `40×40m` (`20×20` ô / chunk):**
   - Toàn bản đồ chia thành `10 × 8 = 80` chunk độc lập (`ChunkNode` chứa `MeshInstance3D` + `StaticBody3D` riêng).
   - **Lợi ích kép:**
     - Godot tự động **Frustum Culling** ẩn ~70% số chunk nằm ngoài góc nhìn camera mỗi frame!
     - Khi mua mở rộng đất (`TerritorySystem`), chỉ cần `rebuild_chunks_in_rect(plot_rect.grow(26.0))` (cập nhật 4–6 chunk lân cận trong **~3 ms**) thay vì dựng lại toàn bộ bản đồ!
3. **Thuật Toán *2D Greedy Meshing* Giữ Nguyên Vân Pixel-Art Kiểu Minecraft (Không Lệch Atlas UV):**
   - *Lưu ý kỹ thuật cực kỳ quan trọng:* Hiện tại `TerrainView` đang gộp 5 ảnh `16×16` vào 1 dải Atlas ngang nên nếu kéo rộng 1 quad `UV > 1.0` sẽ bị tràn sang ô màu bên cạnh trong Atlas.
   - **Cách giải quyết chuẩn xác:** Tách thành **5 `StandardMaterial3D` dùng chung (Shared Materials)** cho 5 bề mặt (`dirt.png`, `grass_top.png`, `grass_side.png`, `sand.png`, `stone.png`) với chế độ lặp vân tự nhiên (`TEXTURE_FILTER_NEAREST_WITH_MIPMAPS`, lặp chuẩn mỗi `2.0 m` theo tọa độ thế giới `UV = Vector2(world_x / 2.0, world_z / 2.0)`).
   - Trên mỗi Chunk `20×20` ô:
     - **Mặt đỉnh ngang (`Top Faces`):** Chạy *2D Greedy Meshing* gộp mọi hình chữ nhật `W × H` ô liên tiếp có **cùng độ cao bậc `h` và cùng loại bề mặt `surf`** thành **1 Quad duy nhất (2 tam giác)**! Riêng 1 chunk đất thành trì phẳng sẽ giảm từ `800` tam giác xuống đúng **`2` tam giác**!
     - **Mặt vách đứng (`Side Steps`):** Gộp các dải vách liền kề trên cùng một hàng/cột có cùng `(h_top, h_bottom, side_surf)` thành 1 dải Quad dài.
   - **Kết quả:** Tổng số tam giác toàn map và số tam giác trong `ConcavePolygonShape3D` giảm từ **`~65.000` xuống còn `~5.000 – 7.500` tam giác** (giảm **~88%**), trong khi hình ảnh từng khối đất cỏ Minecraft và bậc nhảy vật lý `0.5 m` vẫn giống hệt 100%!
   - Đồng thời xóa node tĩnh `Ground` (`BoxMesh` + `BoxShape3D` `200×1×200` dư thừa nằm chìm ở `y = -0.5`) khỏi `scenes/map/world.tscn`.

---

### Phương Án 5 (`PA-05`): Gộp Mesh Tường Thành, Cắt Bóng Đổ Xa & Ẩn Vật Trang Trí Nhỏ Theo Tầm Nhìn

#### 5.1. Nguyên nhân gây lag hiện tại
- Mỗi ô `wall_wood` hoặc `wall_stone` tạo 1 `Node3D` cha chứa **4 bản sao `.glb`** (`wall_wood_post.glb` / `wall_stone_post.glb`). Thành có `100` ô tường = `400` `MeshInstance3D` riêng biệt = `400` lần gọi vẽ chính + `400` lần vẽ bóng đổ mỗi frame!
- `DirectionalLight3D` trong `world.tscn` đang để mặc định của Forward+: bóng đổ 4 tầng (`4 PSSM splits`), tầm xa bóng `200 m`, bắt cả mây trên trời, hoa cỏ li ti và cây cối cách xa `180 m` phải đổ bóng mỗi frame.

#### 5.2. Thiết kế giải pháp
1. **Bake sẵn 1 `ArrayMesh` Gộp 4 Cột Cho Tường Gỗ & Tường Đá (`_baked_wall_wood_mesh`, `_baked_wall_stone_mesh`):**
   - Lần đầu khởi tạo `World`, đọc mesh từ `wall_wood_post.glb` và dùng `SurfaceTool` ghép sẵn 4 cột ở vị trí `[-0.75, -0.25, 0.25, 0.75]` thành **1 `ArrayMesh` tĩnh duy nhất** (tương tự cho `wall_stone_post.glb`).
   - Mỗi ô tường đặt ra bản đồ chỉ cần **1 `MeshInstance3D` duy nhất** dùng chung `ArrayMesh` đã bake → **giảm ngay 75% số node & 75% số Draw Call của toàn bộ hệ thống tường thành** mà hình dáng không khác 1 pixel!
2. **Tối ưu Đèn Mặt Trời (`DirectionalLight3D`) cho Góc Nhìn Chiến Thuật:**
   - Thiết lập trong `World._spawn_rich_world_props()` / `world.tscn`:
     - `directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS` (giảm một nửa số pass vẽ Shadow Map của GPU so với 4 splits!).
     - `directional_shadow_max_distance = 58.0` (tập trung toàn bộ độ phân giải bóng đổ vào phạm vi `58 m` quanh camera người chơi → bóng vừa sắc nét hơn vừa bỏ qua toàn bộ rừng núi xa!).
3. **Distance Culling & Tắt Bóng Đổ Cho Vật Trang Trí Nhỏ:**
   - Với các đám mây (`_clouds`): đặt `cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF`.
   - Với cỏ, hoa, bụi cây, sỏi đá nhỏ (`deco_grass`, `deco_flowers`, `deco_bush`, `pebbles`, `deco_log`): tắt `cast_shadow = OFF` và gán `visibility_range_end = 58.0`, `visibility_range_end_margin = 4.0` trên mọi `MeshInstance3D` con để GPU tự động không vẽ cỏ hoa ở tít chân trời.
   - Với cây thông & đá trang trí lớn ở xa (`tree_pine`, `rock_big`): đặt `visibility_range_end = 115.0`.

---

### Phương Án 6 (`PA-06`): Ngủ Đông Quái Xa (*AI & Animation Distance LOD*) & Giảm Nhịp Tính Toán Phụ

#### 6.1. Nguyên nhân gây lag hiện tại
- 4 doanh trại quái dã ngoại có gần **60 `Enemy` (`CharacterBody3D`)**. Ngay cả khi người chơi đang đứng xây thành ở `(0, 0)` cách trại 2, 3, 4 tới `100 m – 170 m`, toàn bộ 60 con quái đó vẫn chạy `_physics_process` / `camp.step()`, cập nhật `AnimationPlayer` và kiểm tra `_clamp_characters_above_terrain()` `60 lần/giây`.

#### 6.2. Thiết kế giải pháp
1. **Chế độ Ngủ Đông Theo Trại (`EnemyCamp` Dormant LOD):**
   - Trong `EnemyCamp` (và vòng lặp `for camp in _camps` ở `world.gd`):
     - Nếu không có đơn vị nào của người chơi (Tướng hoặc Lính) nằm trong bán kính **`52 m`** tính từ tâm trại **và** tất cả quái trong trại đang ở trạng thái canh gác `State.GUARD`:
       - Trại chuyển sang trạng thái **`is_dormant = true`**.
       - Tạm dừng `AnimationPlayer` (`ap.pause()`) của các quái trong trại, bỏ qua hoàn toàn `camp.step()`, `CombatFX.play_anim()` và `_clamp_body_above_ground()` cho trại đó!
       - Chỉ kiểm tra khoảng cách đánh thức nhẹ nhàng mỗi **`0.35 giây`**. Ngay khi Tướng hoặc Lính tiến vào trong `52 m` (hoặc bắn trúng quái), trại lập tức thức dậy (`is_dormant = false`) hoạt động mượt mà 100% như bình thường!
2. **Giãn Nhịp Kiểm Tra Cổng & Tìm Mục Tiêu Thợ:**
   - `_step_gates()` (kiểm tra mở cổng tự động) chỉ cần chạy mỗi `0.10 giây` (`10 Hz`) thay vì `60 Hz`.
   - Khi Thợ đang chạy trên đường đã có sẵn `path` hợp lệ, không gọi lại tìm kiếm mục tiêu hay A* cho tới khi tới đích hoặc bị kẹt.

---

### Phương Án 7 (`PA-07`): Object Pooling Cho Hiệu Ứng Chiến Đấu & Nút Cấu Hình Đồ Họa (`Mượt / Vừa / Cao`)

#### 7.1. Nguyên nhân gây lag hiện tại
- Trong `CombatFX.spawn_damage_number()`, `CombatFX.spawn_hit_sparks()` và `World._spawn_arrow()`:
  - Giữa một trận Đại Tập Kích (20 lính + 3 tháp canh + 25 quái đánh nhau), mỗi giây có **~25–40 lần** khởi tạo mới `Label3D.new()`, `CPUParticles3D.new()` (kèm `BoxMesh.new()`, `StandardMaterial3D.new()`, `create_timer()`), `arrow.glb.instantiate()` và `queue_free()`. Việc cấp phát / hủy node 3D + shader material liên tục gây giật khung hình đúng lúc trận chiến gay cấn nhất!

#### 7.2. Thiết kế giải pháp
1. **Bể Tái Sử Dụng (`Object Pool`) Trong `CombatFX` & `World`:**
   - **Damage Number Pool (`24` `Label3D` tạo sẵn):** Dùng vòng tròn (`ring buffer`), khi có sát thương chỉ cần gán lại `text`, `position`, `modulate`, `visible = true` và chạy tween tái sử dụng, hết `0.55s` thì ẩn `visible = false` (không bao giờ `new()` hay `queue_free()`!).
   - **Hit Sparks Pool (`16` `CPUParticles3D` dùng chung 1 `BoxMesh` & `StandardMaterial3D`):** Khi va chạm chỉ cần dời `position`, đổi màu và bật `restart(); emitting = true` — giảm **100%** chi phí biên dịch lại material hạt mỗi nhát chém!
   - **Arrow Pool (`20` node `arrow.glb` tạo sẵn trong `World`):** Bắn tên xong ẩn `visible = false` trả về bể thay vì hủy node.
2. **Nút Chuyển Nhanh Chế Độ Đồ Họa Trong Menu Dropdown (`☰ Tính năng ▾` → `⚡ Đồ họa: Cao / Vừa / Mượt`):**
   - Cho phép người chơi bấm đổi trực tiếp trong lúc chơi (lưu vào cài đặt):
     - **`Cao`:** Bóng đổ 2-split `58 m` + Sương mù + Cỏ hoa đầy đủ (ẩn ngoài `58 m`).
     - **`Vừa` *(Khuyên dùng mặc định)*:** Bóng đổ 2-split gọn `42 m` + Sương mù nhẹ + Ẩn cỏ hoa ngoài `38 m`.
     - **`Mượt` *(Tối đa FPS cho máy yếu / laptop không card rời)*:** Tắt bóng đổ mặt trời (`shadow_enabled = false`), tắt sương mù (`fog_enabled = false`), ẩn cỏ hoa trang trí nhỏ (giữ nguyên toàn bộ cây tài nguyên, mỏ đá, công trình, nhân vật và mây).

---

### Phương Án 8 (`PA-08`): Điều Phối Nhân Công Tối Thiểu Theo Nhu Cầu Kho & Nghỉ Ngơi Trong Trại (*Smart Worker Dispatch & Indoor Resting*)

#### 8.1. Nguyên nhân & Bất cập hiện tại
- Hiện tại `_step_woodcutters()`, `_step_miners()` và `WorkerAI.pick_resource_index()` **chưa kiểm tra dung lượng kho** (`stockpile.stored(id) >= stockpile.capacity()`).
- Khi kho đã đầy `100%`, toàn bộ ~9 Tiều phu và ~9 Thợ mỏ vẫn liên tục chạy ra rừng/mỏ, chặt phá tài nguyên rồi mang về xưởng nộp phần dư bị vứt bỏ (`overflow_lost`), vừa làm cạn kiệt cây/mỏ vô ích vừa tốn CPU/GPU render và tìm đường A*.
- Tương tự, khi Xưởng cưa/Xưởng đá chỉ tiêu thụ 1–2 gỗ/đá mỗi vài giây, việc cử cả 9–18 thợ cùng chạy ra ngoài là dư thừa; ngược lại khi người chơi vừa xây/nâng cấp công trình làm kho hụt mạnh, cần huy động nhiều hoặc toàn bộ thợ cùng lúc để bù kho nhanh nhất.

#### 8.2. Thiết kế giải pháp
1. **Công Thức Tính Số Nhân Công Theo Độ Hụt & Tốc Độ Tiêu Thụ/Giây (`Demand + Rate Dispatch`):**
   - Gọi `CARRY_PER_TRIP = 5` (sức mang mỗi chuyến), `AVG_TRIP_SEC = 10.0` (thời gian trung bình 1 vòng đi chặt/đào và mang về), `cap = stockpile.capacity()`.
   - Hệ thống đo **tốc độ tiêu thụ thực tế mỗi giây (`consume_per_sec`)** cho từng loại nguyên liệu (`wood`, `stone`, `iron_ore`) từ các Xưởng cưa, Xưởng đá, Lò luyện và Thợ xây đang hoạt động (cập nhật trượt mỗi `1.0 giây`).
   - Khi `deficit = maxi(0, cap - stockpile.stored(res_id))`:
     - Nếu `deficit == 0` (kho đang đầy `100%`): `needed = 0` (không xuất phát thêm để tránh chặt/đào tràn kho).
     - Nếu `deficit > 0`: tính tổng nhu cầu dự phòng cho trọn 1 chuyến đi về:
       `effective_demand = float(deficit) + consume_per_sec * AVG_TRIP_SEC`
       → `needed = clampi(int(ceil(effective_demand / 5.0)), 1, total_workers)`
   - Với Thợ mỏ (`stone` + `iron_ore`), cộng tổng nhu cầu của cả `stone` và `iron_ore`, đồng thời `WorkerAI.pick_resource_index()` bỏ qua loại nguyên liệu đã đầy (`stored(type) + pending_from_active >= cap`).
   - **Hiệu quả thực tế theo 3 tình huống:**
     - **Kho đầy (`deficit == 0`):** `needed = 0` → Tất cả thợ đi về trại nghỉ.
     - **Kho vơi nhẹ & ít xưởng (`consume_per_sec` thấp):** `needed = 1` → Chỉ cử **1 thợ tối thiểu** bù đủ lượng mất.
     - **Xây nhiều Xưởng cưa / Xưởng đá (`consume_per_sec` cao) hoặc xây công trình (`deficit` lớn):** `consume_per_sec * 10s` tăng theo số nhà máy đang chạy → tự động duy trì đúng số thợ chạy liên tục để giữ kho luôn đầy kịp tốc độ tiêu thụ!
2. **Trạng Thái `RESTING` Trong Trại & Không Render Khi Nghỉ:**
   - Khi số thợ đang làm việc (`TO_NODE` / `TO_DROP`) lớn hơn `needed`, các thợ dư (ưu tiên thợ vừa nộp xong ở `TO_DROP` hoặc đang rảnh) chuyển sang trạng thái `TO_REST` đi về cửa trại (`sawmill` cho Tiều phu, `stoneworks` cho Thợ mỏ, `builder_hut` / Nhà chính cho Thợ xây rảnh khi không có nhà hỏng hoặc tắt `auto_repair`).
   - Khi chạm tới cửa trại (`dist <= 1.6m`), thợ chuyển sang **`RESTING`**: đặt `node.visible = false`, tạm dừng animation & bỏ qua tìm đường/va chạm (tốn **0 Draw Call & ~0 CPU**).
   - Ngay khi `active_count < needed` (do kho vơi hoặc có nhà hư hỏng cần sửa), số thợ `RESTING` cần thiết lập tức đặt `node.visible = true` tại cửa trại và xuất phát đi làm.
3. **Bảo Toàn Luật Sơ Tán Khi Có Quái Tập Kích (`CivilianShelterSystem`):**
   - Thợ đang ở trạng thái `RESTING` (`visible = false`) vẫn được tính vào quân số dân thường; khi có báo động quái tấn công, họ tự thức dậy (`visible = true`) và chạy vào Hầm trú ẩn (`Shelter`) hoặc sau Nhà chính giống như các thợ đang làm việc.

---

## Kế Hoạch Kiểm Thử Tự Động GUT (`tests/unit/test_m37_performance_optimizations.gd`)

Để đảm bảo mọi tối ưu hóa chạy đúng kỹ thuật và tuyệt đối không gây lỗi hồi quy gameplay, bộ kiểm thử tự động kiểm tra **9 tiêu chí chấp nhận (`AC85 – AC93`)**:

| Mã AC | Kịch bản kiểm thử | Kết quả bắt buộc |
| :-: | :--- | :--- |
| **AC85** | **Debounced Auto-Save (`PA-01`)** | Thay đổi kho `Stockpile` 20 lần liên tiếp trong `1.0s` chỉ bật `_save_dirty = true` mà không ghi đĩa 20 lần; sau `>= 8.0s` hoặc khi gọi `flush_auto_save_now()`, file save ghi đầy đủ 100% dữ liệu mới nhất. |
| **AC86** | **Baked Shop Thumbnails (`PA-02`)** | Sau khi `HUD` khởi tạo xong Cửa hàng, số lượng `SubViewport` 3D chạy ngầm còn tồn tại bằng **`0`** (`_preview_viewports.is_empty()`), các nút vẫn có khung ảnh hiển thị bình thường. |
| **AC87** | **Cache `AnimationPlayer` `O(1)` (`PA-03`)** | Sau lần gọi `CombatFX.play_anim(node, ...)` đầu tiên, `node.has_meta("_cached_ap")` bằng `true` và trả về đúng instance `AnimationPlayer`. |
| **AC88** | **Bảng Cache Độ Cao `TerrainGen` (`PA-04`)** | Giá trị độ cao từ bảng cache RAM khớp tuyệt đối (`sai số < 0.001`) với công thức địa hình chuẩn tại mọi điểm (tâm thành `0.0`, sông `< -0.8`, cao nguyên Boss `3.0`, và ô lãnh thổ mới mua tự cập nhật phẳng `0.0`). |
| **AC89** | **Greedy Meshing & Chunking (`PA-04`)** | Dựng `TerrainView` trên vùng thành trì phẳng và toàn bản đồ: tổng số tam giác giảm ít nhất **`>= 70%`** so với lưới thô `60.000` tam giác (`total_triangles < 18000`), và khi mua thêm 1 lô đất chỉ rebuild các chunk bị ảnh hưởng mà va chạm mặt đất vẫn chính xác. |
| **AC90** | **Gộp Mesh Tường & Culling Bóng Đổ (`PA-05`)** | Đặt 10 ô `wall_wood` và 10 ô `wall_stone`: mỗi ô chỉ tạo **1 `MeshInstance3D` gộp** thay vì 4 node rời; `DirectionalLight3D` dùng `SHADOW_PARALLEL_2_SPLITS` với `max_distance <= 60 m`; vật trang trí cỏ hoa có `cast_shadow == OFF`. |
| **AC91** | **Ngủ Đông Trại Quái Xa (`PA-06`)** | Khi Tướng & Lính đứng ở `(0, 0)`, các trại ở xa `>= 80 m` (`camp_2`, `camp_3`, `boss_lair`) tự vào trạng thái `is_dormant == true`; ngay khi Tướng tiến lại gần `<= 45 m`, trại lập tức thức dậy `is_dormant == false` và quái đuổi đánh bình thường. |
| **AC92** | **Object Pooling FX & Chế Độ Đồ Họa (`PA-07`)** | Gọi `spawn_damage_number` 50 lần và `spawn_hit_sparks` 40 lần liên tiếp không làm phình số lượng node vượt kích thước Pool (`<= 24` Label3D, `<= 16` Particles); chuyển đổi 3 mức Đồ họa `Cao / Vừa / Mượt` bật/tắt đúng bóng đổ, sương mù và cỏ hoa mà không làm mất cây tài nguyên. |
| **AC93** | **Điều Phối Nhân Công Tối Thiểu & Nghỉ Trong Trại (`PA-08`)** | Khi kho đầy `100%`, toàn bộ Tiều phu/Thợ mỏ (và Thợ xây rảnh) về trại chuyển `RESTING` (`visible = false`), không khai thác tràn kho; khi kho hụt `2` gỗ chỉ cử đúng `1` Tiều phu ra làm; khi hụt `40` gỗ lập tức huy động `>= 8` Tiều phu đồng loạt. |

---

## Thứ Tự Thực Hiện Đề Xuất

1. **Đợt 1 (Nhanh & Hiệu quả tức thì):** Thực hiện `PA-01` (Debounce Auto-Save), `PA-02` (Bake & Xóa 36 `SubViewport` Shop), `PA-03` (Cache `AnimationPlayer`).
2. **Đợt 2 (Đồ họa & Địa hình):** Thực hiện `PA-04` (Chunked Greedy Meshing `TerrainView` + Cache `_ground_y` + bỏ `Ground` thừa), `PA-05` (Gộp Mesh Tường + Tối ưu Shadow & Cỏ hoa).
3. **Đợt 3 (Chiến trường đông quân & Tùy chỉnh):** Thực hiện `PA-06` (Ngủ đông quái xa), `PA-07` (Object Pooling FX/Arrow + Nút `⚡ Đồ họa: Cao / Vừa / Mượt`) và chạy trọn bộ test GUT `AC85 – AC92`.
