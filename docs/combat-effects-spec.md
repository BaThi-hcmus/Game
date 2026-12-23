# Đặc tả Hiệu ứng Chiến đấu & Hoạt họa Nhân vật (`combat-effects-spec.md`)

Tài liệu này mô tả hệ thống hiệu ứng hoạt họa thật từ các file `.glb` và hiệu ứng chiến đấu trực quan đã cài đặt trong `scenes/ui/combat_fx.gd` và `scenes/map/world.gd`.

## 1. Hoạt họa thật từ `AnimationPlayer` trong `.glb`

Thay cho hiệu ứng nhún `sin` đơn thuần, mọi nhân vật đều điều khiển `AnimationPlayer` có sẵn trong mô hình `.glb`:

| Nhóm nhân vật | Đứng yên | Di chuyển | Hành động | Gục |
| --- | --- | --- | --- | --- |
| Tướng (`general.glb`) | `idle-loop` | `walk-loop` | `attack` | `down` |
| Lính (`soldier_*.glb`) | `idle-loop` | `walk-loop` | `attack` | `down` |
| Quái & Trùm (`enemy_*.glb`) | `idle-loop` | `walk-loop` | `attack` | `down` |
| Tiều phu (`woodcutter.glb`) | `idle` | `walk` / `carry_walk` | `chop` | — |
| Thợ mỏ (`miner.glb`) | `idle` | `walk` / `carry_walk` | `mine` | — |

## 2. Hiệu ứng va chạm & Phản hồi trực quan (`CombatFX`)

1. **Chữ sát thương bay lên (`spawn_damage_number`):**
   - Mỗi đòn đánh trúng hiện `Label3D` (`-sát thương`) nổi lên `1,1 m` và mờ dần trong `0,6 giây` (màu vàng/cam khi phe ta đánh trúng quái, màu đỏ khi phe ta nhận sát thương).
2. **Thanh máu nhỏ trên đầu đơn vị bị thương (`update_overhead_hp`):**
   - Đúng theo UC15: mọi lính và quái đang bị thương (`0 < hp < max_hp`) hiện số máu `hp/max_hp` trên đầu với màu xanh/vàng/đỏ theo tỷ lệ máu; tự ẩn khi đầy máu hoặc đã gục.
3. **Tia lửa va chạm (`spawn_hit_sparks`):**
   - Dùng `CPUParticles3D` (`8` hạt, `one_shot`, tự hủy sau `0,4 giây`) tóe ra tại vị trí trúng đòn (giữ tổng hạt dưới trần 200 của UC33).
4. **Đẩy lùi trúng đòn (`_play_hit_fx`):**
   - Nhân vật bị đánh trúng bị đẩy lùi nhẹ `1,1 m` (riêng Tướng chỉ nhún `Model` để không rung `Camera3D`).
