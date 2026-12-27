# Đặc Tả Use Case: Thế Giới, Tài Khoản & Lưu Trữ (`06-world-and-save.md`)

Tài liệu này đặc tả chi tiết việc sinh bản đồ thế giới (`core/terrain_gen.gd`), quản lý tài khoản (`core/account_manager.gd`) và hệ thống lưu/tải dữ liệu v2 (`core/save_data.gd`).

---

## UC17: Khởi Tạo Thế Giới & Bãi Quái
- **ID:** UC17
- **Actors:** Hệ thống tạo thế giới (`TerrainGen`)
- **Description:** Sinh ra bản đồ 3D dựa trên seed định sẵn, bao gồm địa hình, sông ngòi, các bãi quái vật, hang ổ trùm cuối và rương báu.
- **Preconditions:** Khởi động màn chơi mới với seed từ cấu hình `config/world.json`.
- **Basic Flow:**
  1. Hệ thống đọc seed (`seed = 20261223`) để đảm bảo tính đồng nhất ngẫu nhiên (cùng seed cho ra thế giới giống hệt nhau).
  2. Tạo vùng thành trì trung tâm và các khu vực địa hình xung quanh (rừng, đồi núi, sông nước).
  3. Đặt các bãi quái vật (`camp_1`, `camp_2`, `camp_3`) và hang ổ trùm cuối (`boss_lair`) theo đúng tọa độ quy định trong `world.json`.
  4. Đặt rương báu (`chest_1`, `chest_2`) chứa vàng phần thưởng dọc theo các đường mòn (`paths`).
- **Alternative Flows:**
  - *Alt 1 (Tải lại map):* Tái tạo chính xác cấu trúc map dựa trên seed lưu trong file save.
- **Postconditions:** Thế giới 3D hoàn chỉnh sẵn sàng cho người chơi khám phá và chinh phạt.
- **Special Requirements:** Đảm bảo khoảng cách giữa các bãi quái và điểm xuất phát raid được phân bố hợp lý.

---

## UC18: Quản Lý Tài Khoản & Lưu/Tải Dữ Liệu V2
- **ID:** UC18
- **Actors:** Người chơi, Hệ thống Lưu trữ (`AccountManager`, `SaveData`)
- **Description:** Quản lý tài khoản người chơi và lưu trữ/tải lại toàn bộ trạng thái game (tài nguyên, quân đội, công trình, vị trí tướng) một cách an toàn, chống file hỏng.
- **Preconditions:** Người chơi thao tác lưu game (`Save`) hoặc tải lại game (`Load`).
- **Basic Flow:**
  1. Khi lưu game, hệ thống gom toàn bộ dữ liệu trạng thái hiện tại (kho tài nguyên, danh sách lính, cấp công trình, vị trí, tiến trình raid) thành một cấu trúc từ điển (Dictionary) và mã hóa sang định dạng JSON.
  2. Ghi dữ liệu vào file tạm trước, sau đó ghi đè an toàn vào file chính (`user://save_<username>.json`) để tránh tình trạng mất điện gây hỏng file save.
  3. Khi tải game, hệ thống đọc file JSON, kiểm tra số phiên bản (`version`), xác thực tính toàn vẹn của dữ liệu.
  4. Khôi phục lại toàn bộ trạng thái game chính xác như lúc lưu.
- **Alternative Flows:**
  - *Alt 1 (File save bị hỏng/lỗi cú pháp):* Hệ thống phát hiện lỗi, báo cáo thông báo cho người chơi, từ chối tải file hỏng và tuyệt đối không làm crash game hoặc ghi đè file bậy bạ.
- **Postconditions:** Trạng thái game được lưu hoặc khôi phục an toàn tuyệt đối.
- **Special Requirements:** Phải luôn bảo vệ file save của người chơi, xử lý ngoại lệ an toàn qua cơ chế kiểm tra kiểm thử.
