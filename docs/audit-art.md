# Báo Cáo Đánh Giá Đồ Họa (Visual Art Audit)

**Ngày kiểm tra:** 2026-12-29  
**Đối tượng kiểm tra:** Scene chính `res://scenes/map/world.tscn` và scene thử nghiệm `res://scenes/art_test.tscn` (chạy trực tiếp bằng Godot 4.3 · OpenGL Compatibility · Mesa Intel UHD Graphics 620, preset `high`).  
**Tài liệu đối chiếu:** 4 ảnh mẫu trong `refs/`:
- [cong_go.png](file:///home/ba-thi/Documents/Game/refs/cong_go.png) — Bảng màu ban ngày, cổng gỗ, nhà khung gỗ, vách đá, thảm cỏ và đường mòn.
- [ngay_toan_canh.png](file:///home/ba-thi/Documents/Game/refs/ngay_toan_canh.png) — Bố cục cao nguyên, rừng thông dày, ruộng cày, hồ nước và thành đá.
- [dem_trai_linh.png](file:///home/ba-thi/Documents/Game/refs/dem_trai_linh.png) — Không khí trại lính ban đêm, ánh lửa ấm hắt lên lều/quân và sắc độ hồ nước đêm.
- [dem_tran_danh.png](file:///home/ba-thi/Documents/Game/refs/dem_tran_danh.png) — Chiến trường đêm, mưa tên lửa và ánh sáng tương phản.

---

## 1. Tổng Quan Nhanh

Refactor vừa qua đã giải quyết được các lỗi kỹ thuật lớn (bỏ khối voxel bậc thang ở đồi/hồ, bỏ hạt đen khi zoom sát `23m`, bỏ hoa văn sin/cos giả trên mặt nước, thêm xoay camera 360° bằng chuột và chu kỳ Ngày–Đêm liên tục).

Tuy nhiên, khi chạy thực tế và đặt cạnh 4 ảnh `refs/`, đồ họa hiện tại **mới đạt mức "sạch sẽ, đúng tông màu cơ bản" chứ chưa đạt độ chân thực (realism & atmosphere)**: bề mặt địa hình còn quá mịn/mờ, mép bờ hồ lộ góc cạnh đa giác, thảm thực vật và vách đá còn mang dáng low-poly cứng, ánh sáng ban ngày có bóng đổ đen gắt, và không khí ban đêm còn thiếu chiều sâu khói/lửa.

---

## 2. Đối Chiếu Chi Tiết Từng Hạng Mục Với `refs/`

### 2.1. Mặt đất: Cỏ, Đường mòn, Bờ hồ & Ruộng cày
*Tham chiếu: `refs/cong_go.png`, `refs/ngay_toan_canh.png`*

- **Đã đạt:**
  - Hết hoàn toàn đốm/hạt đen khi zoom sát `23m`.
  - Tông màu tổng thể (xanh rêu olive, cỏ khô, đất nâu ẩm) đã hài hòa, không còn chói gắt.
- **Chưa đạt (cần cải thiện):**
  1. **Bề mặt cỏ và đất khi zoom vừa/gần vẫn quá "mịn và mờ" như thảm sơn:** Việc làm mờ texture `medieval_grass.png` / `medieval_dirt.png` và bỏ hẳn biến thiên pháp tuyến khiến mặt đất thiếu độ sần hữu cơ (từng thớ cỏ đan xen, sỏi nhỏ, vết đất lồi lõm) như thấy rất rõ trong `cong_go.png`.
  2. **Ranh giới đường mòn – thảm cỏ chuyển quá đều:** Trong `cong_go.png`, mép đường mòn bị cỏ dại và bụi đất ăn lấn tạo hình răng cưa tự nhiên, giữa đường có vệt mòn đậm nhạt theo lối đi; còn trong game, đường mòn trông hơi giống nét cọ airbrush mờ đều.
  3. **Đường bờ hồ và bờ sông lộ góc gãy đa giác (`step = 3m`):** Ở góc nhìn sát bờ hồ, giao tuyến giữa địa hình và mặt nước tạo thành các đoạn gấp khúc tam giác sắc cạnh thay vì đường cong mềm.
  4. **Ruộng cày (`art_test`):** Các luống cày hiện chỉ là sọc màu đều tăm tắp, thiếu cỏ dại xen kẽ và mô đất gồ ghề tự nhiên như góc trên trái của `ngay_toan_canh.png`.

### 2.2. Mặt nước: Hồ & Sông (Ngày và Đêm)
*Tham chiếu: `refs/dem_trai_linh.png`, `refs/ngay_toan_canh.png`*

- **Đã đạt:**
  - Đã loại bỏ hoàn toàn hoa văn lưới lặp giả tạo; màu nước đã chuyển mượt từ bờ cạn vào giữa hồ sâu nhờ `depth_map`.
- **Chưa đạt:**
  1. **Mặt nước ban đêm quá tối đen và thiếu độ phản chiếu bầu trời:** Trong `dem_trai_linh.png`, dải nước ven bờ ánh lên sắc xanh xám tro sáng dịu, còn lòng hồ tuy sâu nhưng vẫn có độ bóng phản chiếu ánh sáng mờ của bầu trời đêm. Trong game hiện tại, hồ ban đêm chìm thành mảng xanh-đen rất tối, khó phân biệt bờ cạn và giữa hồ.
  2. **Mặt nước ban ngày hơi phẳng/đục:** Thiếu các gợn sóng nhỏ bắt sáng lấp lánh nhẹ và sắc chuyển tự nhiên từ bùn sỏi ướt sang mặt nước như `ngay_toan_canh.png`.

### 2.3. Thảm thực vật: Cỏ 3D, Bụi cây, Lau sậy & Rừng thông
*Tham chiếu: `refs/cong_go.png`, `refs/ngay_toan_canh.png`, `refs/dem_trai_linh.png`*

- **Đã đạt:**
  - Đã có cỏ, bụi cây và lau sậy mọc tập trung quanh hồ, dọc sông và rải thành cụm thay vì rải đều vô nghĩa.
- **Chưa đạt:**
  1. **Cỏ 3D (`deco_grass.glb`) và lau sậy (`reeds.glb`) có hình dáng "gai tam giác cứng":** Các lá cỏ làm từ hình chóp 3 cạnh thẳng đơ, đổ bóng đen sắc xuống đất nên nhìn gần giống chông gai hơn là bụi cỏ mềm mại (như thảm cỏ rậm ven bờ hồ ở `dem_trai_linh.png`).
  2. **Rừng thông (`tree_pine_v1..v3.glb`) còn thưa và đơn giản:** Cây thông 5–6 cạnh hình nón trơn đứng khá lẻ tẻ ở bản đồ chính, chưa tạo được các mảng rừng thông rậm rạp, nhiều tầng nhánh tối màu như góc phải trên của `ngay_toan_canh.png`.
  3. **Bụi cây (`deco_bush.glb`):** Hình khối còn góc cạnh đa giác, chưa tạo được tán lá xốp mềm nằm sát mặt đất.

### 2.4. Vách đá & Địa hình cao nguyên
*Tham chiếu: `refs/cong_go.png`, `refs/ngay_toan_canh.png`*

- **Chưa đạt:**
  1. **Vách đá (`cliff_layered_v1..v4.glb`) lộ rõ khối hộp chữ nhật xếp chồng:** Các mô-đun vách đá hiện có cạnh thẳng, mặt phẳng trơn, đặt cạnh nhau dễ thấy vết ghép khối. Trong `cong_go.png` và `ngay_toan_canh.png`, vách đá là khối đá tự nhiên phân tầng nứt vỡ gồ ghề, bám liền mạch vào sườn đồi với cỏ/rêu phủ từ mép trên xuống.
  2. **Bản đồ chính (`world.tscn`) thiếu độ hùng vĩ của cao nguyên & vách đá quanh thành:** Vách đá mới xuất hiện rõ ở `art_test.tscn` và rìa ngoài bản đồ, chưa tạo được thế thành cao – vực sâu ấn tượng như `ngay_toan_canh.png`.

### 2.5. Công trình, Đạo cụ & Nhân vật
*Tham chiếu: `refs/cong_go.png`, `refs/ngay_toan_canh.png`, `refs/dem_trai_linh.png`*

- **Đã đạt:**
  - Tường thành đá (`wall_lv3`) đồng nhất vật liệu, có mạch gạch và rêu chân tường; mái nhà đã đổi sang tông tối trầm trung cổ.
- **Chưa đạt:**
  1. **Đạo cụ trong thành rải rác thiếu chủ đích:** Thùng gỗ, hòm, khúc gỗ nằm rải khắp sân thành (có chỗ nằm ngay lối đi trước cổng), thiếu sự sắp xếp thành cụm sinh hoạt sát vách nhà/góc tường/xe kéo như `cong_go.png`.
  2. **Mái của công trình doanh trại (`barracks`) bị hở khung xương:** Nhìn từ trên xuống thấy dàn kèo gỗ trống không che mái, trông như công trình đang xây dở.
  3. **Kiến trúc nhà còn đơn khối, thiếu chi tiết thực:** Nhà gỗ/vữa thiếu khung dầm gỗ tối nổi bật (half-timbered), cầu thang ngoài, ống khói đá, độ sần mái ngói và cửa sổ sáng đèn vàng ấm vào ban đêm.
  4. **Lệch phong cách giữa Nhân vật Voxel và Môi trường tả thực:** Tướng và lính vẫn là khối hộp vuông màu tươi (cam/đỏ/xanh dương đậm) đặt trên nền cảnh quan tả thực, rất dễ nhận ra khi zoom gần (`23m`).

### 2.6. Ánh sáng, Bóng đổ & Không khí Ngày/Đêm
*Tham chiếu: `refs/cong_go.png`, `refs/dem_trai_linh.png`, `refs/dem_tran_danh.png`*

- **Đã đạt:**
  - Chuyển pha Ngày–Đêm mượt, ánh lửa trại/đuốc cổng có vầng sáng cam ấm dưới đất, ban đêm vẫn nhìn rõ đường đi và đơn vị.
- **Chưa đạt:**
  1. **Bóng đổ ban ngày quá đen và sắc cạnh (răng cưa):** Bóng của hàng rào gỗ và cây thông in xuống đất thành các vạch đen kịt. Trong `cong_go.png`, ánh sáng ban ngày có độ tán xạ mềm (soft overcast/ambient fill cao hơn), bóng đổ dịu chứ không đen gắt.
  2. **Ban đêm thiếu lớp không khí khói lửa và độ hắt sáng lên vật thể:** Trong `dem_trai_linh.png`, lửa trại rọi sáng lên thân lều trắng, quân lính, xe gỗ kèm làn khói mỏng bay lên và ánh lửa bập bùng có độ lan sáng (soft bloom). Trong game, ánh lửa chủ yếu rọi vòng tròn trên đất, phần thân công trình/cây cối xa nguồn sáng hơi tối phẳng; cảnh giao tranh đêm cũng chưa có mưa tên lửa/vệt cháy dày như `dem_tran_danh.png`.

### 2.7. Lỗi hiển thị UI phát hiện thêm khi chạy game
- Một số nút và bảng thông báo UI trên màn hình chính đang hiển thị **ký tự ô vuông hex Unicode** (ví dụ: icon trước `Sửa`, `Quân [T]`, `Bản đồ [M]`, `Trú ẩn [V]`, `ĐáK`, `Đã đẩy lùi quái`) do font UI hiện tại không chứa glyph emoji tương ứng.

---

## 3. Đề Xuất Ưu Tiên Cải Thiện (Roadmap Ngắn Gọn)

| Mức độ | Hạng mục | Hướng xử lý đề xuất |
|---|---|---|
| **P0 (Quan trọng nhất)** | **Làm mềm bóng đổ & tăng chiều sâu mặt đất không gây hạt đen** | Tăng nhẹ `ambient_energy` ban ngày và làm mềm góc/năng lượng mặt trời để hết bóng răng cưa đen gắt; dùng detail noise đa tần số mềm (0.6m + 2.5m) + sỏi/rách mép đường rõ hơn thay vì chỉ blur texture. |
| **P0** | **Làm mượt bờ hồ & chỉnh sáng mặt nước đêm** | Tăng `night_shallow_color` + Fresnel sky sheen trên `water_medieval.gdshader` để bờ hồ đêm ánh xanh xám tro giống `dem_trai_linh.png`; tăng độ phân giải cục bộ hoặc làm mềm chuyển tiếp `shore_wet` quanh hồ để che góc tam giác `step = 3m`. |
| **P1** | **Nâng cấp cỏ 3D, lau sậy & vách đá tự nhiên hơn** | Thay cỏ/lau hình chóp 3D cứng bằng **alpha-tested crossed grass cards** (mềm mại, nhiều lá mảnh, tắt cast shadow) để ven bờ trông rậm và thật như `dem_trai_linh.png`; làm lại `cliff_layered` bằng khối đá vát cạnh ngẫu nhiên + khe nứt (tránh hộp vuông). |
| **P1** | **Sửa bố cục prop & mái `barracks` + khói lửa đêm** | Gom thùng/hòm/củi thành từng cụm gọn sát tường nhà; lợp kín mái cho `barracks`; thêm khói nhẹ + tăng bán kính hắt sáng lửa trại lên lều/quân vào ban đêm. |
| **P2** | **Hoàn thiện chi tiết nhà & sửa lỗi font icon UI** | Thêm khung gỗ dầm nổi + cửa sổ sáng đèn đêm cho nhà; thay các emoji bị ô vuông trên UI bằng text thuần hoặc icon SVG/PNG chuẩn. |
