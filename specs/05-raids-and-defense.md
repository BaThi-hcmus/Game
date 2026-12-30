# Đặc Tả Use Case: Tập Kích & Phòng Thủ Thành Trì (`05-raids-and-defense.md`)

Tài liệu này đặc tả chi tiết cơ chế Đạo diễn tập kích (`core/raid_director.gd`), hệ thống Đồn Trưởng tự động điều động quân (`core/garrison_commander.gd`), và hệ thống cảnh báo mối đe dọa (`core/alert_system.gd`).

---

## UC15: Đạo Diễn Đợt Tập Kích (Raid Director Waves)
- **ID:** UC15
- **Actors:** Đạo diễn Raid, Người chơi, Quái vật tập kích
- **Description:** Hệ thống tự động tính toán thời gian, đánh giá sức mạnh người chơi và điều phối các đợt quái vật hoang dã tập kích vào thành trì.
- **Preconditions:** Thời gian chơi vượt qua mốc khởi đầu (`first_raid_min_play_sec = 450s`), Nhà chính đạt cấp độ ≥ 2 và sức mạnh người chơi đạt ngưỡng tối thiểu (`min_power = 60`).
- **Basic Flow:**
  1. Đạo diễn Raid theo dõi thời gian và phát tín hiệu cảnh báo trước đợt tấn công (`warning_sec = 60s` cho đợt thường, `major_warning_sec = 90s` cho đại tập kích).
  2. Hệ thống tính toán ngân sách quái (`raid budget`) dựa trên tổng sức mạnh quân đội và công trình của người chơi nhân với tỷ lệ theo đợt (`ratio_start = 0.45` đến `1.0`).
  3. Áp dụng hệ thống thích ứng (`adapt`): Tăng độ khó nếu người chơi thắng dễ, giảm độ khó nếu người chơi thua trận trước.
  4. Quái vật được sinh ra ở khoảng cách an toàn bên ngoài (`spawn_distance = 122m`) từ nhiều hướng khác nhau và hành quân tấn công vào thành.
- **Alternative Flows:**
  - *Alt 1 (Người chơi thua trận raid):* Hệ thống kích hoạt chế độ khoan hồng (`mercy_mul = 0.6`), giảm 40% lực lượng quái ở đợt sau, hồi phục 25% máu Nhà chính và chỉ phạt mất 20% tài nguyên trong kho.
- **Postconditions:** Đợt quái tiến đánh thành trì; người chơi phải điều quân chống trả.
- **Special Requirements:** Giới hạn số lượng quái tối đa cùng lúc (`cap = 40`) để đảm bảo hiệu năng 60 FPS.

---

## UC16: Đồn Trưởng Tự Động Điều Động Quân Đồn Trú
- **ID:** UC16
- **Actors:** Đồn Trưởng (`Garrison Commander`), Quân đồn trú, Quái tấn công
- **Description:** Phó doanh trại túc trực tại Nhà chính tự động phát hiện quái tấn công và điều động quân đồn trú ra các hướng chiến tuyến để đánh chặn ngay cả khi Tướng đang đi vắng.
- **Preconditions:** Đã bổ nhiệm Đồn Trưởng tại Nhà chính và có cảnh báo quái xuất hiện trong bán kính phòng thủ (`alert_radius_from_hall = 220m`).
- **Basic Flow:**
  1. Khi quái xuất hiện, Đồn Trưởng mất một khoảng thời gian trễ phản ứng (`reaction_delay_sec`: Cấp 1 = 10s, Cấp 2 = 5.5s, Cấp 3 = 2.5s) để đánh giá tình hình.
  2. Đồn Trưởng phân tích áp lực từ các hướng tấn công (Cấp 1 xử lý 1 hướng, Cấp 2 xử lý 2 hướng, Cấp 3 xử lý 3 hướng).
  3. Đồn Trưởng ra lệnh điều động tỷ lệ quân đồn trú tương ứng (`max_commit_ratio`: Cấp 1 = 50%, Cấp 2 = 80%, Cấp 3 = 100%) lao ra đánh chặn tại các hướng giao chiến.
  4. Nếu áp lực địch vượt quá ngưỡng chịu đựng (`cap_threshold`) hoặc Nhà chính bị đánh đập, Đồn Trưởng phát tín hiệu Cầu Viện Khẩn Cấp (`SOS`) kêu gọi Tướng quay về giải cứu.
- **Alternative Flows:**
  - *Alt 1 (Dẹp xong quái):* Sau 3 giây không còn địch trong bán kính, quân đồn trú tự động thu hồi về vị trí cũ.
- **Postconditions:** Thành trì được tự động bảo vệ bởi lực lượng đồn trú dưới sự chỉ huy của Đồn Trưởng.
- **Special Requirements:** Đồn Trưởng cấp cao cung cấp hào quang buff sát thương và giảm sát thương nhận vào cho toàn quân quanh Nhà chính.
