# Đặc Tả Kỹ Thuật Chi Tiết (M39): Biên Chế Quân Đội Theo Đội & Bản Đồ Chiến Lược Toàn Cục

> **Trạng thái:** Đặc tả kỹ thuật đầy đủ (Sẵn sàng triển khai theo từng Pha)  
> **Các file liên quan:**  
> - Config: `config/command.json`, `core/game_catalog.gd`  
> - Core Logic: `core/squad.gd`, `core/command_center.gd`, `core/garrison_commander.gd`  
> - Combat & Movement: `scenes/soldiers/soldier.gd`, `scenes/map/world.gd`  
> - UI & Strategic Map: `scenes/ui/hud.gd`, `scenes/ui/tactical_hud.gd`, `scenes/ui/strategic_map.gd` *(mới)*  
> - Automated Tests: `tests/unit/test_m39_strategic_squads_and_warmap.gd` *(mới)* + cập nhật hồi quy `test_m25_m30_raid_defense.gd`, `test_m31_garrison_commander.gd`, `test_m38_guard_post_scouting.gd`

---

## 1. Kiến Trúc Tổng Quan & Luồng Dữ Liệu

```mermaid
flowchart TD
    Shop["Cửa Hàng [B]\n- Tab Quân lính: Tuyển Bộ/Cung/Kỵ + Chiêu mộ Đồn Trưởng\n- Tab Rèn & Quân: Nâng cấp Lính, Vũ khí, Giáp + Thăng cấp Đồn Trưởng"]
    Reserve["Quân Dự Bị Doanh Trại\n(Reserve Pool - lính chưa thuộc Đội)"]
    CmdPanel["Bảng Chỉ Huy [T]\n- Tạo Đội (chọn Bộ/Cung/Kỵ ≤ 10)\n- ⚡ Tự Gom Đội Nhanh\n- ✏️ Bổ sung / Sửa quân số Đội\n- Gạt vai trò: 🏰 Trực Thành ↔ 🏇 Viễn Chinh\n- ⭐ Bầu Phó Chỉ Huy"]
    WarMap["Bản Đồ Chiến Lược [M / Click Minimap]\n- Bản đồ Địa hình + Biên giới Chính trị (Zoom/Pan)\n- Click Trạm gác (≤ 6m): Đồn trú & Lính truyền tin\n- Click đất trống: Điểm chốt chặn\n- Nhấp + Kéo vạch: Dàn quân 2 hàng theo đường kẻ\n- 🏰 Triệu hồi vào Thành & ↩️ Trở về vị trí cũ"]
    Delegation{"🤝 Ủy quyền Đồn Trưởng?\n(commander_delegated)"}
    ManualCtrl["👑 User trực tiếp chỉ huy\n(Giữ nguyên 100% vị trí & đường dàn trận của từng Đội;\nĐồn Trưởng chỉ buff Hào quang & tự vệ)"]
    AutoCtrl["🛡️ Đồn Trưởng tự điều phối\n(Điều Đội Trực Thành + Quân Dự Bị đánh chặn tập kích,\nbắn pháo sáng SOS khi quá tải)"]

    Shop -->|"Lính mới mua"| Reserve
    Reserve <-->|"Tạo / Sửa / Giải tán Đội"| CmdPanel
    CmdPanel -->|"Các Đội 🏰 Trực Thành"| WarMap
    WarMap --> Delegation
    Delegation -->|"TẮT (Mặc định)"| ManualCtrl
    Delegation -->|"BẬT"| AutoCtrl
```

---

## 2. Đặc Tả Chi Tiết Cơ Chế "Quân Dự Bị" (Khi User Chưa Chia Đội)

### 2.1. Định nghĩa `Reserve Pool` (Quân Dự Bị Doanh Trại)
Một binh sĩ `u` (`UnitState`) được coi là thuộc **Quân Dự Bị** khi và chỉ khi:
- `int(unit_tasks[u.id]["squad_id"]) <= 0` (chưa nằm trong bất kỳ `Squad` nào).

### 2.2. Nguồn sinh ra Quân Dự Bị
1. **Tuyển quân mới** ở Tab `Quân lính` (Bộ binh / Cung thủ / Kỵ binh) → mặc định vào `Reserve Pool` (`squad_id = -1`, `state = AssignState.GARRISON`).
2. **Giải tán Đội (`🗑️ Giải tán`)** hoặc **Giảm bớt quân số Đội (`✏️ Sửa quân số`)** → những lính rút ra quay về `Reserve Pool`.

### 2.3. Hành vi của Quân Dự Bị trong từng tình huống
| Tình huống | Hành vi của Quân Dự Bị |
| :--- | :--- |
| **Bình thường (Hòa bình)** | Đứng theo vòng gác nội thành quanh Nhà chính (`CommandCenter.garrison_slot_pos`), tự hồi máu `1%/s` nếu bị thương. |
| **Quái tràn vào sát sân Nhà chính (`≤ 20m`)** | Tự động chuyển sang `ENGAGE` đánh trả quái trong bán kính kìm chân `26m` quanh Nhà chính để tự vệ (không bao giờ đứng nhìn Nhà chính bị đập). |
| **Khi bật `🤝 Ủy quyền Đồn Trưởng`** | Đồn Trưởng được phép điều động **cả các Đội `🏰 Trực Thành` lẫn toàn bộ `Quân Dự Bị`** ra nghênh chiến các mũi tập kích. |
| **Khi `👑 User tự chỉ huy` & mở Bảng Chỉ Huy `[T]`** | Đầu bảng hiện thẻ `🪖 Quân Dự Bị: X Bộ • Y Cung • Z Kỵ` cùng nút **`➕ Tạo Đội`** và nút **`⚡ Tự Gom Đội Nhanh`** (1 click tự chia hết Quân Dự Bị thành các Đội `≤ 10` quân, tỷ lệ cân bằng Cận chiến + Cung thủ). |
| **Khi `👑 User tự chỉ huy` & mở Bản Đồ Chiến Lược `[M]`** | Nếu `Quân Dự Bị > 0`, cột trái hiện thẻ đặc biệt **`⚡ Quân Dự Bị Chưa Chia Đội (N lính)`**. Nếu user chọn thẻ này rồi click/vẽ đường trên bản đồ và bấm `✔ Xong`, hệ thống **tự động đóng gói tối đa `10` lính dự bị đầu tiên thành một Đội mới** và lập tức thực thi lệnh dàn quân đó! User không bao giờ bị gián đoạn thao tác giữa trận chiến. |

---

## 3. Đặc Tả Phần 1 — Cửa Hàng `[B]` & Bảng Chỉ Huy Biên Chế Đội `[T]`

### 3.1. Cửa Hàng `[Phím B]` — Tích hợp Đồn Trưởng
1. **Tab 1 (`Quân lính`):**
   - Giữ 3 mục tuyển Bộ binh (`50G`), Cung thủ (`70G`), Kỵ binh (`100G`).
   - Thêm mục thứ 4: **`Chiêu mộ Đồn Trưởng (Phó Doanh Trại)`** (model preview: `garrison_commander`):
     - **Khi `garrison_commander.level == 0`:**
       - Nhãn nút: `"🎖️ Chiêu mộ Đồn Trưởng — 300 Vàng, 30 Ván, 20 Đá khối"`
       - Mô tả: `"Nhân vật chỉ huy phòng thủ nội thành (tối đa 1 người). Có thể nhận Ủy quyền tự động điều quân chặn quái tập kích và phát hào quang thủ thành ở Cấp 2–3."`
       - Click: gọi `garrison_commander.appoint_or_upgrade(...)` (chỉ cho phép từ `0 -> 1`).
     - **Khi `garrison_commander.level >= 1`:**
       - Nhãn nút: `"✅ Đã chiêu mộ: %s (Cấp %d)"` (ví dụ: *Đồn Trưởng Tập Sự (Cấp 1)*).
       - `disabled = true` (khóa không cho mua người thứ 2; tooltip nhắc: *"Đã có Đồn Trưởng tại Bàn Sa Bàn. Sang tab 'Rèn & Quân' để thăng cấp!"*).
2. **Tab 5 (`Rèn & Quân`):**
   - Thêm thẻ đầu tiên: **`🎖️ Thăng cấp Đồn Trưởng`** (model preview: `garrison_commander` hoặc `war_table`):
     - **Nếu `level == 0`:** Nút `disabled = true`, nhãn `"🔒 Thăng cấp Đồn Trưởng (Cần chiêu mộ ở tab Quân lính trước)"`.
     - **Nếu `level == 1`:** Nhãn `"⬆️ Thăng cấp Đồn Trưởng Cấp 2 — 600 Vàng, 60 Ván, 50 Đá khối, 30 Thỏi sắt (Cần Nhà chính C2 + Lò luyện)"`. Mô tả rõ chỉ số tăng: `"Máu 450→750 • Phản ứng 10s→5.5s • Chỉ huy 2 mặt trận • Hào quang -10% sát thương nhận"`.
     - **Nếu `level == 2`:** Nhãn `"⬆️ Thăng cấp Đại Đô Đốc Cấp 3 — 1200 Vàng, 100 Ván, 80 Đá khối, 70 Thỏi sắt (Cần Nhà chính C3 + Lò rèn)"`. Mô tả: `"Máu 750→1200 • Phản ứng 5.5s→2.5s • Chỉ huy 3 mặt trận • Hào quang +15% Công & -15% Sát thương nhận"`.
     - **Nếu `level == 3`:** Nút `disabled = true`, nhãn `"👑 Đồn Trưởng đã đạt Cấp tối đa (Đại Đô Đốc Cấp 3)"`.

### 3.2. Bảng Chỉ Huy `[Phím T]` — Giao diện Quản lý Đội (Squad Roster)
Xóa bỏ Card Đồn Trưởng và Card đếm lẻ lính Viễn chinh cũ. Bố cục mới của Bảng Chỉ Huy `[T]` gồm **3 khu vực rõ ràng**:

1. **Thanh Tổng Quan & Quân Dự Bị (Trên cùng):**
   - Hiển thị: `🪖 Quân Dự Bị: X Bộ binh • Y Cung thủ • Z Kỵ binh  |  🎖️ Số Đội: K / 12  |  ⭐ Phó chỉ huy: L / Max`
   - Cụm nút thao tác:
     - **`➕ Tạo Đội Mới`**: Mở khung chọn thành phần binh chủng ngay bên dưới.
     - **`⚡ Tự Gom Đội Nhanh`**: Tự động chia toàn bộ Quân Dự Bị thành các Đội mới (mỗi Đội tối đa `10` lính, phân bổ tỷ lệ cân bằng Bộ/Kỵ + Cung).
     - **`🗺️ Mở Bản Đồ Chiến Lược [M]`**: Chuyển thẳng sang Bản đồ lớn để bày binh bố trận.

2. **Khung Tạo Đội / Sửa Quân Số Đội (Inline Collapsible Card hoặc Sub-Modal):**
   - Ô nhập `Tên Đội` (mặc định: `"Đội %d"`).
   - 3 dòng chọn số lượng (lấy từ nguồn `Quân Dự Bị` + số quân hiện có của chính Đội đó nếu đang ở chế độ `✏️ Sửa đội`):
     - `⚔️ Bộ binh:  [ − ]  count / avail  [ + ]  [Tối đa]`
     - `🏹 Cung thủ: [ − ]  count / avail  [ + ]  [Tối đa]`
     - `🐴 Kỵ binh:  [ − ]  count / avail  [ + ]  [Tối đa]`
   - Ràng buộc cứng: `1 <= (inf_count + arc_count + cav_count) <= 10` (`max_squad_size = 10` trong `config/command.json`, nâng `max_squads` từ `6` lên `12`).
   - Nút chọn nhanh: `[⚖️ Cân bằng 6+4]`, `[🛡️ Toàn Cận chiến]`, `[🏹 Toàn Cung]`, `[🐴 Kỵ kích]`.
   - Nút xác nhận: **`✔ Lưu Đội`** / **`✖ Hủy`**.
   - *Quy tắc ưu tiên rút quân từ Dự Bị:* Ưu tiên chọn lính đang còn sống (`!is_down()`), máu cao nhất, và khi giảm quân số Đội thì **không loại Phó chỉ huy (`leader_id`)** trừ khi user rút sạch loại binh chủng đó.

3. **Danh Sách Các Đội Hiện Có (`Squad Cards`):**
   Mỗi Đội hiển thị trên 1 Card rõ ràng:
   - **Thông tin:** `[Tên Đội] (Sĩ số sống / Tổng sĩ số, tối đa 10)` — chi tiết icon binh chủng (`4⚔️ 4🏹 2🐴`), tên cấp bậc nếu có `⭐ Phó chỉ huy`, và **Trạng thái nhiệm vụ hiện tại** (*Đang ở trong Thành*, *Đồn trú Trạm gác #2*, *Chốt chặn tại (X, Z)*, *Dàn hàng phòng tuyến 18m*, hoặc *Đang đi theo Tướng*).
   - **Các nút trên từng Đội:**
     1. **Nút gạt vai trò:** **`🏰 Trực Thành`** ↔ **`🏇 Theo Tướng Viễn Chinh`**
        - Chuyển `🏰 → 🏇`: Kiểm tra khoảng cách Tướng tới tâm Thành / biên lãnh thổ `≤ 45m`. Nếu Tướng ở quá xa, hiện thông báo: *"Tướng đang ở quá xa thành (>45m), hãy quay về gần thành để đón Đội đi Viễn chinh!"*. Khi chuyển sang `🏇`, Đội tự xóa chốt gác cũ (`post_id = -1`, `order_type = FOLLOW_GENERAL`) và nhập đội hình hộ tống quanh Tướng.
        - Chuyển `🏇 → 🏰`: Luôn cho phép ở mọi khoảng cách; Đội tách khỏi Tướng, chuyển sang `order_type = IN_CAMP` và hành quân rút về sân Doanh trại.
     2. **`✏️ Sửa quân`**: Mở khung tăng/giảm/bổ sung quân số cho Đội từ Quân Dự Bị (giữ nguyên `id`, `leader_id` và vị trí chốt hiện tại!).
     3. **`⭐ Bầu Phó chỉ huy (150G)`** *(ẩn hoặc báo "✅ Đã có Phó chỉ huy" nếu Đội đã có `leader_id > 0`)*: Phong 1 thành viên Cấp `≥ 2` trong Đội làm Phó chỉ huy Đội đó.
     4. **`🗑️ Giải tán`**: Đưa toàn bộ thành viên về `Quân Dự Bị`, giải phóng Trạm gác đang giữ (nếu có).

---

## 4. Đặc Tả Phần 2 — Mô Hình Dữ Liệu Đội Hình, Ủy Quyền & Bản Đồ Chiến Lược `[M]`

### 4.1. Mở rộng Data Model của `Squad` (`core/squad.gd`)
```gdscript
enum Role { GARRISON = 0, EXPEDITION = 1 }
enum OrderType {
	IN_CAMP = 0,        # Đứng tập kết trong sân Thành trì
	GUARD_POST = 1,     # Đồn trú tại 1 Trạm gác (hưởng buff Trạm + cử Lính truyền tin)
	POINT_GUARD = 2,    # Chốt gác tại 1 điểm tọa độ tự do trên bản đồ
	LINE_FORMATION = 3  # Dàn hàng chiến thuật theo đường kẻ (A -> B) của user
}
```
Các trường dữ liệu của `Squad`:
- `id: int`, `name: String`, `member_ids: Array[int]`, `leader_id: int`
- `role: int = Role.GARRISON` (`GARRISON` hoặc `EXPEDITION`)
- `order_type: int = OrderType.IN_CAMP`
- `post_id: int = -1` *(chỉ `> 0` khi `order_type == OrderType.GUARD_POST`)*
- `anchor_pos: Vector3 = Vector3.ZERO` *(tâm điểm gác hoặc trung điểm đường kẻ)*
- `line_start: Vector3 = Vector3.ZERO`
- `line_end: Vector3 = Vector3.ZERO`
- `facing_dir: Vector3 = Vector3(0, 0, -1)` *(vector đơn vị hướng mặt của đội hình trên mặt phẳng XZ)*
- `slot_map: Dictionary = {}` *(map `unit_id -> Vector3` vị trí đứng cụ thể đã tính sẵn cho từng thành viên)*
- `saved_deployment: Dictionary = {}` *(bản chụp vị trí setup gần nhất ngoài thành để phục vụ nút `↩️ Trở về vị trí cũ`)*
- `player_pinned: bool = false` *(cờ đánh dấu Đội vừa được user chỉ định thủ công trên Bản đồ Chiến lược)*

### 4.2. Thuật toán Toán học Dàn Quân 2 Hàng Theo Đường Kẻ (`compute_line_slots`)
Khi user nhấp tại `P_start` và kéo chuột tới `P_end` trên Bản đồ Chiến lược:
1. **Phân ngưỡng Click đơn vs Kéo đường:**
   - Gọi `L_raw = Vector2(P_end.x - P_start.x, P_end.z - P_start.z).length()`.
   - Nếu `L_raw < 4.0m`: Xử lý là **Click đơn**:
     - Kiểm tra khoảng cách tới mọi Trạm gác còn sống: nếu có Trạm `pid` cách `P_start` **`<= 6.0m`** → `Snap` sang `OrderType.GUARD_POST` tại `pid`! (Nếu Trạm đó trước đây đang có Đội khác giữ, Đội cũ chuyển sang `POINT_GUARD` ngay cạnh đó hoặc hoán đổi rõ ràng).
     - Ngược lại → `OrderType.POINT_GUARD` tại `anchor_pos = P_start`, hướng mặt `facing_dir` quay ra phía ngoài tính từ `CAMP_CENTER` (`(P_start - CAMP_CENTER).normalized()`).
   - Nếu `L_raw >= 4.0m`: Xử lý là **Kéo đường dàn hàng (`OrderType.LINE_FORMATION`)**!

2. **Tính Vector Pháp Tuyến Hướng Mặt (`facing_dir`) của Đường Kẻ:**
   - Gọi vector trục đường kẻ `u = Vector3(P_end.x - P_start.x, 0, P_end.z - P_start.z).normalized()`.
   - Có 2 pháp tuyến vuông góc với đường kẻ: `n1 = Vector3(-u.z, 0, u.x)` và `n2 = -n1`.
   - Gọi trung điểm `M = (P_start + P_end) * 0.5`. Vector hướng từ tâm Thành trì ra trung điểm là `outward = Vector3(M.x - CAMP_CENTER.x, 0, M.z - CAMP_CENTER.z)`.
   - Chọn pháp tuyến `facing_dir` sao cho `facing_dir.dot(outward) >= 0` (tức là **mặc định cả hàng quân luôn quay mặt hướng ra phía ngoài thành để đón đầu quái**, lưng tựa về phía Thành trì!). *(Hỗ trợ thêm nút/phím `R` hoặc click đảo chiều mũi tên ngay lúc preview nếu user muốn quay mặt hướng ngược lại).*

3. **Tách 2 Tuyến Cận Chiến & Tầm Xa dọc Đường Kẻ:**
   - Chia danh sách thành viên của Đội thành 2 nhóm:
     - **Tuyến đầu (`front_units`)**: Tất cả `INFANTRY` và `CAVALRY` trong Đội (ưu tiên xếp `leader_id` ở vị trí trung tâm hàng đầu để hào quang `12m` phủ đều cả đội!).
     - **Tuyến sau (`back_units`)**: Tất cả `ARCHER` trong Đội.
   - **Công thức rải vị trí cho một hàng gồm `K` binh sĩ trên đoạn thẳng chiều dài gốc `L_raw` quanh trung điểm `M`:**
     - Nếu `K == 1`: vị trí nằm ngay tại trung điểm `M + row_offset`.
     - Nếu `K > 1`:
       - Khoảng cách lý tưởng giữa 2 lính: `spacing = clampf(L_raw / float(K - 1), 1.4, 4.5)`.
       - Bề rộng thực tế của hàng: `W = spacing * float(K - 1)`.
       - Lính thứ `i` (`i = 0 .. K - 1`) đứng tại:  
         `pos_i = M + u * (-W * 0.5 + float(i) * spacing) + row_offset`
     - Với **Tuyến đầu (`front_units`)**: `row_offset = Vector3.ZERO` (đứng đè chuẩn lên đường kẻ của user).
     - Với **Tuyến sau (`back_units`)**:
       - Nếu Đội có ít nhất 1 lính Tuyến đầu (`front_units.size() > 0`): `row_offset = -facing_dir * 3.0` (Cung thủ tự động lùi sau hàng Bộ binh `3.0m`!).
       - Nếu Đội là **Đội Cung thủ thuần (`front_units.is_empty()`)**: `row_offset = Vector3.ZERO` (dàn trực tiếp trên đường kẻ user vẽ).

4. **Hiệu chỉnh Địa hình Hợp lệ (`_snap_slot_to_valid_ground`):**
   - Với mỗi `pos_i`, kiểm tra `TerrainGen.surface_at(pos_i.x, pos_i.z) != WATER` và ô lưới `BaseGrid` không trùng lên khối Tường thành / Công trình đặc (`!grid.is_passable`).
   - Nếu rơi trúng mặt nước hoặc khối tường, dịch điểm đó theo vòng xoắn nhỏ (`1.5m → 3.0m → 4.5m`) ưu tiên lùi theo `-facing_dir` để tìm điểm đất khô hợp lệ gần nhất, sau đó gán `pos_i.y = ground_y(pos_i.x, pos_i.z) + 0.2`.

### 4.3. Hành vi Chiến đấu của Lính khi giữ Chốt / Dàn Hàng (`Soldier.step_tactical`)
- Khi Đội ở trạng thái `GUARD_POST`:
  - Giữ nguyên 100% logic Trạm gác M38: tầm phát hiện `22m / 34m / 48m` theo cấp Trạm, buff giáp/hồi máu của Trạm, và **cử 1 Lính Truyền Tin (`MESSENGER`) chạy về Nhà chính thổi tù và** khi phát hiện quái tập kích.
- Khi Đội ở trạng thái `POINT_GUARD` hoặc `LINE_FORMATION`:
  - Mỗi binh sĩ có `slot_pos = sq.slot_map[uid]` riêng biệt trên đội hình/đường kẻ!
  - Tầm phát hiện chủ động quanh chính `slot_pos` của binh sĩ đó: `detect_r = 22.0m`, tầm truy kích tối đa trước khi rút về hàng: `leash_r = 28.0m` quanh `slot_pos` (nhờ tính quanh `slot_pos` từng người thay vì tâm đội, đường dàn hàng rộng `35m` vẫn không có lính ở đầu mút bị giật ngược về giữa đường!).
  - Khi không có địch: binh sĩ đi về đúng `slot_pos`, dừng lại và **xoay người nhìn theo hướng `sq.facing_dir`** (cả hàng quân đứng thẳng tắp, đều răm rắp nhìn về hướng địch!).

### 4.4. Cơ chế Quyền Chỉ Huy & Ủy Quyền Đồn Trưởng (`commander_delegated`)
- Thêm trường `commander_delegated: bool = false` trong `CommandCenter` (lưu vào file save).
- **Mặc định (`commander_delegated == false` — User trực tiếp nắm quyền):**
  - `GarrisonCommander.step_ai` **không chạy nhánh tự động điều quân (`_execute_dispatch`)**.
  - Đồn Trưởng vẫn đứng tại Bàn Sa Bàn, vẫn phát hào quang buff chỉ số cho quân trong phạm vi `45m` quanh Nhà chính (ở Cấp 2–3), và vẫn tự rút kiếm đánh quái nếu quái áp sát `8m`.
  - Mọi Đội do user dàn trận trên Bản đồ Chiến lược đứng giữ nguyên thế trận đúng ý đồ của user.
- **Khi bật `commander_delegated == true` (Ủy quyền cho Đồn Trưởng):**
  - Điều kiện bật: `garrison_commander.is_appointed()` (`level >= 1`). Nếu chưa chiêu mộ Đồn Trưởng mà bấm nút Ủy quyền → thông báo: *"Bạn chưa chiêu mộ Đồn Trưởng! Hãy vào Cửa hàng [B] → Tab Quân lính để chiêu mộ."*
  - Đồn Trưởng tự động điều phối các binh sĩ thuộc **Đội `Role.GARRISON` (không bị gắn `player_pinned`) + `Quân Dự Bị`** ra chặn các điểm báo động tập kích và gửi tín hiệu cầu viện SOS khi quá sức.
  - Sau khi đợt tập kích kết thúc, các Đội Trực Thành tự động quay trở về vị trí đồn trú/dàn hàng ban đầu (`home_state`) của từng Đội!

### 4.5. Cơ chế `🏰 Triệu Hồi Toàn Bộ Vào Thành` & `↩️ Trở Về Vị Trí Cũ`
1. **Khi nào lưu `saved_deployment` (Snapshot thế trận)?**
   - Mỗi khi user bấm **`✔ Xong`** xác nhận một vị trí ngoài thành (`GUARD_POST`, `POINT_GUARD`, `LINE_FORMATION`) cho một Đội, cấu hình đó được cập nhật làm `saved_deployment` của Đội.
   - Đồng thời, ngay tại khoảnh khắc bấm **`🏰 Triệu hồi toàn bộ vào Thành`**, hệ thống quét tất cả các Đội có `role == Role.GARRISON`: Đội nào đang ở ngoài thành (`order_type != OrderType.IN_CAMP`) sẽ được lưu chắc chắn vào `saved_deployment` trước khi chuyển sang `OrderType.IN_CAMP`.
2. **Hành động của nút `🏰 Triệu hồi toàn bộ vào Thành`:**
   - Mọi Đội có `role == Role.GARRISON` lập tức hủy trạng thái giao tranh/truy kích (`RESPOND` / `ENGAGE` / `GUARD`), đổi sang `order_type = OrderType.IN_CAMP` (`post_id = -1`), và chạy thẳng về vòng phòng thủ bên trong sân Thành trì quanh Nhà chính.
   - **Không** kéo các Đội đang có `role == Role.EXPEDITION` đi theo Tướng ở ngoài xa (tránh làm hỏng trận đánh trại quái/Boss của Tướng).
3. **Hành động của nút `↩️ Trở về vị trí cũ`:**
   - Quét tất cả các Đội có `role == Role.GARRISON` và có `not saved_deployment.is_empty()`:
     - Nếu `saved_deployment["order_type"] == GUARD_POST` và Trạm gác đó vẫn còn tồn tại (chưa bị xóa): gán Đội quay lại đúng Trạm gác đó!
     - Nếu `saved_deployment["order_type"]` là `POINT_GUARD` hoặc `LINE_FORMATION`: khôi phục chính xác `anchor_pos`, `line_start`, `line_end`, `facing_dir`, tính lại `slot_map` và cho toàn bộ Đội hành quân ra đứng lại đúng y hệt vạch dàn quân cũ!

---

## 5. Đặc Tả Giao Diện Bản Đồ Chiến Lược Toàn Màn Hình (`scenes/ui/strategic_map.gd`)

### 5.1. Mở / Đóng Bản Đồ
- **3 cách mở:**
  1. Bấm phím tắt **`[Phím M]`** (khi không đang ở trong chế độ Chỉnh sửa công trình; trong Chỉnh sửa công trình phím `M` vẫn giữ nguyên là Di chuyển công trình).
  2. **Click chuột trái trực tiếp vào tấm Minimap nhỏ** ở góc trên bên phải màn hình!
  3. Bấm nút **`🗺️ Bản đồ Chiến lược [M]`** trong Menu góc trái hoặc từ Bảng Chỉ Huy `[T]`.
- **Đóng bản đồ:** Phím `[Esc]`, phím `[M]`, hoặc nút `✖ Đóng` góc trên bên phải.

### 5.2. Kết xuất Bản Đồ Địa Hình & Chính Trị (`Political & Topographic Map Baker`)
- Kích thước khung Modal: `1140 × 680` (hoặc co giãn `90%` màn hình), chia làm:
  - **Cột trái (`290px`)**: Danh sách thẻ Đội (`🏰 Đội Trực Thành`, `⚡ Quân Dự Bị`, và nhóm tham khảo `🏇 Đội Viễn Chinh`) + trạng thái từng Đội.
  - **Khung Bản đồ Trung tâm (`~820 × 560`)**: Hỗ trợ Zoom (`1.0x` đến `3.2x` bằng con lăn chuột quanh tâm trỏ chuột) và Pan (giữ chuột phải hoặc chuột giữa kéo).
  - **Thanh Điều Khiển Chiến Thuật (Phía dưới)**:
    - Trạng thái lệnh đang vẽ + nút **`✔ Xong (Áp dụng lệnh) [Enter]`** + nút **`✖ Hủy vẽ`** + nút **`🔄 Đảo hướng mặt [R]`**.
    - Cụm nút toàn cục: **`🤝 Ủy quyền Đồn Trưởng: TẮT/BẬT`** | **`🏰 Triệu hồi vào Thành`** | **`↩️ Trở về vị trí cũ`** | **`🔍 Toàn cảnh`**.
- **Bảng màu Bản đồ Chính trị / Địa hình (Bake 1 lần ra `ImageTexture` `409×385`, chỉ bake lại vùng nhỏ khi mua thêm đất mới):**
  - `Surface.WATER`: Xanh hải đồ đậm `Color(0.11, 0.27, 0.44)` + viền bờ nước sáng `Color(0.32, 0.58, 0.76)`.
  - `Surface.SAND`: Màu cát cổ điển `Color(0.76, 0.69, 0.50)`.
  - `Surface.GRASS` / `DIRT`: Pha màu theo độ cao `h` từ xanh thung lũng trầm `Color(0.24, 0.38, 0.24)` lên xanh đồi sáng `Color(0.38, 0.52, 0.30)`.
  - `Surface.ROCK` / Núi cao: Xám đá sa bàn `Color(0.44, 0.43, 0.41)` → `Color(0.60, 0.58, 0.55)`.
  - **Đường đồng mức địa hình (Contour Lines):** Cứ mỗi bậc độ cao chẵn `2.0m`, nếu pixel lân cận khác bậc độ cao thì pha đường viền mảnh tối `18%` tạo hiệu ứng bản đồ quân sự thực thụ.
  - **Lớp Lãnh thổ Chính trị (Political Territory Overlay):** Các ô thuộc `TerritorySystem` của người chơi được phủ sắc xanh ngọc/vàng vương quốc `alpha 0.26`, và mọi cạnh tiếp giáp giữa đất đã mua với đất hoang bên ngoài được vẽ **đường biên giới vàng kim sắc nét (`2.5px`)**.
  - **Lớp Ký hiệu Thời gian thực (`_draw()` 2D mượt 60 FPS):**
    - Tường thành (nét xám/vàng dày theo cấp), Cổng thành, Nhà chính 🏰, Tháp canh, Trạm gác 🚩 (kèm vòng tròn tầm phát hiện `22/34/48m` nét đứt).
    - Trại quái hoang dã 💀 (vùng khoanh đỏ sẫm + icon đầu lâu/Boss).
    - Tướng 👑, chấm từng binh sĩ + Huy hiệu cờ Đội `[1]`, `[2]`..., đường dàn hàng hiện tại của từng Đội, chấm đỏ quái tập kích & vòng báo động đỏ nhấp nháy.

### 5.3. Máy Trạng Thái Thao Tác Trên Bản Đồ (Interaction Flow)
1. **Bước 1:** User click chọn **`Đội 1`** ở cột trái (Đội đang chọn sáng khung vàng, camera bản đồ highlight vị trí hiện tại của Đội 1).
2. **Bước 2:**
   - **Nếu Click đơn trên bản đồ:** Hiện preview cờ chốt chặn (hoặc vòng sáng xanh `Snap vào Trạm gác #X` nếu trỏ chuột cách Trạm gác `≤ 6m`) kèm các chấm xanh lá biểu diễn vị trí dự kiến của từng lính trong Đội.
   - **Nếu Nhấp giữ + Kéo chuột trên bản đồ:** Hiện đoạn thẳng vàng kim `A ─── B`, mũi tên hướng mặt vuông góc, hàng chấm xanh lá (Bộ/Kỵ tuyến trước) và hàng chấm xanh lam (Cung thủ tuyến sau `3m`). User có thể bấm `R` để lật hướng mặt `180°`, hoặc kéo vẽ lại đường khác thoải mái.
3. **Bước 3:** User bấm nút **`✔ Xong`** (hoặc phím `Enter`/`Space`):
   - Áp dụng lệnh ngay cho `Đội 1` (lính bắt đầu di chuyển ngay trong thế giới 3D, đồng thời lưu vào `saved_deployment`).
   - Tự động chuyển trạng thái sẵn sàng để user click chọn **`Đội 2`** tiếp theo!

---

## 6. Tương Thích Ngược Dữ Liệu Save (`save_thi.json` Migration)

Khi tải file save cũ (chưa có schema M39) lên phiên bản mới:
1. Toàn bộ tài nguyên, công trình (175+ công trình hiện có), lãnh thổ mở rộng, cấp độ Lính/Vũ khí/Giáp, Phó chỉ huy và cấp độ Đồn Trưởng được **giữ nguyên 100%**.
2. Các `squads` cũ đang gán ở `post_id > 0` được nâng cấp tự động sang `Squad` mới với `role = Role.GARRISON`, `order_type = OrderType.GUARD_POST`.
3. Các lính cũ nằm trong `expedition_ids` (đang đi theo Tướng) được tự động gom thành các Đội Viễn Chinh (`"Đội Viễn Chinh 1"`, tối đa `10` lính/đội, `role = Role.EXPEDITION`) để đội quân hộ tống Tướng của bạn không bị rã đám.
4. Các lính đồn trú lẻ còn lại giữ nguyên trong **`Quân Dự Bị Doanh Trại`** để bạn tùy ý chia đội theo ý thích.
5. `commander_delegated`: Nếu file save cũ **đã từng bổ nhiệm Đồn Trưởng (`level >= 1`)**, có thể mặc định để `false` (theo đúng luật mới *"mặc định quyền điều khiển nằm trong tay user"*) kèm thông báo hướng dẫn nhẹ trên HUD: *"💡 Bản đồ Chiến lược [M] đã sẵn sàng! Bạn đang trực tiếp nắm quyền chỉ huy (bấm '🤝 Ủy quyền' nếu muốn Đồn Trưởng tự điều quân)."*

---

## 7. Danh Sách Tiêu Chí Nghiệm Thu & Kiểm Thử Tự Động (`AC100` – `AC116`)

Tất cả các tiêu chí dưới đây sẽ được kiểm chứng tự động bằng GUT trong `tests/unit/test_m39_strategic_squads_and_warmap.gd`:

- **`AC100` (Đồn Trưởng trong Shop):** Tab `Quân lính` chiêu mộ Đồn Trưởng Cấp 1 đúng giá (`300G, 30 Ván, 20 Đá khối`) và khóa mua lần 2; Tab `Rèn & Quân` nâng cấp Đồn Trưởng lên Cấp 2, Cấp 3 đúng điều kiện công trình & tài nguyên; Bảng Chỉ Huy `[T]` không còn nút Đồn Trưởng.
- **`AC101` (Quân Dự Bị mặc định):** Tuyển lính mới đưa thẳng vào `Reserve Pool` (`squad_id == -1`), đứng gác sân thành và tự đánh trả khi quái vào `≤ 20m` quanh Nhà chính.
- **`AC102` (Tạo Đội tùy chọn binh chủng ≤ 10):** Tạo Đội với số lượng chính xác từng loại (ví dụ `5 Bộ + 3 Cung + 2 Kỵ = 10`), từ chối nếu tổng `> 10` hoặc `== 0` hoặc vượt quá số Quân Dự Bị hiện có.
- **`AC103` (Sửa / Bổ sung quân số Đội không mất trạng thái):** Đội đang có `6` người giữ Trạm gác #1 và có Phó chỉ huy → bổ sung thêm `4` người từ Quân Dự Bị lên `10/10` vẫn giữ nguyên `id`, `leader_id` và `post_id`.
- **`AC104` (Tự Gom Đội Nhanh 1-Click):** Với `23` lính Dự Bị lẻ, bấm `⚡ Tự Gom Đội Nhanh` tự chia thành `3` Đội (`10`, `10`, `3` lính) cân bằng Cận chiến & Cung thủ, `Reserve Pool` còn `0`.
- **`AC105` (Chuyển vai trò Đội Trực Thành ↔ Viễn Chinh):** Gạt Đội sang `🏇 Viễn Chinh` thành công khi Tướng cách thành `≤ 45m` (từ chối khi Tướng cách `> 45m`); gạt từ `🏇 Viễn Chinh` về `🏰 Trực Thành` thành công ở mọi khoảng cách.
- **`AC106` (Bầu Phó chỉ huy theo Đội):** Chọn Đội bất kỳ có lính Cấp `≥ 2` → bầu Phó chỉ huy tốn `150G`, gán `sq.leader_id`, tăng `+50%` máu và phát hào quang `+10%` công/tốc đánh trong `12m`.
- **`AC107` (Trạm gác mới mặc định trống & Snap từ Bản đồ):** Xây Trạm gác mới không tự rút lính vào (`0` đội); trên Bản đồ Chiến lược click trong bán kính `≤ 6m` quanh Trạm gác tự `Snap` Đội vào `OrderType.GUARD_POST` và kích hoạt được Lính Truyền Tin khi thấy quái.
- **`AC108` (Click điểm chốt tự do `POINT_GUARD`):** Click ngoài `6m` khỏi Trạm gác đặt `OrderType.POINT_GUARD`, tạo vị trí đứng khối 2 hàng hướng mặt ra ngoài thành.
- **`AC109` (Kéo vẽ đường dàn hàng `LINE_FORMATION` 2 tuyến):** Kéo vạch từ `(-20, -45)` đến `(20, -45)` cho Đội `6 Bộ + 4 Cung` → `6` Bộ binh rải đều đúng trên đường `z = -45` (khoảng cách hợp lệ `[1.4m, 4.5m]`), `4` Cung thủ tự động dàn song song ở tuyến sau `z = -42` (lùi `3.0m` về phía thành), tất cả quay mặt về hướng Bắc `(0, 0, -1)`.
- **`AC110` (Trượt tránh Nước & Tường khi vẽ đường):** Vẽ đường cắt qua hồ nước hoặc tường đá → toàn bộ `slot_map` tự dịch sang ô đất khô không trùng tường và không có lính nào có `surface == WATER`.
- **`AC111` (Điều động khẩn cấp từ thẻ Quân Dự Bị trên Bản đồ):** Khi chưa tạo Đội mà chọn thẻ `Quân Dự Bị` vẽ đường trên bản đồ rồi bấm `✔ Xong` → tự tạo Đội mới (tối đa `10` lính) và dàn hàng ngay theo đường vừa vẽ.
- **`AC112` (Mặc định User nắm quyền vs Ủy quyền Đồn Trưởng):** Khi `commander_delegated == false`, có báo động tập kích Đồn Trưởng **không** tự ý bốc các Đội đang dàn hàng của user đi chỗ khác; khi bật `commander_delegated == true`, Đồn Trưởng điều động Đội `GARRISON` + `Quân Dự Bị` đánh chặn nhưng tuyệt đối không đụng tới Đội `EXPEDITION`.
- **`AC113` (Triệu hồi toàn bộ vào Thành):** Bấm `🏰 Triệu hồi vào Thành` lưu `saved_deployment` và rút toàn bộ Đội `GARRISON` về `OrderType.IN_CAMP`, giữ nguyên Đội `EXPEDITION` đang đi theo Tướng.
- **`AC114` (Trở về vị trí cũ `↩️`):** Sau khi triệu hồi về thành, bấm `↩️ Trở về vị trí cũ` khôi phục chính xác Đội 1 về lại `GUARD_POST` cũ và Đội 2 về lại đúng tọa độ đường kẻ `LINE_FORMATION` cũ.
- **`AC115` (Kết xuất Bản đồ Địa hình & Biên giới Chính trị):** `StrategicMap` bake thành công `ImageTexture` địa hình từ `TerrainGen` cache mà không rò rỉ bộ nhớ, phép chiếu ngược `screen_to_world(world_to_screen(p))` sai số `< 0.5m` ở mọi mức Zoom/Pan.
- **`AC116` (Save/Load & Tương thích ngược Save cũ):** Lưu & tải lại đầy đủ danh sách Đội, đường kẻ dàn hàng, `saved_deployment`, `commander_delegated`, đồng thời migrate an toàn dữ liệu save định dạng cũ không mất bất kỳ binh sĩ hay công trình nào.
