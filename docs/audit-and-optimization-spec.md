# Báo cáo Rà soát Toàn diện & Đặc tả Tối ưu Logic / Đường đi (`audit-and-optimization-spec.md`)

Tài liệu này tổng hợp kết quả rà soát toàn bộ mã nguồn hiện tại của dự án (`core/` và `scenes/`), chỉ rõ nguyên nhân gốc rễ của các vấn đề bạn vừa gặp (đường đi vướng block cao, thợ bu lại một chỗ, thợ mỏ chỉ đào đá bỏ quên quặng sắt) cùng **các lỗi logic tiềm ẩn khác** và giải pháp khắc phục triệt để.

---

## Phần 1. Ba vấn đề bạn vừa phát hiện (Nguyên nhân & Giải pháp)

### 1.1. Vì sao Thợ mỏ chỉ đào Đá mà không bao giờ đào Quặng sắt?
- **Nguyên nhân trong code (`core/resource_layout.gd` & `scenes/map/world.gd` dòng 603–608):**
  - Mảng `_resource_nodes` được khởi tạo theo thứ tự cứng: 30 Cây (`0..29`) → **16 Mỏ đá (`30..45`)** → **10 Mỏ sắt (`46..55`)**.
  - Hàm `_step_miners()` tìm mỏ bằng vòng lặp `for rn in _resource_nodes:` từ đầu mảng và `break` ngay ở mỏ đầu tiên còn trữ lượng (`remaining > 0`).
  - Vì mỏ đá cạn sau 15 giây lại tự hồi lại, 16 mỏ đá đứng đầu không bao giờ cạn hết cùng lúc → vòng lặp **luôn dừng ở mỏ đá**, không bao giờ chạy tới chỉ số `46..55` của mỏ quặng sắt!
- **Giải pháp chuẩn:**
  - Khi Thợ mỏ tìm điểm khai thác mới, so sánh tồn kho hiện tại `stockpile.stored("iron_ore")` và `stockpile.stored("stone")`:
    - Loại nào trong kho đang **ít hơn** thì lọc ưu tiên tìm mỏ của loại đó trước (nếu loại đó tạm hết sạch trên bản đồ mới chuyển sang loại kia).
    - Nếu thuê nhiều Thợ mỏ, tính cả lượng hàng các thợ khác đang nhắm tới để chia đều giữa Đá và Quặng sắt.

### 1.2. Vì sao Tiều phu và Thợ mỏ không tản ra nhiều hướng mà đi chung một đoàn?
- **Nguyên nhân trong code (`scenes/map/world.gd` dòng 539–544 & 603–608):**
  - Cả Tiều phu lẫn Thợ mỏ không lưu mục tiêu riêng (`target_idx`) và đều lấy **phần tử đầu tiên còn hàng trong mảng** (`break` ngay lập tức).
  - Do đó, dù thuê 5 hay 10 thợ, tất cả đều nhắm vào **cùng 1 cái cây / cùng 1 tảng đá**, cây đó đổ xong cả đoàn lại kéo sang cây tiếp theo.
- **Giải pháp chuẩn (Phân tán đa hướng - Smart Worker Distribution):**
  1. Mỗi thợ lưu cố định `target_idx` của chuyến hiện tại (chỉ đổi khi điểm đó đã cạn).
  2. Đếm số thợ đang nhắm vào từng điểm (`assigned_count[idx]`), **giới hạn tối đa 2 thợ / 1 điểm tài nguyên**.
  3. Chấm điểm chọn cây/mỏ theo công thức:
     $$\text{Score} = \text{Khoảng cách tới xưởng} + 18.0 \times \text{assigned\_count} + \text{random}(0, 12)$$
     Nhờ hệ số phạt `+18 m` cho điểm đã có người làm và nhiễu khoảng cách nhẹ, các thợ sẽ **tự động tỏa ra nhiều phía Đông / Tây / Nam / Bắc** quanh thành nhìn rất tự nhiên và sinh động.

### 1.3. Tối ưu đường đi khi gặp Block cao / Vách đá / Sông nước
- **Nguyên nhân trong code hiện tại:**
  - **Với Lính & Quái (`soldier.gd` dòng 142, `enemy.gd` dòng 171):**
    - `probe_xf.origin.y += 0.9` kết hợp điều kiện `elif is_on_wall() and steer == dir: velocity.y = 8.5`.
    - Khi gặp bậc cao `1.0 m` (2 bậc `0.5 m` liền nhau — hoàn toàn nhảy qua được vì sức bật `8.5 m/s` đạt độ cao `~1.8 m`), tia dò ở `+0.9 m` tưởng nhầm là tường cao nên bẻ lái `steer != dir` → **tắt mất lệnh nhảy**, khiến nhân vật cứ lượn qua lượn lại dưới chân đồi thay vì nhảy lên!
    - Khi gặp vách núi thật sự cao (`≥ 2.0 m` hoặc tường thành dài), tầm dò `1.3 m` quá ngắn làm nhân vật cạ sát vào tường rồi đảo hướng liên tục.
  - **Với Tiều phu & Thợ mỏ (`world.gd` dòng 518–531):**
    - `_steer_worker_step` không lưu hướng rẽ (`avoid_sign`) qua các khung hình: khung hình trước rẽ `+45°`, khung hình sau quay lại hướng đích lại đụng vách cũ → bị rung/khựng tại chỗ, đồng thời chưa né mặt nước sâu (`WATER`).
- **Giải pháp chuẩn (Phân tầng Nhảy vs. Đi vòng + Lưới tìm đường A\* nhẹ):**
  1. **Tự động phân biệt "Bậc nhảy được" và "Vách phải đi vòng":**
     - Đo chênh lệch độ cao phía trước `Δh = ground_y(ahead) - current_y`:
       - Nếu `0.4 m ≤ Δh ≤ 1.5 m` (và không phải tường thành): **đi thẳng + tự bật nhảy (`velocity.y = 8.5`)**.
       - Nếu `Δh > 1.5 m`, hoặc gặp tường thành (`StaticBody3D`), hoặc gặp nước sâu (với thợ): **không nhảy**, chuyển sang đi vòng.
  2. **Tìm đường vòng mượt (Grid A\* thô 4×4 m cho Thợ & Wall-Following có nhớ hướng cho Lính/Quái):**
     - Với **Tiều phu / Thợ mỏ**: tính danh sách tọa độ trung gian (`waypoints`) bằng **A\* trên lưới ô 4×4 m** từ Xưởng tới Cây/Mỏ (né các ô có `Δh > 1.5 m` giữa 2 ô kề và né lòng sông trừ cây cầu) → thợ sẽ tự biết **đi vòng qua sườn đồi thoai thoải hoặc đi qua cầu** cực kỳ thông minh!
     - Với **Lính / Quái** (cần phản ứng tức thời 60 FPS): quét tia 8 góc (`±30°, ±60°, ±90°, ±120°`) với tầm nhìn xa `2.5 m`, khóa hướng vòng (`_avoid_sign`) tối thiểu `1.0 giây` cho đến khi tia nhìn thẳng tới mục tiêu không còn bị chắn.

---

## Phần 2. Các Bug Logic Nghiêm trọng khác phát hiện khi rà soát Code

Ngoài 3 vấn đề trên, rà soát toàn bộ code cho thấy **9 lỗi logic** đang tồn tại cần sửa ngay để vòng chơi khép kín 100%:

| Mã lỗi | Mức độ | Mô tả lỗi & Vị trí trong code | Cách sửa |
| --- | --- | --- | --- |
| **BUG-01** | **Nghiêm trọng** | **Hạ Trùm không thắng game:** `EnemyCamp._on_enemy_down(id, gold, _is_boss)` bỏ qua cờ `_is_boss`, và `expedition.boss_killed()` chưa từng được gọi trong `world.gd`. Đánh chết Trùm không nhận thưởng thắng trận, không hiện màn chiến thắng, về thành Trùm lại hồi sinh. | Phát cờ `is_boss` từ `EnemyCamp` lên `World`; khi `is_boss == true` gọi `expedition.boss_killed()`, hiện thông báo Chiến thắng và lưu `boss_defeated = true`. |
| **BUG-02** | **Nghiêm trọng** | **Thứ tự khởi tạo làm Hang Trùm & Công trình quái đặt sai độ cao `y = 0`:** Trong `_spawn_environment_models()` (`world.gd` dòng 111–120), `_build_monster_fortresses()` và `_spawn_rich_world_props()` chạy **trước khi** khởi tạo `_tgen`! Lúc đó `_ground_y()` trả về `0.0` khiến toàn bộ thành trì Hang Trùm bị chìm dưới mặt bục cao `+3.0 m`. | Khởi tạo `_tgen` và `TerrainView` **đầu tiên** trước khi spawn bất kỳ công trình, bãi quái, rương hay cây cối nào. |
| **BUG-03** | **Cao** | **Nhà kho (`warehouse`) không tăng sức chứa kho:** `construction.start("warehouse", ...)` đặt `build_left = 20.0`, nhưng `world.gd` không gọi `construction.update(delta, stockpile)`. Khi tải lại save cũng không cộng lại `warehouse_count`. Kho luôn bị khóa cứng ở `200` dù xây nhiều Nhà kho. | Gọi `construction.update(delta, stockpile)` mỗi frame (hoặc hoàn tất ngay `build_left = 0` như các công trình khác hiện tại) và tính lại `stockpile.warehouse_count` theo số `warehouse` đang có cả khi xây, xóa lẫn khi tải save. |
| **BUG-04** | **Cao** | **Quái bắn cung trên đỉnh Tháp canh bị rơi xuống đất:** Quái trên tháp (`_place_tower_archer`, `y + 4.5 m`) chịu trọng lực `20 m/s²` mà đỉnh tháp không có sàn đỡ, khi aggro lại chạy bộ `CHASE` nên rơi khỏi tháp. | Thêm cờ `is_perched = true` cho xạ thủ trên tháp: giữ cố định vị trí đứng trên đỉnh tháp (tắt trọng lực & di chuyển ngang), chỉ xoay người bắn tên xuống khi mục tiêu vào tầm `15 m`. |
| **BUG-05** | **Cao** | **Vùng thành vẫn tính hình tròn bán kính `8 m` thay vì hình vuông `40×40 m`:** `check_camp_entry` và giới hạn quái đuổi vẫn dùng `CAMP_RADIUS = 8.0`, nhỏ hơn nhiều so với khu đất xây thành `[-20, 20]`. | Chuyển toàn bộ kiểm tra trong/ngoài thành và chặn quái ngoài thành sang `CityZone.contains(pos)` (`[-20, 20]`). |
| **BUG-06** | **Trung bình** | **Tướng gục (`_on_defeated`) không hiện lại lính đã chết & không tự lưu:** Khi thua trận đưa về thành, máu lính được hồi nhưng `s.visible` vẫn `false` (lính tàng hình), và chưa gọi `_auto_save()`. | Trong `_on_defeated()`, đặt lại vị trí toàn quân về thành, bật `s.visible = true`, ẩn thanh máu phụ và gọi `_auto_save()`. |
| **BUG-07** | **Trung bình** | **Nâng cấp Tháp canh (lv2, lv3) không tăng sức mạnh:** `_step_watchtowers` đang viết cứng `12` sát thương và tầm `14 m` thay vì lấy theo cấp từ `Tower.stats(level)`. | Đọc `Tower.stats(wt["level"])` (lv1: 12/14m, lv2: 18/15m, lv3: 26/16m) và cập nhật `wt["level"]` khi bấm Nâng cấp. |
| **BUG-08** | **Trung bình** | **Rương mở xong không đổi hình & chưa nạp từ Save:** `_on_authenticated` chưa nạp `chests_opened`, và rương mở rồi vẫn mang hình rương đóng. | Nạp `expedition.chests_opened` khi tải save; rương đã mở chuyển sang mô hình `treasure_chest_open.glb` (hoặc chạy animation `open`). |
| **BUG-09** | **Bổ sung vòng chơi** | **Lò rèn (`forge`), Xưởng giáp (`armory`) và Nâng cấp cấp lính chưa có nút dùng trên UI:** Người chơi đã sản xuất được Thỏi sắt & Ván/Đá khối và xây được Lò rèn/Xưởng giáp nhưng chưa có tab UI để nâng cấp Vũ khí, Giáp và Cấp lính. | Thêm tab **`Rèn & Nâng cấp`** trong Cửa hàng `B`: cho phép nâng Cấp lính (1→3), Vũ khí (0→3, cần Lò rèn) và Giáp (0→3, cần Xưởng giáp), áp dụng ngay vào sát thương & máu thực chiến của quân lính. |

---

## Phần 3. Kế hoạch Thực hiện Đề xuất

Nếu bạn duyệt bản rà soát này, mình sẽ thực hiện theo 3 bước gọn gàng và viết đầy đủ unit/integration test cho từng phần:

1. **Bước 1 (AI Thợ & Đường đi):** Sửa phân bổ Thợ mỏ (cân bằng Đá & Quặng sắt), Tiều phu/Thợ mỏ tản ra đa hướng (tối đa 2 thợ/điểm), tìm đường A\* thô 4×4 m cho thợ và hoàn thiện cơ chế phân biệt Nhảy / Đi vòng cho Lính & Quái.
2. **Bước 2 (Sửa dứt điểm BUG-01 → BUG-08):** Sửa thứ tự khởi tạo `_tgen`, thắng game khi hạ Trùm, xạ thủ đứng cố định trên tháp, sức chứa Nhà kho, vùng thành `40×40 m`, hồi lính khi thua, sức mạnh Tháp canh theo cấp và lưu/mở Rương.
3. **Bước 3 (Khép kín vòng chơi BUG-09):** Mở tab **Rèn & Nâng cấp** để Lò rèn, Xưởng giáp và Thỏi sắt phát huy đúng tác dụng nâng sức mạnh quân đội đi công thành Hang Trùm.
