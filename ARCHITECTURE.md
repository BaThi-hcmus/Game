# Kiến Trúc Hiển Thị & Theo Dõi Hiệu Năng (`ARCHITECTURE.md`)

Tài liệu này ghi nhận kiến trúc tầng hiển thị 3D của **Army Adventure** (Godot 4.3 · `gl_compatibility` · mục tiêu GPU tích hợp Intel UHD 620 & Mobile) cùng số liệu đo thực tế trước và sau từng bước refactor đồ họa theo [specs/art-guide.md](specs/art-guide.md).

---

## 1. Sơ đồ Kiến trúc Tầng Hiển Thị

### 1.1. Hiện trạng (Baseline — Trước Bước 1)
```text
World (scenes/map/world.gd)
├── General (scenes/general/general.tscn) -> Camera3D (FOV 75°, cam_dist 18m, pitch -43°)
├── DirectionalLight3D (nắng tĩnh -55°, shadow 2048px, 2 splits, max_dist 42m/58m)
├── WorldEnvironment (BG_SKY ProceduralSkyMaterial xanh tươi, Fog #add6fa density 0.0018)
├── TerrainView (scenes/map/terrain_view.gd)
│   ├── 132 Chunk Voxel Greedy Box (40x40m, quantize 0.5m, 5 StandardMaterial3D 16x16px, 0 StaticBody3D)
│   ├── LocalizedWaterMesh (UNSHADED xanh phẳng, opaque)
│   └── SwampWaterMesh (#2f4438 opaque, UV scroll 0.02/s)
├── Buildings & Walls (assets/models/*.glb — khối hộp vertex/flat material không UV)
│   ├── PlotWallLv3_* (gộp tường đá Lv3 theo plot 20x20m)
│   └── MergedWallMesh (tường Lv1 gộp 4 post)
├── OwnedTerritoryBorders & camp_zone_ring.glb (viền vàng vuông vức luôn bật)
└── SwampRegion (scenes/stages/swamp/swamp_region.gd) -> tự ghi đè WorldEnvironment khi vào đầm lầy
```

### 1.2. Kiến trúc Mục tiêu (Qua các Bước 1 → 6)
```text
ArtThemeResource (core/art_theme_resource.gd -> config/medieval_art_theme.tres)
  │  (Toàn bộ màu sắc, camera, khí quyển 4 pha, thông số shader, mật độ scatter, ánh lửa)
  ├──► General / Camera3D (Bước 1: FOV 32°, sa bàn 62m, zoom 26..105m)
  ├──► AtmosphereController (Bước 1 & 6: Filmic Tonemap, Chu kỳ Dawn/Day/Dusk/Night mượt, đồng bộ SwampRegion)
  ├──► TerrainView + terrain_medieval.gdshader + SplatMap 256x256 (Bước 2 & 5: Smooth Heightmap + Đường mòn/Ruộng + Nước sâu-nông)
  ├──► MedievalMaterialLibrary + triplanar_medieval.gdshader (Bước 3 & 4: Re-skin .glb không UV sang Đá/Gỗ/Vữa/Mái sẫm)
  ├──► PropScatterManager (Bước 4: MultiMeshInstance3D chia theo Plot 20x20m, tự ẩn theo BaseGrid)
  └──► NightFireManager (Bước 6: Emissive + Fake Ground Glow + Pool 4-6 OmniLight3D + CPUParticles3D nhẹ)
```

---

## 2. Nguyên tắc Tách biệt Lõi & Hiển thị

1. **Không sửa luật chơi trong `core/`:** Lưới xây dựng (`BaseGrid`), mở rộng đất (`TerritorySystem`), độ cao mặt đất trong RAM (`TerrainGen`), toán học chu kỳ (`DayNight`), AI & chiến đấu không bị thay đổi bởi refactor đồ họa.
2. **Không hardcode thông số thẩm mỹ:** Toàn bộ cấu hình hình ảnh đi qua `ArtThemeResource` (`config/medieval_art_theme.tres`).
3. **Tương thích `gl_compatibility` (Intel UHD 620 / Mobile):**
   - Không phụ thuộc Volumetric Fog hay HDR Glow toàn màn hình.
   - Không bake lại sky radiance cubemap ở 60Hz (`AMBIENT_SOURCE_COLOR` + `REFLECTION_SOURCE_DISABLED`, cập nhật màu sky cách quãng theo `sky_update_step_t`).
   - Toàn bộ shader vật liệu `.glb` dùng Triplanar World/Local-space vì model nguồn không có `TEXCOORD_0`.
   - Bảo toàn hợp đồng của `SwampRegion` (`WorldEnvironment` theo tên và `SwampWaterMesh`).

---

## 3. Bảng Theo Dõi Hiệu Năng (Benchmark trên Intel UHD Graphics 620 · Preset `medium`)

| Giai đoạn | FPS | Draw Calls (`RENDER_TOTAL_DRAW_CALLS_IN_FRAME`) | Số tam giác / Primitives (`RENDER_TOTAL_PRIMITIVES_IN_FRAME`) | Terrain Chunks / Tris | Water Tris | Ghi chú đo đạc |
|---|---:|---:|---:|---:|---:|---|
| **Baseline (Prompt 0)** | **22.0** | **1,370** | **186,770** | 132 / 74,050 | 338 | Đo trực tiếp trên `world.tscn` (OpenGL Compatibility · Mesa Intel UHD 620 KBL GT2, preset `medium`, load save mặc định `thi`) |
| Bước 1 (Camera & Lighting) | — | — | — | — | — | Chờ triển khai |
| Bước 2 (Smooth Terrain & Splatmap) | — | — | — | — | — | Chờ triển khai |
| Bước 3 (Walls & Gate) | — | — | — | — | — | Chờ triển khai |
| Bước 4 (Buildings, Pines & MultiMesh) | — | — | — | — | — | Chờ triển khai |
| Bước 5 (`art_test.tscn` Cliffs & Water) | — | — | — | — | — | Chờ triển khai |
| Bước 6 (Day/Night Cycle & Night Fires) | — | — | — | — | — | Chờ triển khai |

---

## 4. Nhật ký Thay đổi Theo Từng Bước

- **Prompt 0 (Khởi tạo nền tảng):**
  - Chuẩn hóa lại tên 4 ảnh mẫu trong `refs/` cho đúng nội dung (`cong_go.png`, `ngay_toan_canh.png`, `dem_trai_linh.png`, `dem_tran_danh.png`).
  - Tạo [core/art_theme_resource.gd](core/art_theme_resource.gd) (`class_name ArtThemeResource`) và lưu tài nguyên mặc định [config/medieval_art_theme.tres](config/medieval_art_theme.tres) chứa đầy đủ 11 nhóm `@export`.
  - Tạo `ARCHITECTURE.md` và ghi nhận thông số Baseline.
  - Chưa chỉnh sửa bất kỳ node hiển thị, shader hay logic game nào.

---

## 5. Theo Dõi Hiệu Năng Hệ Đại Quân (`stress_test.tscn` · Intel UHD Graphics 620)

| Kịch bản đo | FPS | P95 Frame (ms) | Physics (ms) | Draw Calls | Primitives (Tris) | Nodes | Ghi chú |
|---|---:|---:|---:|---:|---:|---:|---|
| `empty_arena` (0 lính) | **59.9** | 20.39 | 0.33 | 15 | 653 | 20 | Sa bàn phẳng Bước 0 |
| `old_100` (50 vs 50 hệ cũ) | **39.3** | 38.42 | 18.32 | 1,957 | 101,116 | 1,284 | Node `Soldier` + `Enemy` cũ |
| `old_300` (150 vs 150 hệ cũ) | **12.1** | 184.56 | 24.21 | 5,718 | 294,591 | 3,820 | Nghẽn draw call & physics |
| `multimesh_600` (300 vs 300 Bước 1) | **60.6** | 18.46 | 0.23 | 24 | 220,079 | 29 | 6 MultiMesh + 1 bóng (+9 DC) |
| `multimesh_1000` (500 vs 500 Bước 1) | **56.1** | 25.81 | 0.35 | 24 | 366,136 | 29 | 1.000 lính trên UHD 620 |
| `movement_600` (300 vs 300 Bước 2) | **56.9** | 34.17 | 0.37 | 26 | 217,016 | 30 | Sim 30Hz (`3.48 ms`), nội suy 60Hz |
| `combat_600` (300 vs 300 Bước 3) | **56.4** | 22.04 | 0.26 | 29 | 217,376 | 32 | Giáp lá cà + tên bay (`4.21 ms` sim) |
| `siege_p99` (300 vs 300 + Banner + LOD Bước 5) | **58.9** | 20.55 | 0.28 | 31 | 215,531 | 35 | Không spike `> 33 ms`, `0` orphan node |
