# Đặc tả Địa hình & Thế giới Sống động (`terrain-spec.md`)

Tài liệu này mô tả chi tiết cách nâng cấp mặt đất phẳng hiện tại thành **địa hình 3D nhấp nhô có sông, hồ, đường đất, cầu và vách núi** (phục vụ UC29–UC33 trong `world-and-base-spec.md`).

## 1. Vì sao map hiện tại vẫn phẳng?

Hiện tại `scenes/map/world.gd` mới chỉ gọi `ResourceLayout.generate()` cho vị trí tài nguyên, còn mặt đất vẫn đang lát `ground_tile.glb` phẳng ở `y = 0`. Để map trông như thế giới thật, cần:
1. Thay `ground_tile.glb` bằng **mesh địa hình 3D (`ArrayMesh`)** dựng từ `TerrainGen.height_at(x, z)` kèm `HeightMapShape3D`.
2. Khắc **dòng sông uốn lượn** và **đường đất mòn** trực tiếp vào hàm độ cao và màu đỉnh (`COLOR`).
3. Đặt **cầu gỗ / cầu đá** bắc qua sông tại các tuyến đường chính.

## 2. Kiến trúc địa hình (`TerrainGen` + `TerrainView`)

### 2.1 Độ cao (`height_at(x, z)`)
- **Vùng thành** (`|x| ≤ 20, |z| ≤ 20`): phẳng tuyệt đối `y = 0.0` để xây công trình khớp lưới 2×2 m.
- **Đồi & thung lũng:** ngoài vùng thành, nhân `smoothstep(0, 24, dist_city)` với nhiễu fBm 4 tầng (`±6 m`).
- **Sông uốn lượn:** một dòng sông rộng **8 m** chảy theo đường cong `z_river(x) = -30 + 12 * sin(x * 0.03)`. Lòng sông lõm xuống `y = -1.6 m`, mặt nước ở `y = -0.5 m` (có shader sóng gợn).
- **Hồ nước:** 2 hồ tại `(-75, -30)` (bán kính 18 m) và `(80, -110)` (bán kính 14 m).
- **Bãi quái & Hang trùm:**
  - Bãi 1, 2, 3: san phẳng bán kính 12 m quanh tâm bãi.
  - Hang trùm `(0, -120)`: bục cao `+3.0 m` bán kính 16 m, có dốc lên rộng 14 m.
- **Viền núi:** 10 m ngoài cùng nâng cao `≥ 10 m` kèm `cliff_segment.glb` và `mountain_peak.glb`.

### 2.2 Bề mặt & Đường đất (`surface_at(x, z)`)
- `WATER`: `y < -0.8` (tốc độ di chuyển `×0.6`, phát tiếng lội nước + hạt tóe nước).
- `DIRT`: trong phạm vi `1.5 m` quanh các đoạn đường mòn nối Thành → Bãi 1 → Bãi 2 / Bãi 3 / Hang trùm.
- `SAND`: dải cát rộng `2 m` ven sông và hồ.
- `ROCK`: nơi có độ dốc `> 35°`.
- `GRASS`: các vùng còn lại.

### 2.3 Shader địa hình (`assets/shaders/terrain.gdshader`)
- Pha trộn 4 màu/vân (`GRASS`, `DIRT`, `SAND`, `ROCK`) theo `COLOR` đỉnh và độ dốc (`NORMAL.y`).
- Vùng Bãi 3 và Hang trùm pha thêm sắc tối/xám để tạo cảm giác nguy hiểm.

## 3. Danh sách file `.glb` cần bổ sung cho địa hình

| Tên file (`assets/models/`) | Mô tả ngắn |
| --- | --- |
| `bridge_stone.glb` | Cầu đá vòm dài 8 m, rộng 3 m để bắc qua sông trên đường chính |
| `waterfall.glb` | Thác nước cao 8 m đặt ở đầu nguồn sông tại vách núi biên |
| `river_rock.glb` | Cụm đá cuội nhẵn rải dọc bờ sông và lòng suối |
| `fallen_log_bridge.glb` | Thân cây lớn đổ bắc ngang đoạn sông hẹp |
| `pebbles.glb` | Cụm sỏi nhỏ rải dọc đường đất mòn |
| `lantern_post.glb` | Cột đèn treo lồng đèn đặt dọc đường đất (bật sáng ban đêm) |

## 4. Nghiệm thu phần địa hình
1. Bỏ hoàn toàn `ground_tile.glb`; toàn bộ bản đồ 280×220 m là lưới địa hình 3D liên tục chia chunk 20×20 m.
2. Đi từ Thành ra Bãi 1 đi qua **đường đất** và **cầu bắc qua sông**; lội xuống sông/hồ bị chậm `×0.6`.
3. Mọi nhân vật (`General`, `Soldier`, `Enemy`, `Woodcutter`, `Miner`) bám sát mặt đất `height_at(x, z)` không bị lơ lửng hay chìm.
4. Giữ **≥ 60 FPS** ở 1920×1080 trên máy phát triển.
