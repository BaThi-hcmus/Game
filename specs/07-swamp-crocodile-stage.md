# Đặc Tả Use Case: Ải Đầm Lầy Cá Sấu (`07-swamp-crocodile-stage.md`)

Tài liệu này chuyển hóa đầy đủ đặc tả nghiệp vụ từ [swamp.md](file:///home/ba-thi/Documents/Game/docs/scripts/swamp/swamp.md) thành các Use Case chi tiết (`UC41`–`UC47`) phục vụ triển khai chính xác trên lõi (`core/swamp_terrain.gd`, `core/combat_rules.gd`, `core/team_plan.gd`, `core/crocodile_ai.gd`, `core/swamp_stage_state.gd`, `core/swamp_audio_state.gd`) và giao diện/scene (`scenes/ui/strategic_map.gd`, `scenes/ui/hud.gd`, `scenes/ui/sound_fx.gd`, `scenes/map/terrain_view.gd`, `scenes/map/world.gd`, `scenes/stages/swamp/swamp_region.gd`).

---

## Phạm Vi & Quy Tắc Chung Của Ải

- **Tích hợp thế giới mở:** Trong game chính (`scenes/map/world.tscn`), ải được tích hợp thành vùng Đầm Lầy (`SwampRegion`) phía Đông qua cầu sông tại tâm thế giới `WORLD_CENTER (180, 0, 75)` (cầu tại `(180, 0, -39.3)`, Bến thuyền `WORLD_DOCK_POS (180, 0, -31.0)`), song song với hệ tọa độ cục bộ chuẩn `80 × 80 m` trong `SwampTerrain`.
- **Cốt truyện & Mục tiêu:** Thợ rèn của làng bị mắc kẹt trên gò đất giữa đầm lầy. Đưa Thợ rèn về Bến thuyền an toàn (không bắt buộc tiêu diệt hết cá sấu).
- **Mở khóa & Chơi lại:** Mở khóa từ đầu. Sau khi hoàn thành ải có thời gian hồi (`cooldown = 300 s`) trước khi vào đánh lại; nếu thua có thể bấm **Chơi lại ngay** để khôi phục lực lượng tại Bến thuyền.
- **Lực lượng tham gia:** Tướng và tối đa **20 lính** thuộc 3 loại (`INFANTRY`, `ARCHER`, `CAVALRY`), chia tối đa **3 Đội** (`Squad`, cả `GARRISON` lẫn `EXPEDITION`, mỗi đội ≤ 10 lính). Chỉ số, cấp, vũ khí, giáp lấy từ `config/balance.json` và `CombatRules`.
- **Giới hạn không làm:** Không bơi, không di chuyển thuyền, cá sấu không lặn, không hồi máu trong ải, không lưu tiến độ giữa ải. Không dùng lệnh Tiến (`ADVANCE`) và Thủ (`HOLD`), chỉ dùng cơ chế **Kế hoạch / Triển khai** (`1`/`2`/`3`) và vẫn hỗ trợ lệnh Rút (`RETREAT` qua phím `4`, phím `3` khi chưa gán đủ 3 đội, hoặc nút `🚩 Rút [4]`).

---

## UC41: Địa Hình Đầm Lầy, Bùn & Rừng Tre
- **ID:** UC41
- **Actors:** Hệ thống địa hình (`SwampTerrain`), Tướng, Quân lính, Cá sấu, Thợ rèn
- **Description:** Quản lý bản đồ đầm lầy kích thước `80 × 80 m` (tâm cục bộ `(0, 0)`, trục `−Z` là Bắc, `+X` là Đông), xác định vùng địa hình, áp dụng hệ số làm chậm trong bùn và cơ chế che giấu đơn vị trong rừng tre.
- **Preconditions:** Khởi tạo ải Đầm Lầy Cá Sấu với cấu hình tọa độ vùng chuẩn (`mud_drained = false`).
- **Basic Flow:**
  1. Hệ thống chia vùng theo tọa độ cục bộ `(x, z)`:
     - **Bến thuyền (`DOCK`):** `x ∈ [-10, 10], z ∈ [30, 40]` — điểm xuất phát và điểm thắng; cá sấu không được phép đi vào.
     - **Đầm bùn (`MUD`):** `x ∈ [-20, 15], z ∈ [-20, 20]` — làm chậm quân ta, tăng tốc cá sấu.
     - **Rừng tre (`BAMBOO`):** `x ∈ [-40, -22], z ∈ [-30, 30]` — đất khô, che tầm nhìn cá sấu.
     - **Bãi đá (`ROCKS`):** `x ∈ [18, 34], z ∈ [-8, 16]` — đất khô, trống trải.
     - **Gò thợ rèn (`MOUND`):** tâm `(0, -32)`, bán kính `6 m` — Thợ rèn đứng tại tâm.
     - **Đập gỗ mục (`DAM`):** `(30, -28)` — công trình phá hủy được.
     - **Đống xác thú (`CARCASS`):** `(-21, 0)`, điểm mồi rơi xuống `(-10, 10)`.
     - Các vùng còn lại mặc định là **Đất khô (`DRY`)**.
  2. Khi đơn vị di chuyển vào vùng `MUD` (và `mud_drained == false`), tốc độ di chuyển nhân với hệ số:
     - **Kỵ binh (`CAVALRY`):** `× 0.4` (Cấp 1 từ `7.0 m/s` → `2.8 m/s`).
     - **Bộ binh (`INFANTRY`), Cung thủ (`ARCHER`), Tướng, Thợ rèn:** `× 0.5` (Bộ binh Cấp 1 từ `5.5 m/s` → `2.75 m/s`; Thợ rèn từ `3.0 m/s` → `1.5 m/s`).
  3. Khi đơn vị đứng trong vùng `BAMBOO`, hệ thống đánh dấu đơn vị đang ẩn nấp (`concealed = true`) nếu không thực hiện đòn đánh trong `3.0` giây gần nhất.
- **Alternative Flows:**
  - *Alt 1 (Đập gỗ vỡ sau 10 giây):* `mud_drained` chuyển thành `true`; toàn bộ vùng `MUD` chuyển thành `DRY`, tốc độ mọi đơn vị và cá sấu tính theo đất khô.
  - *Alt 2 (Đơn vị trong rừng tre vừa tấn công):* Nếu `last_attack_age_s < 3.0`, đơn vị mất trạng thái ẩn nấp và bị phát hiện theo khoảng cách thường (`10 m`).
- **Postconditions:** Tốc độ di chuyển và trạng thái ẩn nấp của mọi thực thể phản ánh chính xác vùng địa hình đang đứng.
- **Acceptance Criteria:**
  - `AC41.1`: Kỵ binh Cấp 1 trong bùn có tốc độ `2.8 m/s`.
  - `AC41.2`: Bộ binh Cấp 1 trong bùn có tốc độ `2.75 m/s`.
  - `AC41.3`: Đơn vị đứng trong rừng tre, cá sấu cách `5 m` và chưa đánh trong `3 s` gần nhất thì không bị phát hiện.

---

## UC42: Giáp Theo Hướng Cá Sấu
- **ID:** UC42
- **Actors:** Quân lính, Tướng, Cá sấu thường, Cá sấu chúa (`CombatRules`)
- **Description:** Tính toán sát thương thực tế lên cá sấu dựa trên góc tấn công θ giữa hướng mặt cá sấu và vị trí người đánh tại thời điểm ra đòn.
- **Preconditions:** Cá sấu còn sống (`hp > 0`); đơn vị quân ta thực hiện đòn đánh cận chiến hoặc bắn cung trúng cá sấu.
- **Basic Flow:**
  1. Cá sấu mang hệ `NONE`, do đó hệ số khắc chế luôn là `1.0`.
  2. Hệ thống tính góc phẳng `θ` (độ, trong mặt phẳng XZ) giữa vector hướng mặt cá sấu (`facing`) và vector từ tâm cá sấu đến vị trí người đánh tại thời điểm ra đòn.
  3. Xác định hệ số hướng (`dir_mult`):
     - **Đầu:** `θ ≤ 60°` → `0.2`.
     - **Hông:** `60° < θ ≤ 135°` → `1.0`.
     - **Đuôi:** `θ > 135°` → `1.25`.
  4. Tính sát thương theo công thức `raw = CombatRules.damage(...) × dir_mult`, làm tròn **một lần duy nhất ở cuối** (0,5 làm tròn lên), tối thiểu `1`.
  5. Trừ HP của cá sấu và ghi nhận thống kê tỷ lệ đòn trúng Đầu / Hông / Đuôi phục vụ màn hình tổng kết nếu thua.
- **Alternative Flows:**
  - *Alt 1 (Người đánh là Cung thủ di chuyển sau khi bắn):* Vị trí dùng để tính góc `θ` là vị trí lúc ra đòn (tạo mũi tên), không đổi theo vị trí mới sau đó.
  - *Alt 2 (Sát thương tính ra < 1):* Hệ thống ép về tối thiểu `1` sát thương.
- **Postconditions:** Sát thương được trừ chính xác vào HP cá sấu và thống kê hướng đánh được cập nhật.
- **Acceptance Criteria:**
  - `AC42.1`: Bộ binh Cấp 1 (`dmg = 10`) đánh đầu (`θ = 0°`) gây `2` sát thương.
  - `AC42.2`: Bộ binh Cấp 1 đánh hông (`θ = 90°`) gây `10` sát thương.
  - `AC42.3`: Kỵ binh Cấp 1 (`dmg = 14`) đánh đuôi (`θ = 180°`) gây `18` sát thương (`14 × 1.25 = 17.5` làm tròn lên).
  - `AC42.4`: Biên góc `θ = 60°` tính là Đầu (`0.2`); `θ = 135°` tính là Hông (`1.0`).

---

## UC43: Hành Vi & AI Cá Sấu Thường và Cá Sấu Chúa
- **ID:** UC43
- **Actors:** Cá sấu thường (8 con), Cá sấu chúa (1 con), Quân ta, Thợ rèn (`CrocodileAI`)
- **Description:** Điều khiển quy trình phát hiện, truy đuổi theo bầy đàn, khóa mục tiêu 3 giây, xoay thân theo tốc độ góc, quay về khi quá tầm giữ chỗ và cơ chế ngủ/thức của Cá sấu chúa.
- **Preconditions:**
  - Nhóm A (4 con thường) đặt quanh `(-16, 0)`; Nhóm B (4 con thường) đặt quanh `(4, 4)`.
  - Chỉ số Cá sấu thường: `200 HP`, `20 dmg / 2.0 s`, tầm `1.8 m`, bán kính thân `0.8 m`, tốc độ bùn/khô `4.0 / 2.5 m/s`, tốc độ xoay `60°/s`.
  - Cá sấu chúa (1 con) đặt ngủ tại `(6, -27)`: `800 HP`, `40 dmg / 2.5 s`, tầm `2.5 m`, bán kính thân `1.5 m`, tốc độ bùn/khô `3.5 / 2.0 m/s`, tốc độ xoay `45°/s`.
- **Basic Flow:**
  1. Ở trạng thái chờ (`IDLE`), cá sấu thường quét mọi đơn vị sống (bao gồm Tướng, lính và Thợ rèn) trong bán kính `10 m` (hoặc `< 3 m` nếu mục tiêu đang ẩn nấp trong rừng tre; `≤ 3 m` nếu cá sấu đang ăn mồi).
  2. Khi có ít nhất 1 con trong nhóm phát hiện mục tiêu hoặc bị đánh, **cả nhóm cùng chuyển sang truy đuổi (`CHASE`)**.
  3. Chọn đơn vị bị phát hiện gần nhất làm mục tiêu (`target_id`) và **khóa mục tiêu tối thiểu `3.0` giây** (trừ khi mục tiêu gục).
  4. Mỗi khung hình, cá sấu xoay hướng mặt dần về phía mục tiêu theo đúng tốc độ góc (`60°/s` hoặc `45°/s`), không quay đầu tức thời.
  5. Di chuyển với tốc độ theo địa hình (bùn/khô) và không đi vào vùng `DOCK` (Bến thuyền). Khi mục tiêu vào tầm đánh (`1.8 m` hoặc `2.5 m`), gây sát thương theo nhịp.
  6. Nếu khoảng cách từ cá sấu tới vị trí gốc vượt quá `35 m`, chuyển sang trạng thái quay về (`RETURNING`), **không hồi máu**.
- **Alternative Flows:**
  - *Alt 1 (Cá sấu chúa ngủ `SLEEPING`):* Không di chuyển và không tấn công cho đến khi: (a) có đơn vị vào trong `5 m`, (b) bị tấn công, hoặc (c) Đập gỗ mục bị phá vỡ. Một khi đã thức thì không ngủ lại.
  - *Alt 2 (Bị đánh khi đang `RETURNING`):* Nếu cá sấu vẫn ở trong phạm vi `≤ 35 m` quanh vị trí gốc thì chuyển lại sang `CHASE` truy đuổi kẻ tấn công.
  - *Alt 3 (Mục tiêu hiện tại gục trước 3 giây):* Mở khóa ngay lập tức để chọn mục tiêu bị phát hiện gần nhất tiếp theo.
- **Postconditions:** Cá sấu vận hành theo bầy đàn và góc xoay giới hạn, tạo ra kẽ hở chiến thuật đánh hông/đuôi.
- **Acceptance Criteria:**
  - `AC43.1`: Cá sấu mới chọn mục tiêu được `2 s`, khi có đơn vị khác đến gần hơn thì chưa đổi mục tiêu.
  - `AC43.2`: Cá sấu cách vị trí gốc `35.1 m` thì chuyển sang quay về vị trí gốc và giữ nguyên lượng máu hiện tại.

---

## UC44: Điều Quân Thống Nhất (`Tiến / Thủ / Rút`) & Đồn Trú Trạm Gác
- **ID:** UC44
- **Actors:** Người chơi, Tướng, Quân Viễn Chinh (`EXPEDITION`), Đội Trực Thành (`GARRISON`)
- **Description:** Sử dụng thống nhất hệ thống lệnh `1: Tiến (ADVANCE)`, `2: Thủ (HOLD)`, `3: Rút (RETREAT)` cho quân Viễn Chinh ở cả ngoài thành lẫn trong Đầm Lầy Cá Sấu; giữ nguyên khả năng điều Đội Trực Thành ra các Trạm gác.
- **Preconditions:** Người chơi có quân Viễn Chinh đi theo Tướng (hoặc các Đội Trực Thành tại thành).
- **Basic Flow:**
  1. Phím `1` (`Tiến`): Quân Viễn Chinh bám theo Tướng và tấn công kẻ địch/cá sấu/đập trong bán kính `12 m` quanh Tướng.
  2. Phím `2` (`Thủ`): Quân Viễn Chinh giữ vị trí hiện tại và đánh kẻ địch trong tầm (phù hợp đặt Cung thủ ở Rừng tre / Bãi đá bắn hông cá sấu).
  3. Phím `3` (`Rút`): Quân Viễn Chinh ngừng tấn công và di chuyển theo đội hình hộ tống Tướng rút lui.
- **Postconditions:** Điều khiển quân đội nhất quán 100% giữa Thành trì và Đầm Lầy, không đổi nghĩa phím tắt.
- **Acceptance Criteria:**
  - `AC44.1`: Trong vùng Đầm Lầy, bấm phím `1`/`2`/`3` chuyển `army_controller.current_command` sang `ADVANCE` / `HOLD` / `RETREAT` tương ứng.

---

## UC45: Bản Đồ Chiến Lược Chung `[M]` & Tooltip Địa Điểm
- **ID:** UC45
- **Actors:** Người chơi, Bản đồ chiến lược (`StrategicMap`)
- **Description:** Sử dụng **1 bản đồ chung duy nhất** cho toàn thế giới để xem địa hình, hướng đi, các địa điểm Đầm Lầy, và cử Đội Trực Thành ra các Trạm gác (`GUARD_POST`). Bỏ các thao tác Chốt chặn (`POINT_GUARD`), Kéo vạch dàn hàng (`LINE_FORMATION`), làm chậm `0.2×` và chế độ Đầm Lầy riêng.
- **Preconditions:** Người chơi nhấn phím `M` hoặc click Minimap để mở `StrategicMap`.
- **Basic Flow:**
  1. Khi vào Đầm Lầy lần đầu, bảng Trinh sát (`SwampScoutingPanel`) hiện 3 manh mối gợi ý (*"Da đầu chúng chém mẻ cả rìu."*, *"Chúng bu quanh đống xác thú phía tây."*, *"Con đập kia mục lắm rồi."*), tuyệt đối không chỉ dẫn cách thắng, kèm nút mở Bản đồ `[M]` hoặc Tiếp tục.
  2. Bản đồ `[M]` hiển thị chung toàn thế giới: Thành trì, Trạm gác, Hang quái, vùng Đầm Lầy (Cầu, Bến thuyền, Gò Thợ rèn, Đập gỗ, Đống xác thú, Rừng tre, Bãi đá, Cá sấu). Thời gian game giữ nguyên (`Engine.time_scale = 1.0`).
  3. **Hover Label:** Khi di chuột lên bất kỳ địa điểm hoặc biểu tượng nào trên bản đồ (Tướng, Nhà chính, Trạm gác, Bãi quái, Thợ rèn, Đập gỗ, Đống xác, Bến thuyền, Cầu, Rừng tre, Bãi đá, Đầm bùn, Cá sấu), bản đồ hiển thị nhãn (tooltip) cho biết tên và vai trò của địa điểm đó.
  4. **Điều quân ra Trạm gác:** Chọn 1 Đội Trực Thành (hoặc Quân Dự Bị) ở cột trái rồi click vào Trạm gác trên bản đồ (`≤ 8 m`) → bấm `✔ Áp dụng [Enter]` để cử đội ra đóng chốt. Các thao tác Chốt chặn / Kéo vạch dàn hàng đã được loại bỏ.
- **Postconditions:** Bản đồ dùng chung thống nhất toàn game, hiển thị rõ ràng mọi địa điểm khi rê chuột.
- **Acceptance Criteria:**
  - `AC45.1`: Khi mở `StrategicMap` cả trong lẫn ngoài đầm lầy, `Engine.time_scale` giữ nguyên `1.0` và chỉ có chế độ chọn Trạm gác (`post`).
  - `AC45.2`: Di chuột lên các địa điểm (Nhà chính, Trạm gác, Bến thuyền, Thợ rèn, Đập gỗ, Đống xác, Rừng tre, Bãi đá, Cá sấu) trả về đúng nhãn mô tả tương ứng.

---

## UC46: Đập Gỗ, Đống Xác Thú, Hộ Tống Thợ Rèn & Kết Thúc Ải
- **ID:** UC46
- **Actors:** Người chơi, Tướng, Các đội quân, Thợ rèn, Đập gỗ mục, Đống xác thú (`SwampStageState`)
- **Description:** Xử lý tương tác các vật thể chiến thuật trong đầm lầy, cơ chế hộ tống Thợ rèn, đánh giá điều kiện thắng/thua, tính sao, thưởng 10 thỏi sắt, kích hoạt cooldown hồi ải và thống kê khi thua.
- **Preconditions:** Ải đang diễn ra (`Result.ONGOING`), Đập gỗ mục (`150 HP`) chưa vỡ, Đống xác thú chưa khuấy, Thợ rèn (`60 HP`) đang đứng tại tâm Gò thợ rèn `(0, -32)`.
- **Basic Flow:**
  1. **Đập gỗ mục:** Không có giáp hướng (nhận `100%` sát thương từ mọi phía). Khi HP về `0`:
     - Cá sấu chúa thức giấc ngay lập tức và truy đuổi đội vừa phá đập.
     - Đếm ngược `10.0` giây; hết `10.0` giây toàn bộ đầm bùn rút cạn thành đất khô (`mud_drained = true`).
  2. **Đống xác thú:** Khi có ít nhất 1 đơn vị quân ta đứng cách đống xác `≤ 3.0 m` trong `3.0` giây liên tục, đống xác bị khuấy đổ (chỉ dùng 1 lần). Mọi cá sấu thường còn sống, không đang đuổi, trong phạm vi `40 m` đi tới điểm mồi `(-10, 10)` ăn trong `60.0` giây (khi ăn chỉ phát hiện trong `3 m`, bị đánh sẽ bỏ ăn; hết `60 s` quay về gốc).
  3. **Hộ tống Thợ rèn:**
     - Thợ rèn đứng yên tại gò cho tới khi có quân ta (đội hoặc nhóm đi cùng Tướng) tiến vào bán kính `≤ 4.0 m`, sau đó di chuyển đi theo đội dẫn đường đó với tốc độ `3.0 m/s` (`1.5 m/s` trong bùn).
     - Cá sấu được phép chọn Thợ rèn làm mục tiêu tấn công.
  4. **Thắng ải:** Khi Thợ rèn tiến vào vùng `DOCK` (Bến thuyền) và còn sống (`blacksmith_hp > 0`), đồng thời Tướng còn sống (`general_hp > 0`) → `VICTORY`:
     - Thưởng **10 thỏi sắt** đưa thẳng vào kho (`Stockpile`, tuân theo sức chứa).
     - Tính **1–3 sao**: Sao (1) Thắng ải; Sao (2) Mất không quá `3` lính; Sao (3) Hạ gục Cá sấu chúa.
     - Kích hoạt **thời gian hồi ải** (`cooldown`) và lưu vào file save.
- **Alternative Flows:**
  - *Alt 1 (Đội dẫn đường gục hết):* Nếu toàn bộ đơn vị trong đội đang dẫn đường gục hết, Thợ rèn dừng đứng yên tại chỗ chờ đội khác (hoặc Tướng) tới trong `4 m` để đi theo tiếp.
  - *Alt 2 (Thua ải):* Thợ rèn gục (`≤ 0 HP`) hoặc Tướng gục (`≤ 0 HP`) → `DEFEAT`. Nếu cả điều kiện Thắng và Thua xảy ra trên **cùng một khung hình**, hệ thống ưu tiên xử lý **Thua (`DEFEAT`)**.
  - *Alt 3 (Sau khi thua / thắng):* Hiện modal tổng kết (`SwampEndPanel`): khi thua hiển thị tỷ lệ phần trăm đòn đánh trúng Đầu / Hông / Đuôi và nút **Chơi lại ngay** khôi phục Tướng + quân số tại Bến thuyền; khi thắng hiển thị số sao (`1–3 ⭐`), `+10` thỏi sắt và đồng hồ đếm ngược hồi ải (`300 s`, cho phép chơi lại khi hết cooldown).
- **Postconditions:** Trạng thái thắng/thua, sao, phần thưởng kho và cooldown hồi ải được cập nhật nhất quán.
- **Acceptance Criteria:**
  - `AC46.1`: Khi Đập gỗ còn `0 HP` và trôi qua `10` giây, bùn không còn làm chậm.
  - `AC46.2`: Khi Thợ rèn vào Bến thuyền còn sống và Tướng còn sống thì Thắng.
  - `AC46.3 (Thủ công)`: Người chơi thử có thể thắng ải bằng ít nhất 3 chiến thuật khác nhau tự phát sinh từ luật (Nhử đánh hông, Lẻn cứu qua rừng tre & đống xác, Phá đập rút nước, hoặc Săn cá chúa) mà không lập trình kịch bản riêng cho cách nào.

---

## UC47: Không Khí Rùng Rợn, Cá Sấu Chìm, Hiệu Ứng Môi Trường & Âm Thanh
- **ID:** UC47
- **Actors:** Hệ thống môi trường (`SwampRegion`), `CrocodileAI`, `SwampAudioState`
- **Description:** Tạo không khí đầm lầy âm u, rùng rợn chỉ bằng **hình ảnh và âm thanh** (không thay đổi luật, chỉ số, va chạm, tầm phát hiện hay tốc độ của `UC41`–`UC46`), chỉ áp dụng khi ở trong vùng Đầm Lầy (rời vùng thì khôi phục nguyên trạng).
- **Preconditions:** Cảnh chính có đúng một `WorldEnvironment` và `DirectionalLight3D`.
- **Basic Flow:**
  1. **Ánh sáng & Sương mù (chỉ trong vùng Đầm Lầy):** Chỉnh `WorldEnvironment` (node đặt tên tường minh `"WorldEnvironment"` trong `world.gd`) sang `BG_COLOR` `#3a4a44`, `AMBIENT_SOURCE_COLOR` `#5d7468` (`energy = 0.6`), `fog_enabled = true`, `fog_light_color = #56695f`, `fog_density = 0.012`; Mặt trời `#c9b87a` (`energy = 0.6`, `rotation_degrees = (-25, -50, 0)`). Rời vùng Đầm Lầy tự động khôi phục các giá trị cũ.
  2. **Bảng màu & Nước đục:** Cỏ `#5c6b3a`, Bùn `#4a3b2a`, Đất khô `#7a6a48`, Nước/vũng tù trong đầm (`TerrainView.SwampWaterMesh`) màu `#2f4438` (đục, không trong suốt, có ánh sáng môi trường, UV dịch `0.02/s`), Đốm lửa thợ rèn `#f2a63a`. Không đổi ranh giới địa hình trong `UC41`.
  3. **Cá sấu chìm một phần (chỉ dịch model Y, giữ nguyên vị trí logic & va chạm):**
     - Khi đứng yên (`IDLE` / `SLEEPING`) trên bùn/nước: Cá sấu thường chìm `-0.55 m`, Cá sấu chúa chìm `-1.05 m`.
     - Khi chuyển sang đuổi, bị đánh, ăn mồi hoặc lên đất khô (hoặc khi `mud_drained == true`): trồi lên `0.0 m` trong `0.4 s`, bắn `12–20` hạt nước (`CPUParticles3D`, `lifetime = 0.6 s`) và phát `splash.ogg`.
     - Khi quay về đứng yên trên bùn: chìm lại trong `1.0 s`. Cá đang chìm trong tầm nhìn vẫn bị chọn làm mục tiêu bình thường.
  4. **Chuyển động môi trường (dùng `CPUParticles3D`, seed cố định, chạy theo `Engine.time_scale`):**
     - 8 điểm phát bong bóng trên bùn (1 bong bóng mỗi `2–5 s`, đặt trong vùng `MUD`, ngưng phát khi `mud_drained == true`).
     - 12 tấm sương là là `8 × 8 m`, cao `0.4 m`, `alpha = 0.15` (texture tròn mờ viền mềm), trôi `0.3 m/s`.
     - 40 hạt đom đóm màu `#d8f08a` trong rừng tre.
     - Lau sậy đung đưa `±4°` theo chu kỳ `3–5 s` lệch pha.
     - Lửa thợ rèn có `OmniLight3D` bán kính `6 m`, cường độ dao động `0.8–1.2`.
  5. **Âm thanh động (`SwampAudioState` + `SoundFX`):**
     - Khi ở trong vùng Đầm Lầy, `SoundFX.set_swamp_ambient_suppressed(true)` tắt nhạc nền thành trì (`bgm_peace`) và tiếng thiên nhiên ban ngày (`amb_nature_day`); rời vùng sẽ bật lại.
     - `wind_low.ogg` lặp suốt ải; `ambience_frogs.ogg` lặp theo `audio_state.frog_volume` khi Yên.
     - Yên → Báo động: tắt ếch trong `0.3 s` → lặng `1.0 s` → phát `croc_alert.ogg` → lặp `tension_drum.ogg` theo `audio_state.drum_volume`. Nhóm thứ hai phát hiện khi đang Báo động thì phát `croc_alert.ogg` luôn, không lặp khoảng lặng.
     - Báo động → Yên: không còn cá đuổi liên tục `5.0 s` → tắt trống → ếch kêu lại dần trong `3.0 s`.
     - Thiếu file `.ogg` thì `push_warning` một lần + dùng fallback an toàn (hoặc bỏ qua), tuyệt đối không crash.
  6. **Đồ vật kể chuyện (không có `CollisionShape3D`, tránh bán kính `3 m` quanh đống xác, đập, thợ rèn):**
     - `dead_tree` (12–16), `reed_clump` (30–40), `boat_broken` (1 gần `(-8, 14)`), `spear_broken` (5 rải trong bùn), `helmet` (3 trên nước), `bone_pile` (6: 4 quanh cá chúa, 2 quanh nhóm B). Model mới chưa có file thì bỏ qua, không dựng tạm.
- **Postconditions:** Không khí âm u, hiệu ứng chuyển động & âm thanh hoàn chỉnh mà vẫn đạt ≥ 60 FPS ở 1920×1080 và không phá vỡ luật `UC41`–`UC46`.
- **Acceptance Criteria:**
  - `AC47.1`: Trong vùng Đầm Lầy chỉ có đúng 1 `WorldEnvironment` với `fog_enabled = true`; rời vùng khôi phục environment cũ.
  - `AC47.2`: Cá sấu thường đứng yên trên bùn có `sink_offset_y = -0.55`; khi bắt đầu đuổi sau `0.4 s` về `0.0`; khi `mud_drained = true` mọi cá có `sink_offset_y = 0.0`; vị trí logic/va chạm không đổi.
  - `AC47.3`: Hết cá đuổi `4.9 s` vẫn ở trạng thái Báo động; đủ `5.0 s` chuyển về Yên. Thiếu file âm thanh không crash.
  - `AC47.4`: Không đồ trang trí kể chuyện nào có `CollisionShape3D`.
