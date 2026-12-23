# Đặc tả Thành trì Quái vật (`monster-fortress-spec.md`)

Tài liệu này mô tả hệ thống **tự động dựng thành trì cho 3 bãi quái và Hang Trùm** khi tạo bản đồ. Khác với thành trì của người chơi (gỗ sáng, đá xám gọn gàng), kiến trúc của quái vật mang phong cách **hắc ám, gai góc, xương sọ, đá đen và pha lê đỏ**.

## 1. Quy mô thành trì theo từng bãi

| Địa điểm | Tọa độ tâm | Quy mô & Bố cục tự động |
| --- | --- | --- |
| **Bãi 1 (Tiền đồn)** | `(0, -48)` | Vòng rào gai (`monster_wall_wood`) bán kính 10 m, mở lối phía Nam bằng `monster_gate_wood`, 1 `monster_watchtower_lv1`, 2 `enemy_tent`, `skull_pole`, `bone_pile`. |
| **Bãi 2 (Pháo đài Đá)** | `(-50, -75)` | Tường đá răng cưa (`monster_wall_stone`) hình vuông 24×24 m, 1 `monster_gate_stone` hướng về đường mòn, 2 `monster_watchtower_lv1`, 1 `monster_barracks` (trại lính quái), 2 `monster_brazier` (lò lửa xanh/đỏ). |
| **Bãi 3 (Thành Hắc Ám)** | `(50, -85)` | Tường đá đen (`monster_wall_dark`) 28×28 m, 1 `monster_gate_dark` hướng về đường mòn, 4 `monster_watchtower_lv2`, 1 `monster_altar` (tế đàn quỷ), 1 `monster_barracks`, 4 `monster_brazier`. |
| **Hang Trùm (Đại Điện)** | `(0, -120)` | Đặt trên bục cao `+3 m`: vòng tường `monster_wall_dark` 30×30 m, cổng chính `monster_gate_boss`, 4 `monster_watchtower_lv2`, `boss_throne` ở trung tâm, 4 `crystal_red` + 4 `monster_brazier`. |

## 2. Luật tương tác & Chiến đấu

- **Mục tiêu có thể phá hủy:** `monster_gate_*` (Cổng quái), `monster_watchtower_*` (Tháp canh quái), `monster_altar` (Tế đàn). Tường bao quanh có thể làm vật cản hoặc phá với máu cao.
- **Chỉ số công trình quái:**
  - `monster_gate_wood`: 300 máu. `monster_gate_stone`: 600 máu. `monster_gate_dark`: 1000 máu. `monster_gate_boss`: 1500 máu.
  - `monster_watchtower_lv1`: 400 máu, tầm 13 m, 8 sát thương, nhịp 1,8 giây.
  - `monster_watchtower_lv2`: 700 máu, tầm 15 m, 14 sát thương, nhịp 1,6 giây.
- **Phần thưởng:** Phá hủy tháp canh hoặc cổng quái rơi **20–50 vàng tạm**; phá `monster_altar` rơi **100 vàng tạm**.
- **Hồi sinh khi về thành:** giống quái thường, công trình quái được dựng lại khi người chơi về thành (trừ Hang Trùm nếu Trùm đã bị hạ).

## 3. Danh sách file `.glb` cần thiết kế (`assets/models/monster_fortress/`)

Quy ước chung: 1 đơn vị = 1 m, gốc (pivot) ở chân/đáy, mặt trước hướng `-Z`, phong cách khối vuông low-poly.

| Tên file `.glb` | Kích thước | Mô tả chi tiết hình dáng (phong cách quái vật) |
| --- | --- | --- |
| `monster_wall_wood.glb` | `2×3×1 m` | Tường gỗ đen cháy xém, ghép từ các khúc gỗ vót nhọn đầu, buộc dây thừng thô và gắn thêm 1–2 đầu lâu/gai nhọn phía trước. |
| `monster_wall_stone.glb` | `2×3,5×1,2 m` | Tường đá xám sẫm lởm chởm, đỉnh tường có răng cưa nhọn thay vì lỗ châu mai vuông như người. |
| `monster_wall_dark.glb` | `2×4×1,2 m` | Tường đá đen hắc diện thạch (obsidian), có khe nứt phát sáng màu đỏ/tím và gai sắt đen nhô ra. |
| `monster_gate_wood.glb` | `4×3,5×1 m` | Cổng gỗ mục đóng đinh sắt lớn, hai trụ cổng cắm sừng thú hoặc đầu lâu, cánh cổng có khe hở. |
| `monster_gate_stone.glb` | `4×4×1,2 m` | Cổng đá răng cưa với song sắt đen nhọn hoắt, phía trên vòm cổng treo biểu tượng đầu lâu lớn. |
| `monster_gate_dark.glb` | `4×4,5×1,5 m` | Cổng thành hắc ám với hai trụ sừng quỷ uốn cong, chính giữa gắn viên pha lê đỏ phát sáng. |
| `monster_gate_boss.glb` | `6×5,5×1,8 m` | Cổng đại điện Trùm khổng lồ: khung đá đen chạm khắc đầu lâu quỷ có sừng dài, hai bên có đuốc lửa đỏ. |
| `monster_watchtower_lv1.glb` | `3×6×3 m` | Tháp canh gỗ đen & xương: 4 cột gỗ nghiêng chụm lại, sàn canh ở trên có hàng rào gai và cờ rách màu đỏ sẫm. |
| `monster_watchtower_lv2.glb` | `3,5×7,5×3,5 m` | Tháp canh đá đen cao lớn, đỉnh tháp có chóp nhọn như sừng và viên pha lê đỏ lơ lửng/gắn trên đỉnh. |
| `monster_barracks.glb` | `5×3,5×5 m` | Trại lính quái vật: khung xương sườn khổng lồ phủ da thú rách nát, cửa vào tối om, trước cửa có giá treo vũ khí thô sơ. |
| `monster_altar.glb` | `3×3×3 m` | Tế đàn quỷ: bục đá đen 2 bậc, chính giữa có cột đá khắc ký tự đỏ và pha lê đỏ lớn phát sáng. |
| `boss_throne.glb` | `4×4,5×4 m` | Ngai vàng Trùm: đặt trên bục đá đen, lưng ngai cao làm từ xương khổng lồ và sừng quỷ, xung quanh có gai đá. |
| `monster_brazier.glb` | `1×1,8×1 m` | Chậu lửa sắt đen có chân nhọn, bên trên cháy ngọn lửa màu đỏ cam hoặc xanh ma quái để thắp sáng thành quái ban đêm. |
