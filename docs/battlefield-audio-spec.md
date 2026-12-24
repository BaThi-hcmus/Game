# Kế Hoạch & Đặc Tả Nâng Cấp Âm Thanh Chiến Trường (`battlefield-audio-spec.md`)

Tài liệu này đặc tả lộ trình nâng cấp toàn diện hệ thống âm thanh của game từ các tiếng bíp đơn giản hiện tại lên **Hệ thống Âm thanh Chiến trường Đa tầng (4-Layer Battlefield Audio)**, tập trung tạo cảm giác rực lửa, dồn dập và chân thực nhất khi quái vật công thành và hai bên giao chiến.

---

## 1. Kiến trúc 4 Tầng Âm Thanh (Godot 4 Audio Bus)

Hệ thống chia thành 5 Audio Bus độc lập (`Master` → `BGM`, `Ambient`, `SFX_3D`, `Tactical_2D`) để âm thanh dày, có chiều sâu không gian mà không bao giờ bị rè hoặc lấn át nhau:

1. **Tầng 1 – Nhạc Nền Chiến Trận Thích Ứng (`BGM` • Crossfade mượt 2.0 giây):**
   - Tự động chuyển nhạc theo diễn biến thực tế:
     - **Thời bình:** Nhạc xây thành, đi rừng nhẹ nhàng.
     - **Sắp bị tập kích (`WARNING`):** Nhạc trống trận căng thẳng, nhịp tim dồn dập báo hiệu bão sắp tới.
     - **Đang công thành / Hỗn chiến (`ACTIVE`):** Nhạc giao hưởng chiến trường dồn dập, hào hùng.
     - **Đại Tập Kích / Đánh Chúa Quỷ (`MAJOR / BOSS`):** Bản nhạc sử thi cao trào nhất.
2. **Tầng 2 – Lớp Không Khí Hỗn Chiến & Môi Trường (`Ambient`):**
   - **Bí quyết tạo cảm giác "trận chiến lớn":** Khi có từ **6 đơn vị trở lên** (lính + quái) đang giao chiến, hệ thống tự động pha (fade-in) một lớp âm nền **`amb_battle_clamor`** (tiếng quân lính hò reo xung trận, tiếng kim khí va chạm xa gần, tiếng gầm gừ của bầy quái). Âm lượng lớp này tự động to dần theo số lượng quân đang đánh nhau và tắt dần khi trận đánh ngã ngũ!
   - Thời bình có tiếng chim rừng/gió ban ngày, tiếng côn trùng ban đêm và tiếng nước sông chảy 3D quanh khu vực Cầu Đá.
3. **Tầng 3 – Hiệu Ứng Chiến Đấu Không Gian 3D (`SFX_3D` • `AudioStreamPlayer3D`):**
   - Phát trực tiếp tại tọa độ 3D của thanh kiếm, mũi tên, bức tường bị đập. Nếu quái đang phá cổng Đông mà camera bạn đang nhìn cổng Tây, bạn sẽ nghe tiếng tường nứt vọng tới từ bên tai phải!
   - **Chống chát tai / Vỡ tiếng (Anti-Spam & Pitch Variation):** Khi 20 lính cùng chém 1 lúc, mỗi nhóm âm thanh có giới hạn số luồng phát đồng thời (`max_polyphony = 4` trong cửa sổ `90 ms`) và tự biến thiên cao độ ngẫu nhiên `pitch_scale ∈ [0.90, 1.12]` để mỗi nhát chém nghe khác nhau như đời thực.
4. **Tầng 4 – Hiệu Lệnh Chiến Thuật & Ducking (`Tactical_2D`):**
   - Dành cho những âm thanh mang tính hiệu lệnh sống còn: **Tù và Quái Công Thành**, **Chuông Đồng Hầm Trú Ẩn**, **Tù và Đồn Trưởng Điều Binh**, **Pháo Sáng Cầu Viện SOS**.
   - Khi các hiệu lệnh này vang lên, nhạc nền tự động hạ nhẹ `-4 dB` trong `2.0 giây` (*Audio Ducking*) để tiếng tù và / tiếng chuông vang rền uy lực khắp chiến trường.

---

## 2. Kịch Bản Diễn Biến Âm Thanh Trong 1 Đợt Công Thành

| Thời điểm | Sự kiện trên màn hình | Tổ hợp Âm thanh kích hoạt | Cảm giác mang lại cho người chơi |
| :--- | :--- | :--- | :--- |
| **T - 60s / 90s** | Xuất hiện cảnh báo quái sắp tập kích | 📯 **`horn_monster_raid`** (Tù và sừng thú trầm đục hú dài từ xa) → Nhạc nền chuyển sang **`bgm_raid_tension`** (trống trận dồn dập). | Giật mình cảnh giác, biết ngay sắp có biến lớn để chuẩn bị điều quân. |
| **T - 20s** | Dân thường bỏ việc chạy vào Hầm Trú Ẩn | 🔔 **`bell_shelter_alarm`** (Chuông đồng khẩn cấp gõ liên hồi 3–4 nhịp). | Không khí thành trì hối hả chuẩn bị đóng cổng tử thủ. |
| **T = 0s** | Quái xuất hiện & tràn về phía thành | 👹 **`monster_charge_roar`** (Tiếng gầm rú xung phong của bầy quái) → Nhạc chuyển sang **`bgm_siege_battle`** bùng nổ! | Cao trào mở màn trận công thành. |
| **T + 2.5..10s** | Đồn Trưởng chỉ kiếm cử quân ra nghênh chiến | 🎺 **`horn_ally_command`** (Kèn đồng quân ta vang lên đanh thép) + **`footsteps_march_group`** / **`cavalry_gallop`** (tiếng rầm rập hành quân & vó ngựa). | Thấy rõ khí thế quân đồn trú có tổ chức lao ra chặn địch. |
| **Đang giao tranh** | Quân ta và quái đụng độ trước tường thành | ⚔️ Lớp nền **`amb_battle_clamor`** nổi lên + 3D **`sword_hit`** (xoảng thép/chém thịt), **`bow_release`**, **`arrow_impact`**, **`brute_heavy_smash`** (cú đập nặng của quái khổng lồ), **`unit_grunt_hit`**. | Nghe dày đặc, khốc liệt đúng chất chiến trường trung cổ thật sự. |
| **Quái đập tường** | Quái bâu vào đập Tường / Cổng / Nhà chính | 🪨 **`wall_impact_heavy`** (tiếng rầm rầm đập gỗ/đá) → Nếu công trình vỡ 0 HP: 💥 **`building_collapse`** (tiếng đổ sập vang rền). | Xót ruột nghe tường thành rung chuyển, biết ngay có hướng vừa vỡ tường dù chưa nhìn vào đó! |
| **Nguy cấp (SOS)** | Quái quá đông, Đồn Trưởng bắn pháo sáng cầu viện | 🚀 **`sos_flare_whistle`** (tiếng pháo sáng rít vút lên trời nổ bụp + hồi tù và cầu viện gấp gáp). | Thúc giục Chỉ huy lập tức dẫn quân Viễn Chinh chạy về cứu thành. |
| **Diệt sạch quái** | Con quái cuối cùng gục ngã | 🏆 Nhạc chiến đấu dứt → **`fanfare_victory`** (Kèn khải hoàn + tiếng lính reo hò ngắn) → Cửa hầm mở, nhạc **`bgm_peace`** êm đềm quay lại. | Cảm giác nhẹ nhõm, thỏa mãn sau một trận huyết chiến giữ thành! |

---

## 3. Danh Sách Nguồn Âm Thanh Bạn Cần Tìm (`assets/audio/`)

### Quy chuẩn định dạng khuyên dùng (tương thích tốt nhất với Godot 4.3):
- **Nhạc nền (`bgm/`) & Âm môi trường (`ambient/`):** Định dạng **`.ogg`** (OGG Vorbis, Stereo, `44.1 kHz`) — nhẹ và lặp (loop) mượt không bị khựng đầu/cuối.
- **Hiệu ứng ngắn (`sfx/`):** Định dạng **`.wav`** (16-bit PCM, `44.1 kHz`) hoặc **`.ogg`** đều hoạt động tốt (thời lượng ngắn gọn `0.2s – 3.5s`, cắt sát khoảng lặng ở đầu file để bấm đánh là phát tiếng ngay lập tức 0 ms trễ!).

*(Mẹo: Bạn không bắt buộc phải kiếm đủ 100% cùng một lúc — file nào có trong thư mục game sẽ tự ưu tiên phát file thật, file nào chưa có hệ thống vẫn có âm thanh dự phòng để không bao giờ văng lỗi!).*

---

### Nhóm A — Nhạc Nền & Không Khí Chiến Trường (`assets/audio/bgm/` & `assets/audio/ambient/`) — *7 file*

| STT | Tên file chuẩn | Thời lượng gợi ý | Mô tả chất âm để dễ tìm kiếm (Keyword tiếng Anh gợi ý) |
| :-: | :--- | :---: | :--- |
| 1 | `bgm/bgm_peace.ogg` | `60s – 150s` *(Loop)* | Nhạc trung cổ thanh bình, ấm áp (đàn luýt, guitar gỗ, sáo trúc nhẹ nhàng). *Keyword: `medieval village peaceful music loop`*. |
| 2 | `bgm/bgm_raid_tension.ogg` | `30s – 60s` *(Loop)* | Trống trận trầm dồn dập từ xa + đàn dây căng thẳng, chưa bung hết cao trào (phát lúc đếm ngược quái sắp tới). *Keyword: `war drums tension buildup loop`*. |
| 3 | `bgm/bgm_siege_battle.ogg` | `60s – 120s` *(Loop)* | Nhạc giao chiến trung cổ hào hùng, tiết tấu nhanh, trống lớn & kèn đồng. *Keyword: `epic medieval battle orchestral music loop`*. |
| 4 | `bgm/bgm_boss_fight.ogg` | `60s – 120s` *(Loop)* | Nhạc đánh Boss / Đại Tập Kích cực kỳ kịch tính, có dàn hợp xướng (choir) dồn dập. *Keyword: `dark fantasy boss fight music loop`*. |
| 5 | **`ambient/amb_battle_clamor.ogg`** | `20s – 45s` *(Loop)* | **(Rất quan trọng)** Âm nền chiến trường hỗn chiến từ xa: tiếng binh lính la hét xung trận, tiếng gươm giáo va chạm lách cách liên tục, không kèm nhạc. *Keyword: `medieval battle ambience crowd fighting swords loop`*. |
| 6 | `ambient/amb_nature_day.ogg` | `30s – 60s` *(Loop)* | Tiếng gió thảo nguyên nhẹ + chim rừng hót thoảng qua khi thời bình. *Keyword: `forest wind birds ambient loop`*. |
| 7 | `ambient/amb_river_flow.ogg` | `15s – 30s` *(Loop)* | Tiếng nước sông chảy rì rào (sẽ đặt 3D ở khu vực sông & Cầu Đá). *Keyword: `gentle river stream water loop`*. |

---

### Nhóm B — Hiệu Lệnh Chiến Trường & Công Thành (`assets/audio/sfx/`) — *7 file*

| STT | Tên file chuẩn | Thời lượng | Mô tả chất âm & Keyword tìm kiếm |
| :-: | :--- | :---: | :--- |
| 8 | **`sfx/horn_monster_raid.wav`** | `2.5s – 4.0s` | Tiếng **Tù và Sừng Quái Vật** trầm đục, rợn người vang vọng từ xa báo hiệu đợt công thành. *Keyword: `orc war horn deep blast`*. |
| 9 | **`sfx/monster_charge_roar.wav`** | `1.5s – 3.0s` | Tiếng bầy quái gầm rú dữ tợn lúc bắt đầu lao vào thành. *Keyword: `monster horde roar war cry`*. |
| 10 | **`sfx/bell_shelter_alarm.wav`** | `1.5s – 3.0s` | Tiếng **Chuông Đồng Báo Động** gõ dồn dập gọi dân chạy vào Hầm Trú Ẩn. *Keyword: `medieval town alarm bell ringing fast`*. |
| 11 | **`sfx/horn_ally_command.wav`** | `1.2s – 2.2s` | Tiếng **Kèn Đồng / Tù Và Quân Ta** sáng, đanh thép khi Chỉ huy ra lệnh Tiến công hoặc Đồn Trưởng xuất quân. *Keyword: `medieval brass trumpet charge horn`*. |
| 12 | **`sfx/sos_flare_whistle.wav`** | `1.5s – 2.5s` | Tiếng pháo sáng rít vút lên không trung rồi nổ bụp khi Đồn Trưởng phát Cầu Viện SOS. *Keyword: `signal flare launch whistle pop`*. |
| 13 | **`sfx/fanfare_victory.wav`** | `2.5s – 4.0s` | Khúc kèn chiến thắng ngắn + tiếng quân lính reo hò `"Hurrah!"` khi đẩy lùi xong đợt quái. *Keyword: `medieval victory fanfare soldiers cheer`*. |
| 14 | `sfx/horn_retreat.wav` | `1.2s – 2.0s` | Tiếng tù và trầm ngắn hiệu lệnh Rút lui / Thu quân. *Keyword: `short horn signal retreat`*. |

---

### Nhóm C — Vũ Khí, Xáp Lá Cà & Phá Hủy Công Trình (`assets/audio/sfx/`) — *11 file*

| STT | Tên file chuẩn | Thời lượng | Mô tả chất âm & Keyword tìm kiếm |
| :-: | :--- | :---: | :--- |
| 15 | **`sfx/sword_clash_1.wav`** | `0.2s – 0.5s` | Tiếng kiếm thép chém chạm giáp sắt / đỡ kiếm đanh gọn (biến thể 1). *Keyword: `sword metal clash impact`*. |
| 16 | **`sfx/sword_clash_2.wav`** | `0.2s – 0.5s` | Tiếng kiếm chém ngọt / va khiên gỗ sắt (biến thể 2 — giúp chém liên tục không bị lặp nhàm). *Keyword: `sword hit shield slash`*. |
| 17 | `sfx/sword_swing.wav` | `0.2s – 0.35s` | Tiếng vung kiếm xé gió khi Tướng chém vào không khí. *Keyword: `sword whoosh swing`*. |
| 18 | **`sfx/bow_shoot.wav`** | `0.2s – 0.4s` | Tiếng bật dây cung và mũi tên vút đi (dùng cho Cung thủ & Tháp canh). *Keyword: `bow string release arrow whoosh`*. |
| 19 | `sfx/arrow_hit.wav` | `0.15s – 0.3s` | Tiếng mũi tên cắm phập vào mục tiêu / khiên. *Keyword: `arrow impact thud`*. |
| 20 | **`sfx/brute_heavy_smash.wav`** | `0.4s – 0.7s` | Tiếng chùy/tay khổng lồ của quái `BRUTE` hoặc `BOSS` nện xuống đất/lính cực nặng, trầm chắc. *Keyword: `heavy club smash ground thud`*. |
| 21 | **`sfx/wall_hit_heavy.wav`** | `0.3s – 0.6s` | Tiếng quái vật đập rầm rầm vào tường gỗ/đá (nghe rạn nứt gỗ đá). *Keyword: `heavy wood stone impact battering ram`*. |
| 22 | **`sfx/building_collapse.wav`** | `1.2s – 2.2s` | Tiếng gỗ gãy + đá đổ sập ầm vang khi tường thành hoặc công trình vỡ về `0 HP`. *Keyword: `stone wood structure collapse crash`*. |
| 23 | `sfx/cavalry_gallop.wav` | `0.8s – 1.5s` | Tiếng vó ngựa phi lộp cộp mạnh mẽ khi Kỵ binh xung kích. *Keyword: `horse gallop hooves dirt`*. |
| 24 | `sfx/soldier_hit_grunt.wav` | `0.2s – 0.5s` | Tiếng hự ngắn / rên nhẹ khi lính hoặc quái trúng đòn nặng (phát thưa có tỉ lệ `25%` để không bị ồn). *Keyword: `warrior hit grunt short`*. |
| 25 | `sfx/monster_die.wav` | `0.4s – 0.8s` | Tiếng quái gầm gục xuống khi bị tiêu diệt. *Keyword: `goblin orc death groan short`*. |

---

### Nhóm D — Đời Sống Thành Trì & Thao Tác Xây Dựng (Tùy chọn làm giàu trải nghiệm • `assets/audio/sfx/`) — *5 file*

| STT | Tên file chuẩn | Thời lượng | Mô tả chất âm & Keyword tìm kiếm |
| :-: | :--- | :---: | :--- |
| 26 | `sfx/builder_hammer.wav` | `0.3s – 0.6s` | Tiếng búa công binh đóng gỗ / gõ đá cộc cộc khi Thợ xây đang sửa thành. *Keyword: `hammer wood construction hit`*. |
| 27 | `sfx/wood_chop.wav` | `0.25s – 0.4s` | Tiếng rìu Tiều phu bổ vào thân cây ngoài rừng. *Keyword: `axe chop wood tree`*. |
| 28 | `sfx/pickaxe_mine.wav` | `0.25s – 0.4s` | Tiếng cuốc chim Thợ mỏ bổ keng vào tảng đá/quặng sắt. *Keyword: `pickaxe hit rock metal clink`*. |
| 29 | `sfx/building_place.wav` | `0.3s – 0.6s` | Tiếng đặt công trình xuống đất chắc nịch (gỗ/đá khớp vào nền). *Keyword: `building place thud wood construct`*. |
| 30 | `sfx/gold_coin.wav` | `0.3s – 0.6s` | Tiếng túi tiền vàng leng keng khi mua đồ, mở rương hoặc nhận thưởng thắng trận. *Keyword: `gold coins jingle pouch`*. |

---

## 4. Lộ Trình Triển Khai Kỹ Thuật (Ngay khi bạn đưa file âm thanh vào)

1. **Bước 1 – Xây dựng `BattlefieldAudioManager` (`scenes/ui/sound_fx.gd` nâng cấp):**
   - Tạo tự động 5 Audio Bus (`BGM`, `Ambient`, `SFX_3D`, `Tactical_2D`) bằng code để không phụ thuộc cấu hình ngoài.
   - Bộ Crossfade 2 kênh `AudioStreamPlayer` cho nhạc nền (`BGM`) và bộ trộn `amb_battle_clamor` tự động tính cường độ giao tranh mỗi `0.25s` dựa trên số lính/quái đang đánh nhau.
   - Pool `24` luồng `AudioStreamPlayer3D` tái sử dụng (Object Pooling, 0 cấp phát rác bộ nhớ mỗi frame!) kèm bộ chống spam (`cooldown_ms` theo từng loại âm) + random `pitch_scale` + Audio Ducking khi tù và/chuông vang lên.
2. **Bước 2 – Gắn Điểm Phát Âm 3D Chính Xác Toàn Chiến Trường (`scenes/map/world.gd`):**
   - Nối toàn bộ sự kiện công thành (`raid_warning`, `bell_shelter_alarm`, `raid_started`, `commander_dispatched`, `sos_requested`, `wall_hit`, `just_ruined`, `raid_victory`) và đòn đánh 3D (`sword_clash`, `bow_shoot`, `arrow_hit`, `brute_heavy_smash`, `builder_hammer`, `wood_chop`, `pickaxe_mine`).
   - Đặt `amb_river_flow` 3D tại Cầu Đá `(0, 0, -30)` để chạy ngang cầu nghe tiếng nước chảy chân thực.
3. **Bước 3 – Bổ Sung Cài Đặt Âm Lượng Gọn Trong Menu & Kiểm Thử GUT:**
   - Thêm thanh trượt chỉnh nhanh **Nhạc nền / Hiệu ứng chiến trường** để người chơi tùy ý cân chỉnh.
   - Viết bộ test tự động kiểm tra chuyển trạng thái nhạc (`Peace → Tension → Siege → Victory`), chống spam polyphony và dọn sạch stream khi thoát game (không báo lỗi `StringName` lúc đóng cửa sổ).
