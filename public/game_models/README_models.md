# Mô hình 3D (chép thư mục assets/ vào gốc dự án Godot)

| File | Dùng cho | Animation |
| --- | --- | --- |
| general.glb | Tướng | idle, walk, attack, down |
| soldier_infantry.glb / soldier_archer.glb / soldier_cavalry.glb | Bộ binh / cung thủ / kỵ binh | idle, walk, attack, down |
| enemy_melee.glb / enemy_ranged.glb / enemy_boss.glb | Quái cận chiến / đánh xa / trùm | idle, walk, attack, down |
| arrow.glb | Mũi tên (chỉ là hình ảnh) | không |
| treasure_chest.glb | Rương 1, 2 | closed, open |
| camp_tent.glb | Lều doanh trại | không |
| camp_fire.glb | Lửa trại | burn |
| camp_banner.glb | Cờ trại | sway |
| camp_zone_ring.glb | Viền vùng trại bán kính 8 m | không |
| monster_totem.glb | Đánh dấu bãi quái | không |
| boss_lair.glb | Cổng hang trùm | không |
| wall_segment.glb | Tường 4 x 2 x 1 m | không |
| rock.glb, tree.glb | Vật cản | không |
| ground_tile.glb | Nền 10 x 10 m | không |

Quy ước: 1 đơn vị = 1 m, gốc ở chân (mũi tên: ở giữa), mặt trước hướng -Z.
idle, walk, burn, sway tự lặp. Lính đứng dậy: play_backwards("down").
Va chạm: tường, đá, cây, lều, rương, totem, cổng hang, nền đã có StaticBody3D.
Đơn vị (tướng, lính, quái) không có va chạm: tự thêm theo bán kính trong config.
