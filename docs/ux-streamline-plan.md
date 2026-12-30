# Kế Hoạch Tinh Giản Toàn Bộ UX (`ux-streamline-plan.md`)

> **Mục tiêu:** Chia rõ **"Mục nào ra mục đó"**, loại bỏ nút trùng lặp, gộp các màn hình rời rạc, và giữ màn hình chơi 3D sạch thoáng nhất có thể.

---

## 1. Vấn Đề UX Hiện Tại (Audit Thực Tế)

| Khu vực | Tình trạng hiện tại gây rối | Nguyên nhân |
| :--- | :--- | :--- |
| **Menu `☰ Tính năng ▾`** | Nhồi **13 nút** vào 1 danh sách dọc (xây dựng, quân đội, trú ẩn, âm thanh, đồ họa, luật chơi...) | Gom mọi thứ vào 1 chỗ, không phân nhóm |
| **Trùng lặp điều khiển** | `Ủy quyền Đồn Trưởng` có ở cả `[T]` và `[M]`; `Tự sửa [G]` trùng phím với `Kéo dài cổng [G]`; `Âm thanh / Đồ họa` nằm cả trong Menu lẫn `Pause [Esc]` | Thiếu quy hoạch nơi đặt duy nhất cho từng tính năng |
| **HUD góc trên trái** | 4 dòng chữ dày đặc (HP, Vàng, Kho, 6 loại tài nguyên, tóm tắt quân, phím 1-2-3) | Nhét quá nhiều số liệu thô lên màn hình chính |
| **Thanh Chỉnh sửa (`_edit_bar`)** | **9 nút** trải dài cùng lúc, kể cả `Ưu tiên sửa` / `Sửa gấp` khi công trình đang đầy máu | Không ẩn các nút theo ngữ cảnh công trình |
| **Cửa hàng `[B]` & Túi đồ `[I]`** | Tách 2 modal riêng dù cùng mục đích "lấy công trình đặt ra bản đồ" | Chưa gộp vào một luồng Xây dựng thống nhất |
| **Bản đồ `[M]` ở Đầm Lầy** | Chồng cả nút Thành trì (`Triệu hồi`, `Ủy quyền`) lẫn thanh hành động Đầm Lầy (`Tấn công`, `Bố trí`, `Nhử`) | Chưa tách ngữ cảnh Thành trì vs Đầm Lầy trên `[M]` |

---

## 2. Kiến Trúc UX Mới: Chia Đúng 4 Nhóm Rõ Ràng

Thay vì 1 menu dài 13 dòng + nhiều thanh trôi nổi, gom toàn bộ giao diện chính thành **4 cửa vào gọn gàng**:

| Cụm giao diện | Phím tắt | Chức năng duy nhất |
| :--- | :---: | :--- |
| **1. Xây Dựng & Thành Trì** | **`B`** | Xây công trình mới + **Tab `Túi đồ`** (đặt lại công trình đã cất) + **Mở rộng đất** + **Chế độ Sửa (`🛠️`)** |
| **2. Quân Đội & Chỉ Huy** | **`T`** | Tuyển quân + Nâng cấp lính/vũ khí/giáp + Chia Đội (`Squad`) + Đồn Trưởng (`Ủy quyền`) |
| **3. Bản Đồ Chiến Lược** | **`M`** | Điều quân toàn bản đồ (tự đổi bộ nút theo ngữ cảnh: **Thành trì** hoặc **Đầm Lầy**) |
| **4. Hệ Thống & Cài Đặt** | **`Esc` / `H`** | Nhạc, Âm thanh, Đồ họa, Luật chơi (nằm gọn trong Pause Menu, xóa khỏi HUD chính) |

---

## 3. Chi Tiết Từng Giai Đoạn Tinh Giản

### Giai đoạn 1: Dọn Sạch HUD Chính & Menu `☰ Tính năng` (`hud.gd`)
- **Thanh HUD trên cùng (1 hàng gọn):**
  - Chỉ giữ: `❤️ HP` · `🪙 Vàng` · `📦 Kho (tổng/max)` · tóm tắt quân (`⚔️ Bộ / 🏹 Cung / 🐴 Kỵ`).
  - **6 loại tài nguyên** gom thành 2 nhóm dễ nhìn (`Thô: 🪵 🪨 ⛏️` | `Tinh chế: 🪵Ván 🧱ĐáK ⛓️Thỏi`) với icon + số ngắn gọn, bỏ chữ thừa.
- **Thanh nút nhanh góc trên (thay cho Menu 13 dòng):**
  - Chỉ còn **4 nút rõ ràng**:
    1. `🏗️ Xây & Sửa [B]`
    2. `🎖️ Quân đội [T]`
    3. `🗺️ Bản đồ [M]`
    4. `⚙️ Cài đặt [Esc]` *(đã gộp Nhạc, Âm lượng, Đồ họa, Luật chơi `[H]` vào đây)*
- **Nút trạng thái khẩn cấp (chỉ hiện hoặc nằm gọn cạnh Minimap):**
  - `🔔 Trú ẩn [V]` (bỏ nút `🔧 Tự sửa [G]` khỏi menu, chuyển thành 1 công tắc nhỏ ngay trên thẻ trạng thái dưới Minimap).

### Giai đoạn 2: Gộp Luồng Xây Dựng – Túi Đồ – Chỉnh Sửa (`hud.gd`, `world.gd`)
- **Gộp `Túi đồ [I]` thành 1 tab trong `[B]`:**
  - Trong modal Xây dựng `[B]`, có các tab: `Công trình` · `Phòng thủ` · `Sản xuất` · **`🎒 Túi đồ (N)`** · **`🗺️ Mở rộng đất`**.
  - Bỏ nút và modal `Túi đồ [I]` riêng biệt trên HUD (vẫn có thể giữ phím `[I]` mở thẳng tab Túi đồ nếu quen tay).
- **Tinh giản Thanh Chỉnh sửa (`_edit_bar`) từ 9 nút → tối đa 5 nút theo ngữ cảnh:**
  - **Luôn hiện:** `Di chuyển` · `Xoay [R]` · `Nâng cấp [U]` · `Cất vào túi [K]` · `Xóa [X]`.
  - **Chỉ hiện khi đúng loại:**
    - `☑️ Chọn cùng loại [A]` → chỉ hiện khi có `> 1` công trình cùng loại.
    - `↔️ Kéo dài cổng [G]` → chỉ hiện khi chọn Cổng thành (và không bị trùng phím `[G]` với Tự sửa nữa).
    - `🔧 Sửa ngay` → **chỉ hiện khi công trình đang bị hư hại (`hp < max_hp`)**, gộp `Ưu tiên sửa` + `Sửa gấp` thành 1 nút duy nhất.

### Giai đoạn 3: Gộp Tuyển Quân & Quản Lý Đội Vào Một Nơi (`tactical_hud.gd` + `hud.gd`)
- **Hiện tại bị xé đôi:** Muốn tuyển lính phải mở `[B]`, tuyển xong phải đóng `[B]` mở `[T]` để chia Đội.
- **Sau khi gộp:**
  - Chuyển toàn bộ **Tuyển lính (Bộ/Cung/Kỵ)**, **Chiêu mộ/Thăng cấp Đồn Trưởng**, và **Nâng cấp Vũ khí/Giáp/Cấp lính** từ `[B]` sang thành **Tab `Tuyển & Nâng cấp`** ngay trong **`[T]` (Quân đội & Chỉ huy)**.
  - Tab còn lại trong `[T]` là **`Biên chế Đội (Squads)`** + nút **`🤝 Ủy quyền Đồn Trưởng`** (đặt duy nhất ở đây, bỏ bản sao ở `[M]` nếu không cần thiết).
  - Như vậy: **`[B]` chỉ lo Nhà & Đất**, **`[T]` lo toàn bộ Lính & Đội**.

### Giai đoạn 4: Tinh Giản Bản Đồ Chiến Lược `[M]` (`strategic_map.gd`)

Hiện tại trên `[M]` đang có tới **12 nút + 2 thanh công cụ dưới đáy + 3 đoạn chữ dài**, gây chật và rối mắt. Tinh gọn lại như sau:

1. **Header gọn:** Tiêu đề ngắn `🗺️ BẢN ĐỒ CHIẾN LƯỢC [M]` + `🔍 Toàn cảnh` + `✖ Đóng [Esc]`.
2. **Gộp thành 1 thanh đáy duy nhất (tối đa 3 nút hiện cùng lúc theo ngữ cảnh):**
   - **Bỏ nút `🤝 Ủy quyền Đồn Trưởng`** khỏi bản đồ (chỉ giữ duy nhất trong `[T]` Quân đội).
   - **Bỏ thanh thứ 2 (`_swamp_action_hb`)** — không xếp 2 tầng nút chồng nhau dưới bản đồ.
   - **Khi đang vẽ lệnh (`has_pending_order()`):** Ẩn các nút toàn cục, chỉ hiện `🔄 Đảo hướng [R]` *(chỉ khi ở Thành)* · `✖ Hủy` · `✔ Áp dụng [Enter]`.
   - **Khi chưa vẽ lệnh ở Thành trì (`swamp_mode == false`):** Chỉ hiện `🏰 Về Thành` · `↩️ Vị trí cũ`.
   - **Khi chưa vẽ lệnh ở Đầm Lầy (`swamp_mode == true`):** Chỉ hiện `⚔️ Tấn công` · `🛡️ Bố trí` · `🪝 Nhử` (và 1 nút nhỏ `💡 Manh mối` bật/tắt tooltip thay vì in 3 câu dài chiếm chỗ).
3. **Cột trái (Danh sách Đội):** Mỗi thẻ đội chỉ hiện **Tên đội + Sĩ số + Trạng thái ngắn** (ví dụ: `Đội 1 • 4⚔️ 2🏹 • Trạm #2` hoặc `Sẵn sàng [1]`), bỏ mô tả dài.

### Giai đoạn 5: Sửa Phím Tắt Cho Nhất Quán
| Phím | Chức năng duy nhất (không trùng lặp) |
| :---: | :--- |
| `B` | Xây dựng & Đất & Túi đồ công trình |
| `T` | Quân đội (Tuyển, Nâng cấp, Chia Đội, Đồn Trưởng) |
| `M` | Bản đồ chiến lược (tự chuyển giao diện Thành / Đầm Lầy) |
| `V` | Còi báo động trú ẩn dân |
| `1 / 2 / 3` | Ngoài đầm: `Tiến / Thủ / Rút` · Trong đầm: `Triển khai Đội 1 / 2 / 3` |
| `R / G / K / U / X` | Chỉ hoạt động trong chế độ Chỉnh sửa công trình (`Xoay / Kéo cổng / Cất / Nâng / Xóa`) |
| `Esc` | Đóng modal đang mở hoặc mở Cài đặt (Pause Menu) |

---

## 4. Thứ Tự Thực Hiện Đề Xuất

1. **Bước 1 (Ít rủi ro, hiệu quả thấy ngay):** Dọn Menu 13 dòng → 4 nút chính + gộp Nhạc/Âm thanh/Đồ họa/Luật chơi vào Pause Menu + ẩn nút sửa trên `_edit_bar` khi công trình đầy máu.
2. **Bước 2:** Tách ngữ cảnh Thành trì / Đầm Lầy trên Bản đồ `[M]` để chỉ hiện đúng 1 thanh công cụ.
3. **Bước 3:** Gộp `Túi đồ` thành tab trong `[B]`, và chuyển `Tuyển/Nâng cấp quân` từ `[B]` sang `[T]` để tách bạch hoàn toàn **Xây dựng `[B]`** và **Quân đội `[T]`**.
4. **Kiểm tra hồi quy:** Chạy toàn bộ GUT tests hiện có (đặc biệt `test_m23_build_edit.gd`, `test_m35_territory_inventory_multiselect.gd`, `test_m39_strategic_squads_and_warmap.gd`) và cập nhật test nếu signal UI thay đổi.
