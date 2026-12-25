# Kế Hoạch Kiểm Tra & Sửa 4 Lỗi Chiến Trường (`bugfix-raid-gates-audio-plan.md`)

Tài liệu này ghi lại **nguyên nhân gốc rễ trong code** và **kế hoạch sửa + viết test kiểm chứng** cho 4 lỗi phát hiện khi kiểm thử thực tế.

---

## Bug 1: Vật Cảnh Của Bãi Quái #1 (`camp_1`) Chưa Được Dời Theo Bãi Quái

### 1.1. Nguyên nhân gốc rễ đã tìm thấy
- Trong [world.gd](file:///home/ba-thi/Documents/Game/scenes/map/world.gd#L3018) (`_spawn_rich_world_props()`):
  ```gdscript
  for cp in [Vector3(0, 0, -55), Vector3(-85, 0, -100), Vector3(85, 0, -110)]:
  ```
- Quân quái và tháp canh của `camp_1` đã dời ra `(-18, -96)`, nhưng lều quái (`enemy_tent.glb`), cọc đầu lâu (`skull_pole.glb`), đống xương (`bone_pile.glb`) và hàng rào gai (`spike_fence.glb`) vẫn đang bị gắn cứng tọa độ cũ `(0, 0, -55)`.

### 1.2. Phương án khắc phục
- Đọc động tọa độ cả 3 trại (`camp_1`, `camp_2`, `camp_3`) trực tiếp từ `_wcfg["camps"]` thay vì hardcode `(0, 0, -55)`, đảm bảo toàn bộ vật trang trí đi theo đúng vị trí mới `(-18, -96)`.

---

## Bug 2: Quân Chi Viện Chạy Tới Chỗ Trống Không Có Quái, Đứng Yên Một Lúc Rồi Mới Quay Lại Đánh

### 2.1. Nguyên nhân gốc rễ đã tìm thấy (3 điểm nối tiếp nhau)
1. **Tọa độ tình báo bị trễ so với tốc độ hành quân của quái:**
   - Khi Trạm Gác phát hiện quái ở `(0, -104)` và cử Lính truyền tin chạy `~50m` về Thành (mất `~7 giây`), trong `7 giây` đó đàn quái đã di chuyển `~35m` xuống `(0, -69)`.
   - Khi Lính truyền tin về tới nơi, `Alert` vẫn được tạo tại tọa độ cũ `(0, -104)`.
2. **`AlertSystem.step()` bị mất dấu quái & giữ điểm báo động rỗng suốt 8 giây ([alert_system.gd](file:///home/ba-thi/Documents/Game/core/alert_system.gd#L119-L145)):**
   - `AlertSystem` chỉ quét quái trong bán kính `clear_radius = 25m` quanh điểm báo động cũ `(0, -104)`. Vì đàn quái đã đi quá `25m`, `cnt == 0` → `Alert` không cập nhật vị trí mới mà **nằm chết ở chỗ trống suốt `expire_sec = 8.0 giây`**.
3. **Lính `RESPOND` giữ cứng `task["alert_pos"]` cũ & vòng lặp cũ ở `_step_tactical_systems` ([world.gd](file:///home/ba-thi/Documents/Game/scenes/map/world.gd#L4224-L4228), [soldier.gd](file:///home/ba-thi/Documents/Game/scenes/soldiers/soldier.gd#L136-L144)):**
   - `task["alert_pos"]` của lính chi viện không được cập nhật động theo vị trí thật của toán quái; đồng thời dòng `4224` trong `_step_tactical_systems` vẫn còn đoạn code cũ tự tạo alert tại Trạm Gác trống. Kết quả là lính chạy tuốt ra tọa độ rỗng, đứng chờ hết `8 giây` mới được gọi về đánh quái.

### 2.2. Phương án khắc phục
1. Xóa bỏ hoàn toàn đoạn `report_threat` cũ ở `_step_tactical_systems` (`world.gd:4224-4228`).
2. Khi Lính truyền tin về tới Thành, lấy **tọa độ hiện tại mới nhất** của nhóm quái trên hướng đó (nếu quái còn sống) thay vì tọa độ cũ lúc mới thấy.
3. Trong `AlertSystem.step()` & `CommandCenter`:
   - Mở rộng bán kính bám mục tiêu theo hướng (`direction`) để `alert["pos"]` luôn bám sát trọng tâm thực tế của đoàn quái đang di chuyển về thành, và **đồng bộ realtime `task["alert_pos"] = alert["pos"]`** cho mọi lính đang ở trạng thái `RESPOND`.
   - Nếu toàn bộ quái của mặt trận đó đã bị diệt hoặc không còn quái trong vùng mà lính đã chạy tới nơi (`dist <= 6m`), lập tức chuyển lính sang khóa mục tiêu con `is_raider` gần thành nhất (hoặc đóng `Alert` ngay lập tức, không bắt lính đứng đơ `8 giây`).

---

## Bug 3: Vừa Triệu Hồi Quái Ở Xa Đã Nghe Tiếng Hò Hét / Đánh Nhau (`amb_battle_clamor`)

### 3.1. Nguyên nhân gốc rễ đã tìm thấy
- Trong [world.gd](file:///home/ba-thi/Documents/Game/scenes/map/world.gd#L5277-L5280) (`_update_battlefield_audio_mix()`):
  ```gdscript
  var combatants := 0
  for re in _raiders:
      if is_instance_valid(re) and not re.unit_state.is_down():
          combatants += 1
  ```
- Hệ thống đang đếm **tất cả `_raiders` vừa sinh ra ở cự ly `122m`** là `combatants` (quân đang giao chiến)! Vì mỗi đợt sinh `>= 6` quái nên vừa triệu hồi xong là `combatants >= 6`, kích hoạt ngay file âm thanh nền **`amb_battle_clamor.ogg` (tiếng người dân/binh lính la hét & tiếng binh khí va chạm)** kèm nhạc `SIEGE` dù quái còn đang đi bộ tít ngoài rừng xa và chưa ai chạm mặt nhau!

### 3.2. Phương án khắc phục
1. **Chỉ tính `combatants` khi thực sự đang giao chiến (va chạm chiến đấu):**
   - Một `Soldier` chỉ tính là đang giao chiến khi `current_target_id >= 0` **và** khoảng cách tới mục tiêu `<= attack_range + 3.5m`.
   - Một `Enemy` (cả quái tập kích `_raiders` lẫn quái trại) chỉ tính là đang giao chiến khi đang thực sự trong tầm đánh lính/tướng/công trình (`<= attack_range + 3.5m` hoặc vừa vung đòn tấn công).
   - Nhờ vậy `amb_battle_clamor.ogg` (tiếng hò reo hỗn chiến) **chỉ nổi lên đúng khoảnh khắc hai bên thực sự lao vào chém nhau**!
2. **Phân tách nhạc nền & báo động sơ tán theo đúng "Sương mù chiến tranh":**
   - Khi quái vừa spawn ở `122m` nhưng **chưa bị phát hiện** (`alert_system.alerts.is_empty()` và chưa vào tầm thành): giữ nhạc `PEACE` (hoặc `TENSION` nhẹ nếu đã có cảnh báo trước), dân làng vẫn làm việc bình thường.
   - Chỉ khi **Lính truyền tin về tới Thành báo động** (hoặc quái đã vào sát `<= 35m` quanh thành) mới nổi nhạc `SIEGE / BOSS` và rung chuông sơ tán dân vào Hầm trú ẩn!

---

## Bug 4: Cổng Thành (`gate_lv3` / Cổng) Bị Quay Mặt Chính Vào Bên Trong Thành

### 4.1. Nguyên nhân gốc rễ đã tìm thấy
- Kết quả đo lưới đỉnh 3D của 3 file cổng:
  - `gate_wood.glb` và `gate_stone.glb` đối xứng trước–sau (`+Z` và `-Z` giống nhau).
  - Riêng **`gate_lv3.glb` không đối xứng**: mặt tiền chính hầm hố (`9.499` đỉnh: lưới sắt portcullis, lỗ châu mai) hướng về **`+Z` (Nam)**, còn mặt sau bên trong (`1.945` đỉnh) hướng về **`-Z` (Bắc)**.
- Trong khi đó:
  1. Nếu cổng đặt ở tường **phía Bắc** thành (`z < 0`, nhìn ra sông) với góc mặc định `rot = 0°`, mặt tiền `+Z` sẽ **quay ngược vào tâm thành `(0, 0)`**!
  2. Phím `[R]` lúc đặt/sửa (`world.gd:494`) và hàm `Construction.rotate_building()` (`construction.gd:190`) hiện đang **khóa cứng chỉ cho xoay `0°` hoặc `90°`** (`90 if cur_rot == 0 else 0`), khiến người chơi **không thể xoay `180°` hoặc `270°`** để lật mặt tiền cổng hướng ra ngoài!
  3. Hàm `_placement_world_pos()` (`world.gd:1506`) đang kiểm tra `rot == 0` thay vì `(rot % 180) == 0`.

### 4.2. Phương án khắc phục
1. **Mở khóa xoay đủ 4 hướng `0° → 90° → 180° → 270°`** cho phím `[R]` (cả khi đang đặt mới, đang di chuyển và trong chế độ Chỉnh sửa `Construction.rotate_building()`), đồng thời sửa `_placement_world_pos()` dùng `(rot % 180) == 0` để tâm cổng `2×1` / `1×2` luôn khớp khít lưới ở cả 4 góc xoay.
2. **Tự động hướng mặt tiền Cổng ra phía ngoài Thành Trì**:
   - Khi đặt cổng mới hoặc khi nâng cấp từ `gate_stone` lên `gate_lv3` (hoặc load save cũ chỉ có `rot = 0` / `90`), nếu cổng nằm ở bờ Bắc (`wpos.z < CAMP_CENTER.z - 2.0` với `rot == 0`) thì tự động lật ra `180°`; nếu nằm ở bờ Tây (`wpos.x < CAMP_CENTER.x - 2.0` với `rot == 90`) thì tự động lật ra `270°` để mặt tiền luôn hướng thẳng về phía quân địch (người chơi vẫn có thể bấm `[R]` lật tùy ý).

---

## Kế Hoạch Kiểm Thử Tự Động GUT Sau Khi Sửa
Bổ sung 4 bài test hồi quy tự động vào `tests/unit/test_m38_guard_post_scouting.gd`:
1. **`test_camp_1_props_relocated_with_camp`**: Xác nhận không còn `enemy_tent / skull_pole / spike_fence` nào bị bỏ sót quanh tọa độ cũ `(0, 0, -55)`.
2. **`test_responders_track_moving_raiders_without_stalling_at_old_pos`**: Mô phỏng quái đi từ `-105m` xuống `-55m` trong lúc Lính truyền tin chạy về; quân Đồn Trú xuất kích phải bám thẳng vào vị trí mới `-55m` của quái chứ không chạy lố ra `-105m` đứng chờ.
3. **`test_battle_clamor_only_plays_on_actual_combat_clash`**: Khi 10 quái vừa spawn ở `122m` chưa chạm trán ai, số `combatants` truyền vào `SoundFX` phải bằng **`0`** (`amb_battle_clamor` tắt); chỉ khi lính và quái áp sát đánh nhau mới tăng `combatants > 0`.
4. **`test_gate_lv3_faces_outward_and_supports_360_rotation`**: Đặt/nâng cấp `gate_lv3` ở tường Bắc tự quay mặt tiền ra ngoài (`180°`), và bấm xoay `[R]` tuần tự đi qua đủ `0° → 90° → 180° → 270°` không lệch ô lưới.
