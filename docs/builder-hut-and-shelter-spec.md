# Đặc tả Trại Công Binh & Hầm Trú Ẩn Dân Thường (`builder-hut-and-shelter-spec.md`)

Tài liệu này đặc tả chi tiết hệ thống **Trại Công Binh (`builder_hut`)** làm nơi túc trực cho Thợ xây và **Hầm Trú Ẩn (`shelter`)** làm nơi sơ tán toàn bộ nhân vật phi chiến đấu (Tiều phu, Thợ mỏ, Thợ xưởng, Thợ xây) khi thành trì bị quái vật tập kích.

---

## 1. Mục tiêu Gameplay

1. **Xóa cảm giác "thợ đứng bơ vơ trước Nhà chính":** Thợ xây có doanh trại riêng (**Trại Công Binh**). Xây nhiều trại ở các góc thành giúp chia đều đội ngũ Thợ xây trực chiến sát các tuyến tường thành, đồng thời nhận buff tăng tốc độ sửa chữa theo cấp trại.
2. **Tạo nhịp sống thời bình – thời chiến chân thực:** Khi chuông báo động vang lên, toàn bộ dân thường hối hả bỏ việc chạy vào **Hầm Trú Ẩn**. Khi sạch bóng quái, cửa hầm mở ra và dân ùa trở lại rừng, mỏ, xưởng làm việc.
3. **Áp lực quy hoạch sức chứa Hầm Trú Ẩn:** Nếu không xây Hầm hoặc sức chứa Hầm nhỏ hơn tổng số thợ trong thành, số dân dôi ra bên ngoài sẽ bị quái truy sát — có thể dẫn đến **1–2 người thợ bị đánh chết vĩnh viễn** mỗi đợt công thành (phải tốn Vàng thuê lại) và số còn lại bị trọng thương làm tê liệt kinh tế tạm thời.

*(Phạm vi giai đoạn này: Nâng cấp Trại Công Binh chỉ cộng chỉ số, không sinh thêm mô hình phụ như kệ đồ/xe cút kít; Hầm Trú Ẩn thuần túy bảo vệ dân, chưa làm cơ chế bắn trả từ lỗ châu mai).*

---

## 2. Thông số 2 Công trình Mới

Cả hai công trình được đặt trên lưới thành trì (`BaseGrid` `20×20`, `1 ô = 2.0 m`), mua trong **Cửa hàng `[B]` → tab Thành trì**, hỗ trợ đầy đủ **Xoay / Di chuyển / Nâng cấp / Phá dỡ hoàn 50%** ở Chế độ Chỉnh sửa và có va chạm chặn quái tập kích như các công trình khác.

### 2.1. Trại Công Binh (`builder_hut`)
- **Kích thước lưới:** `2×2` ô (`4.0 × 4.0 m`, mô hình `~3.9 × 3.6 × 3.9 m`).
- **Tương thích hoàn toàn với file save hiện tại:** Giữ nguyên **100%** số lượng Thợ xây người chơi đã thuê sẵn (ví dụ 12 Thợ xây hiện có).
- **Cấp độ & Chỉ số:**

| Cấp | Yêu cầu Nhà chính | Chi phí xây / nâng cấp | Máu tối đa (`max_hp`) | Buff Tốc độ Sửa chữa | Giảm Vật liệu Sửa chữa |
| :---: | :---: | :--- | :---: | :---: | :---: |
| **Cấp 1** | Cấp 1 | `50 Gỗ + 30 Đá` | `800` | **`+15%`** | **`-10%`** |
| **Cấp 2** | Cấp 2 | `40 Ván gỗ + 30 Đá khối + 100 Vàng` | `1100` | **`+30%`** | **`-15%`** |
| **Cấp 3** | Cấp 3 | `60 Ván gỗ + 50 Đá khối + 25 Thỏi sắt + 250 Vàng` | `1500` | **`+45%`** | **`-20%`** |

- **Quy tắc cộng Buff & Phân bổ Trạm nghỉ:**
  - **Buff chỉ số** tính theo **cấp cao nhất** trong số các Trại Công Binh đang nguyên vẹn (`ruined == false`) trong thành (không cộng dồn vô hạn nếu xây 10 trại Cấp 1, tránh phá cân bằng). Nếu mọi Trại Công Binh đều bị đập đổ nát (`ruined == true`), buff tạm về `+0%` cho tới khi sửa lại.
  - **Chia vùng túc trực thông minh:** Nếu trong thành có $K \ge 1$ Trại Công Binh nguyên vẹn, đội Thợ xây rảnh việc sẽ tự động chia đều (`builder_index % K`) về đứng nghỉ thành hàng ngay ngắn trước sân của $K$ trại đó. Nếu chưa xây Trại Công Binh nào ($K = 0$), thợ xây vẫn đứng nghỉ tại sân trước Nhà chính như cũ.

---

### 2.2. Hầm Trú Ẩn Lớn (`shelter`)
- **Kích thước lưới:** `4×4` ô (`8.0 × 8.0 m`, mô hình `~7.8 × 4.6 × 7.8 m` — công trình kiên cố, bề thế bậc nhất trong thành).
- **Cấp độ, Độ bền & Sức chứa dân thường:**

| Cấp | Yêu cầu Nhà chính | Chi phí xây / nâng cấp | Máu tối đa (`max_hp`) | Sức chứa Trú ẩn (`capacity`) |
| :---: | :---: | :--- | :---: | :---: |
| **Cấp 1** | Cấp 1 | `80 Gỗ + 60 Đá` | `2000` | **`12 dân`** |
| **Cấp 2** | Cấp 2 | `60 Ván gỗ + 60 Đá khối + 150 Vàng` | `2800` | **`24 dân`** |
| **Cấp 3** | Cấp 3 | `90 Ván gỗ + 100 Đá khối + 40 Thỏi sắt + 350 Vàng` | `3800` | **`40 dân`** |

- **Cộng dồn sức chứa:** Nếu thành rất đông thợ, người chơi có thể nâng cấp Hầm lên Cấp 2–3 hoặc xây thêm Hầm thứ 2 (tổng sức chứa bằng tổng `capacity` của tất cả Hầm Trú Ẩn đang nguyên vẹn `ruined == false`).

---

## 3. Logic Sơ Tán, Trú Ẩn & Thương Vong Dân Thường

### 3.1. Danh sách nhân vật thuộc diện Trú ẩn (Dân thường phi chiến đấu)
Tổng dân số lao động (`total_civilians`) bao gồm 4 nhóm:
1. **Tiều phu (`woodcutter`):** đang chặt cây ngoài rừng hoặc vác gỗ về Xưởng cưa.
2. **Thợ mỏ (`miner`):** đang đào Đá / Quặng sắt ngoài mỏ hoặc vác về Xưởng đá.
3. **Thợ xưởng (`carpenter`, `stonemason`, `smelter_worker`):** đang đứng chế biến tại Xưởng cưa, Xưởng đá, Lò luyện.
4. **Thợ xây (`builder`):** lực lượng công binh (có quy tắc ra/vào hầm linh hoạt ở Mục 3.4).

*(Đồn Trưởng, Phó chỉ huy và toàn bộ Bộ binh / Cung thủ / Kỵ binh là quân chiến đấu nên KHÔNG bao giờ chui vào Hầm Trú Ẩn).*

---

### 3.2. Điều kiện Kích hoạt & Tắt Báo Động Trú Ẩn
Trạng thái `evacuation_active: bool` bật khi **một trong hai** điều kiện sau xảy ra:
1. **Báo động Tự động:**
   - Đợt tập kích bước vào `20 giây` đếm ngược cuối cùng (`RaidDirector.state == WARNING` và `countdown <= 20.0`) — giúp Tiều phu/Thợ mỏ đang ở xa ngoài rừng có 20 giây chạy về thành trước khi quái xuất hiện!
   - Hoặc đang trong đợt tập kích (`RaidDirector.state == ACTIVE`).
   - Hoặc phát hiện có quái vật bất kỳ lọt vào bán kính `60 m` quanh tâm thành `CAMP_CENTER`.
2. **Chuông Trú Ẩn Thủ công (`Phím [V]` hoặc nút `🔔 Trú ẩn [V]` trên HUD):**
   - Người chơi có thể chủ động bấm rung chuông gọi toàn bộ dân vào hầm bất cứ lúc nào. Bấm `[V]` lần nữa để tắt chuông thủ công.

Khi `evacuation_active` chuyển từ `true → false` (quái tập kích đã bị diệt sạch **và** người chơi không bật khóa chuông thủ công): phát hiệu ứng tù và giải giới, mở cửa tất cả Hầm Trú Ẩn.

---

### 3.3. Luồng Di chuyển Sơ tán & Chui vào Hầm
1. **Chọn Hầm thông minh:**
   - Mỗi người thợ tìm **Hầm Trú Ẩn nguyên vẹn gần nhất còn chỗ trống** (`occupied + reserved < capacity`).
   - Ngay khi chọn được Hầm, hệ thống giữ chỗ tạm (`reserved`) để tránh 30 người cùng chạy dồn vào 1 Hầm Cấp 1 (12 chỗ) trong khi Hầm thứ 2 đang trống.
2. **Chạy nước rút & Bảo toàn hàng đang vác:**
   - Khi chạy sơ tán, tốc độ di chuyển của thợ tăng **`+35%`** (`4.5 → 6.1 m/s`), đi theo đường tìm lối `WorkerAI.find_terrain_path` để không kẹt bậc địa hình.
   - Khi chạy cách tâm Hầm `≤ 3.6 m` (chạm cửa hầm):
     - Nếu Tiều phu / Thợ mỏ đang cầm sẵn tài nguyên trên tay (`carry > 0`), số tài nguyên đó được **cất thẳng vào kho `Stockpile`** trước khi vào hầm.
     - Nhân vật chuyển sang trạng thái `SHELTERED`: ẩn model (`visible = false`), miễn nhiễm 100% sát thương, cộng `+1` vào số người trong Hầm.
3. **Nhãn hiển thị trực quan trên nóc Hầm & trên HUD:**
   - Trên nóc mỗi Hầm Trú Ẩn hiện `Label3D` nổi rõ ràng khi có người hoặc khi đang báo động:  
     `🏠 Hầm Trú Ẩn: 12 / 12 (ĐẦY)` (màu Vàng/Đỏ khi đầy, màu Xanh lá khi còn chỗ).
   - Trên thẻ trạng thái góc phải (`TacticalHUD`), hiển thị dòng gọn:  
     `👷 Dân & Thợ: 33 • 🏠 Trú ẩn: 24/24 (⚠️ 9 người ngoài hầm!)`.

---

### 3.4. Quy tắc Công Binh riêng cho Thợ Xây (`builder`)
Thợ xây không trốn cố định từ đầu đến cuối trận như Tiều phu, mà hoạt động đúng chất **Công binh giữ thành**:
- Khi đang có báo động (`evacuation_active == true`):
  - Những Thợ xây **đang được giao sửa công trình** (công trình hỏng nằm ở vùng an toàn cách quái `> 20 m` và kho đủ vật liệu): nếu đang ở trong Hầm sẽ **tự bước ra khỏi Hầm**, chạy ra sửa công trình đó cho tới khi xong.
  - Những Thợ xây **chưa có việc sửa** (hoặc vùng tường hỏng đang có quái áp sát `≤ 20 m`, hoặc kho hết vật liệu): lập tức **chạy vào Hầm Trú Ẩn** (nếu Hầm còn chỗ; ưu tiên nhường chỗ cho Tiều phu/Thợ mỏ/Thợ xưởng trước, còn dư chỗ mới vào, hết chỗ thì rút về đứng sát Trại Công Binh / Nhà chính).

---

### 3.5. Khi Hầm Quá Tải / Không Có Hầm / Hầm Bị Đập Sập (`1–2 Dân Chết Thật`)
1. **Dân bị kẹt ngoài Hầm (`EXPOSED`):**
   - Nếu không có Hầm nào hoặc tất cả Hầm đã đầy `100%` sức chứa, số thợ dư ra sẽ chạy về núp tạm phía sau Nhà chính (hoặc đang trên đường từ rừng chạy về chưa tới kịp).
   - Nếu một Hầm Trú Ẩn đang chứa dân bị quái đập về **`0 HP` (`ruined = true`)**: toàn bộ dân đang trốn trong Hầm đó bị **bật tung ra ngoài** quanh chân hầm và phải chạy tìm Hầm khác (hoặc chạy về Nhà chính).
2. **Quái tấn công Dân phơi mình bên ngoài:**
   - Mỗi người thợ bên ngoài Hầm có máu thực tế:
     - Tiều phu / Thợ mỏ / Thợ xưởng: **`80 HP`**
     - Thợ xây (mặc giáp da, đội mũ sắt): **`110 HP`**
   - Trong `Enemy.step_raid`: quái vật vẫn ưu tiên đánh **Lính chặn đường và Tường/Công trình chắn mặt** trước, nhưng nếu có người thợ phơi mình trong tầm **`≤ 6.5 m`** gần hơn lính, quái sẽ lao vào chém người thợ đó!
3. **Cơ chế Tử trận Vĩnh viễn (Giới hạn `1–2` dân/đợt) & Trọng thương:**
   - Để tạo tổn thất thật sự đúng yêu cầu mà không làm "bay màu" sạch cả 30 người thợ trong một tai nạn vỡ tường:
   - Hệ thống đếm `raid_permanent_worker_deaths` (reset về `0` ở đầu mỗi đợt tập kích), với ngưỡng cấu hình `max_permanent_deaths_per_raid = 2`:
     - **Từ người thứ 1 đến người thứ 2 bị quái đánh về `0 HP`** (áp dụng cho Tiều phu, Thợ mỏ, Thợ xây — những thợ thuê bằng Vàng):
       - **Tử trận vĩnh viễn:** Ngã xuống đất `2.0 giây` rồi biến mất, trừ vĩnh viễn khỏi danh sách `_woodcutters` / `_miners` / `_builders` và tự cập nhật vào file save.
       - Hiện cảnh báo nổi bật trên HUD: `💀 1 Tiều phu đã thiệt mạng vì không có chỗ trong Hầm Trú Ẩn!` (người chơi sẽ phải vào Cửa hàng bỏ Vàng thuê lại sau trận).
     - **Từ người thứ 3 trở đi bị đánh về `0 HP` trong cùng đợt** (hoặc là Thợ xưởng cố định của Xưởng cưa/đá/luyện):
       - Rơi vào trạng thái **Trọng thương (`WOUNDED`)**: nằm bất tỉnh, ngừng toàn bộ công việc và chỉ hồi phục dậy làm tiếp sau **`45 giây`** kể từ lúc đợt tập kích kết thúc.

---

### 3.6. Giải Giới Khi Bình Yên Trở Lại
Ngay khi đợt tấn công kết thúc (`_conclude_active_raid`) hoặc tắt chuông thủ công:
1. Toàn bộ dân đang `SHELTERED` bước ra quanh cửa Hầm theo vòng cung (không đè lên nhau), bật `visible = true`.
2. Tiều phu tự tỏa đi chặt cây, Thợ mỏ tự đi đào đá/quặng, Thợ xưởng quay về đứng trước cửa Xưởng tiếp tục chế biến, Thợ xây chạy đi sửa nốt tường vỡ hoặc về đứng nghỉ trước **Trại Công Binh**.

---

## 4. Danh sách & Mô tả Chi tiết File `.glb` Cần Thiết Kế

Quy ước kỹ thuật chung (đồng bộ 100% với `warehouse.glb`, `sawmill.glb`, `watchtower_lv1.glb` hiện có trong `assets/models/`):
- **Tỉ lệ:** `1 unit = 1 mét`.
- **Điểm gốc (Origin / Pivot):** Đặt ở **chính giữa mặt đáy** của công trình `(0, 0, 0)` (tức `min.y = 0`, tâm X và Z đối xứng quanh `0`).
- **Hướng mặt trước (Cửa ra vào chính):** Hướng về trục **`-Z`** (để khi mở Cửa hàng `[B]`, ảnh preview 3D tự xoay mặt cửa chính về phía người chơi).
- **Phong cách:** Medieval Low-poly / Stylized Voxel-like ấm áp, rõ khối khi nhìn từ góc camera chiến thuật trên cao. **Không cần animation** trong `.glb` công trình.

Chỉ cần thiết kế **2 file `.glb`** sau:

| STT | Tên file `.glb` | Ô lưới & Kích thước chuẩn (X × Y × Z) | Mô tả chi tiết hình dáng để thiết kế 3D |
| :-: | :--- | :--- | :--- |
| **1** | **`builder_hut.glb`** | `2×2` ô<br>**`~3.9 × 3.6 × 3.9 m`**<br>*(X, Z từ `-1.95` đến `+1.95`)* | **Trại Công Binh (Trạm nghỉ Thợ xây):**<br>• Một căn nhà trạm gỗ – đá gọn gàng, vững chãi: chân tường xây đá hộc cao khoảng `1 m`, thân trên dựng khung gỗ sồi nâu đậm, mái ngói dốc màu **Xanh Lam đậm hoặc Nâu cam** có hiên gỗ nhỏ nhô ra phía trước (`-Z`).<br>• Phía trước cửa chính có **mái hiên che nắng + băng ghế gỗ dài** gắn sát vách để nhận diện ngay đây là "trạm nghỉ chân" của đội công binh.<br>• Trên trán mái hiên treo một **biển hiệu gỗ khắc hình chiếc Búa Vồ màu Vàng Đồng** (đồng bộ tông màu với mũ của `builder.glb`) để nhìn từ trên cao phân biệt ngay với Tháp canh và Nhà kho. |
| **2** | **`shelter.glb`** | `4×4` ô<br>**`~7.8 × 4.6 × 7.8 m`**<br>*(X, Z từ `-3.90` đến `+3.90`)* | **Hầm Trú Ẩn Lớn (Khu Lánh Nạn Dân Thường):**<br>• Công trình **to rộng, đầm chắc kiểu pháo đài nửa ngầm (bunker trung cổ)**, diện tích đáy rộng hơn cả Nhà kho và Xưởng để nhìn vào thấy ngay chứa được hàng chục người.<br>• Kết cấu: Bốn bức tường đá tảng xám dày hơi vát nghiêng kiểu lô cốt chống va đập, bốn góc gia cố trụ đá lớn bọc đai sắt đen; phần mái vòm gỗ dày lợp phiến đá xám + đắp một lớp đất cỏ mỏng hoặc dầm gỗ chéo chịu lực bên trên.<br>• Mặt trước (`-Z`): Có **bậc tam cấp dẫn xuống bộ cửa đôi bằng gỗ sồi cực dày nẹp đinh tán sắt** (như cửa hầm kiên cố), hai bên cửa gắn 2 đuốc sắt.<br>• Điểm nhấn trên nóc mặt trước: Có một **tháp chuông nhỏ treo quả Chuông Đồng màu Vàng sáng** ngay trên đầu hồi cửa hầm — biểu tượng "Chuông báo động lánh nạn" cực dễ nhận biết từ xa! |

---

## 5. Kiến trúc Code & Tích hợp Hệ thống (Thực hiện ngay khi có `.glb`)

| Tệp | Thay đổi / Nhiệm vụ |
| :--- | :--- |
| `config/shelter.json` *(mới)* | Cấu hình máu, sức chứa `12 / 24 / 40`, bán kính báo động `60 m`, ngưỡng đếm ngược sơ tán `20s`, hệ số chạy nước rút `1.35`, máu từng loại thợ (`80 / 110`), `max_permanent_deaths_per_raid: 2`, thời gian dưỡng thương `45s`, và bảng buff `builder_hut` (`+15%/+30%/+45%` tốc sửa, `-10%/-15%/-20%` chi phí sửa). |
| `core/civilian_shelter_system.gd` *(mới)* | Class thuần `RefCounted` (`class_name CivilianShelterSystem`): quản lý trạng thái chuông sơ tán (tự động + thủ công `[V]`), phân bổ chỗ trống các Hầm Trú Ẩn không bị dồn cục, xử lý bật dân ra khi Hầm vỡ, tính sát thương lên dân phơi ngoài và giới hạn tối đa `2` ca tử trận vĩnh viễn mỗi đợt tập kích. |
| `core/base_grid.gd` & `core/construction.gd` | Thêm `"builder_hut": Vector2i(2, 2)` và `"shelter": Vector2i(4, 4)`, bảng giá 3 cấp và `MAX_HP` 3 cấp. Cập nhật `_placement_world_pos` căn tâm chuẩn cho công trình `2×2` và `4×4`. |
| `core/repair_system.gd` | Áp dụng hệ số buff tốc độ sửa chữa (`1.15 / 1.30 / 1.45`) và hệ số giảm vật liệu sửa (`0.90 / 0.85 / 0.80`) từ cấp `builder_hut` cao nhất đang nguyên vẹn; chia điểm tập kết rảnh của Thợ xây về các `builder_hut`. |
| `scenes/enemies/enemy.gd` | Mở rộng `step_raid()` để quái có thể đánh dân thường đang phơi mình ngoài Hầm trong tầm `≤ 6.5 m` nếu không bị lính chặn trước mặt. |
| `core/game_catalog.gd`, `scenes/ui/hud.gd`, `scenes/ui/tactical_hud.gd` | Đưa **Trại Công Binh** và **Hầm Trú Ẩn** vào Cửa hàng `[B]` → Thành trì kèm mô tả tiếng Việt; thêm nút `🔔 Chuông Trú Ẩn [V]` và dòng hiển thị `🏠 Trú ẩn: X/Y` trên HUD; cập nhật Cẩm nang Luật chơi `[H]`. |
| `scenes/map/world.gd` | Nối vòng lặp sơ tán cho `_woodcutters`, `_miners`, `_workshop_workers`, `_builders`; hiển thị `Label3D` số dân trên nóc `shelter.glb`; lưu đầy đủ công trình & số thợ còn sống vào `SaveData` (giữ nguyên toàn bộ tiến độ tài khoản `thi`). |

---

## 6. Kế hoạch Kiểm Thử Tự Động GUT (`tests/unit/test_m34_builder_hut_and_shelter.gd`)

1. **AC77 – Đặt & Nâng cấp `builder_hut` (`2×2`) và `shelter` (`4×4`):** Kiểm tra đặt trên lưới, chống chồng lấn, nâng cấp 3 cấp theo cấp Nhà chính và hoàn 50% tài nguyên khi phá dỡ.
2. **AC78 – Chia vùng nghỉ Thợ xây & Buff sửa chữa của `builder_hut`:** Có 2 Trại Công Binh ở 2 góc thành và 12 Thợ xây → 6 thợ về trại 1, 6 thợ về trại 2; Trại Cấp 1/2/3 tăng đúng `+15% / +30% / +45%` tốc độ sửa và tắt buff khi trại bị đánh `ruined`.
3. **AC79 – Tự động Rung chuông ở `countdown <= 20s` & Phím `[V]`:** Khi `RaidDirector` đếm ngược xuống `19.5s` (hoặc bấm `[V]`), `evacuation_active` bật `true`, toàn bộ Tiều phu/Thợ mỏ/Thợ xưởng chuyển sang chạy nước rút về Hầm và cất tài nguyên đang vác vào kho khi chạm cửa.
4. **AC80 – Giới hạn Sức chứa & Chia tải nhiều Hầm:** Có `16` dân và 1 Hầm Cấp 1 (`12` chỗ) → đúng `12` dân vào được Hầm (miễn nhiễm sát thương), `4` dân bị kẹt bên ngoài (`EXPOSED`). Khi thêm Hầm thứ 2 → `4` dân còn lại vào nốt Hầm 2.
5. **AC81 – Công binh Thợ xây ra/vào Hầm linh hoạt trong Raid:** Khi có tường hỏng ở vùng an toàn (`> 20 m` xa quái) và đủ vật liệu, Thợ xây bước ra khỏi Hầm đi sửa; sửa xong hoặc quái áp sát `≤ 20 m` thì rút lại vào Hầm.
6. **AC82 – Hầm bị đập sập (`0 HP`) bật dân ra ngoài:** Hầm đang chứa 10 dân bị đánh về `0 HP` → cả 10 dân lập tức xuất hiện lại bên ngoài (`EXPOSED`).
7. **AC83 – Thương vong dân bên ngoài (`1–2 dân chết thật` + Trọng thương):** Quái đánh gục 4 người thợ không kịp vào Hầm trong cùng 1 đợt tập kích → đúng **2 người chết vĩnh viễn** (giảm tổng thợ), **2 người tiếp theo bị Trọng thương** và hồi phục dậy làm việc sau `45s` khi hết trận.
8. **AC84 – Giải giới sau trận & Lưu/Tải game:** Khi diệt xong con quái cuối, 100% dân trong Hầm bước ra quay lại công việc; lưu/tải game giữ nguyên các công trình `builder_hut`, `shelter` và quân số thợ.
