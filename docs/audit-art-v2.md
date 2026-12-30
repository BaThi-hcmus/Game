# Báo Cáo Đánh Giá Đồ Họa v2 (Visual Art Audit v2)

**Ngày kiểm tra:** 2026-12-29  
**Cách kiểm tra:** Chạy trực tiếp Godot 4.3 (`GL Compatibility`, `Mesa Intel UHD Graphics 620`) và chụp 7 góc ảnh thực tế từ `res://scenes/map/world.tscn` (ngày cận cảnh `25m`, ngày mặc định, ngày toàn cảnh `95m`, đêm trại lính) và `res://scenes/art_test.tscn` (ngày cổng gỗ/hồ/vách đá, ngày toàn cảnh, đêm hồ/vách đá).  
**Ảnh mẫu đối chiếu trong `refs/`:**
- [cong_go.png](file:///home/ba-thi/Documents/Game/refs/cong_go.png) — Ánh sáng ban ngày dịu trầm, cỏ rêu, đường mòn rách mép, nhà khung gỗ chi tiết, vách đá liền khối.
- [ngay_toan_canh.png](file:///home/ba-thi/Documents/Game/refs/ngay_toan_canh.png) — Cao nguyên hùng vĩ, vách đá phân tầng tự nhiên, rừng thông rậm, ruộng cày hữu cơ, hồ nước trầm.
- [dem_trai_linh.png](file:///home/ba-thi/Documents/Game/refs/dem_trai_linh.png) — Trại lính đêm với lều vải, lửa trại + khói ấm hắt lên quân/lều và mặt hồ đêm ánh xanh thép.
- [dem_tran_danh.png](file:///home/ba-thi/Documents/Game/refs/dem_tran_danh.png) — Chiến trường đêm có khói lửa, tên lửa bay và ánh sáng tương phản có chiều sâu.

---

## 1. Những Điểm Đã Cải Thiện Tốt Ở Bản Hiện Tại

- **Hết lỗi hạt đen khi zoom sát:** Ở góc cận cảnh `25m` trong `world.tscn`, mặt đất cỏ/đất đã sạch hoàn toàn, không còn đốm nhiễu đen.
- **Bố cục thử nghiệm `art_test.tscn` đã bám đúng tinh thần `ngay_toan_canh.png`:** Đã có cao nguyên nâng cao, đường dốc lên cổng gỗ, hồ thung lũng bên dưới, vách đá bao quanh, ruộng cày góc trên trái, cụm rừng thông và cửa sổ nhà sáng đèn vàng vào ban đêm.
- **Ánh sáng đêm đã có điểm nhấn:** Đống lửa trại và đuốc dọc tường thành trong `world.tscn` tạo được vầng sáng cam ấm xuống sân thành và mặt tường gần đó.

---

## 2. Đối Chiếu Những Chỗ Chưa Giống `refs/` & Cần Sửa Để Trông Thật Hơn

### 2.1. Bề mặt địa hình, đường mòn & ruộng cày (còn "nhẵn và phẳng")
*So với `refs/cong_go.png` và `refs/ngay_toan_canh.png`*

1. **Mặt đất thiếu độ sần hữu cơ (micro-detail) & tông màu hơi ngả vàng:**
   - Trong ảnh chụp thực tế của cả `world.tscn` và `art_test.tscn`, thảm cỏ và đất trông khá mịn như bề mặt sơn airbrush, thiếu các hạt sỏi nhỏ, vết đất lồi lõm và sự đan xen giữa cỏ xanh rêu – cỏ úa như thấy rất rõ trong `cong_go.png`.
   - Bảng màu cỏ ban ngày hiện ngả vàng-olive ấm, trong khi `cong_go.png` thiên về **xanh rêu trầm lạnh (muted moss/sage green)** giúp công trình gỗ/đá nổi bật tự nhiên hơn.
2. **Mép đường mòn chuyển đều:**
   - Đường mòn hiện tại giống nét cọ mềm. Ở `cong_go.png`, mép đường bị cỏ dại, bụi nhỏ và mảng đất lốm đốm ăn lấn tạo đường biên rách tự nhiên, lòng đường có vệt mòn đậm nhạt theo lối đi.
3. **Ruộng cày (`art_test.tscn`) quá đều tăm tắp:**
   - Các luống cày hiện chỉ là sọc màu nâu-xám phẳng. Ở `ngay_toan_canh.png`, ruộng có mô đất nổi nhẹ, màu đất ẩm không đều và cỏ dại mọc xen giữa các thửa.

### 2.2. Bờ hồ & mặt nước ngày/đêm (lộ bậc thang lưới & tối tâm hồ)
*So với `refs/ngay_toan_canh.png` và `refs/dem_trai_linh.png`*

1. **Mép bờ hồ lộ rõ bậc thang tam giác/ô vuông 3m:**
   - Do `scenes/map/terrain_view.gd` đang dựng lưới địa hình với `_step = maxi(3, step)` (bước lưới `3m × 3m`), khi chụp thực tế `art_test.tscn` cả ngày lẫn đêm đều thấy rất rõ các ô góc cạnh màu xám sáng cắt vào mép nước (đặc biệt lộ ngay dưới chân tướng vào ban đêm).
2. **Màu nước ban ngày hơi tươi (cyan-teal) và thiếu bờ bùn sỏi ướt:**
   - Trong `ngay_toan_canh.png`, hồ nước có sắc **xanh rêu – xám trầm**, hòa vào bùn ướt sẫm màu quanh bờ thay vì viền sáng.
3. **Mặt nước ban đêm bị đen kịt ở giữa hồ:**
   - Trong `dem_trai_linh.png`, hồ đêm ánh lên sắc **xanh thép / xám tro dịu** phản chiếu bầu trời đêm và gợn sóng nhỏ; còn trong ảnh chụp `art_test.tscn` ban đêm, lòng hồ chìm thành mảng đen đặc, tương phản gắt với các ô bờ xám sáng.

### 2.3. Vách đá & địa hình cao nguyên (còn lộ khối ghép cứng)
*So với `refs/cong_go.png` và `refs/ngay_toan_canh.png`*

1. **Vách đá (`cliff_layered`) giống các phiến đá hộp xếp chồng rời rạc:**
   - Khi nhìn gần và toàn cảnh ở `art_test.tscn`, các mô-đun vách đá có mặt phẳng trơn, cạnh vát thẳng, màu xám đồng đều và lộ vết ghép/khoảng hở với sườn đất (thậm chí một số khối nhô thẳng xuống mặt hồ).
   - Trong `cong_go.png` và `ngay_toan_canh.png`, vách đá là một khối địa chất liền mạch, nhiều khe nứt dọc ngang thô ráp, có rêu/cỏ/đất phủ tràn từ mép cao nguyên xuống chân vách.
2. **Bản đồ chính `world.tscn` vẫn quá phẳng:**
   - Vách đá, cao nguyên và hồ thung lũng mới thử nghiệm ở `art_test.tscn`, chưa đưa vào `world.tscn` nên bản đồ chơi chính vẫn mang cảm giác sân phẳng.

### 2.4. Thảm thực vật: cỏ 3D, lau sậy, bụi cây & rừng thông
*So với `refs/cong_go.png`, `refs/ngay_toan_canh.png`, `refs/dem_trai_linh.png`*

1. **Cỏ 3D và lau sậy còn cứng như gai tam giác:**
   - Ở góc zoom `25m` trong `world.tscn`, từng bụi `deco_grass` lộ rõ các lá hình chóp tam giác cứng và đổ bóng đen sắc xuống đất; `deco_bush` là khối đa giác vón cục.
   - Trong `cong_go.png` và `dem_trai_linh.png`, cỏ và lau sậy ven hồ rất mảnh, mềm, mọc thành thảm dày sát mặt đất (đặc biệt dải lau sậy dày dưới góc dưới-trái hồ trong `dem_trai_linh.png`).
2. **Rừng thông còn thưa:**
   - Cây thông trong `world.tscn` và `art_test.tscn` đứng khá thưa, lộ khoảng trống mặt đất; chưa tạo được các mảng rừng thông rậm rạp, tán tối nhiều lớp như góc phải trên của `ngay_toan_canh.png`.

### 2.5. Công trình, đạo cụ & sự lệch tông của nhân vật
*So với `refs/cong_go.png` và `refs/dem_trai_linh.png`*

1. **Mái `barracks` trong `world.tscn` bị tối đen và trơ kèo:**
   - 3 dãy nhà `barracks` dọc tường thành trái có phần mái gần như đen kịt, lộ các thanh kèo gỗ cong mà thiếu kết cấu ngói/ván lợp bắt sáng.
2. **Đạo cụ rải rời rạc ngoài bãi cỏ:**
   - Trong `world.tscn` (góc `25m` và mặc định), cụm thùng gỗ + khúc gỗ nằm trơ trọi giữa bãi cỏ thay vì xếp gọn sát chân tường, hiên nhà hoặc cạnh xe kéo như `cong_go.png`.
3. **Chi tiết kiến trúc nhà còn đơn giản:**
   - Nhà trong `art_test.tscn` mới có khung gỗ và mái sọc cơ bản; thiếu cầu thang gỗ ngoài, ống khói đá nổi, mái ngói sần nhiều sắc độ (như ngôi nhà chính trong `cong_go.png`). Tường nhà chính ở `world.tscn` khi ánh lửa rọi vào lộ rõ gạch vuông lặp đều.
4. **Nhân vật Voxel lệch phong cách với cảnh quan tả thực:**
   - Tướng và lính vẫn là khối hộp vuông với màu áo/giáp tươi (xanh dương đậm, đỏ, vàng) nên nhìn như đồ chơi đặt trên nền môi trường tả thực. Trong `cong_go.png` và `dem_trai_linh.png`, binh lính dùng tông màu trầm (thép xỉn, nâu da, xám vải) và tỷ lệ mảnh hơn để hòa vào tổng thể.
5. **Thiếu cụm lều trại quân đội ngoài thành ban đêm:**
   - Nếu muốn tái hiện `dem_trai_linh.png`, cần bổ sung cụm lều vải kem/xám dựng quanh đống lửa trại, xe gỗ và giá vũ khí.

### 2.6. Ánh sáng, bóng đổ & không khí Ngày/Đêm
*So với `refs/cong_go.png`, `refs/dem_trai_linh.png`, `refs/dem_tran_danh.png`*

1. **Bóng đổ ban ngày quá đen và sắc (đặc biệt bóng hàng rào & cây):**
   - Trong `art_test.tscn` và `world.tscn`, bóng của hàng rào gỗ, nhà và bụi cỏ in xuống đất thành vạch đen kịt, sắc cạnh (răng cưa ở hàng rào).
   - Trong `cong_go.png`, ánh sáng ban ngày là kiểu **ánh sáng tán xạ dịu (soft overcast/daylight)**: bầu trời cấp nhiều ambient fill hơn và nắng bớt gắt, nên bóng đổ mềm, trong và có sắc xám-xanh dịu thay vì đen đặc.
2. **Ban đêm thiếu khói lửa, độ lan sáng (bloom) và chiều sâu khí quyển:**
   - Ở `world.tscn` ban đêm, lửa trại chủ yếu tạo vầng sáng tròn dưới đất, phần lớn khung cảnh còn lại tối phẳng; chưa có làn khói mỏng bay lên từ lửa trại, chưa có độ hắt sáng ấm lan rộng lên lều/quân/xe gỗ như `dem_trai_linh.png`, và chưa có các vệt cháy/tên lửa rải rác như `dem_tran_danh.png`.

### 2.7. Lỗi UI ghi nhận khi chạy `world.tscn`
- Một số icon trên thanh công cụ và bảng trạng thái vẫn hiển thị **ô vuông thiếu glyph / lỗi chữ** (ví dụ: `ĐáK` ở thanh tài nguyên, icon ô vuông trước `Quân [T]`, `Bản đồ [M]`, `Trú ẩn [V]`, `Đã đẩy lùi quái`, `Đội 1 ☆`).
- Dòng thông báo `Tài khoản: thi...` đang nằm hơi đè lên cạnh dưới của các nút `Quân [T]`, `Bản đồ [M]`, `Trú ẩn [V]`.

---

## 3. Kế Hoạch Chỉnh Sửa Ưu Tiên (Actionable Checklist)

| Ưu tiên | Hạng mục | Việc cần làm cụ thể |
|---|---|---|
| **P0** | **Làm mềm ánh sáng & bóng đổ ban ngày** | Chỉnh `scenes/map/atmosphere_controller.gd` + `config/medieval_art_theme.tres`: tăng `day_ambient_energy`, giảm nhẹ độ gắt `sun_light.light_energy` và đẩy tông ánh sáng bớt vàng để bóng đổ mềm, trong như `cong_go.png` (hết vạch đen kịt ở hàng rào/cỏ). |
| **P0** | **Xóa bậc thang 3m ở bờ hồ & chỉnh mặt nước** | Trong `terrain_view.gd` / `water_medieval.gdshader`: làm mịn độ cao/nhiễu đường bờ quanh hồ (hoặc tăng mật độ lưới cục bộ quanh vùng nước thay vì `step = 3m`), chuyển màu nước ngày sang xanh rêu trầm, và tăng phản chiếu bầu trời + `night_shallow_color` cho hồ đêm hết đen đặc như `dem_trai_linh.png`. |
| **P0** | **Tăng micro-detail mặt đất & làm rách mép đường** | Trong `assets/shaders/terrain_medieval.gdshader`: thêm lớp detail triplanar/noise tần số trung-cao (sỏi, vết đất, thớ cỏ) ở mức dịu (không gây hạt đen) và dùng noise phá biên `path_mask` để mép đường mòn rách tự nhiên thay vì mờ đều. |
| **P1** | **Thay cỏ 3D cứng bằng grass cards & làm lại vách đá** | Thay `deco_grass` / `reeds` hình chóp cứng bằng alpha-tested crossed grass cards tắt `cast_shadow`; gộp/sculpt lại `cliff_layered` với khe nứt dọc ngang, phủ cỏ/rêu ở mép trên để liền khối với địa hình thay vì hộp xếp chồng. |
| **P1** | **Sửa mái `barracks`, gom gọn prop & thêm khói lửa đêm** | Lợp kín vật liệu mái ngói/ván cho `barracks` trong `world.tscn`; gom thùng/củi sát vách nhà; thêm particle khói mỏng + soft glow/bloom cho lửa trại và tăng bán kính ánh sáng điểm để hắt lên quân/nhà ban đêm. |
| **P2** | **Đồng bộ tông màu quân lính, làm dày rừng thông & sửa UI** | Giảm độ bão hòa màu áo giáp quân/tướng sang tông trung cổ trầm; tăng mật độ cụm thông nhiều tầng; thay emoji lỗi glyph trên HUD bằng icon PNG/SVG và chỉnh lại vị trí banner `Tài khoản` không đè nút. |
