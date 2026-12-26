# Đặc Tả Kỹ Thuật Triển Khai: Ải Đầm Lầy Cá Sấu (`swamp-implementation-spec.md`)

Tài liệu này cụ thể hóa [swamp.md](file:///home/ba-thi/Documents/Game/docs/scripts/swamp/swamp.md) thành kế hoạch triển khai theo từng giai đoạn, tích hợp trực tiếp vào kiến trúc hiện có của dự án (`core/`, `scenes/`, `config/balance.json`, `scenes/ui/strategic_map.gd`).

---

## 1. Kiến Trúc & Nguyên Tắc Tích Hợp

- **Lõi thuần GDScript (`core/`):** Không phụ thuộc scene tree, test được bằng GUT headless (`./run_tests_strict.sh`).
- **Tái sử dụng hệ thống hiện có:**
  - Chỉ số lính & công thức cơ bản: `config/balance.json` và `CombatRules` (`core/combat_rules.gd`).
  - Biên chế đội: `Squad` (`core/squad.gd`), giới hạn trong ải tối đa **3 đội** / **20 lính** (lấy từ quân số hiện có).
  - Bản đồ điều quân `[M]`: **Mở rộng trực tiếp** `StrategicMap` (`scenes/ui/strategic_map.gd`), không dựng bản đồ mới.
- **Tài nguyên 3D (`.glb`):**
  - Import các model đặc thù từ `public/swamp_models/` vào `assets/models/` (cá sấu thường, cá sấu chúa, thợ rèn, đập gỗ mục, đống xác thú, bến thuyền, bụi tre).
  - Tận dụng các model có sẵn trong `assets/models/` khi phù hợp (ví dụ: `bone_pile.glb`, `bridge_wood.glb`, `rock.glb`, `tree.glb`, `barrel.glb`).
- **Quy ước kiểm thử:** Mỗi giai đoạn đều có **Unit Test** (`tests/unit/`) và **End-to-End Test** (`tests/integration/`) chạy qua GUT để đảm bảo không vi phạm bất kỳ luật nào trong `swamp.md`.

---

## 2. Kế Hoạch Triển Khai Theo Giai Đoạn

### Giai đoạn 1: Địa Hình Đầm Lầy, Bùn & Rừng Tre (`UC41`)

#### Mục tiêu
Xây dựng bản đồ 80 × 80 m tâm `(0, 0)` với các vùng chức năng, luật giảm tốc độ trong bùn và luật che giấu trong rừng tre.

#### Thiết kế chi tiết
- **File lõi:** `core/swamp_terrain.gd` (`class_name SwampTerrain`, kế thừa `RefCounted`).
  - Định nghĩa vùng theo tọa độ `(x, z)`:
    - `DOCK` (Bến thuyền): `x ∈ [-10, 10], z ∈ [30, 40]`
    - `MUD` (Đầm bùn): `x ∈ [-20, 15], z ∈ [-20, 20]` (trở thành `DRY` sau khi đập vỡ 10 giây)
    - `BAMBOO` (Rừng tre): `x ∈ [-40, -22], z ∈ [-30, 30]`
    - `ROCKS` (Bãi đá): `x ∈ [18, 34], z ∈ [-8, 16]`
    - `MOUND` (Gò thợ rèn): tâm `(0, -32)`, bán kính `6 m`
    - `DAM` (Đập gỗ mục): `(30, -28)`
    - `CARCASS` (Đống xác thú): `(-21, 0)`, điểm mồi `(-10, 10)`
  - `get_zone(pos: Vector3, mud_drained: bool) -> int`
  - `speed_multiplier(unit_type: int, pos: Vector3, mud_drained: bool) -> float`:
    - Trong `MUD` (chưa cạn): `CAVALRY` × `0.4`, các đơn vị khác (kể cả Thợ rèn, Tướng) × `0.5`.
    - Cá sấu tính tốc độ riêng theo bảng bùn/khô (`4.0 / 2.5` cho thường; `3.5 / 2.0` cho chúa).
  - `is_concealed_in_bamboo(pos: Vector3, last_attack_age_s: float) -> bool`:
    - Trả về `true` nếu ở trong `BAMBOO` và `last_attack_age_s >= 3.0`.
- **Scene:** `scenes/stages/swamp/swamp_map.tscn` + `swamp_map.gd` dựng mặt đất, bến thuyền, bụi tre, bãi đá, gò đất.

#### Kiểm thử Giai đoạn 1
- **Unit Test (`tests/unit/test_m41_swamp_terrain.gd`):**
  - `AC41.1`: Kỵ binh (`speed = 7.0`) trong bùn → `2.8 m/s`.
  - `AC41.2`: Bộ binh (`speed = 5.5`) trong bùn → `2.75 m/s`.
  - `AC41.3`: Đơn vị trong rừng tre chưa đánh (hoặc đánh > 3s trước) → `is_concealed_in_bamboo == true`.
  - Kiểm tra biên các vùng (`DOCK`, `MUD`, `BAMBOO`, `MOUND`) và trạng thái `mud_drained = true`.
- **E2E Test (`tests/integration/test_e2e_swamp_phase1.gd`):**
  - Spawn Tướng + Bộ binh + Kỵ binh di chuyển từ Bến thuyền vào Đầm bùn và Rừng tre; xác nhận vận tốc thực tế trên scene giảm đúng hệ số và khôi phục khi ra đất khô.

---

### Giai đoạn 2: Giáp Theo Hướng Cá Sấu (`UC42`)

#### Mục tiêu
Áp dụng hệ số giáp theo góc tấn công θ vào `CombatRules` cho cả cận chiến và cung thủ.

#### Thiết kế chi tiết
- **File lõi:** `core/combat_rules.gd`
  - Thêm hàm `directional_armor_multiplier(attacker_pos: Vector3, target_pos: Vector3, target_facing: Vector3) -> float`:
    - Tính góc `θ` (độ) giữa `target_facing` (phẳng XZ) và vector `(attacker_pos - target_pos)` (phẳng XZ).
    - `θ <= 60.0` → `0.2` (Đầu)
    - `60.0 < θ <= 135.0` → `1.0` (Hông)
    - `θ > 135.0` → `1.25` (Đuôi)
  - Thêm hàm `damage_with_direction(base: int, level: int, attacker_type: int, target_type: int, weapon: int, dir_mult: float) -> int`:
    - Tính `raw = float(base) * level_multiplier(level) * w_mult * counter_multiplier(...) * dir_mult`
    - Làm tròn một lần ở cuối (`int(floor(raw + 0.5))`), tối thiểu `1`.
    - Cá sấu mang `UnitType.NONE` nên `counter_multiplier` luôn là `1.0`.

#### Kiểm thử Giai đoạn 2
- **Unit Test (`tests/unit/test_m42_directional_armor.gd`):**
  - `AC42.1`: Bộ binh cấp 1 (`base = 10`) đánh đầu (`θ = 0°`) → `2`.
  - `AC42.2`: Bộ binh cấp 1 đánh hông (`θ = 90°`) → `10`.
  - `AC42.3`: Kỵ binh cấp 1 (`base = 14`) đánh đuôi (`θ = 180°`) → `18` (`17.5` làm tròn lên).
  - `AC42.4`: Kiểm tra biên `θ = 60°` → Đầu (`0.2`); `θ = 135°` → Hông (`1.0`).
  - Kiểm tra tối thiểu `1` sát thương.
- **E2E Test (`tests/integration/test_e2e_swamp_phase2.gd`):**
  - Đặt 1 Cá sấu giả lập quay mặt hướng Bắc `(0, 0, -1)`, cho Bộ binh và Cung thủ bắn/chém từ phía trước, hông và sau lưng; xác nhận HP trừ đúng theo `AC42.1`–`AC42.3`.

---

### Giai đoạn 3: Kế Hoạch Đội, Trạng Thái & Hành Động (`UC44`)

#### Mục tiêu
Xây dựng bộ máy trạng thái kế hoạch cho từng đội (`CHUA_CO_LENH`, `DANG_DEN`, `SAN_SANG`, `DANG_THI_HANH`, `XONG`, `TAN_RA`) và 3 hành động (`TAN_CONG`, `BO_TRI`, `NHU`).

#### Thiết kế chi tiết
- **File lõi:** `core/team_plan.gd` (`class_name TeamPlan`, kế thừa `RefCounted`) + liên kết `Squad` (`core/squad.gd`).
  - `enum ActionType { TAN_CONG, BO_TRI, NHU }`
  - `enum PlanState { CHUA_CO_LENH, DANG_DEN, SAN_SANG, DANG_THI_HANH, XONG, TAN_RA }`
  - Dữ liệu kế hoạch: `wait_point: Variant` (Vector3 hoặc null), `waypoints: Array[Vector3]`, `action_type: int`, `target_id: int`, `target_pos: Vector3`, `lure_dir: Vector3`, `lure_max_dist: float = 25.0`.
  - Logic chuyển trạng thái:
    - Vào trận: có `wait_point` → `DANG_DEN`; không có → `SAN_SANG`.
    - Ở `DANG_DEN` / `SAN_SANG`: không chủ động đánh, chỉ tự vệ khi bị đánh.
    - Nhấn Triển khai (`1`, `2`, `3`): chuyển ngay sang `DANG_THI_HANH` (trong ≤ 0.2s), bỏ qua `wait_point` nếu đang `DANG_DEN`.
    - Hành vi `NHU`:
      1. Đứng tại `wait_point`.
      2. Cá sấu vào trong `8 m` → chạy theo `lure_dir` tối đa `25 m`.
      3. Con đuổi gần nhất cách `> 8 m` → dừng đợi.
      4. Không còn con nào đuổi hoặc đến cuối đường → dừng / quay lại đánh → `XONG`.
  - Quy tắc lệnh trong ải: không dùng `ADVANCE` (Tiến) và `HOLD` (Thủ); vẫn hỗ trợ `RETREAT` (Rút).

#### Kiểm thử Giai đoạn 3
- **Unit Test (`tests/unit/test_m44_team_plan.gd`):**
  - `AC44.1`: Đội `SAN_SANG` với `TAN_CONG` khi chưa Triển khai → không tự tấn công.
  - `AC44.2`: Nhấn phím Triển khai → chuyển sang `DANG_THI_HANH` trong ≤ 0.2s.
  - `AC44.3`: Đội `NHU` đang chạy, con đuổi gần nhất cách `9 m` → dừng đợi.
  - Kiểm tra đổi kế hoạch giữa trận (cần Triển khai lại) và chuyển `TAN_RA` khi quân số về 0.
- **E2E Test (`tests/integration/test_e2e_swamp_phase3.gd`):**
  - Cho 1 đội thực hiện trọn vẹn vòng đời `DANG_DEN` → `SAN_SANG` → Triển khai `NHU` → chạy khi cá sấu áp sát `< 8 m` → dừng khi cách `> 8 m` → `XONG`.

---

### Giai đoạn 4: AI Cá Sấu Thường & Cá Sấu Chúa (`UC43`)

#### Mục tiêu
Triển khai hành vi phát hiện, bầy đàn, giữ mục tiêu 3 giây, xoay theo tốc độ góc, quay về khi quá 35 m và cơ chế ngủ/thức của Cá sấu chúa.

#### Thiết kế chi tiết
- **File lõi:** `core/crocodile_ai.gd` (`class_name CrocodileAI`).
- **Scene:** `scenes/enemies/crocodile/crocodile.tscn` + `crocodile.gd`.
- Thông số theo `swamp.md`:
  - Cá sấu thường (8 con: nhóm A quanh `(-16, 0)`, nhóm B quanh `(4, 4)`): `200 HP`, `20 dmg / 2.0 s`, tầm `1.8 m`, bán kính `0.8 m`, tốc độ `4.0 / 2.5 m/s`, xoay `60°/s`.
  - Cá sấu chúa (1 con tại `(6, -27)`): `800 HP`, `40 dmg / 2.5 s`, tầm `2.5 m`, bán kính `1.5 m`, tốc độ `3.5 / 2.0 m/s`, xoay `45°/s`.
- Luật AI:
  - Phát hiện trong `10 m` (trong rừng tre: `< 3 m` hoặc vừa đánh trong `3 s` gần nhất).
  - Một con phát hiện hoặc bị đánh → cả nhóm cùng đuổi.
  - Giữ mục tiêu tối thiểu `3.0 s` (trừ khi mục tiêu gục).
  - Cách vị trí gốc `> 35 m` → quay về, không hồi máu; bị đánh trong phạm vi `35 m` → đuổi lại.
  - Cá sấu chúa: ngủ đến khi có đơn vị trong `5 m`, bị đánh, hoặc đập vỡ; đã thức không ngủ lại.

#### Kiểm thử Giai đoạn 4
- **Unit Test (`tests/unit/test_m43_crocodile_ai.gd`):**
  - `AC43.1`: Đang giữ mục tiêu được `2 s`, có đơn vị khác gần hơn → chưa đổi mục tiêu.
  - `AC43.2`: Cách gốc `35.1 m` → chuyển trạng thái quay về và giữ nguyên máu.
  - Kiểm tra đồng bộ nhóm A/B khi 1 con bị đánh, và điều kiện thức của Cá sấu chúa.
- **E2E Test (`tests/integration/test_e2e_swamp_phase4.gd`):**
  - Đặt nhóm A trên scene, cho 1 lính tiến vào `10 m` → cả 4 con cùng đuổi, xoay hướng theo `60°/s`, giữ mục tiêu `3 s`, và quay về khi kéo ra ngoài `35 m`.

---

### Giai đoạn 5: Nâng Cấp Bản Đồ Chiến Lược `[M]` (`UC45`)

#### Mục tiêu
Nâng cấp `StrategicMap` (`scenes/ui/strategic_map.gd`) để hỗ trợ điều quân trong ải Đầm Lầy mà **không tạo bản đồ mới**.

#### Thiết kế chi tiết
- **File sửa:** `scenes/ui/strategic_map.gd`
- **Giữ nguyên:** 2 chế độ sẵn có trên bản đồ chính (`POINT_GUARD` - chấm 1 điểm, `LINE_FORMATION` - vẽ 1 đường dàn trận).
- **Mở rộng cho chế độ ải (`swamp_mode: bool`):**
  - Khi mở `[M]` trong ải: đặt `Engine.time_scale = 0.2`, giữ nguyên tốc độ camera/UI (`process_mode = PROCESS_MODE_ALWAYS`). Khi đóng: trả `Engine.time_scale = 1.0`.
  - Khi chọn 1 Đội ở cột trái, hiển thị 3 nút hành động của `swamp.md`:
    1. **`TAN_CONG`:** Click chọn mục tiêu trên bản đồ (Cá sấu, Đập gỗ, Đống xác thú).
    2. **`BO_TRI`:** Click chọn 1 điểm trên bản đồ để giữ vị trí.
    3. **`NHU`:** Click chọn điểm chờ, sau đó **bấm và kéo** để vẽ mũi tên hướng chạy (giới hạn hiển thị tối đa `25 m`).
  - Vẽ trên bản đồ: vị trí 3 nhóm cá sấu (hoặc bóng mờ vị trí thấy lần cuối ngoài tầm nhìn `12 m`), Thợ rèn, Đập gỗ, Đống xác thú, đường đi và mũi tên `NHU`.
  - Phím `1`, `2`, `3`: Triển khai đội tương ứng ngay lập tức.

#### Kiểm thử Giai đoạn 5
- **Unit Test (`tests/unit/test_m45_strategic_map_swamp.gd`):**
  - `AC45.1`: Mở bản đồ trong `swamp_mode` → `Engine.time_scale == 0.2`; đóng → `1.0`.
  - Kiểm tra chọn đội + chọn `TAN_CONG` / `BO_TRI` / `NHU` tạo đúng `TeamPlan` tương ứng.
- **E2E Test (`tests/integration/test_e2e_swamp_phase5.gd`):**
  - Mở `StrategicMap`, chọn Đội 1 đặt `NHU` (điểm + hướng kéo), Đội 2 đặt `BO_TRI`, đóng bản đồ, nhấn phím `1` và `2` để Triển khai và xác nhận đội di chuyển đúng trên scene.

---

### Giai đoạn 6: Đập Gỗ, Đống Xác, Hộ Tống, Thắng/Thua & Thưởng (`UC46`)

#### Mục tiêu
Hoàn thiện các vật thể tương tác, hộ tống Thợ rèn, điều kiện thắng/thua, sao, thống kê sau thua và phần thưởng.

#### Thiết kế chi tiết
- **File lõi:** `core/swamp_stage_state.gd` (`class_name SwampStageState`).
- **Scene:** `scenes/stages/swamp/swamp_stage.tscn` + `swamp_stage.gd`.
- Cơ chế:
  - **Đập gỗ mục `(30, -28)`:** `150 HP`, không giáp hướng. Vỡ → Cá sấu chúa thức và đuổi đội vừa phá; sau `10 s` đầm bùn thành đất khô.
  - **Đống xác thú `(-21, 0)`:** Đơn vị đứng cách `≤ 3 m` trong `3 s` liên tục → khuấy đổ (1 lần). Mọi cá sấu thường còn sống, không đang đuổi, trong `40 m` đi tới `(-10, 10)` ăn `60 s` (tầm phát hiện giảm còn `3 m`, bị đánh thì bỏ ăn).
  - **Thợ rèn `(0, -32)`:** `60 HP`, tốc độ `3 m/s` (bùn `1.5 m/s`). Đứng yên đến khi có quân ta trong `4 m` → đi theo đội đó; đội dẫn đường gục hết → đứng yên chờ. Cá sấu được chọn Thợ rèn làm mục tiêu.
  - **Thắng / Thua:**
    - Thắng: Thợ rèn vào Bến thuyền (`x ∈ [-10, 10], z ∈ [30, 40]`) và còn sống, Tướng còn sống.
    - Thua: Thợ rèn gục hoặc Tướng gục (cùng khung hình với thắng thì tính thua).
  - **Thưởng & Hồi ải:** 10 thỏi sắt vào thẳng kho; tính 3 sao; mở khóa từ đầu, có cooldown hồi ải sau khi hoàn thành; thua thì hiện tỷ lệ đánh trúng đầu/hông/đuôi và cho chơi lại ngay với quân số khôi phục như lúc vào ải.

#### Kiểm thử Giai đoạn 6
- **Unit Test (`tests/unit/test_m46_swamp_stage_state.gd`):**
  - `AC46.1`: Đập về `0 HP` → sau `10 s` `mud_drained == true`.
  - `AC46.2`: Thợ rèn vào bến còn sống, Tướng còn sống → `VICTORY`.
  - Kiểm tra trường hợp cùng khung hình thắng & thua → `DEFEAT`.
  - Kiểm tra đống xác thú (3s khuấy, 60s ăn, bị đánh bỏ ăn) và tính 3 sao.
- **E2E Test (`tests/integration/test_e2e_swamp_full_flow.gd`):**
  - Chạy kịch bản đầy đủ từ Trinh sát → Lập kế hoạch trên `StrategicMap` → Phá đập / Khuấy xác → Hộ tống Thợ rèn về Bến thuyền → Nhận 10 thỏi sắt và kích hoạt cooldown hồi ải.
  - **Nghiệm thu tay (`AC46.3`):** Chơi thử thắng ải bằng ít nhất 3 cách khác nhau (Nhử đánh hông, Lẻn cứu, Phá đập).
