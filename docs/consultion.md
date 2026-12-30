# Báo Cáo Giám Sát Hệ Thống: Các Điểm Chưa Phù Hợp Với Logic Thực Tế (`consultion.md`)

> **Vai trò:** Giám sát hệ thống (System Audit)  
> **Phạm vi rà soát:** Toàn bộ lõi logic (`core/`), scene vận hành (`scenes/`), cấu hình (`config/`) và vùng Đầm Lầy (`scenes/stages/swamp/`).

---

## 1. Kiến Trúc Thành Trì, Tường Thành & Cổng Thành

### 1.1. Cổng thành mở sẵn 100% nhưng vẫn giữ collider chặn quái & kéo dài cổng chưa cập nhật collider
- **Hiện trạng trong code:**
  - Tại `scenes/map/world.gd` (`_spawn_building_visual`), cổng thành (`gate_wood`, `gate_stone`, `gate_lv3`) luôn chạy animation `"open"` (cửa mở).
  - Tuy nhiên `_attach_raider_wall_collider` vẫn gắn `StaticBody3D` (`collision_layer = 16`) với kích thước cố định `Vector3(3.8, 4.5, 1.3)` ở giữa cổng và **không scale lại collider** khi người chơi kéo dài cổng lên tới `x4.0`.
- **Bất hợp lý thực tế:**
  1. Hình ảnh cổng thì **đang mở toang**, nhưng quái tập kích (`Enemy`) vẫn bị tường vô hình ở cổng chặn lại và đứng đập vào khoảng không giữa cổng.
  2. Khi kéo dài cổng lên `x4.0`, phần cánh cổng mở rộng hai bên chỉ là hình ảnh rỗng (collider vẫn chỉ rộng `3.8 m` ở tâm), nên quái có thể đi xuyên qua hai bên cánh cổng vừa kéo dài.
- **Đề xuất:**
  - Hoặc cho cổng tự động **đóng lại khi có đợt tập kích** (hoặc khi quái lại gần), chỉ mở cho quân ta đi qua; hoặc tách collider của cổng thành 2 trụ cổng hai bên (`gate_scale`) khi mở.
  - Khi `_confirm_resize_gate` thành công, cập nhật kích thước `BoxShape3D` trong `_wall_colliders[bid]` tỷ lệ theo `gate_scale`.

### 1.2. Tướng (người chơi) đi xuyên tường thành, nhà cửa, cây và mỏ đá
- **Hiện trạng trong code:**
  - `scenes/general/general.tscn` đặt `collision_mask = 9` (layer 1 = mặt đất, layer 8 = quái). Công trình/tường dùng `collision_layer = 16`.
  - Bạn có chủ đích cho phép Tướng đi xuyên tường thành để thao tác nhanh, nhưng hiện tại Tướng cũng đi xuyên qua luôn cả **Nhà chính, Kho, Xưởng, Chòi canh, Cây cối, Mỏ đá** (hoặc chỉ bị đẩy nhẹ bởi hộp nhỏ).
- **Bất hợp lý thực tế:** Tạo cảm giác thế giới 3D thiếu trọng lượng vật lý; trong chiến đấu Tướng có thể đứng lọt vào giữa mô hình Nhà chính hoặc Tháp canh để né đòn cận chiến.
- **Đề xuất:** Giữ nguyên cho phép Tướng qua cổng/tường (nếu là ý đồ thiết kế), nhưng nên bật va chạm cho các công trình khối đặc (`town_hall`, `warehouse`, `sawmill`, `smelter`, `watchtower`) và tài nguyên thiên nhiên.

### 1.3. Cung thủ và Tháp canh bắn xuyên tường, xuyên núi đá
- **Hiện trạng trong code:**
  - `CombatRules.in_range(...)` và `_step_watchtowers` trong `scenes/map/world.gd` chỉ kiểm tra khoảng cách 3D (`distance_to`), **không kiểm tra đường ngắm (Line of Sight)**.
- **Bất hợp lý thực tế:** Cung thủ đứng sâu bên trong thành kín hoặc dưới chân vách núi cao vẫn bắn tên xuyên qua tường đá/đồi núi trúng mục tiêu bên ngoài (mũi tên bay xuyên vật thể).
- **Đề xuất:** Nếu không raycast từng phát bắn (để giữ FPS), có thể kiểm tra nhanh chênh lệch độ cao địa hình giữa điểm bắn và mục tiêu, hoặc giảm tầm/sát thương khi bắn qua vật cản cao.

---

## 2. Điều Phối Quân Đội, Chiến Đấu & Tập Kích

### 2.1. Hồi sinh tức thì toàn bộ lính khi Tướng vừa chạm mép lãnh thổ (`check_camp_entry`)
- **Hiện trạng trong code:**
  - Tại `scenes/map/world.gd` (`check_camp_entry`), ngay khi Tướng bước qua ranh giới lãnh thổ (`in_camp == true`) trong lúc không có `battle_tracker.in_battle()`, hệ thống gọi `_revive_all_soldiers(false)` để hồi sinh toàn bộ lính đã gục.
- **Bất hợp lý thực tế:** Nếu người chơi mở rộng lãnh thổ ra sát bãi quái hoặc dẫn quân đánh ngay ngoài rìa thành, chỉ cần lùi 1 bước vào trong vạch đất là toàn bộ quân gục bật dậy đầy máu ngay lập tức, làm mất tính rủi ro của giao tranh.
- **Đề xuất:** Chỉ hồi sinh lính khi Tướng về tới khu vực trung tâm Doanh trại (`CAMP_CENTER`, bán kính ~12 m quanh Nhà chính) hoặc có thời gian hồi phục ngắn (ví dụ 3–5 giây an toàn không giao chiến).

### 2.2. Lính đi vòng qua cầu & rìa bản đồ dùng teleport dự phòng khi kẹt (`STUCK_WINDOW`)
- **Hiện trạng trong code:**
  - Trong `scenes/soldiers/soldier.gd` (`_move_towards`), nếu lính không tiến thêm được `STUCK_MIN_DIST` trong `STUCK_WINDOW`, hệ thống sẽ dịch chuyển tức thời (nudge/teleport) lính về gần Tướng hoặc tiến về phía trước.
  - Ngoài ra, ở `scenes/enemies/enemy.gd` (`_is_dir_blocked_ram`), quái tập kích ở phía Đông vẫn chỉ biết vùng cầu cũ `(0, -30)` chứ chưa nhận biết cầu Đầm Lầy `(180, -39.3)`.
- **Bất hợp lý thực tế:** Nếu có đợt quái hoặc lính di chuyển ở khu vực bờ sông phía Đông, quái không biết dùng cầu mới mà có thể kẹt ven bờ hoặc lội nước chậm rì.
- **Đề xuất:** Đồng bộ danh sách các cây cầu (cầu cổng chính + cầu Đầm Lầy) thành một cấu hình dùng chung cho cả `Soldier`, `Enemy` và `WorkerAI`.

### 2.3. Tiều phu và Thợ mỏ làm việc ngoài thành bất chấp quái tập kích đang diễn ra ở hướng đó
- **Hiện trạng trong code:**
  - `CivilianShelterSystem` quản lý trạng thái báo động và dân trú ẩn, nhưng `_step_woodcutters` và `_step_miners` vẫn liên tục đi ra các mỏ cây/đá ở xa ngoài thành ngay cả khi `raid_director.state == ACTIVE` (nếu người chơi chưa bật còi báo động trú ẩn thủ công).
- **Bất hợp lý thực tế:** Thợ vẫn thản nhiên vác rìu đi ngang qua đàn quái đang hành quân vào thành.
- **Đề xuất:** Khi có `Alert` hoạt động ở hướng nào, các thợ đang làm việc gần bán kính nguy hiểm (hoặc toàn bộ thợ ngoài thành khi có Đại tập kích) nên tự động chuyển sang `TO_REST` / chạy vào hầm trú ẩn.

---

## 3. Vùng Đầm Lầy Cá Sấu (`SwampRegion`) So Với Đặc Tả `swamp.md`

### 3.1. Chưa gắn cơ chế `TeamPlan` (3 đội: `TAN_CONG`, `BO_TRI`, `NHU`) vào chuyển động lính thật trên 3D
- **Hiện trạng trong code:**
  - `core/team_plan.gd` và `scenes/ui/strategic_map.gd` đã có đầy đủ trạng thái & unit test, nhưng `scenes/stages/swamp/swamp_region.gd` hiện mới xử lý làm chậm trong bùn, AI cá sấu, đập gỗ, đống xác và hộ tống Thợ rèn theo Tướng/lính; **chưa điều khiển từng `Squad` trên bản đồ 3D theo `TeamPlan`** (đứng chờ ở điểm chờ `SAN_SANG`, nhấn `1/2/3` mới Triển khai, tự chạy rồi dừng đợi khi `NHU`).
- **Bất hợp lý thực tế:** Người chơi mở bản đồ `[M]` đặt kế hoạch cho 3 đội nhưng khi ra ngoài 3D thì lính vẫn đi theo logic `CommandCenter` cũ của thành trì thay vì thực thi kế hoạch Đầm Lầy.
- **Đề xuất:** Nối `TeamPlan` vào vòng lặp `_step_soldiers` trong `world.gd` khi đội đó đang tham gia khu vực Đầm Lầy (`SwampTerrain.is_world_in_swamp`).

### 3.2. Thời gian hồi ải (cooldown) & trạng thái hoàn thành Đầm Lầy chưa lưu vào file save
- **Hiện trạng trong code:**
  - `SwampStageState` có `cooldown_remaining_s = 300.0`, nhưng `flush_auto_save_now()` trong `world.gd` chưa lưu trạng thái này vào `save_<user>.json`.
- **Bất hợp lý thực tế:** Người chơi thắng ải Đầm Lầy lấy 10 thỏi sắt xong, thoát ra vào lại game là toàn bộ đầm lầy reset mới tinh, có thể farm lại 10 thỏi sắt liên tục không cần chờ hồi ải.
- **Đề xuất:** Lưu trường `"swamp": {"cooldown_remaining": ...}` vào `SaveData` và đếm ngược mỗi giây trong `world.gd`.

### 3.3. Tầm nhìn sương mù `12 m` và bóng mờ cá sấu ngoài tầm nhìn chưa thể hiện
- **Hiện trạng trong code:**
  - Theo `swamp.md` mục 5.7, mỗi đơn vị quân ta nhìn `12 m`, cá sấu ngoài tầm nhìn chỉ hiện bóng mờ ở vị trí thấy lần cuối.
  - Hiện tại trên bản đồ thật `world.gd`, toàn bộ 9 con cá sấu đều hiển thị rõ mô hình 3D ở bất kỳ khoảng cách nào.
- **Bất hợp lý thực tế:** Mất yếu tố trinh sát & bất ngờ trong rừng tre / đầm bùn.
- **Đề xuất:** Ẩn/làm mờ mesh cá sấu khi khoảng cách tới mọi đơn vị quân ta > `12 m` (hoặc đặt một bóng mờ tại vị trí thấy lần cuối trên `StrategicMap` `[M]`).

### 3.4. Cá sấu hiện tại chưa có cơ chế xoay thân dần theo `turn_speed_deg` trong `SwampRegion`
- **Hiện trạng trong code:**
  - Trong `swamp.md` mục 4.2 & 5.2, cá sấu thường xoay `60°/s`, cá sấu chúa xoay `45°/s` để tạo kẽ hở cho người chơi đánh hông/đuôi.
  - Tại `scenes/stages/swamp/swamp_region.gd`, đoạn cập nhật hướng hiện đang dùng `cnode.look_at(look_wp, Vector3.UP)` và gán thẳng `ai.facing = diff.normalized()` **tức thời trong 1 frame**.
- **Bất hợp lý thực tế:** Cá sấu quay đầu `180°` ngay lập tức khi người chơi vòng ra sau lưng, làm luật **Giáp theo hướng** (Đầu `0.2x` / Hông `1.0x` / Đuôi `1.25x`) mất đi ý nghĩa chiến thuật vì khó đánh được vào hông/đuôi khi đấu tay đôi.
- **Đề xuất:** Nội suy góc quay của `ai.facing` bị giới hạn tối đa bởi `deg_to_rad(ai.turn_speed_deg) * delta` mỗi frame.

---

## 4. Kinh Tế, Kho Bãi & Dữ Liệu Lưu Trữ

### 4.1. Vàng/tài nguyên tràn kho khi nhận thưởng trực tiếp hoặc phá hủy hoàn trả
- **Hiện trạng trong code:**
  - `Construction.demolish` và một số hàm thưởng gọi `stockpile.add_stored(..., true)` (`ignore_cap = true`), trong khi `SwampRegion` gọi `add_stored(..., false)` (tuân theo sức chứa).
- **Bất hợp lý thực tế:** Phá công trình thì chứa vượt sức chứa kho (ví dụ kho tối đa 500 vẫn chứa được 800), còn đánh ải Đầm Lầy xong nếu kho đang đầy thì bị mất trắng 10 thỏi sắt mà không có cảnh báo trước khi vào.
- **Đề xuất:** Thông báo rõ cho người chơi nếu kho sắp đầy trước khi nhận thưởng, hoặc đưa phần thưởng vào `pending` / hộp thư nhận sau nếu kho đầy.

### 4.2. Đường dẫn file save & auto-login tài khoản cố định trong `world.gd`
- **Hiện trạng trong code:**
  - Ở `scenes/map/world.gd` (~dòng 280), game tự động đăng nhập cứng vào tài khoản `"thi"` khi khởi động để tiện playtest.
- **Bất hợp lý thực tế:** Nếu đóng gói phát hành cho người chơi khác, ai mở game lên cũng vào thẳng file save `save_thi.json` thay vì màn hình đăng nhập/tạo tài khoản mới.
- **Đề xuất:** Tách cờ `OS.is_debug_build()` hoặc biến cấu hình `auto_login_dev` để bản build chính thức hiện màn hình `AuthOverlay` bình thường.
