# Tài Liệu Tầm Nhìn Hệ Thống (Vision Document)

**Phiên bản:** 3.0 · Phản ánh chính xác 100% mã nguồn hiện tại của dự án game Army Adventure.

---

## 1. Tổng Quan Sản Phẩm
Army Adventure là tựa game chiến thuật kết hợp nhập vai một người chơi trên PC (Godot 4.3). Người chơi điều khiển Tướng, xây dựng và quản lý thành trì, khai thác tài nguyên, tuyển mộ và điều phối đội quân chiến đấu chống lại các đợt tập kích của quái vật để tiến đến tiêu diệt Chúa Quỷ (Boss) ở phương Bắc.

---

## 2. Danh Sách Toàn Bộ Tính Năng Hiện Có Trong Hệ Thống

### 2.1. Hệ Thống Chiến Đấu & Tướng (`Combat & Units`)
- **Điều khiển Tướng:** Di chuyển 8 hướng (WASD), nhảy, tấn công cận chiến hướng về phía trước.
- **Hệ thống Khắc chế (Oẳn tì tì):** Bộ binh (Infantry) khắc Kỵ binh (Cavalry) > Cung thủ (Archer) > Bộ binh, gây x1.5 sát thương.
- **Giáp hướng (Directional Armor):** Tính toán góc tấn công so với mặt mục tiêu (Chính diện giảm 80% sát thương, sườn chịu 100%, sau lưng chí mạng +25%).
- **Tầm đánh & Góc quét:** Kiểm tra tầm đánh từ mép thân nhân vật (edge distance) và góc quét cận chiến hình nón 90 độ trước mặt Tướng.
- **Cấp độ & Nâng cấp:** Đơn vị tăng trưởng +20% máu và sát thương mỗi cấp (tối đa cấp 3). Nâng cấp vũ khí/giáp tại Lò rèn và Xưởng giáp (+10% mỗi cấp).

### 2.2. Hệ Thống Kinh Tế & Tài Nguyên (`Economy & Resources`)
- **Tài nguyên cơ bản & chế biến:** Gỗ (`wood`), Đá (`stone`), Quặng sắt (`iron_ore`) được chế biến thành Ván gỗ (`plank`), Đá khối (`stone_block`), Thỏi sắt (`iron_ingot`).
- **Kho bãi & Sức chứa:** Sức chứa mặc định 200, tăng +300 cho mỗi Nhà kho (`warehouse`) được xây dựng.
- **Lực lượng Lao động (Dân thường):** Tiều phu (`woodcutter`), Thợ mỏ (`miner`), Thợ xưởng (`workshop worker`), Thợ xây (`builder`) tự động khai thác và vận chuyển tài nguyên.

### 2.3. Hệ Thống Quân Đội & Lệnh Quân (`Army & Commands`)
- **Tuyển mộ & Giới hạn:** Tuyển tối đa 30 lính thuộc 3 binh chủng (Bộ binh, Cung thủ, Kỵ binh).
- **Lệnh điều khiển:** 4 lệnh đội hình: Tiến công (`ADVANCE` - bám sát Tướng trong 12m), Giữ vị trí (`HOLD`), Rút lui (`RETREAT`), Thu hoạch (`HARVEST`).
- **Phó chỉ huy (`Lieutenant`):** Lính cấp ≥ 2 được phong làm Phó chỉ huy (+50% máu, hào quang buff +10% công/tốc đánh trong 12m).
- **Trạm gác & Lính truyền tin (`Guard Post & Messenger`):** Đặt trạm gác ngoài thành tới 90m, tự động phát hiện địch từ xa và cử lính truyền tin chạy về thành cấp báo.

### 2.4. Hệ Thống Xây Dựng & Sửa Chữa (`Buildings & Repair`)
- **Công trình đa dạng:** Nhà chính (`town_hall`), Kho, Xưởng cưa, Xưởng đá, Lò luyện, Lò rèn, Xưởng giáp, Trại công binh, Hầm trú ẩn, Tháp canh, Trạm gác, Tường và Cổng (gỗ/đá).
- **Sửa chữa tự động:** Công trình đổ nát (0 máu) không mất vĩnh viễn; thợ xây tự động đi sửa chữa với vật liệu tiêu hao giảm dần theo cấp Trại công binh.
- **Hầm trú ẩn dân thường (`Civilian Shelter`):** Tự động tản cư thợ thuyền vào hầm khi có báo động tập kích để tránh thương vong.
- **Mở rộng lãnh thổ (`Territory`):** Dùng tài nguyên để mở rộng các ô lãnh thổ 20×20m xung quanh thành, tự động san phẳng mặt bằng.

### 2.5. Hệ Thống Tập Kích & Phòng Thủ (`Raids & Defense`)
- **Đạo diễn Raid (`Raid Director`):** Tự động tính toán thời gian, cảnh báo (60s/90s) và điều phối các đợt quái tập kích dựa trên sức mạnh quân đội người chơi (Adaptive Difficulty).
- **Đồn Trưởng (`Garrison Commander`):** Phó doanh trại túc trực tại Nhà chính, tự động điều động quân đồn trú đánh chặn theo cấp độ (Cấp 1 đến 3) và phát cầu viện khẩn cấp (SOS).
- **Hệ thống Cảnh báo (`Alert System`):** Phát hiện mối đe dọa quanh thành và phân loại mức độ nguy hiểm.

### 2.6. Hệ Thống Thế Giới & Lưu Trữ (`World & Save`)
- **Bản đồ thế giới (`World`):** Sinh địa hình theo seed, 3 bãi quái vật, hang ổ Trùm cuối (Boss Lair), rương báu và hệ thống đường đi.
- **Quản lý Tài khoản & Lưu/Tải (`Account & Save V2`):** Hệ thống tài khoản người chơi, lưu trữ file JSON (`user://save_*.json`) có kiểm tra số phiên bản và bảo vệ dữ liệu chống file hỏng.
- **Kiểm thử tự động (`GUT`):** Hơn 40 file test unit và integration kiểm chứng toàn bộ lõi luật chơi.
