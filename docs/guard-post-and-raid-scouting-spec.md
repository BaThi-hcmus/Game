# Đặc Tả Hệ Thống Trạm Gác 3 Cấp, Lính Truyền Tin & Khoảng Cách Chiến Trường (`guard-post-and-raid-scouting-spec.md`)

Tài liệu này đặc tả chi tiết việc tái bố trí khoảng cách chiến trường (**dời Trại Quái #1 ra xa**, **mở rộng biên Nam & đẩy điểm xuất phát Quái Tập Kích ra ngoài vòng Trạm Gác**), kết hợp **nâng cấp Trạm Gác Cấp 1 → 3** và cơ chế **Lính Truyền Tin chạy về thành cấp báo** nhằm biến Trạm Gác thành tuyến phòng thủ chiến lược đúng nghĩa.

---

## 1. Phân Tích Bất Cập Hiện Tại Trong Code

1. **Trại Quái #1 (`camp_1`) nằm quá sát thành trì:**
   - Trong `config/world.json` và `scenes/map/world.gd`, biên thành mặc định ở `[-20..20] × [-20..20]`, cầu đá bắc qua sông ở `(0, -30)`, còn `camp_1` nằm ngay tại **`(0, -55)`** (chỉ cách tường thành Bắc `35m` và cách đầu cầu `25m`).
   - Vị trí này án ngữ ngay cửa ngõ phía Bắc, khiến người chơi không có không gian trống (`-40m → -85m`) để cắm Trạm Gác tiền tiêu bên kia cầu.
2. **Điểm xuất phát Quái Tập Kích (`Raid`) quá gần & biên Nam bản đồ bị hẹp:**
   - Trong `world.gd` (`_find_dry_raid_spawn`), quái tập kích hiện sinh ra ở khoảng cách chỉ **`45m – 54m`** tính từ tâm thành (tức chỉ cách tường thành `25m – 34m`!).
   - Trong khi đó, Trạm Gác cho phép đặt xa tới **`90m`** (`post_range_from_hall: 90`). Hậu quả là quái tập kích thường **sinh ra ngay sau lưng Trạm Gác**, làm Trạm Gác mất tác dụng đánh chặn từ xa.
   - Riêng hướng Nam (`+Z`), biên bản đồ `z_max` trong `config/world.json` hiện chỉ là `80` (trừ `10m` núi biên giới chỉ còn tới `z = 70`), không đủ đất để quái xuất phát xa hơn Trạm Gác.
3. **Báo động "thần giao cách cảm" làm giảm vai trò Trạm Gác:**
   - Hiện tại trong `_on_raid_group_due()`, vừa sinh quái ở biên là hệ thống lập tức gọi `alert_system.report_threat(...)`. Đồn Trưởng và bảng HUD biết ngay hướng, số lượng và sức mạnh địch dù hướng đó **không hề có một bóng lính canh nào**.

---

## 2. Tái Quy Hoạch Không Gian Bản Đồ & Khoảng Cách Tập Kích

### 2.1. Sơ Đồ Các Vòng Chiến Thuật Tính Từ Tâm Thành `(0, 0)`

```mermaid
flowchart LR
    A["Thành Trì Cốt Lõi<br/>0m – 20m"] --> B[" Sông & Vùng Đệm Gần<br/>20m – 40m"]
    B --> C["Vành Đai Trạm Gác Tiền Tiêu<br/>40m – 90m"]
    C --> D["Trại Quái #1 Mới & Rừng Xa<br/>92m – 115m"]
    D --> E["Điểm Xuất Phát Quái Tập Kích<br/>115m – 135m"]
```

### 2.2. Dời Trại Quái #1 (`camp_1`) & Điều Chỉnh Đường Mòn
- **Vị trí cũ của `camp_1`:** `(0, -55)` (cách tâm thành `55m`).
- **Vị trí mới của `camp_1`:** **`(-18, -96)`** (cách tâm thành **`~98m`**, cách cầu đá `66m`, nằm lệch nhẹ về Tây-Bắc để nhường trục đường chính `(0, -40..-85)` thông thoáng cho người chơi lập Trạm Gác tiền tiêu bên kia sông!).
- Kiểm tra khoảng cách an toàn với các công trình/địa hình khác:
  - Cách sông (`rz ≈ -30 + 12*sin(x*0.03) ≈ -36`): `60m` (hoàn toàn trên đất khô, không chạm sông).
  - Cách `camp_2 (-85, -100)`: `~67m`.
  - Cách `camp_3 (85, -110)`: `~104m`.
  - Cách `boss_lair (0, -170)`: `~76m`.
- Cập nhật mảng `"paths"` trong `config/world.json` nối từ cầu `(0, -30)` → ngã ba tiền tiêu `(0, -68)` → tỏa đi `camp_1 (-18, -96)`, `camp_2 (-85, -100)`, `camp_3 (85, -110)` và `boss_lair (0, -170)`.

### 2.3. Mở Rộng Biên Nam Bản Đồ & Đẩy Xa Điểm Spawn Raid (`115m – 135m`)
1. **Mở rộng biên Nam (`+Z`) của bản đồ:**
   - Tăng `map.z_max` trong `config/world.json` từ `80` → **`155`** (đồng bộ `TerrainView` `z_max = 155` và `TerrainGen.CACHE_Z_MAX = 160`).
   - Nhờ vậy cả 4 hướng **Bắc (`-220`), Đông (`+200`), Nam (`+155`), Tây (`-200`)** đều có dư địa >= `140m` tính từ tâm thành.
2. **Khoảng cách xuất phát mới của Quái Tập Kích (`spawn_distance`):**
   - Cập nhật `spawn_distance` trong `config/raids.json` từ `80` → **`122`**.
   - Công thức `_find_dry_raid_spawn(dir_idx)` mới đảm bảo điểm sinh quái luôn thỏa mãn **cả 2 điều kiện**:
     - Cách tâm thành tối thiểu **`118m – 132m`** (luôn nằm **ngoài** bán kính đặt Trạm Gác tối đa `90m` ít nhất `28m – 42m`!).
     - Nếu người chơi đã mua mở rộng lãnh thổ về hướng đó (`max_extent`), điểm sinh quái tự lùi thêm `max(122.0, max_extent + 65.0)` (kẹp an toàn trước dãy núi biên giới `15m`) và luôn tránh mặt nước (`Surface.WATER`).

---

## 3. Hệ Thống Trạm Gác 3 Cấp (`Guard Post Lv1 → Lv3`)

### 3.1. Bảng Chỉ Số & Chi Phí Theo Cấp Độ
Trạm Gác có thể đặt **trong thành** hoặc **ngoài thành (tới `90m`)**. Cả 2 loại đều cho phép chọn trong chế độ **Chỉnh sửa (`[U] Nâng cấp`)** lên Cấp 2 và Cấp 3 (giới hạn bởi cấp Nhà chính):

| Cấp | Yêu cầu Nhà chính | Chi phí xây / nâng cấp | Máu (`MAX_HP`) | Tầm phát hiện (`detect_radius`) | Tầm đánh chặn (`leash_radius`) | Tốc chạy Lính truyền tin | Buff cho Đội lính gác tại trạm |
| :-: | :-: | :--- | :-: | :-: | :-: | :-: | :--- |
| **Cấp 1** | Cấp 1 | `30 Gỗ + 20 Đá` | `700` | **`22 m`** | `28 m` | **`+25%`** (`×1.25`) | Hồi `1%` máu/giây khi đứng gác |
| **Cấp 2** | Cấp 2 | `35 Ván + 25 Đá khối + 80 Vàng` | `1.200` | **`34 m`** | `36 m` | **`+40%`** (`×1.40`) | Hồi `1.5%` máu/giây, **`-10%` sát thương nhận** |
| **Cấp 3** | Cấp 3 | `55 Ván + 45 Đá khối + 20 Thỏi sắt + 180 Vàng` | `1.900` | **`48 m`** | `44 m` | **`+55%`** (`×1.55`) | Hồi `2%` máu/giây, **`-18%` sát thương nhận & `+12%` sát thương** |

> [!TIP]
> Với Trạm Gác **Cấp 3** cắm ở cự ly `75m` và tầm phát hiện `48m`, đội gác sẽ phát hiện toán quái ngay từ cự ly **`~123m`** (vừa chớm xuất hiện ở bìa rừng!), cho Lính truyền tin và Đồn Trưởng dư dả thời gian điều đại quân ra đón lõng trước khi địch qua cầu!

### 3.2. Mô Tả Thiết Kế File `.glb` Cho Trạm Gác (Khi Bạn Thiết Kế Model)
- **Kích thước đế chuẩn:** gói gọn trong diện tích `3.2m × 3.2m` (tương ứng `1×1` hoặc `2×2` ô thoáng ngoài thực địa, tâm `(0, 0, 0)` nằm ngay mặt đất `y = 0`).
- **Cấp 1 *(Đã có sẵn bằng tổ hợp `camp_banner` + `weapon_rack` + `torch_post` trên bệ gỗ, hoặc có thể thay bằng `guard_post_lv1.glb`)*:** Bệ gỗ thấp sơ khai, cọc cờ vải và giá giáo.
- **`guard_post_lv2.glb` (Trạm Gác Cấp 2 — Chòi Canh Gỗ Đá):**
  - Cao khoảng `3.8m – 4.4m`: nền lát đá hộc bo viền, dựng 4 cột gỗ lớn có mái dốc lợp ván che mưa nắng, lan can gỗ thấp bao quanh, 1 chậu lửa/đuốc sắt treo góc cột và cờ hiệu lớn hơn để nhìn từ xa thấy rõ đã lên cấp 2.
- **`guard_post_lv3.glb` (Trạm Gác Cấp 3 — Vọng Gác Pháo Đài Đá Bọc Sắt):**
  - Cao khoảng `5.0m – 5.8m` (nhấp nhô thấp hơn Tháp Canh `watchtower_lv3` để phân biệt rõ vai trò): chân đài xây đá khối kiên cố có bậc tam cấp, tầng gác có mái ngói/đá viền sắt, treo **tù và đồng / chuông báo động** bên hông cột, 2 ngọn đuốc lửa đỏ và kỳ đài cao trên đỉnh.
- *Lưu ý tương thích:* Nếu chưa có file `guard_post_lv2.glb` / `guard_post_lv3.glb` ngay, code sẽ hỗ trợ fallback tự động (nâng nền đá + thêm đuốc/cờ phụ) và tự nhận file `.glb` ngay khi bạn bỏ vào `assets/models/`.

---

## 4. Cơ Chế Phát Hiện Địch & Lính Truyền Tin (`Scout Messenger Flow`)

### 4.1. Lưu Đồ Hoạt Động Từ Lúc Quái Xuất Hiện Đến Khi Viện Binh Tới

```mermaid
sequenceDiagram
    participant R as Toán Quái Tập Kích (122m)
    participant GP as Trạm Gác & Đội Canh (65m–80m)
    participant M as Lính Truyền Tin (1 Quân)
    participant TH as Thành Trì / Đồn Trưởng (0m)

    R->>GP: Hành quân âm thầm từ 122m vào (Chưa có Báo động HUD!)
    Note over R,GP: Chạm bán kính detect_radius (22m / 34m / 48m)
    GP->>M: Cử 1 Lính nhanh nhất tách đội làm Lính Truyền Tin
    GP->>R: Các lính còn lại ở lại Trạm Gác đánh chặn / cầm chân địch!
    M->>TH: Cắm đầu chạy nước rút về Thành (+25% / +40% / +55% tốc độ, không ham đánh)
    Note over M,TH: Chạm cổng/vành đai Thành (<= 22m từ Nhà chính)
    M->>TH: Hô vang Cấp Báo! (Phát tù và + Hiện Cảnh Báo Đỏ trên HUD + Vị trí & Quân số địch)
    TH->>GP: Đồn Trưởng bắt đầu điều quân Đồn Trú chạy ra chi viện
    M->>GP: Lính Truyền Tin quay đầu chạy cùng đoàn viện binh ra lại Trạm Gác!
```

### 4.2. Luật Chi Tiết Cho Từng Tình Huống (Đảm Bảo Không Kẹt Logic)

1. **Khi Quái Tập Kích vừa sinh ra ở `~122m`:**
   - **KHÔNG** gọi `alert_system.report_threat()` ngay lúc spawn nữa.
   - Toán quái âm thầm hành quân về phía Thành Trì (tạo yếu tố "Sương mù chiến tranh" thực sự).
2. **Khi Toán Quái lọt vào `detect_radius(post_level)` của một Trạm Gác có lính đang đồn trú:**
   - Trạm Gác ghi nhận gói tin tình báo: `{direction, enemy_pos, enemy_count, enemy_power, post_id}` và đánh dấu `report_cooldown = 18.0s` cho toán quái đó (để không cử 3–4 người chạy về báo trùng cùng 1 tin).
   - **Quy tắc chọn Lính Truyền Tin (`pick_messenger`) trong Đội canh gác (`Squad`):**
     - Ưu tiên chọn đơn vị còn sống có **tốc độ chạy cơ bản cao nhất** (Kỵ binh → Bộ binh → Cung thủ; **không** chọn Phó Chỉ Huy `Lieutenant` nếu trong đội còn lính thường, để Phó Chỉ Huy ở lại giữ hào quang buff cho đội chặn địch!).
     - **Nếu đội có `>= 2` lính:** **1 lính** chuyển sang trạng thái `AssignState.MESSENGER`, các lính còn lại chuyển sang `AssignState.ENGAGE` lao ra cầm chân toán quái tại Trạm Gác.
     - **Nếu đội chỉ có đúng `1` lính duy nhất:** Lính đó ưu tiên chuyển sang `AssignState.MESSENGER` chạy ngay về thành báo tin (thay vì đứng lại tự sát 1 chọi 15 mà thành không hề hay biết!).
3. **Hành vi của Lính Truyền Tin trên đường chạy về Thành (`AssignState.MESSENGER`):**
   - Bỏ qua toàn bộ aggro dọc đường (không dừng lại chém quái), tìm đường ngắn nhất chạy thẳng về vành đai Thành Trì (`dist_to_hall <= 22.0m`).
   - Được nhận hệ số tốc độ `messenger_speed_mul` (`1.25 / 1.40 / 1.55` theo cấp Trạm Gác) và hiển thị nhãn nhỏ trên đầu **`📯 Báo tin!`** để người chơi nhìn thấy trực quan một người lính đang hớt hải chạy về doanh trại!
   - **Khi về tới Thành (`dist_to_hall <= 22.0m`):**
     - Kích hoạt `alert_system.report_threat(...)` với đầy đủ thông tin đã trinh sát được!
     - Phát âm thanh tù và đồng minh (`horn_ally_command`) + hiện thông báo trên HUD: *"📯 Lính truyền tin từ Trạm gác #X cấp báo: Phát hiện Y quái hướng [Bắc/Đông/Nam/Tây]!"*.
     - Đồn Trưởng (`GarrisonCommander`) nhận được `Alert` ngay từ lúc quái còn đang bị cầm chân ngoài `65m – 85m`, lập tức xuất quân ra ứng cứu!
     - Bản thân Lính Truyền Tin sau khi báo tin xong lập tức chuyển về trạng thái chiến đấu của đội (`MOVING_TO_POST` / `ENGAGE`) chạy ngược ra sát cánh cùng đồng đội.
   - **Trường hợp rủi ro Lính Truyền Tin bị quái bắn hạ dọc đường (`is_down()`):**
     - Nếu chẳng may Lính Truyền Tin ngã xuống trước khi về tới Thành: sau `3.0 giây` nếu toán quái vẫn đang giao tranh tại Trạm Gác và còn lính sống sót, Trạm Gác được phép cử người thứ 2 chạy về báo tin tiếp.
4. **Trường hợp Hướng Tập Kích KHÔNG đặt Trạm Gác (hoặc Trạm Gác bỏ trống không có lính):**
   - Không có ai phát hiện từ xa!
   - Toán quái đi thẳng một mạch tới sát **Tầm nhìn Thành Trì / Tháp Canh (`<= 30m` tính từ biên lãnh thổ `TerritorySystem`, hoặc ngay khi quái đánh nhát đầu tiên vào bất kỳ công trình/lính đồn trú nào của thành)**.
   - Lúc đó chuông báo động tại thành mới vang lên (`report_threat`) — người chơi và Đồn Trưởng bị mất hoàn toàn thời gian chuẩn bị sớm, buộc tường thành phải chịu đòn trực tiếp trong lúc chờ Đồn Trưởng tập hợp quân (`reaction_delay_sec`).

---

## 5. Lưu Trữ Dữ Liệu (`SaveData`) & Quản Lý Trạm Gác Ngoài Thành

- Mở rộng cấu trúc dữ liệu `posts[pid]` trong `CommandCenter` (`to_save_dict` / `load_save_dict`):
  - Lưu đầy đủ `"level": 1..3`, `"hp"`, `"max_hp"`, `"paid"` cho cả Trạm Gác đặt ngoài lãnh thổ (`building_id == -1`) lẫn Trạm Gác đặt trong thành (`building_id > 0`).
  - Khi người chơi bấm **`[K] Cất vào túi`** hoặc **`[X] Xóa (hoàn 50%)`** trên một Trạm Gác Cấp 2/3 ngoài thành, hệ thống giữ nguyên cấp độ trong `BuildingInventory` và tính hoàn trả 50% tổng tài nguyên đã nâng cấp giống hệt các công trình trong thành.
  - Tương thích ngược 100% với file save hiện tại (`save_thi.json`): các Trạm Gác cũ chưa có trường `"level"` tự động mặc định là `Cấp 1` (`700/700 HP`).

---

## 6. Kế Hoạch Kiểm Thử Tự Động GUT (Khi Bắt Đầu Code)

Khi triển khai code ở bước tiếp theo, sẽ viết bộ test `tests/unit/test_m38_guard_post_scouting.gd` kiểm tra **6 tiêu chí chấp nhận (`AC94 – AC99`)**:

| Mã AC | Kịch bản kiểm thử | Kết quả bắt buộc |
| :-: | :--- | :--- |
| **AC94** | **Vị trí mới `camp_1` & Biên Nam bản đồ** | `camp_1` nằm cách tâm thành `>= 90m`, không đè lên sông/hồ; biên `z_max >= 150` có địa hình & va chạm hợp lệ. |
| **AC95** | **Khoảng cách Spawn Quái Tập Kích** | Điểm spawn của cả 4 hướng Bắc/Đông/Nam/Tây đều nằm trên đất khô, cách tâm thành `>= 115m` (xa hơn vòng Trạm Gác tối đa `90m`). |
| **AC96** | **Nâng cấp Trạm Gác Cấp 1 → 2 → 3 (Trong & Ngoài thành)** | Kiểm tra nâng cấp tốn đúng tài nguyên, chặn đúng cấp Nhà chính, cập nhật đúng `MAX_HP` (`700 / 1200 / 1900`), `detect_radius` (`22 / 34 / 48m`), `messenger_speed_mul` (`1.25 / 1.40 / 1.55`) và lưu/đọc save chính xác. |
| **AC97** | **Không tự báo động khi chưa lộ diện (Fog of War)** | Khi quái tập kích vừa spawn ở `122m` trên hướng không có Trạm Gác, `alert_system.alerts` phải **rỗng (`0` alert)** cho tới khi quái tiến vào `<= 30m` quanh thành. |
| **AC98** | **Lính Truyền Tin tách đội chạy về Thành báo tin** | Đặt Trạm Gác Cấp 2 ở `(0, -70)` có 3 lính; khi quái tiến vào cự ly `-102m` (`dist = 32m <= 34m`), đúng **1 lính** chuyển sang `MESSENGER` chạy về thành (2 lính kia ở lại `ENGAGE`); `Alert` chỉ xuất hiện trên `AlertSystem` ngay khoảnh khắc Lính Truyền Tin chạm vành đai thành (`<= 22m`), sau đó lính đó quay lại chiến đấu. |
| **AC99** | **Trạm Gác chỉ có 1 lính duy nhất** | Khi đội gác chỉ có 1 người, phát hiện quái từ xa sẽ ưu tiên chạy về báo tin (`MESSENGER`) thay vì đứng lại chết lẻ loi mà không báo động được cho thành. |
