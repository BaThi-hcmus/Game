# Đặc tả Luồng Sản xuất Tự động trong Thành (`stronghold-production-flow.md`)

Tài liệu này mô tả luồng thu thập và tự động chế biến tài nguyên hoàn chỉnh bên trong thành trì, không cần nhân vật vận chuyển trung gian giữa các xưởng.

## 1. Sơ đồ luồng tài nguyên khép kín

```text
[Ngoài thành]                         [Trong thành - Tự động hóa]
  Cây ──(Tiều phu)──▶ Xưởng cưa ──(Thợ mộc: 2 Gỗ → 1 Ván)──────────┐
                                                                    ├──▶ Kho chung (200 + 300/Nhà kho)
  Mỏ đá/sắt ──(Thợ mỏ)──▶ Xưởng đá ──(Thợ đá: 2 Đá → 1 Đá khối)────┤
                                  └──▶ Lò luyện ──(Thợ luyện: 2 Quặng + 1 Gỗ → 1 Thỏi sắt)
```

## 2. Vai trò từng nhân vật

| Nhân vật | Nơi làm việc | Nguyên liệu đầu vào | Thành phẩm (vào thẳng kho) | Nhịp chế biến (Cấp 1/2/3) |
| --- | --- | --- | --- | --- |
| **Tiều phu** (`woodcutter.glb`) | Cây ngoài thành → Xưởng cưa | Cây tài nguyên | `wood` (Gỗ) | 5 gỗ / lượt (2,0s) |
| **Thợ mỏ** (`miner.glb`) | Mỏ đá/sắt → Xưởng đá | Mỏ đá / Mỏ sắt | `stone` (Đá), `iron_ore` (Quặng) | 5 đơn vị / lượt (2,5s) |
| **Thợ mộc** (`carpenter.glb`) | Đứng tại **Xưởng cưa** (`sawmill`) | `2 wood` từ kho | `1 plank` (Ván) | 4s / 3s / 2s |
| **Thợ đá** (`stonemason.glb`) | Đứng tại **Xưởng đá** (`stoneworks`) | `2 stone` từ kho | `1 stone_block` (Đá khối) | 5s / 4s / 3s |
| **Thợ luyện kim** (`smelter_worker.glb`) | Đứng tại **Lò luyện** (`smelter`) | `2 iron_ore + 1 wood` từ kho | `1 iron_ingot` (Thỏi sắt) | 6s / 5s / 4s |

## 3. Quy tắc vận hành

1. **Tự động xuất hiện (hoặc thuê 1 lần theo xưởng):** ngay khi xây xong Xưởng cưa / Xưởng đá / Lò luyện, nhân vật thợ tương ứng đứng làm việc tại vị trí trước cửa xưởng (không đi lại xa, không cần nhân vật vận chuyển).
2. **Tự động tạm nghỉ:** khi kho thiếu nguyên liệu thô, hoặc thành phẩm đã đạt sức chứa tối đa (`200 + 300 × số Nhà kho`), thợ chuyển sang trạng thái chờ (`idle`) và không trừ tài nguyên.
3. **Đổi xưởng hoặc phá dỡ:**
   - Nếu người chơi **di chuyển** Xưởng cưa / Xưởng đá / Lò luyện ở Chế độ Chỉnh sửa, vị trí thợ tự dịch chuyển theo xưởng.
   - Nếu **xóa** hoặc xưởng **đổ nát** / đang trong đợt tập kích `ACTIVE`, thợ tạm dừng sản xuất.
4. **Kết hợp nút thủ công:** vẫn giữ tab `Chế biến` trong Cửa hàng (`B`) để người chơi có thể bấm chế thêm nếu muốn.

## 4. Danh sách 3 file `.glb` mới cần thiết kế (`assets/models/`)

Quy ước chung: 1 đơn vị = 1 m, gốc (pivot) ở chân, mặt trước hướng `-Z`, phong cách khối vuông low-poly đồng bộ với `woodcutter.glb` và `miner.glb`. Cần 2 animation: `idle` (lặp) và `work` (lặp).

| Tên file `.glb` | Kích thước | Mô tả chi tiết hình dáng & Animation |
| --- | --- | --- |
| `carpenter.glb` | `~0,7×1,8×0,9 m` | **Thợ mộc (Xưởng cưa):** mặc áo sơ mi tay ngắn màu be/xanh nhạt, đeo **tạp dề da nâu** có túi đựng thước, đội mũ vải hoặc băng đô; tay phải cầm **cưa tay** (hoặc bào gỗ). Animation `work`: kéo đẩy cưa nhịp nhàng qua lại. |
| `stonemason.glb` | `~0,7×1,8×0,9 m` | **Thợ đá (Xưởng đá):** mặc áo xám bụi, đeo **găng tay da dày** và tạp dề vải bố cứng; tay phải cầm **búa sắt đầu vuông**, tay trái cầm **đục đá**. Animation `work`: giơ búa gõ nhịp nhàng lên cây đục. |
| `smelter_worker.glb` | `~0,75×1,85×0,95 m` | **Thợ luyện kim (Lò luyện):** mặc **tạp dề da dày chống lửa màu đen/đỏ sẫm**, đeo găng tay dài và **mặt nạ/kính bảo hộ thợ rèn**; tay cầm **kìm gắp dài** kẹp phôi sắt nóng đỏ (hoặc búa rèn lớn). Animation `work`: vung búa đập hoặc đảo phôi sắt trước lò. |
