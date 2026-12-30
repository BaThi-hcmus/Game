class_name CombatRules
extends RefCounted

# Phân loại binh chủng / đơn vị để tính khắc chế oẳn tì tì
enum UnitType { 
	NONE,      # Không thuộc hệ nào (ví dụ: Tướng)
	INFANTRY,  # Bộ binh (Khắc chế Kỵ binh)
	ARCHER,    # Cung thủ (Khắc chế Bộ binh)
	CAVALRY    # Kỵ binh (Khắc chế Cung thủ)
}

# Các lệnh điều khiển đội hình quân đội trong trận
enum Command { 
	ADVANCE,   # Tiến công (Bám sát theo Tướng trong bán kính 12m)
	HOLD,      # Giữ vị trí chiến đấu trong tầm đánh
	RETREAT,   # Rút lui (Không tìm mục tiêu tấn công)
	HARVEST    # Thu hoạch tài nguyên
}

const LEVEL_STEP := 0.2          # Hệ số tăng trưởng: mỗi cấp tăng +20% chỉ số
const COUNTER_MULT := 1.5        # Hệ số sát thương khi khắc chế đơn vị địch (x1.5)
const NEUTRAL_MULT := 1.0        # Hệ số sát thương chuẩn khi đánh ngang hệ (x1.0)
const MELEE_CONE_COS := 0.7071067811865476 # cos(45 deg) -> Góc quét cận chiến hình nón 90 độ trước mặt
const GENERAL_ATTACK_RANGE := 2.0          # Tầm đánh cận chiến cơ bản của Tướng (2 mét)
const ADVANCE_GENERAL_RADIUS := 12.0       # Bán kính bám sát Tướng khi nhận lệnh Tiến công (12 mét)


# Hàm tính hệ số tăng trưởng sức mạnh theo cấp độ của đơn vị (mỗi cấp tăng +20%).
static func level_multiplier(
	level: int # Cấp độ hiện tại của đơn vị
) -> float:
	# Bước 1: Đảm bảo cấp độ tối thiểu là 1, sau đó nhân với bước nhảy 20% (0.2)
	return 1.0 + LEVEL_STEP * float(maxi(1, level) - 1)


# Hàm kiểm tra xem binh chủng tấn công có khắc chế binh chủng phòng thủ hay không (theo quy tắc oẳn tì tì).
static func is_counter(
	attacker_type: int, # Loại binh chủng của bên tấn công
	target_type: int    # Loại binh chủng của bên phòng thủ
) -> bool:
	# Bước 1: Kiểm tra 3 cặp khắc chế chuẩn (Bộ > Kỵ > Cung > Bộ)
	if attacker_type == UnitType.INFANTRY and target_type == UnitType.CAVALRY:
		return true
	if attacker_type == UnitType.CAVALRY and target_type == UnitType.ARCHER:
		return true
	if attacker_type == UnitType.ARCHER and target_type == UnitType.INFANTRY:
		return true
	# Bước 2: Nếu không thuộc 3 cặp trên thì không phải khắc chế
	return false


# Hàm trả về hệ số sát thương tương ứng: nhân 1.5 nếu khắc chế, nhân 1.0 nếu đánh bình thường.
static func counter_multiplier(
	attacker_type: int, # Loại binh chủng tấn công
	target_type: int    # Loại binh chủng phòng thủ
) -> float:
	# Bước 1: Gọi hàm is_counter để kiểm tra, trả về 1.5 nếu đúng và 1.0 nếu sai
	if is_counter(attacker_type, target_type):
		return COUNTER_MULT
	return NEUTRAL_MULT


# Hàm tính tổng sát thương cuối cùng gây ra dựa trên sát thương gốc, cấp độ, vũ khí và hệ số khắc chế.
static func damage(
	base: int,          # Sát thương gốc ban đầu
	level: int,         # Cấp độ đơn vị tấn công
	attacker_type: int, # Binh chủng tấn công
	target_type: int,   # Binh chủng phòng thủ
	weapon: int = 0     # Cấp độ nâng cấp vũ khí (mặc định cấp 0)
) -> int:
	# Bước 1: Tính hệ số cộng dồn từ cấp độ nâng cấp vũ khí (+10% mỗi cấp)
	var w_mult: float = 1.0 + 0.1 * float(maxi(0, weapon))
	# Bước 2: Nhân sát thương gốc với hệ số cấp, hệ số vũ khí và hệ số khắc chế
	var raw: float = float(base) * level_multiplier(level) * w_mult * counter_multiplier(attacker_type, target_type)
	# Bước 3: Làm tròn chuẩn và trả về số nguyên kết quả
	return int(floor(raw + 0.5))


# Hàm tính lượng máu tối đa của đơn vị sau khi tính gia tăng theo cấp độ và cấp độ giáp.
static func max_hp(
	base: int,     # Máu gốc tối đa ban đầu
	level: int,    # Cấp độ đơn vị
	armor: int = 0 # Cấp độ nâng cấp giáp (mặc định cấp 0)
) -> int:
	# Bước 1: Tính hệ số cộng dồn từ cấp độ nâng cấp giáp (+10% máu mỗi cấp)
	var a_mult: float = 1.0 + 0.1 * float(maxi(0, armor))
	# Bước 2: Nhân máu gốc với hệ số cấp và hệ số giáp
	var raw: float = float(base) * level_multiplier(level) * a_mult
	# Bước 3: Làm tròn chuẩn và trả về số nguyên kết quả
	return int(floor(raw + 0.5))


# Hàm kiểm tra xem mục tiêu có nằm trong tầm đánh hay không (được tính từ mép thân nhân vật thay vì tâm).
static func in_range(
	from: Vector3,        # Tọa độ 3D của người xuất phát tấn công
	to: Vector3,          # Tọa độ 3D của mục tiêu
	target_radius: float, # Bán kính thân của mục tiêu
	attack_range: float   # Tầm đánh tối đa
) -> bool:
	# Bước 1: Tính khoảng cách từ tâm đến mép thân mục tiêu (trừ bán kính thân)
	var dist_to_edge: float = maxf(0.0, from.distance_to(to) - target_radius)
	# Bước 2: So sánh khoảng cách đến mép với tầm đánh (cộng thêm sai số nhỏ chống lẹm số thực)
	return dist_to_edge <= attack_range + 0.0001


# Hàm giúp Tướng tìm và chọn ra con quái phù hợp nhất để chém trong tầm nhìn hình nón 90 độ phía trước mặt.
static func pick_melee_target(
	origin: Vector3,    # Tọa độ 3D của Tướng
	facing: Vector3,    # Hướng mặt Tướng đang nhìn
	candidates: Array   # Danh sách các ứng viên quái vật xung quanh
) -> int:
	# Bước 1: Chuẩn hóa hướng mặt của Tướng trên mặt phẳng XZ (bỏ qua độ cao Y)
	var flat_facing := Vector3(facing.x, 0.0, facing.z)
	if flat_facing.length_squared() < 0.00001:
		flat_facing = Vector3.FORWARD
	else:
		flat_facing = flat_facing.normalized()

	var best_id: int = -1
	var best_dist: float = INF

	# Bước 2: Duyệt qua từng ứng viên quái vật trong danh sách
	for c in candidates:
		var cid: int = c.get("id", -1)
		var chp: int = c.get("hp", 0)
		# Bỏ qua quái đã chết hoặc ID không hợp lệ
		if cid < 0 or chp <= 0:
			continue
		var cpos: Vector3 = c.get("position", Vector3.ZERO)
		var cradius: float = c.get("radius", 0.4)
		
		# Bước 3: Kiểm tra xem quái có nằm trong tầm đánh cận chiến không
		if not in_range(origin, cpos, cradius, GENERAL_ATTACK_RANGE):
			continue

		# Bước 4: Kiểm tra góc quét hình nón 90 độ trước mặt (dùng tích vô hướng dot product)
		var to_target := Vector3(cpos.x - origin.x, 0.0, cpos.z - origin.z)
		if to_target.length_squared() > 0.00001:
			var dir := to_target.normalized()
			if flat_facing.dot(dir) < MELEE_CONE_COS - 0.0001:
				continue # Quái đứng sau lưng -> Bỏ qua

		# Bước 5: Áp dụng thuật toán Tie-break: chọn con gần nhất, nếu bằng khoảng cách thì ưu tiên ID nhỏ hơn
		var dist: float = origin.distance_to(cpos)
		if dist < best_dist - 0.0001 or (absf(dist - best_dist) <= 0.0001 and cid < best_id):
			best_dist = dist
			best_id = cid

	return best_id


# Hàm giúp lính tự động tìm mục tiêu tấn công dựa theo mệnh lệnh đang nhận (Tiến công hoặc Giữ vị trí).
static func pick_target(
	soldier: Dictionary,  # Dữ liệu thông tin của lính
	command: int,         # Lệnh đội hình hiện tại (ADVANCE, HOLD,...)
	general_pos: Vector3, # Tọa độ của Tướng
	enemies: Array        # Danh sách kẻ địch xung quanh
) -> int:
	# Bước 1: Nếu lệnh là Rút lui thì không tìm mục tiêu đánh
	if command == Command.RETREAT:
		return -1

	var spos: Vector3 = soldier.get("position", Vector3.ZERO)
	var srange: float = soldier.get("range", 1.5)

	var best_id: int = -1
	var best_dist: float = INF

	# Bước 2: Duyệt qua danh sách kẻ địch để tìm mục tiêu phù hợp nhất
	for e in enemies:
		var eid: int = e.get("id", -1)
		var ehp: int = e.get("hp", 0)
		var returning: bool = e.get("returning", false)
		# Bỏ qua địch đã chết hoặc đang rút lui
		if eid < 0 or ehp <= 0 or returning:
			continue

		var epos: Vector3 = e.get("position", Vector3.ZERO)
		var eradius: float = e.get("radius", 0.4)

		# Bước 3: Lọc theo mệnh lệnh đội hình (ADVANCE phải bám sát Tướng trong 12m, HOLD phải trong tầm đánh)
		if command == Command.ADVANCE:
			if epos.distance_to(general_pos) > ADVANCE_GENERAL_RADIUS + 0.0001:
				continue
		elif command == Command.HOLD:
			if not in_range(spos, epos, eradius, srange):
				continue

		# Bước 4: Áp dụng Tie-break chọn khoảng cách gần nhất và ID nhỏ hơn
		var dist: float = spos.distance_to(epos)
		if dist < best_dist - 0.0001 or (absf(dist - best_dist) <= 0.0001 and eid < best_id):
			best_dist = dist
			best_id = eid

	return best_id


# Hàm tính hệ số giáp hướng dựa trên góc tấn công: đánh chính diện trước mặt (giảm 80%), đánh sườn (100%), đánh sau lưng (tăng +25%).
static func directional_armor_multiplier(
	attacker_pos: Vector3, # Tọa độ bên tấn công
	target_pos: Vector3,   # Tọa độ mục tiêu bị tấn công
	target_facing: Vector3, # Hướng mặt của mục tiêu đang nhìn
	has_fang_weapon: bool = false # Có Nanh Phá Giáp (UC48) hay không
) -> float:
	# Bước 1: Xác định hướng mặt mục tiêu trên mặt phẳng XZ
	var flat_facing := Vector2(target_facing.x, target_facing.z)
	if flat_facing.length_squared() < 0.00001:
		flat_facing = Vector2(0.0, -1.0)
	else:
		flat_facing = flat_facing.normalized()

	# Bước 2: Xác định hướng từ mục tiêu hướng về phía kẻ tấn công
	var to_attacker := Vector2(attacker_pos.x - target_pos.x, attacker_pos.z - target_pos.z)
	if to_attacker.length_squared() < 0.00001:
		return 0.7 if has_fang_weapon else 0.2
	to_attacker = to_attacker.normalized()

	# Bước 3: Tính góc lệch giữa mặt mục tiêu và hướng kẻ tấn công (dùng tích vô hướng và acos)
	var dot_val := clampf(flat_facing.dot(to_attacker), -1.0, 1.0)
	var angle_deg := rad_to_deg(acos(dot_val))
	
	# Bước 4: So sánh góc lệch để phân loại hướng tấn công và trả về hệ số tương ứng
	if angle_deg <= 60.0 + 0.0001:
		return 0.7 if has_fang_weapon else 0.2  # Chính diện trước mặt: 0.7 với Nanh Phá Giáp, 0.2 mặc định
	if angle_deg <= 135.0 + 0.0001:
		return 1.0  # Bên sườn: nhận 100% sát thương chuẩn
	return 1.25     # Sau lưng: đánh chí mạng tăng +25% sát thương


# Hàm tính sát thương kết hợp thêm yếu tố giáp hướng (trước mặt / sườn / lưng).
static func damage_with_direction(
	base: int,          # Sát thương gốc
	level: int,         # Cấp độ
	attacker_type: int, # Binh chủng tấn công
	target_type: int,   # Binh chủng phòng thủ
	weapon: int,        # Cấp vũ khí
	dir_mult: float     # Hệ số giáp hướng
) -> int:
	# Bước 1: Tính hệ số vũ khí
	var w_mult: float = 1.0 + 0.1 * float(maxi(0, weapon))
	# Bước 2: Nhân toàn bộ các hệ số (gốc, cấp, vũ khí, khắc chế, giáp hướng)
	var raw: float = float(base) * level_multiplier(level) * w_mult * counter_multiplier(attacker_type, target_type) * dir_mult
	# Bước 3: Đảm bảo sát thương tối thiểu là 1 và làm tròn chuẩn
	return maxi(1, int(floor(raw + 0.5)))
