# Game quân đội phiêu lưu: Đặc tả mở rộng “Thành trì” (Bản 3)

Tài liệu này bổ sung cho Bản 2, không thay thế. Bản 2 (M0–M7) đã hoàn thành. Chỗ nào tài liệu này ghi khác Bản 2 thì làm theo tài liệu này (xem mục 2).

## 0. Quyết định thiết kế đã tự chọn

Các mục dưới đây chưa được chủ dự án duyệt. Đổi mục nào thì sửa các use case liên quan trước khi code.

| Mã | Quyết định | Lý do |
| --- | --- | --- |
| QĐ1 | Thành xây ngay tại trại, lưới 20×20 ô, mỗi ô 2 m (40×40 m) | Một bản đồ, không cần chuyển cảnh |
| QĐ2 | Thuê Tiều phu (`woodcutter.glb`) và Thợ mỏ (`miner.glb`) tự động khai thác từ Cửa hàng (`B`), bỏ phím 4 | Đúng trải nghiệm quản lý thành trì |
| QĐ3 | 3 nguyên liệu thô (gỗ, đá, quặng sắt), 3 thành phẩm (ván, đá khối, thỏi sắt) | Đủ tạo chuỗi sản xuất, vẫn dễ hiểu |
| QĐ4 | Quái có đợt tập kích vào thành, chỉ khi tướng ở nhà | Tường, cổng, tháp canh có tác dụng thật |
| QĐ5 | Thua tập kích chỉ mất 20% tài nguyên trong kho, không mất công trình vĩnh viễn | Phạt vừa phải |
| QĐ6 | Giữ tối đa 30 lính | Giữ mục tiêu 60 FPS |
| QĐ7 | Không tính sản xuất khi đã tắt game | Đơn giản, không gian lận bằng đồng hồ máy |

## 1. Vòng chơi mới

Ra ngoài thành → đánh quái, chặt gỗ, đào đá và quặng → mang về kho → chế biến ở xưởng → xây thành, rèn vũ khí và giáp → giữ thành trước đợt tập kích → đi xa hơn → hạ trùm.

**Chưa làm:** dân làng, lương thực, nhiều thành, quái công thành bằng máy, lính đứng trên tường, sửa địa hình, chơi online.

## 2. Thay đổi so với Bản 2

| Phần cũ | Thay đổi |
| --- | --- |
| A3 “Chưa làm: xây công trình” | Bỏ dòng này |
| Vùng trại tròn bán kính 8 m | Thay bằng **vùng thành**: hình vuông 40×40 m, tâm trại. Mọi điểm gốc quái cách mép vùng thành ít nhất 20 m |
| UC07 | Lính gục biến mất, chỉ hồi khi tướng về thành. **AC07.1 cũ trái với luồng chính**, thay bằng AC07.1b |
| UC09 | Về thành còn chốt tài nguyên, hồi lính đã gục, tính bộ đếm tập kích |
| UC10, UC11 | Dùng được ở bất kỳ đâu trong vùng thành |
| Công thức chiến đấu | Thêm cấp vũ khí và giáp (mục 3.2) |
| UC13 | File lưu lên `version: 2` |

- **AC07.1b:** Given 3 lính gục, When trận kết thúc, Then 3 lính vẫn gục; When tướng về thành, Then cả 3 sống lại đầy máu.

Test cũ nào mâu thuẫn với bảng trên được phép sửa. Test khác phải giữ nguyên và vẫn pass.

## 3. Quy tắc chung

### 3.1 Tài nguyên

| ID | Tên | Nguồn |
| --- | --- | --- |
| `wood` | Gỗ | Cây |
| `stone` | Đá | Mỏ đá |
| `iron_ore` | Quặng sắt | Mỏ sắt |
| `plank` | Ván | Xưởng cưa |
| `stone_block` | Đá khối | Xưởng đá |
| `iron_ingot` | Thỏi sắt | Lò luyện |
| `gold` | Vàng | Như Bản 2 |

- Mỗi tài nguyên trừ vàng chứa tối đa **200**, mỗi nhà kho cộng **300**. Phần vượt sức chứa bị mất.
- Tài nguyên thu thập ngoài thành là **tạm**, về thành mới vào kho. Tướng gục hoặc thoát game thì mất.
- Mang tạm tối đa = số lính còn sống × 20 (tính chung mọi loại).
- Chi phí luôn trừ từ kho. Thiếu bất kỳ thứ gì thì không trừ gì cả.

### 3.2 Chiến đấu

- Sát thương = gốc × hệ số cấp × (1 + 0,1 × cấp vũ khí) × hệ số khắc.
- Máu tối đa = gốc × hệ số cấp × (1 + 0,1 × cấp giáp).
- Cấp vũ khí, giáp từ 0 đến 3, tính theo **loại lính**. Chỉ làm tròn một lần ở cuối (0,5 làm tròn lên).
- Công trình không có hệ, hệ số khắc khi đánh hoặc bị đánh là 1,0.

### 3.3 Lưới xây dựng

- Ô (0,0) ở góc tây bắc. Tâm ô (i, j) = (−19 + 2i, 0, −19 + 2j) so với tâm trại.
- Nhà chính đặt sẵn tại các ô (9,9)–(11,11), không di chuyển, không phá dỡ.
- Cổng chiếm 2×1 ô, xoay 0° hoặc 90°. Tường 1×1. Tháp canh 2×2. Nhà xưởng và kho 3×3.
- Lều, lửa trại, cờ cũ chỉ để trang trí, không va chạm.

## 4. Giao việc cho AI

Áp dụng mục B1 của Bản 2. Mỗi lần giao một use case, kèm mục 0–4 tài liệu này và B1–B2 của Bản 2.

Cấu hình mới: `config/resources.json`, `config/buildings.json`, `config/equipment.json`, `config/raids.json`. Không viết số cứng trong code.

| File trong `core/` | Hàm chính |
| --- | --- |
| `stockpile.gd` | `stored(id)`, `pending(id)`, `capacity()`, `add_pending(id, n) -> int` (trả số nhận được), `add_stored(id, n) -> int`, `can_afford(cost)`, `spend(cost) -> bool`, `bank_pending()`, `lose_pending()`; signal `changed` |
| `harvest.gd` | `update(delta, node, worker_count, stockpile) -> int` |
| `base_grid.gd` | `can_place(type, cell, rot) -> Error`, `place()`, `remove()`, `has_exit() -> bool`, `find_path(from, to) -> Array[Vector2i]` |
| `construction.gd` | `start(type, cell, rot, stockpile, economy)`, `upgrade(id, ...)`, `demolish(id, ...)`, `repair(id, ...)`, `update(delta)`; signal `completed(id)` |
| `workshop.gd` | `enqueue(recipe, n, stockpile) -> bool`, `cancel_all(stockpile)`, `update(delta, stockpile)` |
| `equipment.gd` | `upgrade_weapon(type, ...)`, `upgrade_armor(type, ...)` |
| `raid.gd` | `on_return(had_activity, hall_level)`, `update(delta)`, `start_now()`, `win()`, `lose()`; signal `raid_warning`, `raid_started`, `raid_ended(won)` |

Mọi đồng hồ nhận `delta` từ ngoài vào để test được. `combat_rules.damage()` và `max_hp()` thêm tham số `weapon := 0`, `armor := 0` để test cũ vẫn chạy.

## 5. Mốc thực hiện

| Mốc | Nội dung | Use case | Nghiệm thu |
| --- | --- | --- | --- |
| M8 | Tài nguyên và thu thập | UC17, UC18 | Chặt gỗ, mang về kho đúng số |
| M9 | Lưới và xây dựng | UC19, UC20 | Xây, nâng cấp, phá, không thể tự nhốt mình |
| M10 | Kho và xưởng | UC21 | Đủ chuỗi thô → thành phẩm |
| M11 | Vũ khí và giáp | UC22 | Chỉ số lính đổi đúng công thức |
| M12 | Phòng thủ và tập kích | UC23–UC25 | Trận 30 đấu 30 có 8 tháp đạt 60 FPS |
| M13 | Lưu bản 2, giao diện, hoàn thiện | UC26, UC27 | Người mới chơi xây được thành không cần giải thích |

## 6. Use case

### UC17: Thu thập tài nguyên (M8)

- **Mục tiêu:** lính khai thác điểm tài nguyên. **Không làm:** tướng tự khai thác, cấp công cụ.
- **File:** `core/harvest.gd`, `core/stockpile.gd`, `scenes/soldiers/`, `scenes/map/`.
- **Giao diện:** thêm `HARVEST` vào `enum Command`.
- **Luồng chính:** nhấn 4. Lính đến điểm tài nguyên còn hàng gần tướng nhất trong 12 m. Mỗi lính đứng cách tâm điểm không quá 2 m thu 1 đơn vị mỗi 2 giây. Tối đa 8 lính một điểm. Hết điểm này thì sang điểm kế tiếp trong 12 m quanh tướng.
- **Ngoại lệ:** không có điểm nào thì lính theo tướng và hiện “Không có tài nguyên gần đây”. Có quái trong 15 m quanh tướng thì tự chuyển sang Thủ. Đầy sức mang thì dừng và báo. Trong vùng thành thì lệnh bị bỏ qua.
- **AC17.1:** Given 5 lính đứng tại cây còn 40 gỗ, When qua 10 giây, Then gỗ tạm 25, cây còn 15.
- **AC17.2:** Given 8 lính tại cây còn 40, When qua 20 giây, Then gỗ tạm tăng đúng 40, cây cạn.
- **AC17.3:** Given 2 lính còn sống và đang mang 40, When thu thập, Then không tăng thêm.
- **AC17.4:** Given đang thu thập, When quái vào trong 15 m, Then lệnh là Thủ.

### UC18: Điểm tài nguyên và chốt về kho (M8)

- **Mục tiêu:** tài nguyên có hạn mỗi chuyến và phải mang về. **Không làm:** tái sinh theo thời gian.
- **File:** `core/expedition.gd`, `core/stockpile.gd`, `scenes/map/`.

| Điểm | Số lượng trên bản đồ | Trữ lượng mỗi điểm | Vị trí |
| --- | --- | --- | --- |
| Cây | 30 | 40 | Quanh thành, ngoài vùng thành |
| Mỏ đá | 16 | 40 | Gần bãi 1 và 2 |
| Mỏ sắt | 10 | 30 | Gần bãi 3 và hang trùm |

- **Luồng chính:** cây và mỏ đá/sắt khi cạn có hiệu ứng đổ/thu nhỏ rồi ẩn đi và tự hồi lại sau 15 giây. Tiều phu và thợ mỏ tự động khai thác mang về kho (`sawmill.glb`, `ore_storage.glb`).
- **AC18.1:** Given kho gỗ 190, sức chứa 200, tạm 40, When về thành, Then kho 200, tạm 0, báo mất 30.
- **AC18.2:** Given gỗ tạm 50, When tướng gục, Then gỗ tạm 0, gỗ trong kho không đổi.

### UC19: Chế độ xây dựng (M9)

- **Mục tiêu:** đặt công trình lên lưới. **Không làm:** xây ngoài vùng thành, hoàn tác.
- **File:** `core/base_grid.gd`, `core/construction.gd`, `scenes/camp/`, `scenes/ui/`.
- **Luồng chính:** trong thành nhấn V. Tướng đứng yên, camera nâng cao, WASD kéo camera. Chọn công trình, thấy bóng mờ xanh (đặt được) hoặc đỏ kèm lý do. R xoay, chuột trái đặt, giữ chuột kéo tường liên tiếp, chuột phải hoặc Esc thoát (Esc lúc này không mở menu tạm dừng).
- **Ngoại lệ:** không đặt chồng, không đặt ra ngoài lưới, không đặt đè lên đơn vị. Không được đặt nếu làm mất đường đi từ cạnh Nhà chính ra ngoài lưới (cổng tính là đi được). Không xây khi đang tập kích.
- **AC19.1:** Given ô đã có tường, When đặt tường nữa, Then lỗi và không trừ tài nguyên.
- **AC19.2:** Given vòng tường chỉ còn một ô hở, không có cổng, When đặt tường vào ô đó, Then bị từ chối.
- **AC19.3:** Given vòng tường có một cổng, Then `has_exit()` là true.

### UC20: Xây, nâng cấp, phá dỡ (M9)

- **Mục tiêu:** vòng đời công trình. **Không làm:** di chuyển công trình (phá rồi xây lại).
- **File:** `core/construction.gd`, `scenes/camp/`.
- **Luồng chính:** trả chi phí ngay, hiện giàn giáo, hết thời gian thì hoạt động. Tường và cổng xong ngay. Nhiều công trình xây song song.
- **Ngoại lệ:** cấp công trình không vượt cấp Nhà chính. Đang nâng cấp thì công trình không hoạt động. Phá dỡ hoàn 50% mọi chi phí đã trả (làm tròn xuống). Nâng tường hoặc cổng gỗ lên đá trả đủ giá đá.

Ký hiệu: G gỗ, Đ đá, V ván, K đá khối, T thỏi sắt, Au vàng.

| ID | Tên | Tối đa | Cấp 1 | Cấp 2 | Cấp 3 | Máu (theo cấp) | Xây (giây) | Điều kiện |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `town_hall` | Nhà chính | 1 | có sẵn | 40V 20K 200Au | 100V 80K 40T 500Au | 1500/2500/4000 | 60/90 | Cấp 2 cần xưởng cưa và xưởng đá |
| `warehouse` | Nhà kho | 3 | 60G | — | — | 600 | 20 | |
| `sawmill` | Xưởng cưa | 1 | 60G 20Đ | 40V 20K | 60V 40K 20T | 600/800/1000 | 30 | |
| `stoneworks` | Xưởng đá | 1 | 60G 40Đ | 40V 20K | 60V 40K 20T | 600/800/1000 | 30 | |
| `smelter` | Lò luyện | 1 | 40V 40K | 60V 60K | 80V 80K 40T | 600/800/1000 | 30 | Có xưởng cưa và xưởng đá |
| `forge` | Lò rèn | 1 | 40V 20K 20T | 60V 40K 40T | 80V 60K 80T | 600/800/1000 | 30 | Có lò luyện |
| `armory` | Xưởng giáp | 1 | 30V 30K 20T | 50V 50K 40T | 70V 70K 80T | 600/800/1000 | 30 | Có lò luyện |

| ID | Tên | Giá | Máu | Điều kiện |
| --- | --- | --- | --- | --- |
| `wall_wood` | Tường gỗ | 5G | 300 | tối đa tổng tường 40/80/120 theo cấp Nhà chính |
| `wall_stone` | Tường đá | 4K | 900 | Nhà chính cấp 2 |
| `gate_wood` | Cổng gỗ | 40G | 800 | tối đa 4 cổng |
| `gate_stone` | Cổng đá | 30K 10T | 2000 | Nhà chính cấp 2 |

- **AC20.1:** Given kho 60G 20Đ, When xây xưởng cưa, Then kho 0G 0Đ; sau 30 giây xưởng hoạt động.
- **AC20.2:** Given xưởng cưa cấp 1 đã xong, When phá, Then kho nhận 30G 10Đ.
- **AC20.3:** Given Nhà chính cấp 1, When nâng xưởng cưa lên 2, Then bị từ chối.

### UC21: Sản xuất ở xưởng (M10)

- **Mục tiêu:** đổi nguyên liệu thô thành thành phẩm. **Không làm:** tự sản xuất không giới hạn, phân công thợ.
- **File:** `core/workshop.gd`, `scenes/ui/`.

| Xưởng | Công thức | Thời gian cấp 1/2/3 (giây) |
| --- | --- | --- |
| Xưởng cưa | 2G → 1V | 4/3/2 |
| Xưởng đá | 2Đ → 1K | 5/4/3 |
| Lò luyện | 2 quặng + 1G → 1T | 6/5/4 |

- **Luồng chính:** đứng gần xưởng (trong 4 m tính từ mép) nhấn E, chọn số lượng 1, 5 hoặc tối đa. Trừ nguyên liệu khi xếp hàng. Hàng chờ tối đa 20. Sản xuất tiếp khi tướng ra ngoài.
- **Ngoại lệ:** kho thành phẩm đầy thì tạm dừng, không mất hàng. Hủy thì hoàn đủ nguyên liệu của món chưa xong (được vượt sức chứa). Đang tập kích hoặc tạm dừng game thì xưởng đứng.
- **AC21.1:** Given 20G, When xếp 5 ván, Then còn 10G ngay; sau 8 giây ở cấp 1 có 2V.
- **AC21.2:** Given xếp 5 ván, When hủy ở giây thứ 9, Then có 2V và được hoàn 6G.
- **AC21.3:** Given kho ván đầy, When qua 60 giây, Then hàng chờ giữ nguyên.

### UC22: Rèn vũ khí và giáp (M11)

- **Mục tiêu:** nâng trang bị theo loại lính. **Không làm:** trang bị cho tướng, từng lính riêng.
- **File:** `core/equipment.gd`, `core/army.gd`, `core/combat_rules.gd`, `scenes/ui/`.

| Cấp trang bị | Vũ khí (ở Lò rèn) | Giáp (ở Xưởng giáp) |
| --- | --- | --- |
| 1 | 10T 10V 50Au | 10T 5K 50Au |
| 2 | 20T 20V 100Au | 20T 10K 100Au |
| 3 | 40T 30V 200Au | 40T 20K 200Au |

- **Luồng chính:** nhấn E tại lò. Cấp n cần công trình cấp n. Áp dụng ngay cho lính đang có và lính tuyển sau, máu đầy.
- **AC22.1:** Given bộ binh cấp 2, vũ khí 2, đánh quái hệ Kỵ, Then sát thương 22.
- **AC22.2:** Given bộ binh cấp 2, giáp 2, Then máu tối đa 144.
- **AC22.3:** Given lò rèn cấp 1, vũ khí cấp 1, When nâng, Then bị từ chối.

### UC23: Tường, cổng và tháp canh (M12)

- **Mục tiêu:** phòng thủ thật. **Không làm:** lính đứng trên tường, đóng mở cổng bằng tay.
- **File:** `scenes/camp/`, `core/base_grid.gd`, `core/combat_rules.gd`.
- **Tường tự nối:** mỗi ô tường là một trụ (`*_post`) cộng một nhánh (`*_arm`) cho mỗi ô tường hoặc cổng kề bốn phía.
- **Cổng:** tự mở khi có quân ta trong 4 m và không có quái trong 4 m. Cổng đóng cản mọi người.
- **Tháp canh:** tự bắn quái gần nhất trong tầm, hòa thì chọn mã nhỏ hơn. Không có hệ. Mũi tên chỉ là hình ảnh.

| Cấp | Giá | Máu | Sát thương | Tầm (m) | Nhịp (giây) |
| --- | --- | --- | --- | --- | --- |
| 1 | 40G 30Đ | 500 | 12 | 14 | 1,5 |
| 2 | 30V 30K | 800 | 18 | 15 | 1,5 |
| 3 | 40K 30T | 1200 | 26 | 16 | 1,5 |

Số tháp tối đa 4/6/8 theo cấp Nhà chính. Xây mất 20 giây.

- **AC23.1:** Given quái 80 máu trong tầm tháp cấp 1, When tháp bắn một lần, Then còn 68.
- **AC23.2:** Given quân ta cách cổng 3 m, quái cách cổng 3 m, Then cổng đóng.

### UC24: Đợt tập kích (M12)

- **Mục tiêu:** tạo áp lực phải phòng thủ. **Không làm:** trùm trong đợt, tập kích khi tướng ở ngoài.
- **File:** `core/raid.gd`, `scenes/enemies/`, `scenes/ui/`.
- **Kích hoạt:** mỗi chuyến đi có hạ quái hoặc thu được tài nguyên, khi về thành bộ đếm tăng 1. Đủ 3 và Nhà chính từ cấp 2 thì báo động, đếm ngược 90 giây, hiện hướng tấn công. Enter để bắt đầu sớm. Tướng không rời vùng thành cho đến khi xong đợt.
- **Quái xuất hiện:** ngoài mép lưới 12 m, một hướng chọn bằng random có seed.

| Đợt | Cận chiến | Đánh xa |
| --- | --- | --- |
| 1 | 8 | 0 |
| 2 | 10 | 4 |
| 3 | 14 | 8 |
| 4 trở đi | 18 | 12 |

- **Hành vi quái:** đánh quân ta trong 6 m. Nếu không có thì đi tới Nhà chính. Đường bị chặn hoàn toàn thì phá công trình trên đường rẻ nhất (chi phí thêm mỗi ô = máu còn lại / 20).
- **Thắng:** mọi quái của đợt gục. Thưởng 50 × số thứ tự đợt, tối đa 200 vàng vào vàng giữ. Số đợt tăng 1.
- **Thua:** Nhà chính hết máu hoặc tướng gục. Mất 20% mỗi tài nguyên trong kho (làm tròn xuống), không mất vàng. Quái biến mất. Số đợt giữ nguyên.
- **Sau đợt (thắng hay thua):** tướng và lính đầy máu, công trình còn máu được sửa miễn phí, bộ đếm về 0.
- **AC24.1:** Given Nhà chính cấp 2, bộ đếm 2, When về thành sau khi chặt gỗ, Then có báo động.
- **AC24.2:** Given ra khỏi thành rồi vào lại mà không làm gì, Then bộ đếm không tăng.
- **AC24.3:** Given kho 101G, When thua, Then còn 81G.
- **AC24.4:** Given cùng seed, Then hướng tấn công giống nhau.

### UC25: Công trình bị phá và sửa (M12)

- **File:** `core/construction.gd`, `scenes/camp/`.
- **Luồng chính:** công trình hết máu thành đống đổ nát, không cản đường, không hoạt động (Nhà chính không bị phá, thua đợt rồi tự hồi). Sửa bằng 50% giá của cấp hiện tại (làm tròn lên), thời gian như xây.
- **AC25.1:** Given tường gỗ bị phá, When sửa với 3G, Then tường đầy máu, trừ 3G.
- **AC25.2:** Given hàng chờ xưởng cưa còn 5, When xưởng bị phá, Then hàng chờ giữ nguyên và chạy tiếp sau khi sửa.

### UC26: Lưu phiên bản 2 (M13)

- **File:** `core/save_data.gd`.

```json
{"version": 2, "gold": 100,
 "units": {"infantry": {"count": 5, "level": 1, "weapon": 0, "armor": 0}},
 "chests_opened": [], "boss_defeated": false,
 "stock": {"wood": 0, "stone": 0, "iron_ore": 0, "plank": 0, "stone_block": 0, "iron_ingot": 0},
 "buildings": [{"id": 1, "type": "town_hall", "cell": [9, 9], "rot": 0, "level": 1,
                "ruined": false, "build_left": 0.0, "queue": 0, "progress": 0.0}],
 "raid": {"counter": 0, "next_wave": 1, "seed": 12345}}
```

`units` phải có đủ ba loại như Bản 2 (ví dụ trên rút gọn).

- **Tự lưu:** thêm khi xây, phá, sản xuất, hủy hàng, rèn, hết đợt tập kích. Kéo tường liên tiếp chỉ lưu một lần khi thả chuột.
- **Ngoại lệ:** file version 1 được chuyển lên version 2 (giữ mọi dữ liệu cũ, Nhà chính cấp 1, kho rỗng), sao file cũ thành `save.v1.bak` trước khi ghi. Đang tập kích mà thoát thì tải lại ở trạng thái đếm ngược 90 giây.
- **AC26.1:** Given file v1 có 350 vàng, When tải, Then 350 vàng, có Nhà chính, có file `.bak`.
- **AC26.2:** Given lưu rồi tải, Then mọi trường giống hệt.

### UC27: Giao diện (M13)

- **File:** `scenes/ui/`.
- Thanh tài nguyên hiện kho/sức chứa, phần tạm hiện dạng “+n”.
- Bảng xây dựng, bảng xưởng, bảng rèn: món bị khóa phải ghi rõ còn thiếu gì.
- Thanh tiến độ trên công trình đang xây hoặc sản xuất. Thanh máu công trình khi bị hỏng.
- Cảnh báo tập kích có đếm ngược và mũi tên chỉ hướng.
- **AC27.1:** Given thiếu 10V, When rê vào nút xây, Then hiện “Thiếu 10 ván”.

## 7. Mô hình 3D

| Nhóm | File (`assets/models/`) |
| --- | --- |
| Tài nguyên | `resource_tree`, `resource_tree_depleted`, `resource_rock`, `resource_rock_depleted`, `resource_iron`, `resource_iron_depleted` |
| Vật phẩm (biểu tượng, hiệu ứng) | `item_wood`, `item_stone`, `item_iron_ore`, `item_plank`, `item_stone_block`, `item_iron_ingot` |
| Công trình | `town_hall_lv1..3`, `warehouse`, `sawmill`, `stoneworks`, `smelter`, `forge`, `armory` |
| Phòng thủ | `wall_wood_post`, `wall_wood_arm`, `wall_stone_post`, `wall_stone_arm`, `gate_wood`, `gate_stone`, `watchtower_lv1..3` |
| Trạng thái | `construction_site` (co giãn theo diện tích), `rubble` (co giãn theo diện tích) |
| Lính | `soldier_*` bản mới có thêm animation `gather` |

Quy ước như Bản 2: 1 đơn vị = 1 m, gốc ở chân, mặt trước hướng −Z. `*_arm` đi từ tâm ô ra cạnh theo −Z. Cổng rộng 4 m theo trục X, có animation `open`, `closed`. Cánh cổng không kèm va chạm: scene tự bật tắt `CollisionShape3D`.