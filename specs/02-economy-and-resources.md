# Đặc Tả Use Case: Kinh Tế & Tài Nguyên (`02-economy-and-resources.md`)

Tài liệu này đặc tả chi tiết hệ thống thu thập tài nguyên, kho bãi (`stockpile.gd`), chuỗi sản xuất xưởng cưa/đá/luyện kim (`workshop.gd`), và lao động dân thường dựa trên mã nguồn `core/resource_layout.gd`, `core/harvest.gd`, `core/economy.gd`.

---

## UC04: Khai Thác Tài Nguyên Tự Nhiên
- **ID:** UC04
- **Actors:** Tiều phu (`woodcutter`), Thợ mỏ (`miner`), Tài nguyên bản đồ (Cây, Đá, Quặng)
- **Description:** Thợ tự động di chuyển đến các mỏ tài nguyên trên bản đồ để khai thác Gỗ, Đá hoặc Quặng sắt theo chu kỳ thời gian.
- **Preconditions:** Có mỏ tài nguyên còn trữ lượng (`amount > 0`) và thợ rảnh rỗi.
- **Basic Flow:**
  1. Thợ tìm mỏ tài nguyên gần nhất và di chuyển đến vị trí mỏ (tối đa `max_workers_per_node = 8` thợ trên một mỏ).
  2. Sau mỗi chu kỳ khai thác (`gather_interval_s = 2.0` giây), thợ thu hoạch một lượng tài nguyên (tối đa bằng `carry_per_soldier = 20`).
  3. Trữ lượng của mỏ bị trừ dần tương ứng. Khi trữ lượng mỏ về 0, mỏ biến mất khỏi bản đồ.
  4. Thợ mang tài nguyên vừa thu được quay về cất vào Kho (`stockpile`).
- **Alternative Flows:**
  - *Alt 1 (Kho đã đầy):* Nếu kho đạt sức chứa tối đa, thợ tạm dừng khai thác cho đến khi kho có chỗ trống.
- **Postconditions:** Trữ lượng tài nguyên trên bản đồ giảm; tài nguyên trong kho của người chơi tăng lên.
- **Special Requirements:** Quá trình khai thác hoàn toàn tự động khi có công nhân làm việc.

---

## UC05: Quản Lý Kho Bãi & Sức Chứa Tài Nguyên
- **ID:** UC05
- **Actors:** Người chơi, Kho chính (`Stockpile`)
- **Description:** Quản lý sức chứa tối đa của kho bãi đối với từng loại tài nguyên và cơ chế mở rộng sức chứa khi xây thêm nhà kho.
- **Preconditions:** Kho đang lưu trữ các loại tài nguyên (`wood`, `stone`, `iron_ore`, `plank`, `stone_block`, `iron_ingot`).
- **Basic Flow:**
  1. Kho thiết lập sức chứa mặc định ban đầu là `base_capacity = 200` cho mọi loại tài nguyên.
  2. Khi người chơi xây dựng công trình Nhà kho (`warehouse`), hệ thống cộng thêm `warehouse_bonus = 300` sức chứa cho mỗi kho hoạt động (`Sức chứa tối đa = 200 + 300 * số_lượng_kho`).
  3. Khi có tài nguyên mới được mang về, hệ thống kiểm tra xem tổng số lượng hiện tại cộng thêm số lượng mới có vượt quá sức chứa tối đa hay không.
  4. Nếu vượt quá, số tài nguyên thừa bị loại bỏ (không được lưu vào kho).
- **Alternative Flows:**
  - *Alt 1 (Nâng cấp/Xây thêm kho):* Sức chứa mở rộng tức thì, cho phép tích trữ lượng tài nguyên lớn hơn phục vụ nâng cấp thành trì.
- **Postconditions:** Tài nguyên được lưu trữ an toàn trong giới hạn sức chứa cho phép.
- **Special Requirements:** Không cho phép kho lưu trữ vượt quá giới hạn sức chứa tối đa.

---

## UC06: Chuỗi Sản Xuất Xưởng Chế Biến (Sawmill, Stoneworks, Smelter)
- **ID:** UC06
- **Actors:** Thợ mộc, Thợ đá, Thợ luyện kim, Các xưởng sản xuất
- **Description:** Tự động chuyển đổi tài nguyên thô thành tài nguyên tinh chế (Gỗ → Ván gỗ, Đá → Đá khối, Quặng + Gỗ → Thỏi sắt).
- **Preconditions:** Kho có đủ tài nguyên thô đầu vào và xưởng sản xuất đã được xây dựng.
- **Basic Flow:**
  1. Thợ trong xưởng kiểm tra kho nguyên liệu thô theo định mức:
     - Xưởng cưa (`sawmill`): Tiêu thụ 2 Gỗ thô $\rightarrow$ Tạo ra 1 Ván gỗ (`plank`).
     - Xưởng đá (`stoneworks`): Tiêu thụ 2 Đá thô $\rightarrow$ Tạo ra 1 Đá khối (`stone_block`).
     - Lò luyện (`smelter`): Tiêu thụ 2 Quặng sắt + 1 Gỗ $\rightarrow$ Tạo ra 1 Thỏi sắt (`iron_ingot`).
  2. Nếu kho đủ nguyên liệu và còn chỗ chứa sản phẩm tinh chế, quá trình chế biến diễn ra liên tục theo chu kỳ.
  3. Sản phẩm hoàn thành được tự động cất vào kho chính.
- **Alternative Flows:**
  - *Alt 1 (Thiếu nguyên liệu thô):* Xưởng tạm ngừng hoạt động cho đến khi thợ mỏ/tiều phu cung cấp đủ nguyên liệu.
- **Postconditions:** Giảm tài nguyên thô, tăng tài nguyên tinh chế trong kho.
- **Special Requirements:** Tài nguyên tinh chế là nguyên liệu bắt buộc để nâng cấp công trình cấp cao và trang bị vũ khí/giáp.
