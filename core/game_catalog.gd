class_name GameCatalog
extends RefCounted

const BUILDING_NAMES := {
	"town_hall": "Nhà chính",
	"warehouse": "Nhà kho",
	"sawmill": "Xưởng cưa",
	"stoneworks": "Xưởng đá",
	"smelter": "Lò luyện",
	"forge": "Lò rèn",
	"armory": "Xưởng giáp",
	"builder_hut": "Trại công binh",
	"shelter": "Hầm trú ẩn",
	"watchtower": "Tháp canh",
	"guard_post": "Trạm gác",
	"wall_wood": "Tường gỗ",
	"wall_stone": "Tường đá",
	"gate_wood": "Cổng gỗ",
	"gate_stone": "Cổng đá",
}

const BUILDING_DESCRIPTIONS := {
	"town_hall": "Trung tâm thành trì (1500–4000 Máu). Nâng cấp để mở giới hạn cấp công trình, tăng số Phó chỉ huy (1/2/3) và số Thợ xây tối đa (4/8/12).",
	"warehouse": "Tăng sức chứa tối đa mọi loại tài nguyên thêm +300 mỗi kho (Mặc định 200 → 500 → 800...).",
	"sawmill": "Nơi Tiều phu cất Gỗ. Tự động có Thợ mộc xẻ 2 Gỗ → 1 Ván gỗ liên tục vào kho.",
	"stoneworks": "Nơi Thợ mỏ cất Đá & Quặng. Tự động có Thợ đá đẽo 2 Đá → 1 Đá khối liên tục vào kho.",
	"smelter": "Tự động có Thợ luyện kim nung 2 Quặng sắt + 1 Gỗ → 1 Thỏi sắt liên tục vào kho.",
	"forge": "Mở khóa Rèn Vũ khí trong Cửa hàng (+10% sát thương mỗi cấp cho từng binh chủng). Cấp vũ khí tối đa bằng cấp Lò rèn.",
	"armory": "Mở khóa Rèn Giáp trong Cửa hàng (+10% máu tối đa mỗi cấp cho từng binh chủng). Cấp giáp tối đa bằng cấp Xưởng giáp.",
	"builder_hut": "Trạm nghỉ chân & phân vùng trực chiến của Thợ xây (800–1500 Máu). Xây nhiều trại ở các góc thành để chia đều thợ túc trực gần tường. Tăng +15% / +30% / +45% tốc độ sửa & giảm 10% / 15% / 20% vật liệu sửa theo cấp trại cao nhất.",
	"shelter": "Hầm lánh nạn kiên cố (4×4 ô • 2000–3800 Máu • Sức chứa C1: 12, C2: 24, C3: 40 dân). Tự động thu Tiều phu, Thợ mỏ, Thợ xưởng vào trú ẩn an toàn trước khi quái ập tới (hoặc bấm [V]). Thiếu chỗ trú có thể khiến 1–2 thợ thiệt mạng!",
	"watchtower": "Tự động bắn tên tiêu diệt quái trong tầm (Cấp 1: 12 công/14m • Cấp 2: 18 công/15m • Cấp 3: 26 công/16m).",
	"guard_post": "Đặt được cả ngoài thành (bán kính 90m). Nơi đóng quân của Đội canh gác: tự phát hiện quái 22m, đánh chặn 30m, hồi 1% máu/giây.",
	"wall_wood": "Chắn đường quái tập kích (300 Máu). Có thể kéo chuột đặt hàng loạt, nâng cấp trực tiếp lên Tường đá khi Nhà chính đạt Cấp 2.",
	"wall_stone": "Tường kiên cố chống quái (900 Máu). Khi đổ nát (0 Máu) sẽ mất va chạm cho đến khi Thợ xây sửa lại.",
	"gate_wood": "Cổng thành (800 Máu) cho quân ta đi qua, chặn quái tập kích. Có thể nâng cấp lên Cổng đá.",
	"gate_stone": "Cổng đá kiên cố (2000 Máu) bảo vệ lối ra vào thành trì.",
}

const SHOP_DESCRIPTIONS := {
	"recruit_infantry": "Máu 100, Công 10 (Cận chiến). Khắc chế Kỵ binh (+50% sát thương). Thích hợp giữ tuyến đầu & trạm gác.",
	"recruit_archer": "Máu 60, Công 9 (Tầm xa 15m). Khắc chế Bộ binh (+50% sát thương). Đứng sau tường/trạm bắn hỗ trợ.",
	"recruit_cavalry": "Máu 130, Công 14 (Tốc chạy nhanh 7m/s). Khắc chế Cung thủ (+50% sát thương). Cơ động chi viện cảnh báo xa.",
	"buy_woodcutter": "Tự tỏa đi đốn cây quanh thành đem Gỗ về Xưởng cưa (tối đa 2 thợ/cây).",
	"buy_miner": "Tự cân bằng đào cả Đá lẫn Quặng sắt đem về Xưởng đá.",
	"buy_builder": "Tự động đi sửa công trình hư hại/đổ nát (ưu tiên Nhà chính, Cổng, Tháp). Tự rút khi có quái trong 20m.",
	"upgrade_unit": "Tăng +20% Máu & +20% Sát thương mỗi cấp cho toàn bộ lính thuộc binh chủng này. Lính từ Cấp 2 có thể bầu làm Phó chỉ huy.",
	"upgrade_weapon": "Cần Lò rèn cùng cấp. Tăng vĩnh viễn +10% Sát thương mỗi cấp (C1: 10 Thỏi+10 Ván+50 Vàng | C2: 20+20+100 | C3: 40+30+200).",
	"upgrade_armor": "Cần Xưởng giáp cùng cấp. Tăng vĩnh viễn +10% Máu tối đa mỗi cấp (C1: 10 Thỏi+5 ĐáK+50 Vàng | C2: 20+10+100 | C3: 40+20+200).",
}

const LIEUTENANT_INFO := "⭐ PHÓ CHỈ HUY (150 Vàng • Yêu cầu lính Cấp ≥ 2 • Tối đa 1/2/3 theo cấp Nhà chính):\n• Bản thân Phó chỉ huy được +50% Máu tối đa & mang cờ chỉ huy.\n• Hào quang 12m: Tăng +10% Sát thương và +10% Tốc độ đánh cho đồng đội cùng Đội.\n• Tự động dẫn đội ra đánh chặn cảnh báo gần trạm (≤ 40m) và giữ vững trận địa không tự rút lui."

const GARRISON_COMMANDER_INFO := "🛡️ ĐỒN TRƯỞNG (PHÓ DOANH TRẠI — Túc trực 24/7 tại Nhà chính):\n• Tự động phát hiện quái tấn công và điều động Quân Đồn Trú ra đánh chặn ngay cả khi Tướng đi xa!\n• Cấp 1 (300V+30Ván+20ĐáK): Trễ phản ứng 10s • Điều tối đa 50% quân • 1 hướng.\n• Cấp 2 (Cần Nhà chính C2+Lò luyện | 600V+60Ván+50ĐáK+30Thỏi): Trễ 5.5s • Điều 80% • 2 hướng • +10% tốc chạy & giảm 10% sát thương nhận trong 45m.\n• Cấp 3 (Cần Nhà chính C3+Lò rèn | 1200V+100Ván+80ĐáK+70Thỏi): Trễ 2.5s • Điều 100% • 3 hướng • +15% Công & giảm 15% sát thương nhận."

const EXPEDITION_SPLIT_INFO := "🧭 BIÊN CHẾ QUÂN ĐỘI (ĐỒN TRÚ ↔ ĐỘI VIỄN CHINH):\n• Mặc định mọi lính mới tuyển đều ở lại ĐỒN TRÚ giữ thành (không tự đi theo bạn).\n• Hãy dùng nút [-] [+] bên dưới để trích số lượng quân lập ĐỘI VIỄN CHINH đi theo bạn chinh phạt. Đồn Trưởng luôn ở lại thành 24/7."

const SQUAD_AND_POST_INFO := "🛡️ ĐỘI CANH GÁC & TRẠM GÁC:\n• Lập Đội từ quân tự do rồi gán vào Trạm gác (đặt trong thành hoặc ngoài thành tới 90m) để chặn đường quái từ xa.\n• Lính ở trạm tự phát hiện quái trong 22m, truy kích tối đa 30m rồi quay về đội hình và tự hồi 1% máu/giây.\n• Khi có Cảnh báo quái tấn công [Tab], bạn có thể điều quân hỗ trợ; dẹp xong quái lính tự quay về chỗ cũ."

const REPAIR_INFO := "🔧 SỬA CHỮA TỰ ĐỘNG [G]:\n• Công trình bị quái đánh về 0 Máu sẽ Đổ nát (ngừng hoạt động, tường mất chắn đường) nhưng KHÔNG mất vĩnh viễn.\n• Bật Tự động sửa + thuê Thợ xây: thợ tự ưu tiên sửa Nhà chính → Cổng/Tháp → Tường → Xưởng (tốn 50% vật liệu gốc, trừ dần theo tiến độ)."

const RULES_GUIDE_TEXT := """📖 CẨM NANG LUẬT CHƠI & PHÒNG THỦ THÀNH TRÌ

1. VÒNG LẶP CHINH PHẠT & XÂY THÀNH
• Điều khiển Tướng [WASD + Space nhảy, Chuột trái đánh, giữ Chuột trái xoay góc nhìn] dẫn quân đi tiêu diệt bãi quái, mở rương và hạ Chúa Quỷ ở phương Bắc.
• Lệnh đội hình quân tự do đi theo Tướng: [1] Tiến công • [2] Giữ vị trí • [3] Rút lui.
• Vàng và chiến lợi phẩm nhặt ngoài thành nằm ở dạng Chờ cất (+Vàng): quay về vùng Thành trì (40×40m) để cất an toàn vào kho và hồi phục toàn bộ binh lính.

2. CHUỖI SẢN XUẤT TỰ ĐỘNG TRONG THÀNH
• Tiều phu chặt Gỗ → Xưởng cưa (Thợ mộc tự xẻ 2 Gỗ → 1 Ván).
• Thợ mỏ tự chia nhau đào Đá & Quặng sắt → Xưởng đá (Thợ đá tự đẽo 2 Đá → 1 Đá khối).
• Lò luyện: Thợ luyện kim tự nung 2 Quặng sắt + 1 Gỗ → 1 Thỏi sắt.
• Nhà kho: Mỗi Nhà kho tăng sức chứa toàn bộ tài nguyên thêm +300.

3. TẬP KÍCH THÀNH TRÌ & LÀN SÓNG QUÁI
• Khi Nhà chính đạt Cấp ≥ 2 (hoặc bấm gọi thử trong Bảng Chỉ huy [T]), quái vật sẽ mở các đợt tập kích vào thành kể cả khi Tướng đang đi xa!
• Có Cảnh báo sớm 60 giây kèm hướng tấn công. Độ khó đợt quái tự động cân bằng theo sức mạnh quân đội & công trình của bạn.
• Thua tập kích KHÔNG bị Game Over: chỉ mất 20% tài nguyên trong kho, Nhà chính còn 25% máu và đợt kế tiếp quái sẽ yếu đi để bạn phục hồi.

4. ĐIỀU BINH, ĐỒN TRƯỞNG & ĐỘI VIỄN CHINH [Phím T]
• Mặc định toàn bộ lính mới tuyển đều ở lại ĐỒN TRÚ giữ thành. Mở Bảng Chỉ Huy [T] để trích quân sang ĐỘI VIỄN CHINH đi theo Tướng chinh phạt.
• Bổ nhiệm ĐỒN TRƯỞNG (Phó Doanh Trại) đứng tại Bàn Sa Bàn cạnh Nhà chính: tự động điều quân đồn trú đánh chặn theo cấp độ & độ trễ phản ứng (10s / 5.5s / 2.5s). Khi quái quá mạnh, Đồn Trưởng sẽ phát Cầu Viện Khẩn Cấp (kèm cột pháo sáng) để bạn quyết định tự đem quân chạy về giải vây!
• Đặt Trạm gác ở các ngả đường ngoài thành (tới 90m) và bầu Phó chỉ huy (Cấp ≥ 2, 150 Vàng) để buff +10% Công & Tốc đánh trong 12m.
• Khi màn hình báo động Đỏ [Phím Tab]: chọn nhanh số quân cử đi chi viện (25% / 50% / Tất cả), dẹp xong quái quân tự rút về vị trí cũ!

5. ĐỔ NÁT, TRẠI CÔNG BINH & HẦM TRÚ ẨN DÂN THƯỜNG [Phím G & Phím V]
• Thuê Thợ xây trong Cửa hàng [B] → Khai thác. Xây Trại Công Binh để chia đội Thợ xây trực sẵn ở các góc tường và tăng +15%/+30%/+45% tốc độ sửa chữa.
• Xây Hầm Trú Ẩn (4×4 ô • chứa 12/24/40 dân): khi tập kích còn ≤ 20s (hoặc bấm Chuông [V]), toàn bộ Tiều phu/Thợ mỏ/Thợ xưởng chạy nước rút vào Hầm lánh nạn. Nếu Hầm quá tải hoặc chưa xây Hầm, dân kẹt bên ngoài có thể bị quái đánh chết (1–2 người/đợt) hoặc trọng thương!

6. MỞ RỘNG LÃNH THỔ [Phím L], CHỌN HÀNG LOẠT [Phím A] & TÚI ĐỒ CÁ NHÂN [Phím I]
• Bấm [L] (Mở rộng đất): click chọn bất kỳ ô lãnh thổ 20×20m nào quanh thành để mua bằng Vàng + Gỗ + Đá. Vùng đất được chọn sẽ tự động san phẳng ngay lập tức (+100 ô xây dựng)!
• Trong chế độ Chỉnh sửa: chọn 1 công trình rồi bấm [ Chọn cùng loại (A) ] để chọn toàn bộ công trình cùng loại & cùng cấp (ví dụ toàn bộ Tường gỗ), sau đó Nâng cấp / Cất vào túi / Xóa hàng loạt chỉ với 1 cú click!
• Bấm [ Cất vào túi (K) ] để thu hồi công trình nguyên vẹn vào Túi Đồ [I] (không mất tài nguyên, giữ nguyên cấp độ) và lấy ra đặt lại miễn phí bất cứ lúc nào."""


const RESOURCE_NAMES := {
	"wood": "Gỗ",
	"stone": "Đá",
	"iron_ore": "Quặng sắt",
	"plank": "Ván gỗ",
	"stone_block": "Đá khối",
	"iron_ingot": "Thỏi sắt",
}

static func resource_name(res_id: String) -> String:
	return RESOURCE_NAMES.get(res_id, res_id)


static func building_name(btype: String) -> String:
	return BUILDING_NAMES.get(btype, btype)


static func building_desc(btype: String) -> String:
	return BUILDING_DESCRIPTIONS.get(btype, "")


static func direction_name(dir: int) -> String:
	match dir % 4:
		0: return "Hướng Bắc"
		1: return "Hướng Đông"
		2: return "Hướng Nam"
		3: return "Hướng Tây"
	return "Hướng Bắc"


static func direction_vector(dir: int) -> Vector3:
	match dir % 4:
		0: return Vector3(0, 0, -1) # North (-Z)
		1: return Vector3(1, 0, 0)  # East (+X)
		2: return Vector3(0, 0, 1)  # South (+Z)
		3: return Vector3(-1, 0, 0) # West (-X)
	return Vector3(0, 0, -1)
