# Đặc tả Hệ thống Tài khoản & Tự động Lưu Tiến độ (`account-save-spec.md`)

Tài liệu này mô tả tính năng **Đăng ký, Đăng nhập và Tự động lưu tiến độ theo từng tài khoản** trên máy.

## 1. Quản lý tài khoản (`core/account_manager.gd`)

- **File lưu danh sách tài khoản:** `user://accounts.json` (dạng từ điển `{ "accounts": { "<username>": { "salt": "...", "hash": "..." } } }`).
- **Quy tắc hợp lệ:**
  - `username`: dài từ **3 đến 20 ký tự**, chỉ gồm chữ cái, số và dấu gạch dưới (`[a-zA-Z0-9_]`).
  - `password`: dài ít nhất **4 ký tự**.
- **Bảo mật mật khẩu:** sinh `salt` ngẫu nhiên và băm bằng `SHA-256` (`(salt + ":" + password).sha256_text()`), không lưu mật khẩu dạng văn bản thường.
- **Đăng ký (`register`):** kiểm tra hợp lệ và trùng tên; nếu hợp lệ thì lưu vào `accounts.json` và tạo file tiến độ mới `user://save_<username>.json`.
- **Đăng nhập (`login`):** kiểm tra tồn tại và khớp hash; nếu đúng trả về đường dẫn file lưu riêng của tài khoản đó.

## 2. Tự động lưu tiến độ theo tài khoản (`SaveData` v2)

- Mỗi tài khoản có file lưu riêng: `user://save_<username>.json`.
- **Thời điểm tự lưu:**
  - Ngay khi đăng ký thành công.
  - Khi về thành (`return_to_camp`), tuyển lính, nâng cấp, xây công trình, thuê tiều phu/thợ mỏ, mở rương, thua trận hoặc hạ Trùm.
- **Khi đăng nhập lại:** nạp đúng Vàng giữ, Quân lính (số lượng & cấp), Tài nguyên kho (`wood`, `stone`, `iron_ore`, `plank`, `stone_block`, `iron_ingot`), Rương đã mở, trạng thái Trùm và số Tiều phu/Thợ mỏ đã thuê.

## 3. Giao diện Đăng nhập / Đăng ký (`scenes/ui/auth_overlay.gd`)

- Hiện ngay khi mở game (tạm dừng thế giới cho đến khi đăng nhập thành công hoặc chọn **Chơi Khách**).
- Gồm ô nhập **Tên đăng nhập**, **Mật khẩu** (ẩn ký tự), nút **Đăng nhập**, **Đăng ký**, **Chơi Khách** và dòng thông báo lỗi tiếng Việt rõ ràng.
- Khi đã đăng nhập, góc trên HUD hiển thị tên tài khoản (`👤 <username>`).
