# Game quân đội phiêu lưu: Vision và Đặc tả use case

Bản 2 · 22/12/2026. Gồm hai phần: **A. Vision** (làm gì, vì sao) và **B. Đặc tả use case** (làm chính xác thế nào). Khi hai phần khác nhau, làm theo phần B. Chỗ ghi **\[mới\]** là đề xuất bổ sung khi viết bản này, chưa được duyệt.

## A. Vision

### A1. Sản phẩm

Game một người chơi trên máy tính. Người chơi điều khiển một tướng, dẫn quân đi tự do trên bản đồ 3D, đánh quái, lấy vàng, về trại tuyển và nâng cấp quân, rồi hạ trùm.

**Mục tiêu bản 1:** hạ được trùm và kiểm chứng vòng chơi này có vui không.

**Vòng chơi:** ra khỏi trại → đánh bãi quái, mở rương → mang vàng tạm về trại → tuyển, nâng cấp → đi xa hơn → hạ trùm.

### A2. Trải nghiệm cần đạt

- Ra lệnh là quân phản ứng ngay, điều khiển sướng tay.
- Khắc chế đơn giản, dễ nhận ra: bộ binh khắc kỵ binh, kỵ binh khắc cung thủ, cung thủ khắc bộ binh.
- Rủi ro rõ ràng: vàng chưa mang về có thể mất.
- Người mới chơi đến lúc hạ trùm mà không cần giải thích.

### A3. Phạm vi bản 1

**Có:** 1 tướng, tối đa 30 lính thuộc 3 loại, 3 lệnh quân, 2 loại quái thường và 1 trùm, 1 bản đồ (trại, 3 bãi quái, hang trùm, 2 rương), tuyển và nâng cấp, lưu và tải.

**Chưa làm:** NPC dẫn quân, liên minh, trả thù, chiếm thành, xây công trình, dân làng giao nhiệm vụ, chơi online, bản điện thoại, kỹ năng riêng của trùm.

### A4. Công nghệ và yêu cầu chất lượng

- Godot 4 (ghim một phiên bản ổn định), GDScript có khai báo kiểu, test bằng GUT. Hình khối vuông, mô hình .glb.
- 30 lính và 30 quái cùng lúc đạt từ 60 FPS ở 1920×1080 trên máy phát triển. Ghi cấu hình máy vào repo.
- Lính đổi hành vi trong không quá 0,2 giây sau khi nhấn lệnh.
- Lõi luật chơi không phụ thuộc scene và có test. Toàn bộ test chạy bằng một lệnh, dưới 60 giây.
- Random trong lõi nhận seed, cùng seed cho cùng kết quả.
- File lưu có số phiên bản. File hỏng thì báo lỗi, không crash, không ghi đè.

### A5. Kế hoạch theo mốc

Mỗi mốc chỉ bắt đầu khi mốc trước đạt nghiệm thu và mọi test cũ vẫn pass. Chưa đặt ngày vì chưa biết thời gian mỗi tuần.

| Mốc | Nội dung | Use case | Nghiệm thu |
| --- | --- | --- | --- |
| M0 | Khung dự án | (mục B3) | Một test mẫu chạy từ dòng lệnh |
| M1 | Lõi chiến đấu | phần lõi của UC03, UC05 | Test đủ 9 cặp khắc chế và trường hợp biên |
| M2 | Tướng, camera, đánh thường | UC02, UC03 | Đi 8 hướng, không xuyên tường, đánh đúng tầm |
| M3 | Đội hình và lệnh quân | UC04, UC05 | 30 lính qua lối rộng 4 m, không ai kẹt quá 3 giây |
| M4 | Quái, trùm, kết thúc trận | UC06, UC07 | Trận thử 30 đấu 30 đạt FPS |
| M5 | Kinh tế, trại, màn hình trong trận | UC08–UC12, UC15 | Test thiếu vàng, đủ 30 lính, thua trận |
| M6 | Lưu, tải, menu, tạm dừng | UC13, UC01, UC16 | Tải lại đúng; file hỏng được xử lý |
| M7 | Bản đồ hoàn chỉnh, mô hình, âm thanh, thắng | UC14 | Người mới chơi đến hạ trùm không cần giải thích |

Chơi thử ngay sau M3 và M4. Nếu điều khiển quân chưa ổn thì sửa trước khi làm tiếp.

### A6. Quy trình với AI

1. Claude viết test cho đúng một mốc theo tài liệu này.
2. Một model khác rà spec và liệt kê chỗ mơ hồ.
3. Gemini viết code đến khi mọi test pass, không được sửa test.
4. Bạn đọc diff, chơi thử, commit.
5. Lỗi sửa hai, ba lần không xong thì chuyển Claude kèm log, test fail và diff.

## B. Đặc tả use case

### B1. Quy ước giao việc cho AI

- Mỗi lần giao **một use case**, kèm mục B1–B4.
- Chỉ sửa file ghi ở mục **File** của use case và file test tương ứng. Cần sửa chỗ khác thì dừng và hỏi.
- Mỗi mã AC có ít nhất một test tự động mang cùng mã. AC ghi (tay) thì kiểm tra bằng tay.
- Scene chỉ gọi lõi và nghe signal, không tự tính luật.
- Gặp chỗ đặc tả không nói đến thì dừng và hỏi, không tự đoán.

### B2. Quy tắc chung

**Chiến đấu**

- Sát thương = sát thương gốc × hệ số cấp × hệ số khắc, chỉ làm tròn một lần ở cuối (0,5 làm tròn lên). Máu tối đa = máu gốc × hệ số cấp.
- Hệ số cấp = 1 + 0,2 × (cấp − 1). Hệ số khắc = 1,5 khi bên đánh khắc bên bị đánh, còn lại 1,0. Áp dụng cả cho quái đánh lính. Tướng không thuộc hệ nào.
- **Tầm đánh** đo từ tâm người đánh đến mép thân mục tiêu. Mọi khoảng cách khác đo từ tâm đến tâm.
- **\[mới\]** Bán kính thân: tướng, lính, quái thường 0,4 m; trùm 1,5 m.
- Đánh được ngay khi mục tiêu vào tầm và đã hết hồi chiêu. Sát thương trừ ngay lúc đánh; mũi tên bay chỉ là hình ảnh.
- Máu ≤ 0 là gục: không đánh, không bị chọn làm mục tiêu, không cản đường.
- Lính đẩy nhẹ nhau để không chồng lên nhau và không bao giờ chặn đường tướng. **\[mới\]** Quái thì cản đường tướng.

**Trận đấu và trại**

- Đang giao chiến: có ít nhất một quái còn sống trong 20 m quanh tướng.
- Trận kết thúc khi không còn quái nào trong 20 m suốt 3 giây liên tục.
- Vùng trại: hình tròn bán kính 8 m. Quái không vào vùng này.

**Trạng thái ban đầu:** 100 vàng giữ, 0 vàng tạm, 5 bộ binh, 3 cung thủ, 0 kỵ binh, mọi loại cấp 1.

**Chỉ số** (nằm trong file cấu hình, không viết cứng)

| Đơn vị | Hệ | Máu | Sát thương | Nhịp (giây) | Tầm (m) | Tốc độ (m/s) | Giá / Vàng rơi |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Tướng | không | 300 | 25 | 0,8 | 2 | 6 | không |
| Bộ binh | Bộ | 100 | 10 | 1,0 | 1,5 | 5,5 | giá 50 |
| Cung thủ | Cung | 60 | 9 | 1,4 | 15 | 5,5 | giá 70 |
| Kỵ binh | Kỵ | 130 | 14 | 1,2 | 1,8 | 7 | giá 100 |
| Quái cận chiến | Bộ | 80 | 8 | 1,2 | 1,5 | 4 | rơi 10 |
| Quái đánh xa | Cung | 50 | 7 | 1,6 | 9 | 3,5 | rơi 15 |
| Trùm | Kỵ | 1500 | 30 | 1,5 | 3 | 3,5 | thưởng 500 |

Nâng cấp theo loại lính, tối đa cấp 3. Giá lên cấp 2 là 200 vàng, lên cấp 3 là 500 vàng.

| Địa điểm | Thành phần |
| --- | --- |
| Bãi 1 | 8 cận chiến |
| Bãi 2 | 10 cận chiến, 6 đánh xa |
| Bãi 3 | 14 cận chiến, 10 đánh xa |
| Hang trùm | 1 trùm, 6 cận chiến, 4 đánh xa |
| Rương 1, rương 2 | 100 vàng, 200 vàng |

### B3. M0: khung dự án

- Thư mục: `core/` (luật chơi), `scenes/` (general, soldiers, enemies, camp, map, ui), `config/`, `tests/unit/`, `tests/integration/`, `assets/`.
- File: `config/balance.json` chứa toàn bộ số ở B2; `CONVENTIONS.md` chép mục B1.
- Lệnh test: `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- **AC00.1:** Given dự án mới clone và đã cài Godot đúng phiên bản, When chạy lệnh test, Then test mẫu pass và lệnh trả mã thoát 0.

### B4. Giao diện lõi

| File trong core/ | Trách nhiệm và hàm chính |
| --- | --- |
| `combat_rules.gd` | `damage(base, level, attacker_type, target_type) -> int`, `max_hp(base, level) -> int`, `in_range(from, to, target_radius, attack_range) -> bool` |
| `unit_state.gd` | `id, type, level, hp, max_hp`; `take_damage(amount)`, `is_down()`, `restore()`; signal `downed(id)` |
| `army.gd` | `add_unit(type)`, `count(type)`, `total()`, `level_of(type)`, `upgrade(type)`, `restore_all()`; signal `army_changed` |
| `economy.gd` | `banked, pending`; `add_pending(n)`, `bank_pending()`, `lose_pending()`, `spend(n) -> bool`; signal `gold_changed(banked, pending)` |
| `battle_tracker.gd` | `update(delta, enemy_within_20m)`, `in_battle()`; signal `battle_ended` |
| `barracks.gd` | `recruit(type, economy, army) -> bool`, `upgrade(type, economy, army) -> bool` |
| `expedition.gd` | `open_chest(id)`, `return_to_camp()`, `general_down()`, `boss_killed()` |
| `save_data.gd` | `write(state, path) -> Error`, `read(path)` trả trạng thái hoặc lỗi |

`type` là một trong `NONE, INFANTRY, ARCHER, CAVALRY`.

### B5. Use case (xếp theo mốc)

Ngân sách hiệu năng chung: mục A4. Mã use case giữ như bản trước.

### UC02: Di chuyển tướng (M2)

- **Mục tiêu:** điều khiển tướng mượt trên bản đồ. **Không làm:** nhảy, lướt, xoay camera.
- **File:** `scenes/general/`, `scenes/map/`.
- **Giao diện:** node `General` (CharacterBody3D); hàm thuần `move_vector(input: Vector2) -> Vector3`; signal `moved(position, direction)`.
- **Luồng chính:** WASD đi theo hướng camera. Giữ chuột phải kéo để xoay góc nhìn 3D (yaw/pitch), cuộn chuột để thu phóng. Camera bám theo tướng.
- **Ngoại lệ:** hai phím vuông góc vẫn đi 6 m/s. Hai phím ngược nhau thì trục đó đứng yên. Gặp vật cản thì trượt dọc theo.
- **AC02.1:** Given bãi trống, When giữ W và D trong 1 giây, Then tướng đi 6 m, sai số 0,1 m.
- **AC02.2:** Given sát tường, When đi vào tường 3 giây, Then tướng không lọt qua.

### UC03: Tướng đánh thường (M1 lõi, M2 điều khiển)

- **Mục tiêu:** đánh một quái phía trước. **Không làm:** combo, kỹ năng, đánh lan.
- **File:** `core/combat_rules.gd`, `core/unit_state.gd`, `scenes/general/`.
- **Giao diện:** `pick_melee_target(origin, facing, candidates) -> int` (trả -1 nếu không có); signal `attacked(target_id, amount)`.
- **Luồng chính:** nhấn chuột trái, tướng quay về con trỏ và đánh tối đa một quái: con gần nhất trong tầm 2 m và trong góc 90 độ phía trước.
- **Ngoại lệ:** đang hồi chiêu 0,8 giây thì bỏ qua lần nhấn, không xếp hàng. Đánh hụt vẫn tính hồi chiêu. Hai quái cùng khoảng cách thì chọn mã nhỏ hơn.
- **AC03.1:** Given quái 80 máu, mép thân cách 1,5 m phía trước, When đánh một lần, Then còn 55 máu.
- **AC03.2:** Given mép thân cách 2,1 m, When đánh, Then quái không mất máu.
- **AC03.3:** Given vừa đánh được 0,5 giây, When nhấn lại, Then không có đòn mới.

### UC05: Lính chiến đấu (M1 lõi, M3 hành vi)

- **Mục tiêu:** lính tự chọn mục tiêu và đánh theo lệnh. **Không làm:** lính tự lùi, kỹ năng riêng, đạn trượt.
- **File:** `core/combat_rules.gd`, `core/unit_state.gd`, `core/army.gd`, `scenes/soldiers/`.
- **Giao diện:** `pick_target(soldier, command, general_pos, enemies) -> int`; signal `attacked(target_id, amount)`.
- **Luồng chính:** chọn mục tiêu theo lệnh, tiến vào tầm, đánh theo nhịp. Giữ mục tiêu đến khi nó gục, ra khỏi phạm vi của lệnh, hoặc lệnh đổi.
- **Ngoại lệ:** hai mục tiêu cùng khoảng cách thì chọn mã nhỏ hơn. Cung thủ bị áp sát vẫn bắn. Không chọn quái đang Quay về.
- **AC05.1:** Given bộ binh cấp 1 đánh quái hệ Kỵ, Then sát thương 15.
- **AC05.2:** Given cung thủ cấp 2 đánh quái hệ Bộ, Then sát thương 16.
- **AC05.3:** Given kỵ binh cấp 1 đánh quái hệ Bộ, Then sát thương 14.
- **AC05.4:** Given quái đánh xa đánh bộ binh, Then sát thương 11.
- **AC05.5:** Given đủ 9 cặp hệ đánh và bị đánh, Then chỉ Bộ→Kỵ, Kỵ→Cung, Cung→Bộ được nhân 1,5.

### UC04: Ra lệnh cho quân (M3)

- **Mục tiêu:** ba lệnh đổi hành vi toàn quân. **Không làm:** lệnh riêng từng loại, chọn từng lính.
- **File:** `scenes/soldiers/`, `scenes/general/`.
- **Giao diện:** `enum Command {ADVANCE, HOLD, RETREAT}`; signal `command_changed(command)`; `formation_slot(type, index, general_pos, heading) -> Vector3`.
- **Luồng chính:** phím 1 Tiến, 2 Thủ, 3 Rút, áp dụng cho mọi lính còn sống và hiện trên màn hình. Mặc định là Thủ.
  - **Tiến:** chọn quái cách tướng không quá 12 m (gần mình nhất). Khi đã khóa mục tiêu thì đánh đến khi mục tiêu gục hoặc người chơi đổi sang Thủ/Rút (không bỏ dở để chạy theo tướng). Không có mục tiêu thì theo tướng.
  - **Thủ:** giữ đội hình trong 6 m quanh tướng, chỉ đánh quái đã ở trong tầm mình. Lính cận chiến không đuổi theo.
  - **Rút:** chạy về đội hình và không đánh, vẫn nhận sát thương.
- **Đội hình:** bộ binh trước, kỵ binh hai cánh, cung thủ sau. Đội hình chỉ xoay theo hướng di chuyển; tướng quay để đánh thì không xoay.
- **Ngoại lệ:** **\[mới\]** lính kẹt là lính muốn đi nhưng dịch chuyển dưới 0,5 m trong 3 giây. Kẹt và cách tướng trên 15 m thì dịch chuyển về cạnh tướng.
- **AC04.1:** Given lính đang đánh, When nhấn 3, Then trong 0,2 giây mọi lính ngừng đánh và quay về.
- **AC04.2:** Given lệnh Thủ, quái cách bộ binh 5 m, Then bộ binh không rời đội hình.
- **AC04.3:** Given lệnh Tiến, quái duy nhất cách tướng 13 m, Then lính theo tướng.
- **AC04.4:** Given đội hình đang đứng yên, When tướng quay ra sau để đánh, Then vị trí đội hình không đổi.
- **AC04.5 (tay):** 30 lính theo tướng qua lối rộng 4 m, không ai kẹt quá 3 giây.

### UC06: Quái và trùm hành động (M4)

- **Mục tiêu:** quái canh bãi, đuổi, đánh, quay về. **Không làm:** tuần tra, kỹ năng trùm.
- **File:** `scenes/enemies/`, `tests/integration/`.
- **Giao diện:** `enum State {GUARD, CHASE, ATTACK, RETURN}`; node `Camp` quản lý một bãi; signal `enemy_down(id, gold)`.
- **Luồng chính:** đứng canh tại điểm gốc riêng. Tướng hoặc lính vào trong 10 m, hoặc một quái bị đánh trúng, thì cả bãi đuổi. Mỗi 0,5 giây chọn đơn vị gần nhất (tướng hoặc lính). Trong tầm thì đánh. Cách điểm gốc trên 30 m thì quay về.
- **Ngoại lệ:** đang quay về thì không đánh, không nhận sát thương, đến nơi thì đầy máu. Quái không vào vùng trại. Trùm theo cùng quy tắc; hang trùm tính là một bãi.
- **AC06.1:** Given tướng cách một quái 9,9 m, Then cả bãi chuyển sang Đuổi trong 0,5 giây.
- **AC06.2:** Given quái cách gốc 30,1 m, Then chuyển sang Quay về.
- **AC06.3:** Given cung thủ bắn trúng quái từ ngoài 10 m, Then cả bãi chuyển sang Đuổi.
- **AC06.4 (tay):** màn thử 30 lính đấu 30 quái đạt từ 60 FPS.

### UC07: Kết thúc trận (M4)

- **Mục tiêu:** hồi quân và đặt lại quái sau trận. **Không làm:** hồi máu trong lúc giao chiến.
- **File:** `core/battle_tracker.gd`, `core/army.gd`, `scenes/enemies/`, `scenes/soldiers/`.
- **Giao diện:** `BattleTracker.update()`, signal `battle_ended`.
- **Luồng chính:** đạt điều kiện kết thúc thì tướng và lính còn sống hồi đầy máu; lính đã gục biến mất và chỉ hồi lại khi tướng về trại. Quái còn sống hồi đầy máu và quay về.
- **Hiệu ứng:** nhân vật bước đi nhún nhẹ, vung kiếm khi đánh cận chiến, và bị đẩy lùi nhẹ khi trúng đòn.
- **Ngoại lệ:** quái vào lại trong 20 m khi chưa đủ 3 giây thì đếm lại từ đầu. Quái đã gục không sống lại cho đến khi tướng về trại.
- **AC07.1:** Given 3 lính gục, When không có quái trong 20 m đủ 3 giây, Then cả 3 sống lại đầy máu.
- **AC07.2:** Given mới qua 2,9 giây, Then chưa ai hồi.
- **AC07.3:** Given trùm còn 500 máu, When trận kết thúc, Then trùm có 1500 máu và quay về.

### UC08: Nhận vàng và mở rương (M5)

- **Mục tiêu:** cộng vàng tạm từ quái và rương. **Không làm:** vật phẩm, nhặt vàng dưới đất.
- **File:** `core/economy.gd`, `core/expedition.gd`, `scenes/map/`.
- **Giao diện:** `add_pending(n)`, `open_chest(id) -> bool`.
- **Luồng chính:** quái gục thì vàng cộng ngay vào vàng tạm. Tướng đến trong 2 m và nhấn E để mở rương.
- **Ngoại lệ:** rương đã mở không mở lại. Gục trước khi về trại thì rương mở trong chuyến đó đóng lại.
- **AC08.1:** Given vàng tạm 0, When hạ 1 quái cận chiến và 1 quái đánh xa, Then vàng tạm 25.
- **AC08.2:** Given mở rương 1 rồi gục, Then vàng tạm 0 và rương 1 mở lại được.

### UC09: Về trại (M5)

- **Mục tiêu:** chốt vàng và làm mới bản đồ. **Không làm:** dịch chuyển nhanh về trại.
- **File:** `core/expedition.gd`, `core/economy.gd`, `scenes/camp/`.
- **Giao diện:** `return_to_camp()`, signal `returned`.
- **Luồng chính:** tướng vào vùng trại khi không giao chiến thì vàng tạm cộng vào vàng giữ, rương đã mở được ghi vĩnh viễn, ba bãi thường sống lại, hang trùm sống lại đầy đủ nếu trùm chưa bị hạ, game tự lưu (từ M6).
- **Ngoại lệ:** đang giao chiến thì chờ trận kết thúc, tướng vẫn trong vùng mới xử lý. Chỉ chạy một lần cho mỗi lần đi vào. Bản đồ đặt mọi điểm gốc quái cách mép trại ít nhất 20 m.
- **AC09.1:** Given giữ 100, tạm 80, When về trại, Then giữ 180, tạm 0.
- **AC09.2:** Given đứng yên trong trại 10 giây, Then các bước về trại chỉ chạy một lần.

### UC10: Tuyển lính (M5)

- **Mục tiêu:** đổi vàng giữ lấy lính. **Không làm:** giải tán lính.
- **File:** `core/barracks.gd`, `core/army.gd`, `core/economy.gd`, `scenes/camp/`, `scenes/ui/`.
- **Giao diện:** `Barracks.recruit(type, economy, army) -> bool`.
- **Luồng chính:** ở trại nhấn B mở bảng doanh trại, chọn loại, trả vàng giữ, lính mới đầy máu xuất hiện cạnh tướng.
- **Ngoại lệ:** nút mờ khi thiếu vàng hoặc đủ 30 lính (tính cả lính gục). Rời vùng trại thì bảng đóng. **\[mới\]** Đang giao chiến thì không mở được bảng.
- **AC10.1:** Given giữ 100, When tuyển bộ binh, Then giữ 50 và thêm 1 bộ binh.
- **AC10.2:** Given giữ 49, Then không tuyển được bộ binh.
- **AC10.3:** Given 30 lính, giữ 1000, Then không tuyển thêm được.

### UC11: Nâng cấp lính (M5)

- **Mục tiêu:** tăng cấp một loại lính. **Không làm:** nâng cấp tướng.
- **File:** `core/barracks.gd`, `core/army.gd`, `scenes/ui/`.
- **Giao diện:** `Barracks.upgrade(type, economy, army) -> bool`.
- **Luồng chính:** trong bảng doanh trại, nâng cấp một loại; áp dụng cho lính đang có và lính tuyển sau, máu đầy.
- **Ngoại lệ:** nút mờ khi thiếu vàng giữ hoặc đã cấp 3. Được nâng loại chưa có lính nào.
- **AC11.1:** Given giữ 200, bộ binh cấp 1, When nâng cấp, Then giữ 0, cấp 2, máu tối đa 120, sát thương 12.
- **AC11.2:** Given cấp 3, Then không nâng được nữa.

### UC12: Tướng gục (M5)

- **Mục tiêu:** phạt thua trận và đưa về trại. **Không làm:** mất lính, mất vàng giữ.
- **File:** `core/expedition.gd`, `scenes/general/`, `scenes/ui/`.
- **Giao diện:** `general_down()`, signal `defeated`.
- **Luồng chính:** máu tướng ≤ 0 thì hiện thông báo thua 3 giây, xóa vàng tạm, đưa tướng và toàn quân về trại đầy máu, ba bãi thường và hang trùm đầy lại, game tự lưu (từ M6).
- **Ngoại lệ:** lính ngừng đánh ngay khi tướng gục. Tướng và trùm cùng gục trong một khung hình thì tính là thua.
- **AC12.1:** Given giữ 300, tạm 150, When tướng gục, Then giữ 300, tạm 0, số lính không đổi.

### UC15: Màn hình trong trận (M5)

- **Mục tiêu:** thấy đủ thông tin để quyết định. **Không làm:** bản đồ nhỏ.
- **File:** `scenes/ui/`.
- **Giao diện:** chỉ nghe `gold_changed`, `army_changed`, `command_changed` và máu tướng; không tự tính luật.
- **Luồng chính:** hiện máu tướng, vàng giữ, vàng tạm, số lính còn đứng trên tổng số theo loại, lệnh hiện tại. **\[mới\]** Thanh máu nhỏ trên đầu đơn vị đang bị thương.
- **Ngoại lệ:** giá trị đổi thì màn hình cập nhật ngay trong khung hình kế tiếp.
- **AC15.1:** Given vàng tạm 0, When hạ một quái cận chiến, Then màn hình hiện vàng tạm 10.
- **AC15.2:** Given lệnh Thủ, When nhấn 1, Then màn hình hiện Tiến.

### UC13: Lưu và tải (M6)

- **Mục tiêu:** giữ tiến trình an toàn. **Không làm:** nhiều ô lưu, lưu đám mây.
- **File:** `core/save_data.gd`, `core/expedition.gd`, `core/barracks.gd`.
- **Giao diện:** `write(state, path) -> Error`, `read(path)`.
- **Dữ liệu:** `user://save.json`:

```json
{"version": 1, "gold": 100,
 "units": {"infantry": {"count": 5, "level": 1},
           "archer": {"count": 3, "level": 1},
           "cavalry": {"count": 0, "level": 1}},
 "chests_opened": [], "boss_defeated": false}
```

- **Luồng chính:** tự lưu khi về trại, tuyển, nâng cấp, tướng gục, thắng game. Ghi ra file tạm rồi đổi tên đè lên file cũ.
- **Ngoại lệ:** file hỏng, thiếu trường, giá trị âm hoặc version lạ thì báo lỗi, giữ nguyên file, nút Tiếp tục mờ; chỉ ghi đè khi chọn Chơi mới và xác nhận. Thoát giữa chuyến thì mất vàng tạm và rương mở trong chuyến.
- **AC13.1:** Given lưu rồi tải, Then mọi trường giống hệt.
- **AC13.2:** Given file chứa chữ rác, When mở game, Then không crash, file không đổi.

### UC01: Bắt đầu hoặc tiếp tục game (M6)

- **Mục tiêu:** vào game đúng trạng thái. **Không làm:** màn cài đặt.
- **File:** `scenes/ui/`, `core/save_data.gd`.
- **Giao diện:** `new_game() -> state`, `continue_game() -> state`.
- **Luồng chính:** menu có Chơi mới, Tiếp tục, Thoát. Vào game, tướng và quân ở trại, mọi bãi đầy đủ (hang trùm trống nếu đã hạ trùm).
- **Ngoại lệ:** không có file lưu thì Tiếp tục mờ. Chơi mới khi đã có file thì hỏi xác nhận; Hủy thì không đổi gì. **\[mới\]** Xác nhận Chơi mới thì ghi file lưu ngay.
- **AC01.1:** Given không có file lưu, When chọn Chơi mới, Then trạng thái đúng bằng trạng thái ban đầu.
- **AC01.2:** Given file lưu 350 vàng, When chọn Tiếp tục, Then 350 vàng giữ, 0 vàng tạm.

### UC16: Tạm dừng (M6)

- **Mục tiêu:** dừng game an toàn. **Không làm:** đổi phím, chỉnh đồ họa.
- **File:** `scenes/ui/`.
- **Giao diện:** dùng `get_tree().paused`; signal `quit_to_menu`.
- **Luồng chính:** Esc mở bảng Tiếp tục, Về menu, Thoát. Khi dừng, mọi chuyển động và đồng hồ đều đứng.
- **Ngoại lệ:** nhấn Esc lần nữa thì chơi tiếp. **\[mới\]** Còn vàng tạm thì Về menu và Thoát phải hỏi xác nhận.
- **AC16.1:** Given đang đếm kết thúc trận được 2 giây, When dừng 10 giây rồi tiếp tục, Then còn 1 giây nữa mới hồi.

### UC14: Thắng game (M7)

- **Mục tiêu:** kết thúc bản 1. **Không làm:** đoạn phim, độ khó mới.
- **File:** `core/expedition.gd`, `scenes/ui/`, `scenes/map/`.
- **Giao diện:** `boss_killed()`, signal `victory`.
- **Luồng chính:** hạ trùm thì vàng tạm cùng 500 vàng thưởng vào thẳng vàng giữ (500 chỉ cộng một lần), rương đã mở được ghi vĩnh viễn, đặt `boss_defeated`, lưu, hiện màn chiến thắng với Chơi tiếp và Về menu.
- **Ngoại lệ:** **\[mới\]** Chơi tiếp đưa tướng và toàn quân về trại đầy máu. Đã thắng thì cả hang trùm để trống, ba bãi thường vẫn sống lại.
- **AC14.1:** Given giữ 100, tạm 50, When hạ trùm và tướng còn sống, Then giữ 650, tạm 0.
- **AC14.2 (tay):** người mới chơi từ đầu đến hạ trùm mà không cần giải thích.