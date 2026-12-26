# Ải đầm lầy cá sấu: đặc tả nghiệp vụ

## 1. Tổng quan

- **Cốt truyện:** thợ rèn của làng đi tìm quặng, đang kẹt trên gò đất giữa đầm.
- **Mục tiêu:** đưa thợ rèn về bến thuyền. Không bắt buộc diệt cá sấu.
- **Ý đồ thiết kế:** xông thẳng thì tốn nhiều lính. Người chơi tự suy ra cách đánh từ hai luật: bùn làm quân chậm, đầu cá sấu rất cứng.
- **Không làm:** bơi, thuyền di chuyển, cá sấu lặn, hồi máu trong ải, lưu giữa ải.

## 2. Thuật ngữ

| Từ | Nghĩa |
| --- | --- |
| Đội | `Squad` (`core/squad.gd`) nhận chung một kế hoạch; tối đa 3 đội trong ải (từ tối đa 12 đội toàn game, mỗi đội ≤ 10 lính) |
| Kế hoạch | Điểm chờ (không bắt buộc), đường đi (không bắt buộc) và một hành động |
| Triển khai | Cho đội bắt đầu thực hiện hành động |
| Bị phát hiện | Cá sấu biết vị trí đơn vị và được phép đuổi |

## 3. Bản đồ

Kích thước 80 × 80 m, tâm (0, 0). Trục −Z là hướng bắc, +X là hướng đông. Tọa độ ghi theo (x, z).

| Khu | Vị trí | Hiệu ứng |
| --- | --- | --- |
| Bến thuyền | x −10..10, z 30..40 | Điểm xuất phát và điểm thắng; cá sấu không vào |
| Đầm bùn | x −20..15, z −20..20 | Quân ta chậm, cá sấu nhanh |
| Rừng tre | x −40..−22, z −30..30 | Đất khô, che quân |
| Bãi đá | x 18..34, z −8..16 | Đất khô, trống trải |
| Gò thợ rèn | tâm (0, −32), bán kính 6 | Thợ rèn đứng tại tâm |
| Đập gỗ mục | (30, −28) | Phá được |
| Đống xác thú | (−21, 0) | Khuấy được, điểm mồi rơi xuống (−10, 10) |

Chỗ không ghi trong bảng là đất khô trống.

## 4. Đơn vị

### 4.1 Quân ta

- Tướng và tối đa **20 lính** (giới hạn riêng của ải, lấy từ quân số hiện có; tối đa toàn game là 30) thuộc 3 loại. Chỉ số, cấp, vũ khí, giáp lấy từ `config/balance.json` và công thức trong `core/combat_rules.gd`.
- Tốc độ trong bùn: kỵ binh × 0,4; các đơn vị còn lại × 0,5.

### 4.2 Cá sấu

Không thuộc hệ nào (`NONE`), hệ số khắc luôn là 1,0.

| Chỉ số | Cá sấu thường | Cá sấu chúa |
| --- | --- | --- |
| Số lượng | 8 | 1 |
| Máu | 200 | 800 |
| Sát thương / nhịp | 20 / 2,0 s | 40 / 2,5 s |
| Tầm (m) | 1,8 | 2,5 |
| Bán kính thân (m) | 0,8 | 1,5 |
| Tốc độ bùn / khô (m/s) | 4 / 2,5 | 3,5 / 2 |
| Tốc độ xoay (độ/s) | 60 | 45 |

Vị trí gốc: nhóm A gồm 4 con quanh (−16, 0); nhóm B gồm 4 con quanh (4, 4); cá chúa ngủ tại (6, −27).

### 4.3 Thợ rèn

60 máu, tốc độ 3 m/s (bùn 1,5). Không đánh.

## 5. Luật chơi

### 5.1 Giáp theo hướng

Góc θ là góc giữa hướng mặt cá sấu và vectơ từ tâm cá sấu đến người đánh.

| Vùng | Điều kiện | Hệ số hướng |
| --- | --- | --- |
| Đầu | θ ≤ 60° | 0,2 |
| Hông | 60° < θ ≤ 135° | 1,0 |
| Đuôi | θ > 135° | 1,25 |

`sát thương = CombatRules.damage(...) × hệ số hướng`, làm tròn một lần ở cuối (0,5 làm tròn lên), tối thiểu 1. Áp dụng cho cả cận chiến và cung, tính theo vị trí người đánh lúc ra đòn.

### 5.2 Phát hiện và đuổi

- Cá sấu thường phát hiện đơn vị trong 10 m.
- Đơn vị trong rừng tre chỉ bị phát hiện khi cách dưới 3 m hoặc vừa đánh trong 3 giây gần nhất.
- Một con phát hiện hoặc bị đánh thì cả nhóm cùng đuổi.
- Mục tiêu là đơn vị bị phát hiện gần nhất. Giữ mục tiêu ít nhất **3 giây**, trừ khi mục tiêu gục. Đây là kẽ hở để đánh hông.
- Cá sấu xoay theo tốc độ xoay, không quay ngay.
- Cách vị trí gốc trên 35 m thì quay về, không hồi máu. Đang quay về vẫn nhận sát thương; bị đánh trong phạm vi 35 m thì đuổi lại.

### 5.3 Cá chúa

Đang ngủ: không di chuyển. Thức khi có đơn vị trong 5 m, khi bị đánh, hoặc khi đập vỡ. Đã thức thì không ngủ lại.

### 5.4 Đống xác thú

- Một đơn vị đứng cách đống xác không quá 3 m trong 3 giây liên tục thì khuấy đổ. Chỉ dùng một lần.
- Mọi cá sấu thường còn sống, không đang đuổi, trong 40 m đi đến điểm mồi (−10, 10) và ăn trong 60 giây.
- Con đang ăn chỉ phát hiện trong 3 m. Bị đánh thì bỏ ăn.
- Hết 60 giây thì quay về vị trí gốc.

### 5.5 Đập gỗ

150 máu, không có giáp hướng. Khi vỡ: cá chúa thức và đuổi đội vừa phá; sau 10 giây toàn bộ đầm bùn thành đất khô (tốc độ cả hai bên tính theo đất khô).

### 5.6 Hộ tống

- Thợ rèn đứng yên đến khi có quân ta trong 4 m, sau đó đi theo đội đó. Đội đi với tướng cũng tính.
- Đơn vị dẫn đường gục hết thì thợ rèn đứng yên chờ.
- Cá sấu được chọn thợ rèn làm mục tiêu.

### 5.7 Tầm nhìn

Mỗi đơn vị quân ta nhìn 12 m. Cá sấu ngoài tầm nhìn hiện bóng mờ ở vị trí thấy lần cuối.

## 6. Điều quân

### 6.1 Hành động

| Hành động | Người chơi nhập | Hành vi sau khi triển khai |
| --- | --- | --- |
| `TAN_CONG` | Một mục tiêu: cá sấu, đập hoặc đống xác | Đến đánh (đống xác thì khuấy). Xong thì đứng tại chỗ, đánh con trong tầm |
| `BO_TRI` | Một điểm | Đến đó và giữ, đánh con trong tầm |
| `NHU` | Điểm chờ và mũi tên hướng chạy | Xem 6.3 |

### 6.2 Trạng thái đội

| Trạng thái | Nghĩa |
| --- | --- |
| `CHUA_CO_LENH` | Đứng tại bến |
| `DANG_DEN` | Đang đi tới điểm chờ |
| `SAN_SANG` | Chờ Triển khai |
| `DANG_THI_HANH` | Đang làm hành động |
| `XONG` | Hành động hoàn tất, chờ lệnh mới |
| `TAN_RA` | Không còn lính |

- Vào trận, đội có điểm chờ tự đi đến đó rồi thành `SAN_SANG`. Đội không có điểm chờ thành `SAN_SANG` ngay tại bến.
- Ở `DANG_DEN` và `SAN_SANG`, lính không chủ động tấn công, chỉ tự vệ khi bị đánh.
- Triển khai khi đội đang `DANG_DEN` thì bỏ điểm chờ, làm hành động ngay.
- Có đường đi thì đội theo lần lượt các điểm của đường; không có thì đi đường ngắn nhất.
- Đổi kế hoạch giữa trận: kế hoạch mới thay kế hoạch cũ, đội cần Triển khai lại.

### 6.3 Nhử

1. Đội đến điểm chờ và đứng.
2. Khi cá sấu vào trong 8 m, đội chạy theo hướng mũi tên, tối đa 25 m.
3. Con đuổi gần nhất cách trên 8 m thì đội dừng đợi.
4. Không còn con nào đuổi thì đội dừng, thành `XONG`.
5. Đến cuối đường thì quay lại đánh, thành `XONG`.

### 6.4 Điều khiển

- **Phím M:** mở Bản đồ chiến lược (`scenes/ui/strategic_map.gd`), trong ải này game chạy ở 0,2 tốc độ. Giao diện và camera bản đồ không bị chậm.
- **Trên bản đồ:** chọn đội → chọn hành động → bấm (với `NHU` thì bấm rồi kéo).
- **Phím 1, 2, 3:** Triển khai đội tương ứng.

## 7. Diễn biến ải

1. **Trinh sát:** hiện bản đồ, vị trí ba nhóm cá sấu và ba manh mối:
   - “Da đầu chúng chém mẻ cả rìu.”
   - “Chúng bu quanh đống xác thú phía tây.”
   - “Con đập kia mục lắm rồi.”
2. **Lập kế hoạch:** thời gian đứng. Chọn đội từ các `Squad` hiện có (tối đa 3 đội; mặc định gom theo loại lính nếu chưa chia) và đặt kế hoạch.
3. **Vào trận:** thời gian chạy.
4. **Kết thúc:** xét thắng thua.

Người chơi không được cho biết cách thắng.

## 8. Thắng, thua, thưởng

- **Thắng:** thợ rèn vào bến thuyền.
- **Thua:** thợ rèn gục hoặc tướng gục. Cả hai điều kiện thắng và thua cùng khung hình thì tính thua.
- **Thưởng:** 10 thỏi sắt, vào thẳng kho (tuân theo sức chứa).
- **Sao:** (1) thắng; (2) mất không quá 3 lính; (3) hạ cá chúa.
- **Sau khi thua:** hiện tỷ lệ đòn đánh trúng đầu, hông, đuôi; cho chơi lại ngay. Quân được khôi phục như lúc vào ải.

## 9. Các cách thắng dự kiến

Dùng để chơi thử. **Không lập trình riêng cho cách nào**; chúng phải tự xuất hiện từ luật ở mục 5.

| Cách | Làm thế nào | Cái giá |
| --- | --- | --- |
| Nhử đánh hông | Một đội kéo đàn lên bãi đá, đội khác đánh vào sườn | Đội nhử dễ bị bắt kịp nếu đi qua bùn |
| Lẻn cứu | Đi rừng tre, khuấy đống xác, đón thợ rèn | Không được sao cá chúa |
| Phá đập | Phá đập cho đầm cạn rồi di chuyển nhanh | Đánh thức cá chúa |
| Săn cá chúa | Hai đội đứng hai phía để luôn có đội đánh được hông | Khó, dễ mất quân |

## 10. Use case và nghiệm thu

*(Lưu ý: các mã `UC28`–`UC33` đã được dùng cho hệ thống Địa hình & Thế giới trước đó; ải này dùng nhóm `UC41`–`UC46`.)*

| Mã | Nội dung | File |
| --- | --- | --- |
| UC41 | Địa hình bùn và rừng | `core/terrain_gen.gd` (hoặc `core/swamp_terrain.gd`) |
| UC42 | Giáp theo hướng | `core/combat_rules.gd` |
| UC43 | Hành vi cá sấu | `scenes/enemies/crocodile/` |
| UC44 | Kế hoạch đội và Triển khai | `core/squad.gd`, `core/team_plan.gd`, `scenes/soldiers/` |
| UC45 | Bản đồ điều quân | `scenes/ui/strategic_map.gd` |
| UC46 | Đập, đống xác, hộ tống, thắng thua | `core/stage_state.gd`, `scenes/stages/swamp/` |

Làm theo thứ tự UC41, UC42, UC44, UC43, UC45, UC46.

Các AC dưới đây dùng lính cấp 1, không vũ khí, không giáp (`config/balance.json`).

- **AC41.1:** Given kỵ binh trong bùn, Then tốc độ 2,8 m/s.
- **AC41.2:** Given bộ binh trong bùn, Then tốc độ 2,75 m/s.
- **AC41.3:** Given đơn vị trong rừng, cá sấu cách 5 m, chưa đánh, Then không bị phát hiện.
- **AC42.1:** Given bộ binh đánh đầu (θ = 0°), Then sát thương 2.
- **AC42.2:** Given bộ binh đánh hông (θ = 90°), Then sát thương 10.
- **AC42.3:** Given kỵ binh đánh đuôi (θ = 180°), Then sát thương 18.
- **AC42.4:** Given θ = 60°, Then tính là đầu; θ = 135° tính là hông.
- **AC43.1:** Given cá sấu vừa chọn mục tiêu 2 giây, When đơn vị khác đến gần hơn, Then chưa đổi mục tiêu.
- **AC43.2:** Given cá sấu cách gốc 35,1 m, Then quay về và máu giữ nguyên.
- **AC44.1:** Given đội `SAN_SANG` với `TAN_CONG`, When chưa Triển khai, Then đội không tự tấn công.
- **AC44.2:** Given đội `SAN_SANG`, When nhấn phím của đội, Then trong 0,2 giây đội thành `DANG_THI_HANH`.
- **AC44.3:** Given đội `NHU` đang chạy, con đuổi gần nhất cách 9 m, Then đội dừng đợi.
- **AC45.1:** Given bản đồ mở, Then `Engine.time_scale` là 0,2; When đóng, Then là 1,0.
- **AC46.1:** Given đập còn 0 máu, When qua 10 giây, Then bùn không còn làm chậm.
- **AC46.2:** Given thợ rèn vào bến và còn sống, tướng còn sống, Then thắng.
- **AC46.3 (tay):** người chơi thử thắng được ải bằng ít nhất 3 cách khác nhau.

## 11. Quy tắc bổ sung đã chốt

- **Điều khiển trong ải:** Khi vào ải, các đội tuân theo cơ chế **Kế hoạch / Triển khai** của ải; không dùng lệnh **Tiến** (`ADVANCE`) và **Thủ** (`HOLD`), nhưng vẫn có thể dùng lệnh **Rút** (`RETREAT`).
- **Mở khóa & chơi lại:** Ải được **mở khóa từ đầu**. Sau khi đánh xong ải sẽ có **thời gian hồi ải** (cooldown) trước khi có thể vào đánh lại.
- **Phần thưởng:** Tạm thời chỉ thưởng **10 thỏi sắt** (như mục 8), chưa có phần thưởng giảm giá hay phụ thêm.