# Đặc tả Chi tiết: Đồn Trưởng (Phó Doanh Trại), Cơ chế Đồn Trú – Viễn Chinh & Cầu Viện Tự Động (M31–M33)

> **Mục tiêu cốt lõi:** Chuyển vai trò của người chơi (Chỉ huy) từ "phải tự bấm điều từng toán lính mỗi khi có báo động" sang **Tổng chỉ huy chiến lược**:
> - Toàn bộ binh lính mặc định **ở lại Đồn trú trong thành**, không tự bám đuôi Chỉ huy.
> - Chỉ huy chủ động trích một phần quân lập **Đội Viễn Chinh** đi theo mình chinh phạt bãi quái, mở rương, săn Trùm.
> - Tại quê nhà, **Đồn Trưởng (Phó doanh trại)** túc trực 24/7 tại Bàn Sa Bàn trước Nhà chính, tự động phát hiện và điều quân Đồn trú ra nghênh chiến theo **năng lực cấp độ** và **độ trễ phản ứng**.
> - Khi quân địch vượt quá sức phòng thủ ở nhà, Đồn Trưởng dốc toàn lực cầm cự và phát **Tín hiệu Cầu Viện Khẩn Cấp** để Chỉ huy tự quyết định dẫn Đội Viễn Chinh chạy về giải vây.

---

## 1. Phân tách Quân số: Đồn Trú (`GARRISON`) vs. Đội Viễn Chinh (`EXPEDITION`)

### 1.1. Quy tắc biên chế mới (Thay đổi hành vi mặc định)

Mỗi binh sĩ trong `Army` luôn thuộc đúng **1 trong 3 biên chế** (`Pool`):

| Biên chế (`Pool`) | Hành vi mặc định | Ai điều khiển? |
|---|---|---|
| **1. Quân Đồn Trú (`GARRISON`) — MẶC ĐỊNH** | Ở lại bảo vệ thành trì (đứng đội hình canh giữ sân thành quanh Nhà chính / Cổng chính). **Mọi lính khởi đầu và lính mới tuyển trong Cửa hàng đều vào thẳng `GARRISON`.** | **Đồn Trưởng** tự động điều động khi có quái tấn công (hoặc người chơi điều thủ công qua `[Tab]` nếu chưa có Đồn Trưởng). |
| **2. Đội Canh Trạm (`GUARD_SQUAD`)** | Lính được người chơi gán riêng vào một **Đội + Trạm gác** tiền tiêu (cơ chế M29 đã có). | Giữ chốt tại Trạm gác. Đồn Trưởng **không tự ý rút** lính đang giữ Trạm gác trừ khi ở **Cấp 3 trong tình trạng NGUY CẤP (Nhà chính bị đánh)** và trạm đó không có giặc. |
| **3. Đội Viễn Chinh (`EXPEDITION`)** | Đi theo Chỉ huy (người chơi) ra ngoài bản đồ, nhận lệnh đội hình `[1-Tiến | 2-Thủ | 3-Rút]` như cơ chế cũ. | **Chỉ huy (người chơi)** toàn quyền dẫn đi. Đồn Trưởng **tuyệt đối không được điều động** quân thuộc `EXPEDITION`. |

### 1.2. Cách người chơi lấy quân đi Viễn chinh
- Mở **Bảng Chỉ Huy `[T]`** → Thẻ **"🧭 Biên chế Đồn Trú & Đội Viễn Chinh"**:
  - Hiển thị rõ số lượng từng binh chủng đang ở **Đồn trú** vs **Đi theo Tướng (Viễn chinh)**:
    - Bộ binh: `Đồn trú: 8` ⇄ `Theo Tướng: [ - ] 4 [ + ]`
    - Cung thủ: `Đồn trú: 5` ⇄ `Theo Tướng: [ - ] 2 [ + ]`
    - Kỵ binh: `Đồn trú: 2` ⇄ `Theo Tướng: [ - ] 2 [ + ]`
  - Các nút thao tác nhanh: **`[Để lại tất cả giữ thành]`**, **`[Mang 50% đi chinh phạt]`**, **`[Mang tối đa]`**.
- **Điều kiện ràng buộc:**
  1. Chỉ được chuyển quân từ `GARRISON` sang `EXPEDITION` khi **Tướng đang đứng trong hoặc gần thành trì (`≤ 35 m` từ Nhà chính)**, hoặc lính được chọn sẽ phải **tự chạy bộ từ thành ra chỗ Tướng** (không dịch chuyển tức thời để tránh gian lận rút quân/bơm quân từ xa).
  2. Ngược lại, Tướng có thể bấm **`[Gửi bớt quân về thành]`** ở bất kỳ đâu: số lính được tách ra sẽ chuyển về `GARRISON` và tự tìm đường chạy bộ về thành trì!
  3. **Đồn Trưởng** là nhân vật chỉ huy cố định tại doanh trại (không phải một `Soldier` thường trong mảng `EXPEDITION`), túc trực 24/7 ở thành nên **không bao giờ** có mặt trong danh sách mang đi viễn chinh.

---

## 2. Nhân vật Đồn Trưởng (Phó Doanh Trại — `GarrisonCommander`)

### 2.1. Vị trí, Vai trò & Điều kiện Bổ nhiệm
- **Bản chất:** Đồn Trưởng là một nhân vật độc lập có mô hình 3D riêng (`garrison_commander.glb`), đứng trước **Bàn Sa Bàn Chiến Thuật** (`war_table.glb`) đặt cạnh Nhà chính (`Vector3(4.2, y, 4.2)`).
- **Chưa bổ nhiệm Đồn Trưởng (Đầu game):**
  - Quân `GARRISON` chỉ đứng gác thụ động quanh sân Nhà chính (`bán kính tuần tra 14 m`). Nếu quái đánh tường ngoài hoặc trạm gác cách `25–60 m`, quân `GARRISON` **không tự chạy ra** mà chờ người chơi bấm `[Tab]` điều quân thủ công.
  - Trên Bảng Chỉ huy `[T]` hiển thị rõ cảnh báo: *"⚠️ Thành trì chưa có Đồn Trưởng: Quân đồn trú sẽ không tự động cơ động ra chi viện khi bạn đi vắng!"*

### 2.2. Bảng Chi phí Bổ nhiệm & Nâng cấp Đồn Trưởng (Chi phí cao đúng tầm quan trọng)

Để tránh việc có Đồn Trưởng quá sớm làm game mất thử thách, chi phí đòi hỏi cả **Vàng** lẫn **tài nguyên chế biến cao cấp** và bị khóa theo **Cấp Nhà chính**:

| Cấp Đồn Trưởng | Yêu cầu mở khóa | Chi phí Bổ nhiệm / Nâng cấp | Máu bản thân (`HP`) | Sát thương cận chiến tự vệ |
|---|---|---|---|---|
| **Cấp 1 — Đồn Trưởng Tập Sự** | Nhà chính **Cấp ≥ 1** | **300 Vàng + 30 Ván gỗ + 20 Đá khối** | `450 HP` | `16` (Tầm `2.0 m`, tốc đánh `1.1 s`) |
| **Cấp 2 — Đồn Trưởng Dày Dạn** | Nhà chính **Cấp ≥ 2** + đã có Lò luyện | **600 Vàng + 60 Ván gỗ + 50 Đá khối + 30 Thỏi sắt** | `750 HP` | `24` |
| **Cấp 3 — Đại Đô Đốc Thủ Thành** | Nhà chính **Cấp ≥ 3** + đã có Lò rèn | **1.200 Vàng + 100 Ván gỗ + 80 Đá khối + 70 Thỏi sắt** | `1.200 HP` | `35` |

### 2.3. Năng lực Chỉ huy, Độ trễ Phản ứng & Giới hạn theo Cấp độ

Đây là phần quyết định độ cân bằng: **cấp càng thấp phản ứng càng chậm và điều quân càng dè dặt**, khiến đợt quái mạnh vẫn đập vỡ vài lớp tường/trạm bên ngoài trước khi quân tiếp ứng chạy tới!

| Thông số logic | Cấp 1 (Tập sự) | Cấp 2 (Dày dạn) | Cấp 3 (Đại Đô Đốc) | Ý nghĩa cân bằng |
|---|---|---|---|---|
| **Độ trễ phản ứng (`reaction_delay_sec`)** | **`10.0 giây`** | **`5.5 giây`** | **`2.5 giây`** | Khoảng thời gian từ lúc phát hiện báo động đến khi Đồn Trưởng thổi tù và phát lệnh xuất quân. Ở Cấp 1 mất 10s, quái đã kịp phá hư công trình ngoài rìa! |
| **Chu kỳ ra quyết định lại (`decision_cooldown_sec`)** | **`12.0 giây`** | **`7.0 giây`** | **`4.0 giây`** | Tránh đổi mục tiêu liên tục và tạo độ trễ khi quái đánh tập hậu hướng thứ 2. |
| **Tỉ lệ quân Đồn trú tối đa được điều đi (`max_commit_ratio`)** | **`50%`** quân Đồn trú | **`80%`** quân Đồn trú | **`100%`** (Tổng động viên) | Cấp 1 luôn giữ cứng 50% quân quanh Nhà chính nên nếu quái đông ở cổng ngoài, cánh quân 50% dễ bị áp đảo. Cấp 3 dám dốc toàn quân đánh chặn khi nguy cấp! |
| **Số mặt trận điều phối cùng lúc (`max_fronts`)** | **`1 hướng`** (chỉ đánh báo động gần nhất) | **`2 hướng`** chia quân theo tỉ lệ sức mạnh quái | **`3 hướng`** chia quân tối ưu theo từng mũi | Từ Đợt 6 trở đi quái đánh 2–3 hướng: Đồn Trưởng Cấp 1 sẽ bị lúng túng bỏ hở sườn kia! |
| **Tốc độ chạy tiếp ứng của quân được điều (`dispatch_speed_mul`)** | `1.00×` | `1.10×` (+10% tốc chạy) | `1.20×` (+20% tốc chạy) | Quân dưới quyền Đồn Trưởng cấp cao cơ động ra cổng thành nhanh hơn hẳn. |
| **Hào quang Thủ Thành (trong bán kính `45 m` quanh Nhà chính)** | Không có | **`+10% Máu tối đa`** (hoặc giảm 10% sát thương nhận vào) cho quân Đồn trú | **`+15% Sát thương & giảm 15% sát thương nhận vào`** cho toàn quân Đồn trú | Khuyến khích đầu tư nâng Đồn Trưởng lên Cấp 3 ở cuối game. |

---

## 3. Thuật toán Ra Quyết Định & Cơ chế Cầu Viện (`SOS`)

### 3.1. Máy trạng thái của Đồn Trưởng (`core/garrison_commander.gd`)

```text
UNAPPOINTED ──(mua Cấp 1)──▶ STANDBY (đứng gác tại Bàn Sa Bàn)
STANDBY ──(có Alert mới trong bán kính 95m quanh thành)──▶ ASSESSING (đếm ngược reaction_delay_sec)
ASSESSING ──(hết reaction_delay_sec)──▶ COMMANDING (phân bổ quân Đồn trú & phát Cầu viện nếu quá sức)
COMMANDING ──(mỗi decision_cooldown_sec còn Alert)──▶ cập nhật phân bổ / điều thêm quân mới hồi
STANDBY / ASSESSING / COMMANDING ──(quái áp sát ≤ 8m quanh Bàn Sa Bàn)──▶ SELF_DEFENSE (rút kiếm trực tiếp chém quái, vẫn duy trì lệnh cũ)
bất kỳ ──(HP == 0)──▶ DOWN (Tê liệt điều quân tự động! Phát cảnh báo Đồn Trưởng gục)
DOWN ──(kết thúc đợt tập kích / hết giao tranh 5s)──▶ hồi sinh 100% HP tại Bàn Sa Bàn → STANDBY
```

### 3.2. Công thức Tính toán Số Quân Điều Đi (Thuần logic, Deterministic)

Gọi:
- $P_{\text{garrison}}$: Tổng sức mạnh (`Power.unit_power`) của toàn bộ quân `GARRISON` hiện còn sống (cộng thêm sức mạnh các `watchtower` còn nguyên gần điểm báo động).
- $P_{\text{enemy}}$: Tổng sức mạnh ước tính của quái tại điểm báo động (`alert.enemy_power`).
- $R = \dfrac{P_{\text{enemy}}}{\max(1.0, P_{\text{garrison}})}$: **Tỉ số áp lực địch / ta**.

Khi kết thúc `reaction_delay_sec`, Đồn Trưởng xử lý theo bảng ngưỡng:

1. **Địch yếu ($R \le 0.40$ — Mức `INFO`):**
   - Chỉ cử một đội vừa đủ sức đè bẹp gọn gàng: chọn các binh sĩ `GARRISON` gần nhất sao cho tổng sức mạnh đội cử đi $\approx 1.35 \times P_{\text{enemy}}$ (tối thiểu `2` lính, không vượt `max_commit_ratio`).
   - Số quân còn lại tiếp tục giữ sân thành đề phòng hướng khác.
   - **Không gửi Cầu viện.**

2. **Địch cân sức ($0.40 < R \le \text{cap\_threshold}$, với `cap_threshold` bằng `0.50` ở Cấp 1, `0.80` ở Cấp 2, `1.00` ở Cấp 3):**
   - Cử lượng quân tương ứng $\min(\text{max\_commit\_ratio}, 1.25 \times R)$ tổng quân `GARRISON` (ưu tiên cân bằng `1 Bộ binh : 1 Cung thủ` như hàm `pick_responders`).
   - **Không gửi Cầu viện** (chỉ hiện dòng thông báo nhẹ màu xanh/vàng trên góc phải: *"🎺 Đồn Trưởng đã cử X quân ra chặn đánh Hướng Đông"*).

3. **Địch áp đảo hoặc quá năng lực cấp độ ($R > \text{cap\_threshold}$, HOẶC Nhà chính đang bị đánh trực tiếp, HOẶC máu Nhà chính `< 60%`):**
   - **Tổng động viên tối đa trong quyền hạn:** Cử toàn bộ số quân tối đa mà cấp độ cho phép (`50%` ở Cấp 1, `80%` ở Cấp 2, `100%` ở Cấp 3; riêng khi **Nhà chính đang bị quái đập trực tiếp**, mọi cấp đều tự động gọi toàn bộ quân `GARRISON` về cứu Nhà chính!).
   - **Phát Tín hiệu Cầu Viện Khẩn Cấp (`sos_requested`)** gửi tới Chỉ huy!

### 3.3. Cơ chế Cầu Viện (`SOS Call`) — Không ép buộc, Tôn trọng Chiến lược Người chơi

Khi `sos_requested` kích hoạt:
1. **Chống spam thông báo:** Có `sos_cooldown_sec = 35.0 giây` cho cùng một đợt tập kích (chỉ phát lại sớm hơn nếu tình trạng leo thang lên mức **"Nhà chính đang bị đánh vỡ máu < 40%"** hoặc **"Đồn Trưởng vừa ngã gục"**).
2. **Hiển thị Thẻ Cầu Viện Khẩn Cấp** (góc trên giữa màn hình, khung viền Đỏ – Vàng nổi bật nhưng **không khóa chuột / không dừng game** để Chỉ huy đang đánh Trùm không bị gián đoạn thao tác):
   ```text
   📯 CẦU VIỆN KHẨN CẤP TỪ ĐỒN TRƯỞNG (Cấp 1)!
   "Thưa Chỉ huy! Hướng Bắc có ~14 quái (Sức địch 110 vs Đồn trú 65) — Vượt quá sức cầm cự!"
   📍 Khoảng cách từ bạn về thành: 115 m (~19 giây chạy bộ)   |   ❤️ Nhà chính: 1320 / 1500
   [ 🏇 Ra lệnh Đội Viễn Chinh theo tôi rút về (Phím 3) ]     [ ✋ Đã rõ, tự cầm cự thêm! ]
   ```
3. **Hành vi khi Chỉ huy tự đem quân chạy về:**
   - Nếu Chỉ huy bấm nút `[🏇 Ra lệnh Đội Viễn Chinh theo tôi rút về]` (tương đương chuyển lệnh đội hình sang `Rút [3]` + bật vạch sáng chỉ đường la bàn thẳng về thành): Đội Viễn Chinh lập tức ngưng đuổi quái hoang dã và chạy sát theo Chỉ huy về thành cứu viện.
   - Người chơi hoàn toàn có thể bấm `[✋ Đã rõ]` để cố nán lại 5–10 giây nhặt nốt Rương vàng / kết liễu con quái đang dở tay rồi mới chạy về — chịu rủi ro là vài bức tường ngoài thành có thể đã bị đập đổ nát trong lúc đó!
4. **Ghi đè thủ công của Chỉ huy:**
   - Bất cứ lúc nào, nếu Chỉ huy bấm `[Tab]` tự ra lệnh điều quân, lệnh của Chỉ huy có quyền ưu tiên cao hơn (`manual_override = true` trên lính đó cho đến khi hết báo động), Đồn Trưởng sẽ không giật ngược các lính mà Chỉ huy vừa đích thân điều đi.

### 3.4. Khi Đồn Trưởng bị Quái đánh gục (`DOWN`)
- Đồn Trưởng đứng ở Bàn Sa Bàn (`(4.2, y, 4.2)`). Nếu tuyến phòng thủ ngoài vỡ và quái tràn vào sân Nhà chính, quái sẽ chém cả Đồn Trưởng lẫn Nhà chính.
- Khi `commander.hp == 0`:
  - Chuyển sang trạng thái `DOWN` (ngã xuống tại Bàn Sa Bàn, ẩn thanh kiếm/cờ, hiện icon choáng).
  - Mọi hào quang Thủ Thành (`+10% / +15%`) **tắt ngay lập tức**.
  - Mọi báo động mới xuất hiện sau thời điểm đó **không còn được tự động điều quân** (lính đang đánh dở thì vẫn đánh nốt tại chỗ).
  - Phát thông báo khẩn: *"🚨 ĐỒN TRƯỞNG ĐÃ TRỌNG THƯƠNG NGÃ GỤC! Hệ thống tự động phòng thủ tê liệt — Hãy tự điều quân [Tab] hoặc quay về cứu thành!"*
  - Khi đợt tập kích kết thúc (hoặc không còn quái trong thành sau `5 giây`), Đồn Trưởng tự hồi tỉnh đầy máu, **không mất cấp độ đã nâng**.

---

## 4. Hiển thị Giải thích Luật & Thông số Trực quan trên Giao diện

Bám sát yêu cầu *"hiển thị rõ cho user biết nhân vật/công trình dùng làm gì, buff cái gì"*:

1. **Thẻ "🎖️ Đồn Trưởng (Phó Doanh Trại)" ở ngay đầu Bảng Chỉ Huy `[T]`:**
   - Luôn hiển thị bảng so sánh **Cấp hiện tại vs Cấp tiếp theo** thật dễ hiểu:
     - *Trạng thái:* Đồn Trưởng Cấp 1 (❤️ 450/450) — Đang túc trực tại Nhà chính
     - *Năng lực hiện tại:* Độ trễ phản ứng **10.0s** • Điều tối đa **50% quân đồn trú** • Chỉ huy **1 hướng** • Chưa có hào quang
     - *Khi nâng lên Cấp 2 (600 Vàng, 60 Ván, 50 Đá khối, 30 Thỏi sắt):* Giảm độ trễ còn **5.5s** • Điều tới **80% quân** • Chia quân **2 hướng** • Mở hào quang **+10% tốc chạy & giảm 10% sát thương nhận** cho quân giữ thành!
2. **Thẻ "🧭 Chia quân: Đồn Trú giữ thành ↔ Đội Viễn Chinh theo bạn":**
   - Có dòng chú thích rõ ràng: *"💡 Mọi lính mới tuyển mặc định ở lại Đồn trú dưới quyền Đồn Trưởng. Hãy bấm [+] bên dưới để trích số lượng lính bạn muốn dẫn theo đi chinh phạt (Đồn Trưởng luôn ở lại giữ làng 24/7)."*
3. **Trên Thanh Thống Kê HUD góc trái trên & Góc phải trên:**
   - Tách rõ quân số để nhìn lướt qua là hiểu ngay:
     - `🏰 Đồn trú: 8 lính (Đồn Trưởng C1)` | `🧭 Theo Tướng: 4 lính` | `🚩 Trạm gác: 3 lính`
4. **Cập nhật Sổ tay `📖 Luật chơi [H]` và `GameCatalog`:**
   - Bổ sung mục giải thích cơ chế Đồn Trưởng, độ trễ phản ứng, cách mang quân đi viễn chinh và tín hiệu Cầu viện.

---

## 5. Danh sách File `.glb` Cần Thiết Kế (Mô tả Chi tiết cho Thiết kế 3D)

Để hệ thống Đồn Trưởng trông uy nghi, sống động và phân biệt rõ ngay lập tức với Tướng chính (`general.glb`), Phó chỉ huy đội (`soldier` + cờ lưng) và lính thường, bạn chỉ cần thiết kế **3 file `.glb`** (trong đó 2 file đầu là quan trọng nhất, file thứ 3 là hiệu ứng cờ hiệu cầu viện):

### 1. `garrison_commander.glb` — Nhân vật Đồn Trưởng (Phó Doanh Trại) *(Quan trọng nhất)*
- **Kích thước & Tỉ lệ:** Cao khoảng **`1.85 m`** (nhỉnh hơn lính thường `1.6 m`, ngang tầm Tướng nhưng dáng đứng đĩnh đạc kiểu tướng trấn thủ thành trì), đáy chân đặt chuẩn ở `y = 0`, mặt quay hướng **`+Z`**.
- **Ngoại hình & Trang phục:**
  - Mặc **giáp vảy đồng / lam sẫm kết hợp áo choàng vai ngắn màu xanh lam hoàng gia viền vàng** (phân biệt rõ với áo choàng đỏ của Tướng đi chinh phạt nếu Tướng màu nóng, hoặc nổi bật giữa đám Bộ binh).
  - Đầu đội **mũ trụ chỉ huy có mào lông chim xanh-vàng** (hoặc khăn giáp chỉ huy lộ khuôn mặt râu quai nón dày dạn kinh nghiệm).
  - **Tay phải** cầm **Thanh đại đao ngắn / kiếm chỉ huy bản rộng**, **tay trái** cầm **Cuộn chiếu chỉ / Tù và đồng đeo bên hông**.
- **Danh sách Animation cần có:**
  - `idle-loop`: Đứng chắp tay sau lưng hoặc chống nhẹ kiếm, quan sát sa bàn.
  - `walk-loop`: Bước đi tuần tra quanh bàn sa bàn.
  - `command`: Giơ cao kiếm / thổi tù và chỉ tay ra hướng cổng thành (dùng khi kết thúc `reaction_delay` phát lệnh điều quân & khi phát Cầu viện!).
  - `attack`: Chém kiếm ngang mạnh mẽ (dùng khi quái tràn vào tới sân Nhà chính tự vệ).
  - `hit`: Giật người đỡ đòn.
  - `die` (hoặc `down`): Khuỵu một gối chống kiếm xuống đất khi trọng thương `0 HP` (vì Đồn Trưởng không chết vĩnh viễn mà trọng thương chờ hết trận hồi phục).

### 2. `war_table.glb` — Bàn Sa Bàn Chiến Thuật & Trống Trận *(Công trình nhỏ đi kèm Đồn Trưởng)*
- **Kích thước:** Rộng **`2.4 m × 1.8 m`**, cao **`1.1 m`**, đáy ở `y = 0`. Tự động xuất hiện ngay cạnh Nhà chính khi người chơi bổ nhiệm Đồn Trưởng lần đầu!
- **Mô tả chi tiết hình dáng:**
  - Một chiếc **bàn gỗ sồi dày nẹp góc sắt**, mặt bàn trải **bản đồ da thuộc của vùng đất** có gắn vài quân cờ gỗ xanh (quân ta) và quân cờ đỏ (quái vật) cùng một chiếc la bàn đồng nhỏ.
  - Sát cạnh bàn có dựng **1 giá treo Trống trận / Tù và báo động bằng gỗ đỏ bọc đồng** và **1 cây đuốc/đèn bão sáng ấm** để ban đêm khu vực chỉ huy vẫn rực sáng.
- **Animation:** Tĩnh (không cần xương), hoặc ngọn lửa đèn khẽ đung đưa nếu muốn.

### 3. `sos_beacon_ horn.glb` (hoặc `sos_flare.glb`) — Cột Tín Hiệu Pháo Sáng Cầu Viện *(Tùy chọn – rất ngầu)*
- **Kích thước:** Cao **`8.0 m`**, bán kính đế `0.8 m`, đặt ở `y = 0` ngay cạnh Bàn Sa Bàn mỗi khi Đồn Trưởng phát **Cầu Viện Khẩn Cấp**.
- **Mô tả chi tiết hình dáng:**
  - Một chậu lửa đồng nhỏ dưới đất bắn thẳng lên trời một **luồng khói / tia pháo sáng màu Vàng Cam – Đỏ rực** (vật liệu `unshaded` hơi trong suốt) để dù Chỉ huy đang đứng tuốt bên kia sông nhìn về phía thành trì vẫn thấy **cột pháo sáng cầu viện bốc lên trời** từ xa như phim chiến trận!

*(Lưu ý kỹ thuật: Trong lúc chờ hoặc nếu bạn thiết kế từng file một, code vẫn sẽ có fallback an toàn để không bao giờ văng lỗi thiếu file, và ngay khi có đủ `.glb` trong `assets/models/` game sẽ tự nạp mô hình thật 100%).*

---

## 6. Kiến trúc Code & Tích hợp Lưu Game

| Tệp | Thay đổi / Nhiệm vụ |
|---|---|
| `config/garrison.json` *(mới)* | Toàn bộ chi phí 3 cấp, `reaction_delay_sec` (`10.0 / 5.5 / 2.5`), `decision_cooldown_sec` (`12.0 / 7.0 / 4.0`), `max_commit_ratio` (`0.50 / 0.80 / 1.00`), `max_fronts` (`1 / 2 / 3`), chỉ số HP/Công/Hào quang và `sos_cooldown_sec` (`35.0`). |
| `core/garrison_commander.gd` *(mới)* | Class thuần `RefCounted` (`class_name GarrisonCommander`): quản lý cấp độ (`0..3`), máu, trạng thái (`UNAPPOINTED / STANDBY / ASSESSING / COMMANDING / DOWN`), hàng đợi đánh giá báo động có độ trễ, thuật toán chia quân `GARRISON` ra `1..3` hướng, phát signal `troops_dispatched`, `sos_requested`, `commander_downed`, `commander_recovered`. |
| `core/command_center.gd` *(cập nhật)* | Đổi trạng thái mặc định của lính mới từ `FOLLOW` sang **`GARRISON`** (đứng giữ sân thành). Bổ sung `expedition_ids: Array[int]` và các hàm `set_expedition_count(unit_type, count, army)`, `garrison_unit_ids(army)`, `expedition_unit_ids(army)`. Đảm bảo Đồn Trưởng và lính `EXPEDITION` không bao giờ bị lấy nhầm bởi AI Đồn Trưởng. |
| `core/game_catalog.gd` *(cập nhật)* | Bổ sung bảng mô tả chi tiết 3 cấp Đồn Trưởng, giải thích cơ chế Đồn Trú vs Viễn Chinh và cập nhật Sổ tay Luật chơi `[H]`. |
| `scenes/ui/tactical_hud.gd` *(cập nhật)* | Thêm Thẻ **Đồn Trưởng** (nút Bổ nhiệm / Nâng cấp + bảng so sánh chỉ số cấp kế tiếp), Thẻ **Điều chỉnh Quân Viễn Chinh `[-]` `[+]`**, và **Banner Cầu Viện Khẩn Cấp** (không khóa màn hình). |
| `scenes/map/world.gd` *(cập nhật)* | Hiển thị `garrison_commander.glb` + `war_table.glb` cạnh Nhà chính; nối vòng lặp AI Đồn Trưởng với `AlertSystem` & `_soldier_nodes`; lưu & khôi phục cấp Đồn Trưởng + danh sách `expedition_ids` trong `_auto_save()` / `_on_authenticated()`. |

---

## 7. Kế hoạch Kiểm Thử Kỹ Lưỡng bằng GUT (`tests/unit/test_m31_garrison_commander.gd`)

Vì logic điều phối tự động có nhiều ngưỡng tỉ lệ, độ trễ thời gian và ràng buộc biên chế, bộ test tự động bắt buộc phải kiểm tra **14 tiêu chí chấp nhận (`AC63` – `AC76`)**:

| Mã AC | Kịch bản kiểm thử chi tiết | Kết quả bắt buộc |
|---|---|---|
| **AC63** | Tuyển lính mới & khởi tạo quân đội ban đầu | 100% lính mặc định nằm ở biên chế `GARRISON` (ở lại thành), `expedition_count == 0` cho đến khi Chỉ huy chọn mang theo. |
| **AC64** | Tách quân sang `EXPEDITION` (`set_expedition_count`) | Chuyển đúng số lượng theo từng binh chủng từ `GARRISON` sang `EXPEDITION` và ngược lại; không bao giờ lấy lính đang `DOWN` hoặc lính đang thuộc `GUARD_SQUAD` ở trạm gác. |
| **AC65** | Cách ly biên chế tuyệt đối | Khi có báo động ở thành, Đồn Trưởng **không bao giờ** điều bất kỳ lính nào thuộc `EXPEDITION`, và Đồn Trưởng **không bao giờ** xuất hiện trong danh sách lính đi theo Chỉ huy. |
| **AC66** | Điều kiện & Chi phí Bổ nhiệm / Nâng cấp 3 cấp | Thiếu vàng/vật liệu hoặc Nhà chính chưa đủ cấp (`C2`, `C3`) → từ chối nâng cấp, không trừ tài nguyên. Đủ điều kiện → trừ đúng chi phí, tăng đúng `max_hp` (`450 → 750 → 1200`). |
| **AC67** | **Độ trễ phản ứng (`reaction_delay_sec`)** theo cấp | Báo động nổ ra tại `t = 0`: Đồn Trưởng Cấp 1 tại `t = 9.5s` **chưa cử quân**, đúng `t = 10.0s` mới phát lệnh cử quân; Cấp 2 phát lệnh đúng ở `t = 5.5s`; Cấp 3 đúng ở `t = 2.5s`. |
| **AC68** | Ngưỡng địch yếu ($R \le 0.40$) | Địch sức mạnh `20`, Đồn trú sức mạnh `100` ($R = 0.20$): chỉ cử đội nhỏ vừa đủ ($\approx 27$ sức mạnh), giữ phần lớn quân ở lại sân thành, **không** phát `sos_requested`. |
| **AC69** | Giới hạn quân điều tối đa (`max_commit_ratio`) ở Cấp 1 vs Cấp 3 | Có `10` lính Đồn trú, quái cực đông tấn công cổng ngoài: Đồn Trưởng Cấp 1 chỉ điều tối đa **`5` lính (`50%`)**; Cấp 2 điều tối đa **`8` lính (`80%`)**; Cấp 3 tổng động viên cả **`10` lính (`100%`)**. |
| **AC70** | Ngoại lệ bảo vệ Nhà chính trực tiếp | Khi báo động đánh dấu `hitting_hall == true` (quái đã lọt vào đập Nhà chính), kể cả Đồn Trưởng Cấp 1 cũng gọi toàn bộ `100%` quân Đồn trú về cứu Nhà chính. |
| **AC71** | Chia quân đa mặt trận (`max_fronts`) | Có 2 báo động Bắc & Nam cùng lúc: Đồn Trưởng Cấp 1 chỉ gửi quân tới **1 hướng** gần nhất; Cấp 2 & Cấp 3 tự chia quân ra **cả 2 hướng** tỷ lệ thuận với sức mạnh quái mỗi bên. |
| **AC72** | Phát tín hiệu **Cầu Viện (`SOS`)** & Chống spam | Khi $R > \text{cap\_threshold}$ (ví dụ Cấp 1 gặp $R = 0.75 > 0.50$, hoặc Cấp 3 gặp $R = 1.25 > 1.00$), signal `sos_requested` phát đúng **1 lần**, không phát lặp lại trong vòng `35s` tiếp theo. |
| **AC73** | Tôn trọng lệnh ghi đè thủ công của Chỉ huy | Lính đang được Chỉ huy bấm `[Tab]` điều đi (`manual_override = true`) sẽ không bị Đồn Trưởng điều sang hướng khác trong các chu kỳ `decision_cooldown_sec`. |
| **AC74** | **Đồn Trưởng bị đánh gục (`DOWN`) & Hồi phục** | Khi Đồn Trưởng nhận sát thương về `0 HP`: trạng thái chuyển sang `DOWN`, hào quang thủ thành tắt về `1.0×`, báo động mới không được tự động điều quân; sau khi gọi `recover_after_battle()`, HP hồi đầy và tự động điều quân hoạt động trở lại. |
| **AC75** | Thu hồi quân sau giao tranh | Khi `AlertSystem` báo báo động đã dọn sạch quái (`alert_resolved`), toàn bộ quân `GARRISON` được Đồn Trưởng cử đi tự động rút về vị trí đồn trú quanh sân thành. |
| **AC76** | Lưu & Tải game (`SaveData`) | Lưu và tải lại giữ nguyên chính xác: cấp Đồn Trưởng, danh sách lính thuộc `GARRISON` vs `EXPEDITION`, nên khi vào lại game lính đồn trú vẫn ở yên giữ thành chứ không chạy ùa theo Tướng. |

---

## 8. Lộ trình Thực hiện (Sau khi bạn duyệt & nạp `.glb`)

1. **Bước 1 (`M31`):** Tạo `config/garrison.json`, `core/garrison_commander.gd` và nâng cấp `core/command_center.gd` (tách biên chế mặc định `GARRISON` vs `EXPEDITION`) + viết full bộ test GUT `AC63–AC76`.
2. **Bước 2 (`M32`):** Dựng giao diện Thẻ **Đồn Trưởng**, Thanh chọn quân **Đồn Trú ↔ Viễn Chinh**, và **Banner Cầu Viện Khẩn Cấp** trong `TacticalHUD` + cập nhật mô tả tiếng Việt trong `GameCatalog`.
3. **Bước 3 (`M33`):** Đưa `garrison_commander.glb`, `war_table.glb`, `sos_flare.glb` vào `world.gd`, nối hoạt ảnh chỉ huy/chiến đấu/cầu viện, lưu tự động vào tài khoản `thi` và kiểm thử toàn bộ hệ thống.
