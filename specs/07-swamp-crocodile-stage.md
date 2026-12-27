# Đặc Tả Use Case: Ải Đầm Lầy Cá Sấu (`07-swamp-crocodile-stage.md`)

Tài liệu này chuyển hóa đầy đủ đặc tả nghiệp vụ từ [swamp.md](file:///home/ba-thi/Documents/Game/docs/scripts/swamp/swamp.md) thành các Use Case chi tiết (`UC41`–`UC46`) phục vụ triển khai chính xác trên lõi (`core/swamp_terrain.gd`, `core/combat_rules.gd`, `core/team_plan.gd`, `core/crocodile_ai.gd`, `core/swamp_stage_state.gd`) và giao diện/scene (`scenes/ui/strategic_map.gd`, `scenes/stages/swamp/`).

---

## Phạm Vi & Quy Tắc Chung Của Ải

- **Cốt truyện & Mục tiêu:** Thợ rèn của làng bị mắc kẹt trên gò đất giữa đầm lầy. Đưa Thợ rèn về Bến thuyền an toàn (không bắt buộc tiêu diệt hết cá sấu).
- **Mở khóa & Chơi lại:** Mở khóa từ đầu. Sau khi hoàn thành ải có thời gian hồi (`cooldown`) trước khi vào đánh lại.
- **Lực lượng tham gia:** Tướng và tối đa **20 lính** thuộc 3 loại (`INFANTRY`, `ARCHER`, `CAVALRY`), chia tối đa **3 Đội** (`Squad`, mỗi đội ≤ 10 lính; mặc định gom theo loại lính nếu chưa chia). Chỉ số, cấp, vũ khí, giáp lấy từ `config/balance.json` và `CombatRules`.
- **Giới hạn không làm:** Không bơi, không di chuyển thuyền, cá sấu không lặn, không hồi máu trong ải, không lưu tiến độ giữa ải. Không dùng lệnh Tiến (`ADVANCE`) và Thủ (`HOLD`), chỉ dùng cơ chế **Kế hoạch / Triển khai** (vẫn hỗ trợ lệnh Rút `RETREAT`).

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

## UC44: Kế Hoạch Đội, Trạng Thái & Cơ Chế Triển Khai
- **ID:** UC44
- **Actors:** Người chơi, 3 Đội quân (`Squad` + `TeamPlan`)
- **Description:** Quản lý vòng đời trạng thái của từng đội (`CHUA_CO_LENH`, `DANG_DEN`, `SAN_SANG`, `DANG_THI_HANH`, `XONG`, `TAN_RA`) và thực thi 3 loại hành động đặc thù của ải (`TAN_CONG`, `BO_TRI`, `NHU`).
- **Preconditions:** Người chơi có tối đa 3 đội (mỗi đội gồm 1..10 lính, tổng ≤ 20 lính) đang đứng tại Bến thuyền.
- **Basic Flow:**
  1. Ở giai đoạn Lập kế hoạch, người chơi gắn cho mỗi đội một `TeamPlan` gồm: Điểm chờ (không bắt buộc), Đường đi (`waypoints`, không bắt buộc) và Hành động (`TAN_CONG`, `BO_TRI`, hoặc `NHU`).
  2. Khi vào trận:
     - Đội có điểm chờ tự di chuyển theo `waypoints` (nếu có) hoặc đường ngắn nhất tới điểm chờ ở trạng thái `DANG_DEN`, tới nơi chuyển sang `SAN_SANG`.
     - Đội không có điểm chờ chuyển ngay sang `SAN_SANG` tại Bến thuyền.
     - Trong suốt `DANG_DEN` và `SAN_SANG`, đội **không chủ động tấn công**, chỉ tự vệ nếu bị đánh.
  3. Khi người chơi nhấn phím Triển khai (`1`, `2`, `3`), đội lập tức chuyển sang `DANG_THI_HANH` (trong `≤ 0.2 s`):
     - **`TAN_CONG`:** Tiến tới mục tiêu đã chọn (cá sấu, Đập gỗ, hoặc đứng cạnh Đống xác để khuấy). Hoàn thành thì đứng tại chỗ đánh địch trong tầm → `XONG`.
     - **`BO_TRI`:** Tiến tới điểm chỉ định và giữ vị trí, đánh địch trong tầm → `XONG`.
     - **`NHU`:** Đứng chờ ở điểm chờ; khi có cá sấu vào trong `8 m`, chạy theo hướng mũi tên tối đa `25 m`. Nếu con đuổi gần nhất cách `> 8 m` thì dừng đợi; nếu không còn con nào đuổi hoặc đã chạy hết `25 m` thì dừng / quay lại đánh → `XONG`.
  4. Khi toàn bộ lính trong đội gục (`alive_count == 0`), đội chuyển sang `TAN_RA`.
- **Alternative Flows:**
  - *Alt 1 (Triển khai khi đang `DANG_DEN`):* Đội bỏ qua điểm chờ và thực hiện hành động ngay lập tức.
  - *Alt 2 (Đổi kế hoạch giữa trận):* Kế hoạch mới thay thế kế hoạch cũ; trạng thái đội quay về `DANG_DEN` / `SAN_SANG` và yêu cầu người chơi nhấn Triển khai lại.
  - *Alt 3 (Lệnh Rút `RETREAT`):* Đội dừng tấn công và rút về Bến thuyền. Không dùng lệnh Tiến (`ADVANCE`) và Thủ (`HOLD`).
- **Postconditions:** Mọi đội vận hành đồng bộ theo kế hoạch người chơi đã lập.
- **Acceptance Criteria:**
  - `AC44.1`: Đội ở trạng thái `SAN_SANG` với hành động `TAN_CONG`, khi chưa Triển khai thì không tự tấn công.
  - `AC44.2`: Đội đang `SAN_SANG`, khi nhấn phím của đội (`1`/`2`/`3`), trong `0.2 s` đội chuyển thành `DANG_THI_HANH`.
  - `AC44.3`: Đội `NHU` đang chạy mà con đuổi gần nhất cách `9 m` thì đội dừng lại đợi.

---

## UC45: Bản Đồ Chiến Lược & Tầm Nhìn Trong Ải
- **ID:** UC45
- **Actors:** Người chơi, Bản đồ chiến lược (`StrategicMap`)
- **Description:** Nâng cấp trực tiếp Bản đồ chiến lược `[M]` để hỗ trợ trinh sát, làm chậm thời gian (`0.2×`), hiển thị tầm nhìn `12 m` / bóng mờ cá sấu, và đặt 3 loại kế hoạch (`TAN_CONG`, `BO_TRI`, `NHU`).
- **Preconditions:** Người chơi đang trong giai đoạn Trinh sát, Lập kế hoạch hoặc Vào trận của ải Đầm Lầy.
- **Basic Flow:**
  1. Ở pha **Trinh sát**, bản đồ hiển thị toàn cảnh vị trí 3 nhóm cá sấu và 3 manh mối gợi ý (*"Da đầu chúng chém mẻ cả rìu."*, *"Chúng bu quanh đống xác thú phía tây."*, *"Con đập kia mục lắm rồi."*), tuyệt đối không chỉ dẫn cách thắng.
  2. Ở pha **Lập kế hoạch**, thời gian game đứng (`paused` / `0.0×`), người chơi chọn đội → chọn hành động → bấm trên bản đồ (với `NHU` thì bấm điểm chờ rồi kéo vẽ mũi tên hướng chạy tối đa `25 m`).
  3. Trong trận, khi nhấn phím **`M`** mở bản đồ: hệ thống đặt `Engine.time_scale = 0.2`, giữ nguyên tốc độ phản hồi của giao diện UI và camera bản đồ.
  4. Tầm nhìn mỗi đơn vị quân ta là `12 m`; các con cá sấu nằm ngoài tầm nhìn của toàn quân chỉ hiện **bóng mờ tại vị trí thấy lần cuối**.
  5. Khi đóng bản đồ (`M` hoặc `ESC`), trả `Engine.time_scale = 1.0`.
- **Alternative Flows:**
  - *Alt 1 (Phím tắt Triển khai ngoài bản đồ):* Nhấn `1`, `2`, `3` khi đang quan sát 3D hoặc đang mở bản đồ đều Triển khai ngay đội tương ứng.
- **Postconditions:** Kế hoạch của đội được lưu vào `TeamPlan` và cập nhật trực quan trên bản đồ lẫn thế giới 3D.
- **Acceptance Criteria:**
  - `AC45.1`: Khi mở bản đồ trong ải, `Engine.time_scale` là `0.2`; khi đóng, `Engine.time_scale` trở về `1.0`.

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
  - *Alt 3 (Sau khi thua):* Hiển thị tỷ lệ phần trăm đòn đánh trúng Đầu / Hông / Đuôi và cho phép chơi lại ngay với quân số khôi phục như lúc vào ải.
- **Postconditions:** Trạng thái thắng/thua, sao, phần thưởng kho và cooldown hồi ải được cập nhật nhất quán.
- **Acceptance Criteria:**
  - `AC46.1`: Khi Đập gỗ còn `0 HP` và trôi qua `10` giây, bùn không còn làm chậm.
  - `AC46.2`: Khi Thợ rèn vào Bến thuyền còn sống và Tướng còn sống thì Thắng.
  - `AC46.3 (Thủ công)`: Người chơi thử có thể thắng ải bằng ít nhất 3 chiến thuật khác nhau tự phát sinh từ luật (Nhử đánh hông, Lẻn cứu qua rừng tre & đống xác, Phá đập rút nước, hoặc Săn cá chúa) mà không lập trình kịch bản riêng cho cách nào.
