# Đặc Tả Use Case: Chiến Đấu & Đơn Vị (`01-combat-and-units.md`)

Tài liệu này đặc tả chi tiết các use case liên quan đến hệ thống chiến đấu, tính toán sát thương, khắc chế binh chủng và giáp hướng dựa trên mã nguồn `core/combat_rules.gd`, `scenes/general/general.gd`, và `scenes/soldiers/soldier.gd`.

---

## UC01: Tính Toán Sát Thương Cơ Bản & Khắc Chế
- **ID:** UC01
- **Actors:** Người chơi (Tướng/Lính), Quái vật
- **Description:** Tính toán lượng sát thương chuẩn của một đòn đánh dựa trên sát thương gốc, hệ số cấp độ, cấp độ vũ khí và quan hệ khắc chế binh chủng (oẳn tì tì).
- **Preconditions:** Bên tấn công thực hiện hành động ra đòn vào mục tiêu hợp lệ (HP > 0).
- **Basic Flow:**
  1. Hệ thống xác định sát thương gốc (`base`) và loại binh chủng của bên tấn công (`attacker_type`) và phòng thủ (`target_type`).
  2. Hệ thống gọi `CombatRules.level_multiplier(level)` để tính hệ số cấp (`1.0 + 0.2 * (level - 1)`).
  3. Hệ thống tính hệ số vũ khí (`1.0 + 0.1 * weapon_level`).
  4. Hệ thống gọi `CombatRules.counter_multiplier` để kiểm tra quan hệ khắc chế:
     - Bộ binh (`INFANTRY`) khắc Kỵ binh (`CAVALRY`) -> Nhân 1.5 lần sát thương.
     - Kỵ binh (`CAVALRY`) khắc Cung thủ (`ARCHER`) -> Nhân 1.5 lần sát thương.
     - Cung thủ (`ARCHER`) khắc Bộ binh (`INFANTRY`) -> Nhân 1.5 lần sát thương.
     - Các trường hợp còn lại -> Hệ số 1.0 (ngang hệ).
  5. Nhân toàn bộ hệ số với sát thương gốc, làm tròn chuẩn (`floor(raw + 0.5)`) và trừ trực tiếp vào máu (`HP`) mục tiêu.
- **Alternative Flows:**
  - *Alt 1 (Mục tiêu đã gục):* Nếu HP mục tiêu ≤ 0, đòn đánh bị bỏ qua, không gây sát thương.
- **Postconditions:** Máu của mục tiêu được cập nhật chính xác; nếu HP ≤ 0, mục tiêu chuyển sang trạng thái gục ngã (defeated).
- **Special Requirements:** Sát thương tối thiểu luôn là 1 đơn vị.

---

## UC02: Tấn Công Cận Chiến Theo Góc Nhìn (Melee Cone Attack)
- **ID:** UC02
- **Actors:** Tướng (`General`)
- **Description:** Xác định con quái nào nằm trong tầm chém và đúng hướng nhìn của Tướng khi người chơi bấm chuột trái tấn công.
- **Preconditions:** Tướng thực hiện hành động tấn công cận chiến (`attack`).
- **Basic Flow:**
  1. Hệ thống xác định vị trí hiện tại (`origin`) và hướng mặt Tướng đang nhìn (`facing`) trên mặt phẳng XZ.
  2. Duyệt qua danh sách các ứng viên quái vật (`candidates`) trong vùng xung quanh.
  3. Kiểm tra điều kiện sống (HP > 0) và kiểm tra tầm đánh từ mép thân (`CombatRules.in_range` với bán kính thân và tầm đánh chuẩn 2.0m).
  4. Kiểm tra góc nhìn bằng tích vô hướng (`dot product`) giữa hướng mặt Tướng và hướng tới quái, đảm bảo nằm trong vùng hình nón 90 độ trước mặt (`cos(45°) ≈ 0.707`).
  5. Áp dụng thuật toán Tie-break: Nếu có nhiều quái cùng khoảng cách, chọn con có ID nhỏ nhất (`cid < best_id`).
  6. Trả về ID của mục tiêu được chọn để gây sát thương.
- **Alternative Flows:**
  - *Alt 1 (Không có quái trong vùng):* Trả về `-1`, Tướng chém gió vào không khí.
- **Postconditions:** Quái vật trúng đòn nhận sát thương chuẩn xác theo hướng chém của Tướng.
- **Special Requirements:** Phải loại bỏ hoàn toàn các quái đứng phía sau lưng hoặc ngoài góc nhìn 90 độ.

---

## UC03: Áp Dụng Giáp Hướng (Directional Armor)
- **ID:** UC03
- **Actors:** Đơn vị chiến đấu (Lính/Tướng/Quái)
- **Description:** Tính toán hệ số sát thương nhận vào dựa trên góc tấn công so với hướng mặt của mục tiêu (chính diện, bên sườn, hay sau lưng).
- **Preconditions:** Đòn đánh chuẩn bị chạm vào mục tiêu có hướng mặt (`target_facing`).
- **Basic Flow:**
  1. Xác định hướng mặt mục tiêu và vector hướng từ mục tiêu về phía kẻ tấn công trên mặt phẳng XZ.
  2. Tính góc lệch (`angle_deg`) giữa hướng mặt và hướng kẻ tấn công bằng hàm `acos` của tích vô hướng.
  3. So sánh góc lệch với các ngưỡng cấu hình:
     - Góc lệch $\le 60^\circ$: Tấn công chính diện (chắn khiên), nhân hệ số **0.2** (giảm 80% sát thương).
     - Góc lệch $60^\circ - 135^\circ$: Tấn công bên sườn, nhân hệ số **1.0** (sát thương chuẩn).
     - Góc lệch $> 135^\circ$: Tấn công sau lưng, nhân hệ số **1.25** (chí mạng +25% sát thương).
  4. Nhân hệ số giáp hướng vào công thức tính sát thương tổng thể.
- **Alternative Flows:**
  - *Alt 1 (Đánh từ tâm trùng tâm):* Mặc định trả về hệ số 0.2 hoặc 1.0 theo quy tắc biên.
- **Postconditions:** Mục tiêu nhận lượng sát thương đã được điều chỉnh phù hợp với vị trí tiếp cận của kẻ địch.
- **Special Requirements:** Khuyến khích người chơi đánh thọc sườn hoặc đánh sau lưng để tối ưu hóa sát thương.
