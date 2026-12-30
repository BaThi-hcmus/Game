# Đặc Tả Use Case: Quân Đội & Lệnh Điều Khiển (`03-army-and-commands.md`)

Tài liệu này đặc tả chi tiết việc tuyển mộ lính, quản lý đội hình, các lệnh điều khiển (`core/squad.gd`, `core/command_center.gd`), Phó chỉ huy và Trạm gác dựa trên mã nguồn hiện tại.

---

## UC07: Tuyển Mộ & Nâng Cấp Binh Sĩ
- **ID:** UC07
- **Actors:** Người chơi, Doanh trại (`Baracks`), Kho tài nguyên
- **Description:** Tuyển mộ binh sĩ mới (Bộ binh, Cung thủ, Kỵ binh) bằng vàng và nâng cấp toàn bộ quân đội lên cấp độ cao hơn.
- **Preconditions:** Kho đủ vàng (`gold`) và tổng số lính hiện tại chưa vượt quá giới hạn tối đa (`max_soldiers = 30`).
- **Basic Flow:**
  1. Người chơi chọn loại binh sĩ muốn tuyển tại Cửa hàng / Doanh trại:
     - Bộ binh (`INFANTRY`): Giá 50 vàng.
     - Cung thủ (`ARCHER`): Giá 70 vàng.
     - Kỵ binh (`CAVALRY`): Giá 100 vàng.
  2. Hệ thống kiểm tra số vàng trong kho. Nếu đủ, trừ vàng và thêm 1 lính mới vào Đồn trú (Garrison).
  3. Người chơi có thể chi vàng (`upgrade_cost`: Cấp 2 = 200 vàng, Cấp 3 = 500 vàng) để nâng cấp toàn bộ quân đội lên cấp mới, gia tăng +20% máu và sát thương mỗi cấp.
- **Alternative Flows:**
  - *Alt 1 (Không đủ vàng hoặc đạt giới hạn 30 lính):* Hệ thống từ chối tuyển mộ và hiển thị thông báo.
- **Postconditions:** Số lượng lính hoặc cấp độ lính tăng lên; số vàng trong kho giảm tương ứng.
- **Special Requirements:** Giới hạn tối đa toàn quân không được vượt quá 30 lính.

---

## UC08: Điều Khiển Đội Hình & Lệnh Quân
- **ID:** UC08
- **Actors:** Người chơi (Tướng), Binh sĩ
- **Description:** Người chơi phát ra các mệnh lệnh chiến thuật (Tiến công, Giữ vị trí, Rút lui) để điều phối đội hình lính viễn chinh đi theo bảo vệ và chiến đấu.
- **Preconditions:** Người chơi đã trích lính từ Đồn trú sang Đội Viễn Chinh (`Expedition`).
- **Basic Flow:**
  1. Người chơi nhấn phím lệnh trên bàn phím:
     - Phím [1] - `ADVANCE` (Tiến công): Lính tự động bám sát theo Tướng trong bán kính 12m và lao vào tấn công kẻ địch trong tầm nhìn.
     - Phím [2] - `HOLD` (Giữ vị trí): Lính đứng giữ vững trận địa và chỉ tấn công kẻ địch bước vào tầm đánh riêng.
     - Phím [3] - `RETREAT` (Rút lui): Lính ngưng giao chiến và rút về tập kết bên cạnh Tướng.
  2. Hệ thống cập nhật trạng thái nhiệm vụ (`unit_tasks`) cho từng binh sĩ theo lệnh mới.
- **Alternative Flows:**
  - *Alt 1 (Không có quân viễn chinh):* Lệnh phát ra nhưng không có lính nào đi theo (vì lính đang bận ở lại đồn trú giữ thành).
- **Postconditions:** Lính thay đổi hành vi và di chuyển tuân thủ tuyệt đối mệnh lệnh của Tướng.
- **Special Requirements:** Lính phải phản ứng đổi hành vi trong thời gian rất ngắn (< 0.2 giây).

---

## UC09: Bổ Nhiệm Phó Chỉ Huy & Kích Hoạt Hào Quang
- **ID:** UC09
- **Actors:** Người chơi, Binh sĩ cấp ≥ 2
- **Description:** Phong chuẩn úy / phó chỉ huy cho một binh sĩ đạt cấp độ từ 2 trở lên để nhận buff hào quang chiến đấu.
- **Preconditions:** Có binh sĩ đạt cấp độ ≥ 2 và người chơi có đủ 150 vàng, đồng thời Nhà chính đủ cấp độ cho phép (Cấp 1: tối đa 1, Cấp 2: tối đa 2, Cấp 3: tối đa 3).
- **Basic Flow:**
  1. Người chơi chọn binh sĩ đủ điều kiện để bổ nhiệm làm Phó chỉ huy (`Lieutenant`).
  2. Hệ thống trừ 150 vàng và gán mác Phó chỉ huy cho binh sĩ đó.
  3. Phó chỉ huy được nhận +50% máu tối đa, mang cờ chỉ huy và tỏa ra vùng hào quang bán kính 12m xung quanh.
  4. Mọi đồng đội đứng trong bán kính 12m này được hưởng buff **+10% sát thương** và **+10% tốc độ đánh**.
- **Alternative Flows:**
  - *Alt 1 (Lính chưa đủ cấp hoặc vượt quá số lượng tối đa):* Không thể bổ nhiệm.
- **Postconditions:** Binh sĩ trở thành Phó chỉ huy, gia tăng sức mạnh chiến đấu cá nhân và buff cho toàn đội xung quanh.
- **Special Requirements:** Phó chỉ huy tự động dẫn đội đánh chặn cảnh báo gần và giữ vững trận địa không tự rút lui.

---

## UC10: Đặt Trạm Gác & Lính Truyền Tin Cấp Báo
- **ID:** UC10
- **Actors:** Người chơi, Trạm gác (`Guard Post`), Lính canh, Lính truyền tin
- **Description:** Đặt trạm gác ngoài thành để mở rộng tầm nhìn, tự động phát hiện quái từ xa và cử lính truyền tin chạy về thành báo động.
- **Preconditions:** Đã mở khóa/xây dựng Trạm gác và có lính gán vào trạm.
- **Basic Flow:**
  1. Người chơi đặt Trạm gác ở các ngả đường ngoài thành (cách nhà chính tới 90m) và gán đội canh gác vào trạm.
  2. Khi toán quái hoang dã hoặc quái raid hành quân lọt vào tầm phát hiện của trạm (Cấp 1: 22m, Cấp 2: 34m, Cấp 3: 48m):
     - Đội canh gác chủ động lao ra đánh chặn.
     - Trạm gác cử ra 1 binh sĩ nhanh nhất làm **Lính truyền tin** (`messenger`).
  3. Lính truyền tin cắm đầu chạy nước rút về thành chính (tốc độ chạy được buff +25% tới +55% tùy cấp trạm gác).
  4. Khi lính truyền tin về đến thành, hệ thống kích hoạt Báo động Đỏ trên HUD, thông báo chính xác vị trí và hướng quái đến cho Đồn Trưởng.
- **Alternative Flows:**
  - *Alt 1 (Không có lính gán vào trạm):* Trạm gác chỉ có tầm nhìn tĩnh, không cử được lính truyền tin khi có địch.
- **Postconditions:** Thành trì nhận được thông tin tình báo sớm về hướng di chuyển của kẻ địch.
- **Special Requirements:** Giúp người chơi chủ động nắm bắt chiến tuyến từ xa trước khi địch tràn đến sát thành.
