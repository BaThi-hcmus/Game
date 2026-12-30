class_name CitadelTerrain
extends RefCounted

## Cao nguyen Thanh Dich dai quy mo (gap >5 lan dien tich cu):
## Tam tai (430, -260), cao nguyen 296 x 252m (cao 19m), noi thanh 64 x 46m (+2.5m), duong doc rong 24m.

const CENTER := Vector2(430.0, -260.0)
const RX := 172.0
const RZ := 148.0
const PLATEAU_H := 19.0
const CLIFF_SKIRT := 13.0

const KEEP_CENTER := Vector2(430.0, -304.0)
const KEEP_HW := 32.0
const KEEP_HD := 23.0
const KEEP_EXTRA_H := 2.5

const RAMP_HALF_W := 12.0 # 24m wide for 500-unit armies
const RAMP_SKIRT := 8.0
const RAMP_POINTS := [
	Vector2(430.0, -166.0),
	Vector2(434.0, -148.0),
	Vector2(448.0, -134.0),
	Vector2(472.0, -124.0),
	Vector2(506.0, -118.0),
	Vector2(544.0, -116.0),
	Vector2(582.0, -117.0),
	Vector2(615.0, -118.0),
]

static var _cum_len: PackedFloat32Array = PackedFloat32Array()
static var _total_len: float = 0.0


static func _ensure_ramp_lengths() -> void:
	if not _cum_len.is_empty():
		return
	_cum_len.resize(RAMP_POINTS.size())
	_cum_len[0] = 0.0
	var acc := 0.0
	for i in range(1, RAMP_POINTS.size()):
		acc += RAMP_POINTS[i - 1].distance_to(RAMP_POINTS[i])
		_cum_len[i] = acc
	_total_len = acc


static func ramp_closest(p: Vector2) -> Vector2:
	_ensure_ramp_lengths()
	var best_d := INF
	var best_t := 0.0
	for i in range(RAMP_POINTS.size() - 1):
		var a: Vector2 = RAMP_POINTS[i]
		var b: Vector2 = RAMP_POINTS[i + 1]
		var ab := b - a
		var ab_len_sq := ab.length_squared()
		var seg_t := 0.0 if ab_len_sq < 0.0001 else clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest := a + ab * seg_t
		var d := p.distance_to(closest)
		if d < best_d:
			best_d = d
			var s := _cum_len[i] + seg_t * sqrt(ab_len_sq)
			best_t = s / maxf(0.001, _total_len)
	return Vector2(best_d, best_t)


static func apply_height(x: float, z: float, base_h: float) -> float:
	if x < 235.0 or x > 660.0 or z < -430.0 or z > -80.0:
		return base_h

	var h := base_h
	var p := Vector2(x, z)

	# 1. Giant Oval Plateau (296 x 252m, height 19m)
	var en := Vector2((x - CENTER.x) / RX, (z - CENTER.y) / RZ).length()
	var skirt_norm := CLIFF_SKIRT / 136.0
	if en <= 1.0:
		h = PLATEAU_H
	elif en < 1.0 + skirt_norm:
		var t := smoothstep(1.0 + skirt_norm, 1.0, en)
		var strata := sin(t * TAU * 4.0) * 0.025 * (1.0 - absf(t * 2.0 - 1.0))
		h = lerpf(base_h, PLATEAU_H, clampf(t + strata, 0.0, 1.0))

	# 2. Inner keep raised dais (+2.5m) & wide 16m walkable south ramp
	var kx := absf(x - KEEP_CENTER.x)
	var kz := absf(z - KEEP_CENTER.y)
	if kx <= KEEP_HW + 2.5 and kz <= KEEP_HD + 2.5 and en <= 1.0:
		var edge_d := maxf(kx - KEEP_HW, kz - KEEP_HD)
		if edge_d <= 0.0:
			h = PLATEAU_H + KEEP_EXTRA_H
		else:
			var kt := smoothstep(2.5, 0.0, edge_d)
			h = lerpf(h, PLATEAU_H + KEEP_EXTRA_H, kt)
	# Wide 16m walkable stair slope on south face of inner keep (z: -281 .. -271, |x - 430| <= 8.5)
	if absf(x - KEEP_CENTER.x) <= 8.5 and z >= -281.5 and z <= -270.5:
		var st := smoothstep(-270.5, -281.0, z)
		var sw := smoothstep(8.5, 7.0, absf(x - KEEP_CENTER.x))
		h = maxf(h, PLATEAU_H + KEEP_EXTRA_H * st * sw)

	# 2b. Deep Center Lake basin at Plaza (430, -242): 27x21m oval, 2.5m deep below plateau (19m -> 16.5m)
	if en <= 0.85:
		var ld := Vector2((x - 430.0) / 13.5, (z + 242.0) / 10.5).length()
		if ld < 1.0:
			var lt := smoothstep(1.0, 0.35, ld)
			h = lerpf(h, PLATEAU_H - 2.5, lt)

	# 3. Wide 24m curved earth ramp sweeping down from south gate to eastern plain
	var rc := ramp_closest(p)
	var r_dist := rc.x
	var r_t := rc.y
	if r_dist <= RAMP_HALF_W + RAMP_SKIRT and r_t > 0.0:
		var ramp_y := lerpf(PLATEAU_H, base_h, smoothstep(0.02, 0.96, r_t))
		if r_dist <= RAMP_HALF_W:
			h = ramp_y
		else:
			var side_t := smoothstep(RAMP_HALF_W + RAMP_SKIRT, RAMP_HALF_W, r_dist)
			h = lerpf(h, ramp_y, side_t)

	return h
