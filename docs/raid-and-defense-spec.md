# Đặc tả: Tập kích, Điều binh, Sửa chữa tự động, Làn sóng tăng dần (M25–M30)

> Đây là "điểm ăn tiền" của game. Vòng lặp: **chinh phạt → thu nguyên liệu → xây thành → bị tập kích → điều binh đánh chặn → sửa thành → mạnh hơn → đợt sau khó hơn**.
> Tài liệu này thay thế phần UC24 (đợt tập kích) trong `stronghold-spec.md`. Mọi con số nằm trong `config/*.json` (mục 9), **không viết cứng trong code**.

## 0. Nguyên tắc thiết kế (mọi quyết định phải bám theo)

| # | Nguyên tắc | Hệ quả |
|---|---|---|
| P1 | Người chơi luôn có quyết định có ý nghĩa trong lúc bị tấn công | Có cảnh báo sớm, có lệnh điều quân, có thời gian để phản ứng |
| P2 | Thua một đợt **không bao giờ là game over** | Chỉ mất 20% kho, Nhà chính còn 25% máu. Không mất công trình vĩnh viễn |
| P3 | Độ khó **bám theo sức mạnh người chơi** | Quân mỏng thì quái yếu (mục 3) |
| P4 | Không bắt người chơi làm việc lặp lại | Sửa chữa có chế độ tự động (mục 2) |
| P5 | Mọi logic nằm trong `core/` thuần (không phụ thuộc scene) để test được bằng GUT | Scene chỉ hiển thị và gọi `core/` |
| P6 | Tất cả deterministic theo `seed` | Test lặp lại được, save/load không đổi kết quả |

## 1. Phần A: Cá nhân hóa binh sĩ và điều binh

### 1.1. Khái niệm

| Thuật ngữ | Định nghĩa |
|---|---|
| **Quân tự do** | Lính đi theo tướng trong đội hình (hành vi hiện tại). Đây là mặc định |
| **Đội (Squad)** | Nhóm 1–10 lính được gom lại, có tên, có nhiệm vụ riêng. Tối đa 6 đội |
| **Trạm gác (Guard Post)** | Công trình đặt trên bản đồ, là điểm đội đóng quân. Tối đa 6 trạm |
| **Phó chỉ huy (Lieutenant)** | 1 lính được bổ nhiệm, dẫn đội và có hào quang tăng sức mạnh |
| **Cảnh báo (Alert)** | Thông báo có quái xuất hiện ở một vị trí |

### 1.2. Trạng thái của mỗi lính

```
FOLLOW   ──gán đội+trạm──▶ MOVING_TO_POST ──đến nơi──▶ GUARD
GUARD    ──thấy quái trong tầm──▶ ENGAGE ──hết quái 5s──▶ GUARD
GUARD/FOLLOW ──lệnh hỗ trợ──▶ RESPOND ──báo động kết thúc──▶ (về trạng thái gốc)
bất kỳ   ──máu = 0──▶ DOWN ──hết trận/về thành──▶ (hồi sinh tại trạm gốc, trạng thái gốc)
bất kỳ   ──giải tán đội──▶ FOLLOW
```

- Trạng thái "gốc" (`home_state`) được lưu khi vào `RESPOND`, để quay lại đúng chỗ cũ.
- Lính `DOWN` ở trạm: được hồi sinh khi `battle_tracker` báo hết trận (cùng luật hiện tại, sau 3s).
- Mỗi lính thêm trường: `squad_id: int = -1`, `state`, `home_state`, `post_id: int = -1`.

### 1.3. Đội và Trạm gác

**Dữ liệu `Squad`** (`core/squad.gd`):
```
id: int, name: String, member_ids: Array[int], post_id: int,
leader_id: int (=-1 nếu không có phó), stance: HOLD_POST | AGGRESSIVE
```

**Trạm gác** (`guard_post`, công trình mới trong `Construction`):
- Giá: 30 Gỗ + 20 Đá. Không cần Nhà chính cấp cao. Xây ngay (build_time 0).
- Đặt **được ngoài thành**, trong bán kính 90 m quanh Nhà chính (không trên nước, không trong tường quái).
- Ô lưới trong thành dùng `BaseGrid`; ngoài thành dùng danh sách riêng `outpost_posts` (tọa độ thế giới, làm tròn theo khối 0.5 m). Phải ghi trong save.
- Mỗi trạm có `slots`: 8 vị trí đứng xếp hình quạt quay mặt ra hướng quái hay đến.
- Có thể di chuyển, xoay, xóa (hoàn 50%) bằng chế độ chỉnh sửa hiện có. Xóa trạm → đội ở đó chuyển về `FOLLOW`.

### 1.4. Phó chỉ huy

- Bổ nhiệm: mở Bảng chỉ huy, chọn 1 lính, bấm "Bổ nhiệm phó chỉ huy". Phí **150 Vàng** (một lần). Lính phải **Cấp ≥ 2**.
- Số phó tối đa: `Nhà chính cấp 1 → 1`, `cấp 2 → 2`, `cấp 3 → 3`.
- Hiệu ứng (đều trong `config/command.json`):
  - Hào quang: lính cùng đội trong bán kính 12 m được **+10% sát thương** và **+10% tốc độ đánh**.
  - Phó chỉ huy có thêm **+50% máu tối đa** và hiển thị cờ trên đầu (`lieutenant_banner.glb`).
  - Đội có phó **tự động xử lý cảnh báo**: nếu cảnh báo cách trạm ≤ 40 m và sức mạnh quái ≤ 120% sức mạnh đội thì cả đội tự ra đánh mà không cần lệnh (người chơi vẫn thấy cảnh báo, có thể hủy bằng "Rút về").
  - Đội có phó không bỏ chạy khi thua thế; đội không phó **tự rút về trạm** khi máu trung bình < 25%.
- Phó chỉ huy `DOWN`: mất hào quang cho đến khi hồi sinh. Không bổ nhiệm lại được khi đang `DOWN`.
- Miễn nhiệm: miễn phí, không hoàn tiền.

### 1.5. Cử lính đi canh gác (luồng thao tác)

Phím **`T`** hoặc nút "🎖️ Chỉ huy" mở **Bảng chỉ huy** (khung bên trái, không chặn điều khiển tướng).

1. Bấm **"Tạo đội mới"** → nhập số lượng theo loại bằng nút `−` `+` (Bộ binh / Cung thủ / Kỵ binh). Chỉ chọn trong **quân tự do**. Có nút tắt "3 lính", "5 lính", "Tất cả".
2. Bấm **"Chọn trạm"** → con trỏ chuột biến thành cờ, **click** vào trạm gác có sẵn. Click vào đất trống sẽ hỏi "Xây trạm gác tại đây? (30 Gỗ, 20 Đá)".
3. Đội di chuyển đến trạm, đứng đúng slot. Hiện tên đội trên đầu và vòng tròn tầm canh trên mặt đất khi rê chuột vào trạm.
4. Có thể **thêm / bớt lính**, **đổi trạm**, **đổi tên**, **giải tán** bất cứ lúc nào (kể cả khi đang đánh).

Ngoại lệ phải xử lý:
- Không đủ quân tự do → nút `+` mờ đi, tooltip "Hết quân tự do".
- Cử lính mà tướng đang ở xa → vẫn đi được (lính tự tìm đường bằng `WorkerAI.find_terrain_path` + nhảy / né như hiện tại).
- Lính bị kẹt > 6 s → dịch chuyển về gần trạm (giống cơ chế `STUCK` hiện có).

### 1.6. Hành vi canh gác (`GUARD`)

| Tham số | Giá trị mặc định |
|---|---|
| Tầm phát hiện quanh trạm `detect_radius` | 22 m |
| Tầm giao chiến tối đa tính từ trạm `leash_radius` | 30 m |
| Thời gian không còn quái để về vị trí `disengage_time` | 5 s |
| Hồi máu khi đứng trạm và không có quái | 1% máu tối đa / giây |

- Quái trong `detect_radius` → cả đội vào `ENGAGE`, chọn mục tiêu theo `CombatRules.pick_target` với lệnh `ADVANCE` (giữ nguyên hàm sẵn có).
- Cung thủ đứng hàng sau, cách trạm ≥ 3 m; bộ binh đứng hàng trước (slot theo loại, như `ArmyController.formation_slot`).
- Vượt `leash_radius` thì bỏ mục tiêu và quay lại (tránh bị dụ đi xa).
- Đội luôn **ưu tiên đánh quái đang tấn công công trình** nếu công trình nằm trong `leash_radius`.

### 1.7. Hệ thống cảnh báo (`core/alert_system.gd`)

**Nguồn tạo cảnh báo:**
1. Quái thuộc đợt tập kích vào trong `detect_radius` của **bất kỳ** trạm gác, đội, công trình hay công nhân.
2. Công trình bị quái đánh (máu giảm do quái).
3. Công nhân (tiều phu, thợ mỏ, thợ xây) bị tấn công.
4. Đợt tập kích bắt đầu (cảnh báo cấp "Toàn thành": hướng + số lượng ước tính).

**Dữ liệu `Alert`:**
```
id, pos: Vector3, direction: int (0=B,1=Đ,2=N,3=T), enemy_count: int,
enemy_power: float, level: INFO|DANGER|CRITICAL, created_at, last_seen_at,
responders: Array[int] (id lính đang hỗ trợ), resolved: bool
```

**Gộp và dọn:**
- Hai cảnh báo cách nhau < 30 m gộp làm một (cập nhật `pos` = trọng tâm quái, `enemy_count`).
- Làm mới mỗi 0.5 s. Cảnh báo tự **kết thúc** khi 8 s không còn quái trong 25 m.
- `level`: `INFO` nếu `enemy_power` < 40% sức mạnh quân gần đó; `DANGER` 40–100%; `CRITICAL` > 100% **hoặc** đang đánh Nhà chính.
- Tối đa 5 cảnh báo cùng lúc, hiển thị theo mức độ rồi theo thời gian.

**Hiển thị cho người chơi:**
- **Banner giữa trên màn hình** (3 s đầu rồi thu nhỏ): `⚠️ QUÁI TẤN CÔNG – Hướng Đông, 8 quái (nguy hiểm)`.
- **Mũi tên đỏ ở mép màn hình** chỉ hướng cảnh báo khi cảnh báo nằm ngoài khung nhìn.
- **Chấm đỏ nhấp nháy trên mini-map** (nếu chưa có mini-map: bổ sung ở M25, ô góc phải trên, 160×160 px, hiển thị Nhà chính, trạm, đội, cảnh báo).
- Âm thanh `alert_horn` (một lần khi cảnh báo mới; hạ mức thì không phát lại).
- Hộp thoại **Điều quân** (mục 1.8) tự bật khi cảnh báo mới ở mức `DANGER` trở lên. Phím `Esc` đóng, phím `Tab` mở lại.

### 1.8. Ra lệnh điều quân hỗ trợ

Hộp thoại gắn với từng cảnh báo:

```
⚠️ Hướng Đông – 8 quái (nguy hiểm)         ⏱ Quân ta cách 34 m, đến sau ~6 s
Đang canh tại đây: Đội Nhất (3 lính)
Quân hiện có: ⚔️ 12  🏹 6  🐴 2          Gửi:  [ 10 ]  ◀ ▶    [25%] [50%] [Tất cả]
Giữ lại để bảo vệ thành tối thiểu: [ 4 ]
[ Gửi hỗ trợ (Enter) ]   [ Tự đi cùng (tướng) ]   [ Bỏ qua ]
```

**Luật chọn quân khi gửi `N` lính:**
1. Loại trừ: lính `DOWN`, lính ở đội đang bị `CRITICAL` ở nơi khác, và lính nằm trong số "giữ lại tối thiểu".
2. Xếp theo **khoảng cách đến cảnh báo tăng dần** (ưu tiên lính gần nhất).
3. Cân bằng loại: ưu tiên tỷ lệ 1 : 1 giữa cận chiến và cung thủ nếu có đủ; còn thiếu thì lấy loại có sẵn.
4. Phó chỉ huy chỉ được rút nếu người chơi bấm "Tất cả" hoặc tích riêng "Cả phó chỉ huy".

**Hành vi `RESPOND`:**
- Lính chạy đến `alert.pos` (tốc độ thường, kỵ binh nhanh hơn); đi theo từng nhóm 3–4 lính để không dồn cục.
- Khi cách ≤ 12 m thì chuyển `ENGAGE` (đánh quái gần nhất).
- Cảnh báo kết thúc → mỗi lính **quay về `home_state`** (trạm cũ hoặc đi theo tướng).
- Nếu có cảnh báo `CRITICAL` mới trong lúc đang `RESPOND`, người chơi vẫn **đổi hướng** được bằng hộp thoại mới.
- Nút "Tự đi cùng" đặt điểm đến cho tướng (vạch chỉ đường) và toàn bộ lính tự do tự theo.

**Hệ quả chiến thuật (cố ý):** rút quân ở đây thì chỗ kia hở; người chơi phải cân nhắc "giữ lại tối thiểu". Đợt có 2 hướng (mục 3.5) buộc phải chia quân.

### 1.9. Phím tắt và HUD

| Phím | Chức năng |
|---|---|
| `T` | Bảng chỉ huy |
| `Tab` | Mở/đóng hộp thoại cảnh báo gần nhất |
| `F1..F4` | Gửi 25% / 50% / 75% / tất cả quân tự do tới cảnh báo gần nhất |
| `Enter` | Xác nhận gửi quân trong hộp thoại |
| `Y` | Mở rộng/thu gọn danh sách đội |

Thanh nhanh trên HUD: mỗi đội 1 ô (tên, số lính còn sống / tổng, thanh máu trung bình, biểu tượng ⚔ nếu đang `ENGAGE`).

### 1.10. Dữ liệu lưu (save v3)

```
"command": {
  "lieutenants": [soldier_id,...],
  "squads": [{"id":1,"name":"Đội Nhất","members":[..],"post_id":2,"leader":-1,"stance":"HOLD_POST"}],
  "posts": [{"id":2,"pos":[x,y,z],"rot":0}],
  "auto_repair": true
}
```
Lính cần `id` ổn định qua save/load (`Army` đã gán `_next_id`; thêm `unit_ids` vào save để khôi phục đúng).

## 2. Phần B: Công trình vỡ và sửa chữa

### 2.1. Mô hình hư hại

| Trạng thái | Điều kiện | Hiệu lực |
|---|---|---|
| **Bình thường** | `hp = max_hp` | Hoạt động |
| **Hư hại** | `0 < hp < max_hp` | Vẫn hoạt động (tháp vẫn bắn, xưởng vẫn làm); hiển thị vết nứt và khói khi < 50% |
| **Đổ nát** | `hp = 0` (`ruined = true`) | **Ngừng hoạt động**, thay mô hình bằng đống đổ nát, **tường/cổng đổ nát mất va chạm** (quái đi xuyên qua) |

- Chỉ đợt tập kích mới làm hư hại. Quái ở bãi quái không phá công trình người chơi.
- Hư hại tự lành? **Không**. Chỉ sửa mới hồi máu.
- Công trình đổ nát vẫn chiếm ô lưới (không xây đè), vẫn xóa được (hoàn 25% thay vì 50%).

### 2.2. Chi phí sửa (theo phần máu bị mất)

Giữ tương thích luật cũ: sửa **hoàn toàn từ đổ nát = 50% giá xây cấp hiện tại** (không tính vàng).

```
missing_frac   = (max_hp - hp) / max_hp
repair_cost[k] = ceil( base_cost[k] * 0.5 * missing_frac )     với k ≠ "gold"
```
Chi phí **trả dần** theo tiến độ (mục 2.4), không trả trước. Nếu hết vật liệu giữa chừng thì tạm dừng, không mất vật liệu đã dùng.

### 2.3. Thời gian sửa và công nhân

**Thợ xây (`builder`):** nhân viên mới (cần `builder.glb`, mục 8).
- Thuê trong Cửa hàng → tab "Khai thác": **40 Vàng / người**.
- Số tối đa: `4 + 4 × (cấp Nhà chính − 1)` → 4 / 8 / 12.
- Khi rảnh thì đứng ở Nhà chính, hoặc đi cùng nhóm sửa chữa. Họ bị quái tấn công như công nhân khác (có thể `DOWN` rồi hồi lại khi hết trận).

**Công việc sửa (`repair_time`)** tính theo **loại và cấp**:

| Nhóm công trình | `base_time` (giây, 1 thợ, sửa từ 0 đến 100%) |
|---|---|
| Tường gỗ / tường đá (1 ô) | 4 / 8 |
| Cổng gỗ / cổng đá | 8 / 14 |
| Trạm gác | 6 |
| Tháp canh | 15 |
| Nhà kho | 20 |
| Xưởng cưa, xưởng đá, lò luyện | 25 |
| Lò rèn, xưởng giáp | 30 |
| Nhà chính | 60 |

```
level_factor = 1 + 0.5 * (level - 1)
work_total   = base_time * level_factor * missing_frac          # công cần làm (giây-thợ)
rate(n)      = n ^ 0.85                                          # n = số thợ đang ở công trường, n ≤ cap
time_needed  = work_total / rate(n)
```

**Số thợ tối đa cùng sửa một công trình (`cap`):** tường 2, cổng 3, trạm/tháp 3, xưởng/kho 4, Nhà chính 6.

Ví dụ kiểm thử: tháp cấp 2 đổ nát hoàn toàn: `15 × 1.5 × 1 = 22.5 giây-thợ`. 1 thợ → 22.5 s; 3 thợ → `22.5 / 3^0.85 = 8.9 s`. Nhà chính cấp 3 hư 50%: `60 × 2 × 0.5 = 60`; 6 thợ → `60 / 6^0.85 = 13.1 s`.

Thợ phải **đứng đúng chỗ công trường** (bán kính 2.5 m quanh công trình, dùng `WorkerAI.find_terrain_path` để đi) và phát hoạt ảnh `work`. Tiến độ chỉ tăng khi ở công trường.

### 2.4. Tiến độ và vật liệu

- `repair_progress` ∈ [0,1] của phần việc **bắt đầu từ lúc nhận việc**. Mỗi tick: `progress += rate(n) * delta / work_total`.
- Mỗi khi `progress` vượt thêm 5% thì trừ phần vật liệu tương ứng; máu tăng tuyến tính: `hp = start_hp + (max_hp - start_hp) * progress`.
- Hết vật liệu → trạng thái `WAITING_MATERIAL`, hiển thị biểu tượng thiếu vật liệu trên công trình; tự tiếp tục khi có đủ (kiểm tra mỗi 2 s).
- Hoàn tất → `ruined = false`, `hp = max_hp`, phát âm thanh `repair_done`, đổi lại mô hình.
- Nếu quái xuất hiện trong 20 m quanh công trường: thợ **ngừng sửa và chạy về Nhà chính**, trở lại khi vùng an toàn trở lại (cảnh báo hết).

### 2.5. Chế độ tự động

Nút **"🔧 Tự động sửa [G]"** (bật/tắt, lưu trong save). Khi bật:

1. **Chỉ chạy khi không có đợt tập kích `ACTIVE`** hoặc công trình ở xa quái hơn 40 m.
2. Mỗi 1 s, quét danh sách công trình hư hại/đổ nát chưa có người nhận.
3. **Điểm ưu tiên** (cao làm trước):
   ```
   score = type_weight * 100 + missing_frac * 30 - distance_to_town_hall * 0.2
   type_weight: Cổng 5, Tháp canh 5, Trạm gác 4, Tường 4 (bị phá thủng 5), Nhà chính 6,
                Xưởng/kho 3, còn lại 2
   ```
   "Tường bị phá thủng" = tường đổ nát nằm trên đường khép kín quanh Nhà chính.
4. **Phân công thợ:** dùng thuật toán tham lam: duyệt công trình theo `score` giảm dần, giao cho đến `cap` thợ; thợ ưu tiên gần nhất. Còn thợ dư thì giúp công trình kế tiếp. Không để 1 công trình nhỏ chiếm hết thợ khi công trình lớn đang chờ.
5. **Kiểm tra vật liệu trước khi nhận:** nếu kho thiếu vật liệu để hoàn tất công trình, vẫn nhận nếu đủ ≥ 25% chi phí (sửa dở), nếu không thì bỏ qua và báo 1 lần `Thiếu <vật liệu> để sửa <công trình>`.
6. Người chơi vẫn bấm "Sửa ngay" thủ công cho từng công trình (đặt lên đầu hàng đợi, `priority_override = true`).

**Hiển thị:**
- Thanh trên HUD: `🔧 Sửa chữa: 5 công trình – còn ~2:10 – 4 thợ` (thời gian ước tính = tổng `time_needed` chia cho số thợ hiện có, làm tròn).
- Mỗi công trình đang sửa có thanh tiến độ nổi và `construction_site.glb` bao phủ phần đổ nát (đã có sẵn).
- Cửa sổ chỉnh sửa có nút **"Sửa tất cả"** (đưa mọi công trình vào hàng đợi, kể cả khi tự động tắt) và **"Sửa gấp"** (xong ngay, tốn **gấp đôi vật liệu**, không dùng thợ, không áp dụng cho Nhà chính).

### 2.6. Dữ liệu save

Mỗi công trình lưu thêm: `hp`, `ruined`, `repair_progress`, `repair_start_hp`. Thợ xây lưu số lượng như các công nhân khác. Khi tải: công trình đổ nát giữ nguyên, tiến độ sửa dở được giữ.

## 3. Phần C: Làn sóng tăng dần theo sức mạnh người chơi

### 3.1. Sức mạnh (`core/power.gd`)

**Sức mạnh người chơi `P`** (dùng một hàm thuần để test):

```
unit_value:   INFANTRY 10,  ARCHER 9,  CAVALRY 15           (cấp 1, chưa trang bị)
unit_power  = unit_value * level_multiplier(level) * (1 + 0.1*weapon) * (1 + 0.1*armor)
              (+ lieutenant: +5 cố định)
general     = 25
tower_power = {lv1: 12, lv2: 20, lv3: 32}                    (mỗi tháp canh đang hoạt động)
wall_power  = min(15, 0.5 * số_ô_tường_đang_nguyên) + 2 * số_cổng_nguyên
P = Σ unit_power(lính còn sống ở mọi trạng thái) + general + Σ tower_power + wall_power
```

**Sức mạnh quái:**

| Loại | `power` |
|---|---|
| `MELEE` (như hiện tại) | 6 |
| `RANGED` | 5 |
| `BRUTE` (mới – trâu bò, nhiều máu) | 22 |
| `SIEGE` (xe phá tường – mới, tùy chọn M30) | 18 |

Bảng giá trị phải được **đối chiếu với chỉ số thật** bằng một test: `power ≈ sqrt(dps * hp) / k` (cho phép sai số ±25%), để khi chỉnh chỉ số lính/quái không làm lệch cân bằng.

### 3.2. Ngân sách của một đợt

```
ratio(w)  = clamp( 0.45 + 0.07 * (w - 1), 0.45, 1.00 )        # w = số thứ tự đợt
budget    = max( min_budget, P * ratio(w) * difficulty_mul * adapt_mul * mercy_mul )
```

| Tham số | Giá trị |
|---|---|
| `min_budget` | 30 (≈ 5 quái cận chiến) – sàn để đợt đầu vẫn có ý nghĩa |
| `difficulty_mul` | Dễ 0.8 / Thường 1.0 / Khó 1.2 |
| `adapt_mul` | Thích nghi theo kết quả trước (mục 3.3), kẹp trong [0.7, 1.3] |
| `mercy_mul` | 0.6 cho **1 đợt** ngay sau khi người chơi **thua** đợt trước, còn lại 1.0 |
| Trần số quái cùng lúc | `min(14 + 2*w, 40)` |

Giải thích: đợt 1 chỉ bằng 45% sức mạnh người chơi, tăng 7% mỗi đợt và dừng ở 100%, **không bao giờ vượt quá lực lượng người chơi** (trước khi nhân hệ số khó). Quân mỏng → `P` thấp → quái yếu (đạt P3).

### 3.3. Thích nghi theo kết quả (chống quá dễ / quá khó)

Sau mỗi đợt tính `score`:
```
alive_frac   = lính sống cuối trận / lính ban đầu
damage_frac  = tổng máu công trình bị mất / tổng máu công trình
Thắng thoải mái (alive_frac ≥ 0.7 và damage_frac ≤ 0.10): adapt_mul *= 1.10
Thắng vất vả   (alive_frac < 0.4 hoặc damage_frac > 0.35): adapt_mul *= 0.90
Thua                                                      : adapt_mul *= 0.85 và đặt mercy
Còn lại                                                   : giữ nguyên
```
`adapt_mul` kẹp trong [0.7, 1.3]; lưu trong save.

### 3.4. Thành phần đợt (`compose`)

Bảng trọng số theo đợt (phần trăm ngân sách):

| Đợt | MELEE | RANGED | BRUTE | SIEGE |
|---|---|---|---|---|
| 1–2 | 100% | 0 | 0 | 0 |
| 3–4 | 70% | 30% | 0 | 0 |
| 5–6 | 55% | 25% | 20% | 0 |
| 7–9 | 45% | 25% | 20% | 10% |
| ≥ 10 | 40% | 25% | 25% | 10% (SIEGE chỉ bật nếu đã có ≥ 10 ô tường) |

Thuật toán (deterministic theo `rng`):
1. Với mỗi loại, `n_type = round(budget * weight / power_type)`.
2. Nếu tổng quá `budget * 1.10` thì bớt từ loại rẻ nhất; nếu thiếu dưới `0.90` thì thêm MELEE.
3. Nếu vượt trần số quái cùng lúc: giữ ngân sách, **thay MELEE bằng BRUTE** để giảm số lượng, phần còn lại sinh trễ thêm (mục 3.6).
4. Chia thành các **toán** 4–10 quái (một toán 1 chỉ huy `BRUTE`/`MELEE` đầu tiên).

### 3.5. Hướng và số toán

| Đợt | Số hướng tấn công | Ghi chú |
|---|---|---|
| 1–5 | 1 | Hướng được báo trước bằng mũi tên |
| 6–11 | 2 | Toán thứ hai đến sau 20 s |
| ≥ 12 | 3 | Toán thứ ba sau 40 s |

- Hướng chọn ngẫu nhiên theo `rng`, hai hướng không trùng nhau. Điểm xuất hiện: **cách Nhà chính 85 m**, trên mặt đất bằng, không trên nước, cách trạm gác ≥ 20 m.
- Chia ngân sách: toán đầu 55%, các toán sau chia đều phần còn lại.

### 3.6. Diễn biến đợt (`core/raid_director.gd`)

Máy trạng thái:
```
IDLE ──(đến lịch + đủ điều kiện)──▶ WARNING(90s) ──▶ ACTIVE ──▶ ENDED(win/lose) ──▶ COOLDOWN ──▶ IDLE
```

**Điều kiện kích hoạt (thay cho luật `counter ≥ 3`):**
- Đã chơi ≥ 8 phút (thời gian chơi, không tính lúc tạm dừng) **và** Nhà chính cấp ≥ 2 **và** `P ≥ 60`.
- Khoảng cách giữa hai đợt: ngẫu nhiên 6–9 phút (`cooldown`), tính từ lúc đợt kết thúc.
- Không kích hoạt khi tướng đang trong hang quái trùm (cách Nhà chính > 120 m); khi đó dời thêm 60 s.

**Trong `WARNING` (90 s):** HUD đếm ngược, mũi tên hướng, người chơi chuẩn bị (xây thêm, gửi đội ra trạm). Không cho **xây công trình mới tại hướng tấn công** trong 20 s cuối (tránh xây trong lúc đang đến).

**Trong `ACTIVE`:**
- Quái xuất hiện đúng lúc đã định (toán sau xuất hiện trễ). Quái sinh theo đợt nhỏ 5 s/lần để không tụt FPS.
- **Mục tiêu của quái** (mỗi toán chạy `step` 5 Hz):
  1. Có lính / tướng / công nhân trong 10 m → đánh (ưu tiên lính gần nhất).
  2. Không thì tiến đến **công trình gần nhất** theo thứ tự ưu tiên: trạm gác/tháp canh nằm gần → tường/cổng → công trình khác → Nhà chính.
  3. Gặp tường/cổng chắn đường (đường dẫn không có lối) thì đánh vào tường/cổng.
  4. `SIEGE` chỉ nhắm tường, cổng, tháp.
- **Rút lui:** nếu một toán còn < 20% sức mạnh ban đầu → bỏ chạy về điểm xuất hiện rồi biến mất (tính là bị đánh bại, không rơi vàng).
- **Rơi vàng và vật liệu:** mỗi quái rơi vàng như quái thường (`gold_drop`), cộng vào vàng chờ (`pending`).

**Kết thúc:**
- **Thắng:** mọi quái chết hoặc rút lui. Thưởng `min(300, 40*w + 3*số_quái_đã_giết)` vàng và 1 rương vật liệu ngẫu nhiên (10–20 Gỗ/Đá). `next_wave += 1`.
- **Thua:** `Nhà chính` về 0 máu **hoặc** > 240 s mà quái vẫn còn ≥ 50% ban đầu. Mất **20% mỗi loại tài nguyên trong kho** (luật cũ), Nhà chính còn 25% máu, quái rút lui, `mercy` bật cho đợt sau. **Không mất công trình vĩnh viễn**, không mất lính.
- Tướng gục trong lúc đợt `ACTIVE`: hồi sinh tại Nhà chính sau 15 s (đợt vẫn tiếp tục).

### 3.7. Bảng ước lượng để kiểm chứng cân bằng (giá trị mong đợi)

Quân người chơi điển hình (không trang bị, tướng 25, 2 tháp lv1):

| Quân người chơi | `P` | Đợt 1 | Đợt 5 | Đợt 10 |
|---|---|---|---|---|
| 5 BB + 3 CT | ≈ 105 | 47 (≈ 8 quái) | 77 | 105 |
| 10 BB + 6 CT + 2 KB | ≈ 215 | 97 | 158 | 215 |
| 20 BB lv2 + 10 CT + vũ khí 1 | ≈ 330 | 150 | 242 | 330 |

(Đợt 1 với 105 sức mạnh: `budget = max(30, 105*0.45) = 47` → ≈ 8 quái cận chiến, đánh được nhờ lính + tháp.)

**Tiêu chí hài lòng:** người chơi "bình thường" (quân như bảng) thắng ≥ 85% đợt đầu, và còn ≥ 40% lính ở các đợt giữa; người chơi chỉ có 5 lính + 0 tháp vẫn thắng đợt 1 nhờ `budget` thấp.

## 4. Kiến trúc

| Tệp (mới) | Nhiệm vụ |
|---|---|
| `core/power.gd` | `army_power()`, `building_power()`, `enemy_power(kind)` – hàm thuần |
| `core/raid_director.gd` | Máy trạng thái đợt, `compute_budget()`, `compose()`, `plan_groups()`, thích nghi |
| `core/squad.gd` | Dữ liệu đội, thêm/bớt lính |
| `core/command_center.gd` | Quản lý đội, trạm, phó chỉ huy, tính danh sách lính gửi hỗ trợ (`pick_responders`) |
| `core/alert_system.gd` | Tạo / gộp / hết hạn cảnh báo, `level` |
| `core/repair_system.gd` | Hàng đợi, ưu tiên, phân công thợ, tiến độ, chi phí |
| `scenes/ui/command_panel.gd`, `alert_banner.gd`, `minimap.gd`, `repair_bar.gd` | Giao diện |
| `config/raids.json`, `config/command.json`, `config/repair.json` | Mọi số liệu trong tài liệu này |

**Sửa các tệp cũ:** `core/raid.gd` (giữ tương thích test cũ nhưng không dùng cho gameplay; bọc lại bằng `RaidDirector`), `core/construction.gd` (thêm `guard_post`, `repair_progress`, `hp` giảm khi bị đánh), `core/army.gd` (id lính ổn định, `lieutenant`), `core/save_data.gd` (version 3 + migrate 2→3), `scenes/soldiers/soldier.gd` (trạng thái `GUARD`/`RESPOND`/`ENGAGE`), `scenes/enemies/enemy.gd` (loại mới, đánh công trình), `scenes/map/world.gd` (nối các hệ thống).

**Hiệu năng:** `RaidDirector`, `AlertSystem`, `RepairSystem` chạy 5–10 Hz, không chạy mỗi khung hình. Mục tiêu 60 FPS với 30 lính + 40 quái + 12 thợ trên máy cấu hình thấp (Intel UHD 620). Tìm mục tiêu dùng lưới ô 8 m (spatial hash) thay vì duyệt O(n²).

## 5. Các trường hợp biên phải xử lý

1. Người chơi xóa trạm gác khi đội đang `ENGAGE`: đội giữ nguyên chỗ, hết trận mới về `FOLLOW`.
2. Lính được gán vào hai đội: **không cho phép** (lệnh thứ hai chuyển lính sang đội mới).
3. Thợ xây `DOWN` giữa chừng: công việc quay về hàng đợi, tiến độ giữ nguyên.
4. Công trình đang sửa bị đánh lại: `progress` đặt lại về 0, `start_hp` = máu hiện tại.
5. Tường đổ nát làm thủng vòng thành: đường đi của quái và lính phải **cập nhật ngay** (bỏ va chạm); khi sửa xong, trả lại va chạm và lính đang đứng trên đó bị đẩy ra 1.5 m.
6. Tải game giữa `WARNING`: đếm ngược tiếp tục từ giá trị đã lưu. Giữa `ACTIVE`: tải lại như `WARNING` còn 30 s và sinh lại quái còn sống theo `budget` còn lại.
7. Người chơi tạm dừng: mọi đồng hồ (đếm ngược, hàng đợi sửa, thích nghi) dừng.
8. Số lính 0: `P = 25` (chỉ tướng) → `budget = 30` → đợt đầu vẫn hợp lý.
9. Hết vàng/vật liệu: tự động sửa báo thiếu và thử lại 10 s/lần, không spam thông báo.
10. Cảnh báo xuất hiện khi tướng ở xa: hộp thoại vẫn hiện và vẫn gửi quân được.

## 6. Tiêu chí chấp nhận (AC)

| AC | Nội dung |
|---|---|
| AC40 | Lập đội 3 lính, chọn trạm: cả 3 đến slot trong 15 s (khoảng cách 40 m), đứng đúng vị trí |
| AC41 | Quái vào `detect_radius` 22 m của trạm: toàn đội `ENGAGE` trong ≤ 0.5 s, vượt `leash` 30 m thì quay lại |
| AC42 | Bổ nhiệm phó khi lính cấp 1: bị từ chối; cấp 2 + đủ 150 vàng: thành công, vàng giảm đúng 150 |
| AC43 | Hào quang: sát thương lính cùng đội trong 12 m tăng 10%; ngoài 12 m không tăng |
| AC44 | Hai cảnh báo cách 20 m gộp thành 1; cách 40 m thì tách; hết quái 8 s tự kết thúc |
| AC45 | `level` cảnh báo: sức mạnh quái 30% quân gần → `INFO`; 80% → `DANGER`; 120% → `CRITICAL` |
| AC46 | `pick_responders(N)`: không lấy lính `DOWN`, tôn trọng "giữ lại tối thiểu", ưu tiên lính gần |
| AC47 | `RESPOND` xong thì mỗi lính quay về đúng `home_state` (trạm cũ / theo tướng) |
| AC48 | Chi phí sửa tường gỗ đổ nát = `ceil(5 * 0.5) = 3` Gỗ; sửa một nửa = `ceil(5*0.5*0.5) = 2` |
| AC49 | `time_needed` tháp lv2 đổ nát: 1 thợ 22.5 s; 3 thợ ≈ 8.9 s (sai số ≤ 0.1 s) |
| AC50 | Số thợ ở một công trình không vượt `cap`; thợ dư được phân sang công trình khác |
| AC51 | Tự động sửa: Cổng và Tháp được làm trước tường thường và nhà kho |
| AC52 | Quái xuất hiện trong 20 m: thợ rời công trường; hết cảnh báo thì quay lại |
| AC53 | Tường đổ nát không còn va chạm; sửa xong thì va chạm trở lại |
| AC54 | `budget` đợt 1 với `P=105` là 47 (±1); với `P=0` quân thì `max(30, …) = 30` |
| AC55 | `budget` không bao giờ vượt `P * 1.0 * difficulty_mul * 1.3` (kẹp trần) |
| AC56 | Cùng `seed` và cùng `P` → cùng thành phần đợt (deterministic) |
| AC57 | Tổng `power` của đợt nằm trong `[0.9, 1.1] × budget` |
| AC58 | Thắng thoải mái → `adapt_mul × 1.10`; thua → `× 0.85` và đợt sau `mercy 0.6`; luôn trong [0.7, 1.3] |
| AC59 | Hai hướng từ đợt 6: toán thứ hai xuất hiện sau 20 s ± 1 s |
| AC60 | Thua đợt: kho mất 20% mỗi loại, Nhà chính 25% máu, **không mất công trình**, lính còn nguyên |
| AC61 | Save/Load giữa `WARNING`, `ACTIVE`, đang sửa dở: khôi phục đúng trạng thái |
| AC62 | 30 lính + 40 quái + 12 thợ: không tụt dưới 50 FPS trên máy thử |

## 7. Lộ trình triển khai (từng bước, mỗi bước test xong mới sang bước kế)

| Mốc | Nội dung | Kiểm chứng |
|---|---|---|
| **M25** | `power.gd`, `raid_director.gd` (ngân sách, thành phần, thích nghi) + `config/raids.json` | AC54–AC58, simulate 1000 đợt bằng test headless |
| **M26** | Đợt tập kích trong world: sinh quái theo toán, mục tiêu công trình, thắng/thua, HUD đếm ngược, quái đánh công trình, `BRUTE` | AC59–AC60 + chơi thử |
| **M27** | `repair_system.gd`, thợ xây, hàng đợi, chế độ tự động, tường đổ nát bỏ va chạm | AC48–AC53 |
| **M28** | `alert_system.gd` + banner + mũi tên + mini-map | AC44–AC45 |
| **M29** | `squad`, `command_center`, trạm gác, bảng chỉ huy, hành vi `GUARD`/`RESPOND`, phó chỉ huy, hộp thoại điều quân | AC40–AC43, AC46–AC47 |
| **M30** | Save v3, cân bằng, `SIEGE`, tối ưu hiệu năng, viết `docs/` tổng kết | AC61–AC62 |

**Vì sao thứ tự này:** M25–M26 cho ra ngay "đợt tấn công" chơi được; M27 giải quyết hậu quả; M28–M29 cho người chơi công cụ phản ứng. Khi chưa có M29, đợt vẫn đánh được bằng đội hình tướng như hiện tại.

## 8. Danh sách file `.glb` cần thiết kế

| File | Mô tả ngắn |
|---|---|
| `guard_post.glb` | Trạm gác nhỏ 3×3 m: sàn gỗ, cọc rào thấp, một cờ xanh của thành, một bàn gỗ nhỏ + giá vũ khí. Điểm giữa có chỗ cắm cờ để đặt `squad_flag` |
| `squad_flag.glb` | Cờ nhỏ cao 2 m, màu theo đội (làm bản trắng để tô màu bằng code) |
| `lieutenant_banner.glb` | Cờ nhỏ đeo lưng, cao 0.8 m, hoa văn sao vàng, gắn trên đầu lính |
| `alert_marker.glb` | Cột sáng đỏ cao 6 m mỏng, đầu có mũi tên chỉ xuống, phát sáng (unshaded) |
| `builder.glb` | Thợ xây: mũ bảo hộ vàng, búa lớn, thắt lưng dụng cụ. Anim: `idle`, `walk`, `carry_walk`, `work` (đập búa), `hit` |
| `rubble_small.glb` | Đống đổ nát 1×1 m cho tường/cổng: vài khối gỗ gãy và đá vụn |
| `rubble_medium.glb` | 3×3 m, cho trạm gác/tháp/kho nhỏ: tường vỡ, dầm gỗ nghiêng, ít khói |
| `rubble_large.glb` | 6×6 m, cho Nhà chính/xưởng lớn: tường còn một nửa, cột gãy, cháy dở |
| `damage_cracks.glb` | Vỏ mỏng bao quanh công trình, có vết nứt, ghép lên công trình khi máu < 50% |
| `enemy_brute.glb` | Quái trâu bò 2.2 m: thân to, giáp xương, tay cầm chùy sắt lớn. Anim: `idle`, `walk`, `attack`, `hit`, `die`. Ngầu hơn `enemy_melee` rõ rệt |
| `enemy_siege_ram.glb` | (M30, tùy chọn) Xe phá tường 4 m, thân gỗ đen, đầu thú bằng sắt, 2 quái đẩy phía sau |
| `raid_spawn_portal.glb` | Cổng xoáy tím/đỏ đường kính 5 m, đặt ở điểm xuất hiện, có hạt tỏa |
| `post_range_ring.glb` | Vòng tròn mảnh bán kính 22 m (tỷ lệ 1 : 1, mặt phẳng, hơi trong suốt) để hiển thị tầm canh khi rê chuột vào trạm |

Quy ước giữ nguyên: đặt `-loop` cho animation lặp (Godot sẽ bỏ hậu tố), nhân vật quay mặt về **+Z**, đáy mô hình ở `y = 0`.

## 9. Cấu hình mặc định (rút gọn)

`config/raids.json`
```json
{
  "first_raid_min_play_sec": 480, "cooldown_sec": [360, 540], "warning_sec": 90,
  "min_power": 60, "min_budget": 30, "ratio_start": 0.45, "ratio_step": 0.07, "ratio_max": 1.0,
  "difficulty": {"easy": 0.8, "normal": 1.0, "hard": 1.2},
  "adapt": {"min": 0.7, "max": 1.3, "win_big": 1.1, "win_hard": 0.9, "lose": 0.85},
  "mercy_mul": 0.6, "max_enemies": {"base": 14, "per_wave": 2, "cap": 40},
  "spawn_distance": 85, "lose_resource_loss": 0.2, "town_hall_hp_after_lose": 0.25,
  "power": {"MELEE": 6, "RANGED": 5, "BRUTE": 22, "SIEGE": 18}
}
```
`config/command.json`
```json
{
  "max_squads": 6, "max_squad_size": 10, "max_posts": 6, "post_range_from_hall": 90,
  "detect_radius": 22, "leash_radius": 30, "disengage_sec": 5, "regen_per_sec": 0.01,
  "lieutenant": {"cost": 150, "min_level": 2, "aura_radius": 12, "dmg_mul": 1.1, "speed_mul": 1.1, "hp_mul": 1.5,
                 "max_by_hall": {"1": 1, "2": 2, "3": 3}},
  "alert": {"merge_dist": 30, "expire_sec": 8, "clear_radius": 25, "max_active": 5}
}
```
`config/repair.json`
```json
{
  "builder_cost": 40, "builders_by_hall": {"1": 4, "2": 8, "3": 12},
  "rate_exponent": 0.85, "level_factor_step": 0.5, "danger_radius": 20, "safe_radius_auto": 40,
  "base_time": {"wall_wood": 4, "wall_stone": 8, "gate_wood": 8, "gate_stone": 14, "guard_post": 6,
                "watchtower": 15, "warehouse": 20, "sawmill": 25, "stoneworks": 25, "smelter": 25,
                "forge": 30, "armory": 30, "town_hall": 60},
  "worker_cap": {"wall": 2, "gate": 3, "tower": 3, "workshop": 4, "town_hall": 6},
  "quick_repair_cost_mul": 2.0
}
```

## 10. Câu hỏi cần bạn quyết định trước khi làm

1. **Độ khó mặc định** là *Thường* (1.0) được chứ, hay muốn có chọn *Dễ/Thường/Khó* ngay từ đầu?
2. Thợ xây cần **hiển thị trên bản đồ** (mỗi người đi sửa riêng) như tiều phu, hay chỉ tính "công suất" ẩn cho gọn? (Tài liệu này giả định **hiển thị thật**, tốn công hơn nhưng sinh động.)
3. Có muốn **đợt tập kích xảy ra cả khi tướng ở xa** không? (Hiện giả định: có, vì đã có đội canh và hộp thoại điều quân.)
4. Có làm `SIEGE` (xe phá tường) ngay không, hay để sau M30?
