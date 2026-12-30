# Đặc Tả Use Case: Xây Dựng, Sửa Chữa & Thành Trì (`04-stronghold-and-buildings.md`)

Tài liệu này đặc tả chi tiết các công trình thành trì, cơ chế sửa chữa tự động (`core/repair_system.gd`), hầm trú ẩn dân thường (`core/civilian_shelter_system.gd`) và mở rộng lãnh thổ (`core/territory_system.gd`).

---

## UC11: Xây Dựng & Nâng Cấp Công Trình
- **ID:** UC11
- **Actors:** Người chơi, Thợ xây (`builder`), Kho tài nguyên
- **Description:** Xây dựng mới hoặc nâng cấp các công trình phòng thủ và sản xuất trong phạm vi thành trì.
- **Preconditions:** Kho có đủ tài nguyên yêu cầu cho từng công trình.
- **Basic Flow:**
  1. Người chơi chọn công trình từ danh mục xây dựng (Nhà chính, Kho, Xưởng, Trại công binh, Hầm trú ẩn, Tháp canh, Tường, Cổng) và đặt vị trí trên lưới xây dựng (`base_grid.gd`).
  2. Hệ thống kiểm tra tài nguyên trong kho. Nếu đủ, trừ tài nguyên và tạo móng công trình với tiến độ xây dựng bắt đầu.
  3. Thợ xây (`builder`) di chuyển đến công trình và tiến hành thi công cho đến khi hoàn thành (`build_left = 0`).
  4. Người chơi có thể chọn công trình trong chế độ Chỉnh sửa để nâng cấp lên cấp độ cao hơn (tối đa cấp 3).
- **Alternative Flows:**
  - *Alt 1 (Thiếu tài nguyên):* Hệ thống báo lỗi thiếu nguyên liệu và từ chối xây dựng.
- **Postconditions:** Công trình xuất hiện trên bản đồ, bắt đầu phát huy tính năng (sản xuất, phòng thủ, chứa tài nguyên).
- **Special Requirements:** Cho phép chọn hàng loạt công trình cùng loại (`[A]`) để thao tác nâng cấp hoặc cất vào túi đồ (`[K]`).

---

## UC12: Sửa Chữa Tự Động Công Trình Hư Hại & Đổ Nát
- **ID:** UC12
- **Actors:** Thợ xây, Công trình bị phá hủy / hư hại
- **Description:** Cơ chế tự động khôi phục các công trình bị quái đánh về 0 máu (trạng thái đổ nát) hoặc bị hư hại.
- **Preconditions:** Có thợ xây thuê sẵn và công trình có lượng HP < Max HP (hoặc bị đổ nát `ruined = true`).
- **Basic Flow:**
  1. Khi công trình bị quái tấn công hạ về 0 Máu, nó chuyển sang trạng thái **Đổ nát** (ngừng hoạt động, tường mất va chạm chặn đường).
  2. Khi bật chế độ Tự động sửa (`[G]`), thợ xây tự động ưu tiên di chuyển đến công trình hư hại theo thứ tự ưu tiên: Nhà chính $\rightarrow$ Cổng/Tháp $\rightarrow$ Tường $\rightarrow$ Xưởng.
  3. Quá trình sửa chữa tiêu hao 50% vật liệu gốc, trừ dần theo tiến độ thời gian dựa trên công thức `repair_system.gd`.
  4. Khi hoàn tất, công trình hồi phục 100% máu và khôi phục hoạt động bình thường.
- **Postconditions:** Công trình đổ nát được hồi sinh và tiếp tục bảo vệ thành trì.
- **Special Requirements:** Xây dựng Trại công binh (`builder_hut`) giúp tăng tốc độ sửa chữa lên tới +45% và giảm tiêu hao vật liệu tới 20%.

---

## UC13: Tản Cư Dân Thường Vào Hầm Trú Ẩn
- **ID:** UC13
- **Actors:** Dân thường (Tiều phu, Thợ mỏ, Thợ xưởng), Hầm trú ẩn (`Shelter`)
- **Description:** Tự động hoặc thủ công sơ tán lực lượng lao động dân thường vào hầm trú ẩn an toàn trước khi quái vật tràn vào tấn công.
- **Preconditions:** Đã xây dựng Hầm trú ẩn (`shelter`) và có báo động tập kích.
- **Basic Flow:**
  1. Khi thời gian cảnh báo tập kích đếm ngược còn ≤ 20 giây (hoặc người chơi bấm chuông báo động `[V]`):
     - Toàn bộ Tiều phu, Thợ mỏ và Thợ xưởng lập tức bỏ dở công việc, chạy nước rút với hệ số tốc độ `1.35x` về phía Hầm trú ẩn.
  2. Dân thường lần lượt chui vào hầm cho đến khi đạt sức chứa tối đa của hầm (Cấp 1: 12 người, Cấp 2: 24 người, Cấp 3: 40 người).
  3. Quái vật lao tới thành chỉ có thể tấn công công trình, dân thường bên trong hầm được bảo vệ hoàn toàn an toàn.
- **Alternative Flows:**
  - *Alt 1 (Hầm quá tải hoặc chưa xây hầm):* Dân thường kẹt bên ngoài có thể bị quái vật tấn công trọng thương hoặc thiệt mạng (tối đa 2 người/đợt).
- **Postconditions:** Dân thường ẩn nấp an toàn trong hầm, tránh thương vong trong đợt giao chiến.
- **Special Requirements:** Hầm trú ẩn là công trình sống còn để bảo vệ nền kinh tế không bị tổn thất nhân sự.

---

## UC14: Mở Rộng Lãnh Tố Thành Trì
- **ID:** UC14
- **Actors:** Người chơi, Hệ thống Lãnh thổ (`Territory System`)
- **Description:** Người chơi dùng tài nguyên để mua và mở rộng các ô đất lãnh thổ xung quanh thành, tự động san phẳng mặt bằng để lấy diện tích xây dựng.
- **Preconditions:** Đủ tài nguyên (Vàng + Gỗ + Đá) để mở ô lãnh thổ mới.
- **Basic Flow:**
  1. Người chơi nhấn phím `[L]` để mở chế độ Mở rộng Lãnh thổ.
  2. Chọn một ô lãnh thổ 20×20m nằm cạnh vùng đã sở hữu.
  3. Hệ thống kiểm tra chi phí. Nếu đủ, trừ tài nguyên trong kho.
  4. Ô đất được mở khóa và tự động san phẳng ngay lập tức, cung cấp thêm không gian xây dựng công trình mới.
- **Alternative Flows:**
  - *Alt 1 (Thiếu tài nguyên):* Không thể mua ô lãnh thổ.
- **Postconditions:** Bản đồ mở rộng vùng kiểm soát, người chơi có thêm đất để bố trí phòng thủ.
- **Special Requirements:** Giúp thành trì phát triển quy mô lớn theo tiến trình game.
