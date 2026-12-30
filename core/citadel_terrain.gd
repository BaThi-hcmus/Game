class_name CitadelTerrain
extends RefCounted

## Tinh do cao cao nguyen Thanh Dich (19m), vach da doc dung, duong doc rong 24m va nen noi thanh (+2.5m).
## Tach khoi terrain_gen.gd de giu core gon gang.

const CENTER := Vector2(295.0, -115.0)
const RX := 68.0
const RZ := 60.0
const PLATEAU_H := 19.0
const CLIFF_SKIRT := 11.5

const KEEP_CENTER := Vector2(295.0, -131.0)
const KEEP_HW := 17.0
const KEEP_HD := 13.0
const KEEP_EXTRA_H := 2.5

const RAMP_HALF_W := 12.0 # 24m wide for 500-unit armies
const RAMP_SKIRT := 7.5
const RAMP_POINTS := [
	Vector2(295.0, -57.0),
	Vector2(297.0, -50.0),
	Vector2(305.0, -45.0),
	Vector2(320.0, -42.5),
	Vector2(340.0, -41.5),
	Vector2(360.0, -42.5),
	Vector2(382.0, -45.0),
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
	## Tra ve Vector2(dist_from_centerline, normalized_t 0..1 tu dinh xuong chan doc).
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
	# Quick AABB reject so 95% of map pays almost zero cost
	if x < 210.0 or x > 405.0 or z < -190.0 or z > -28.0:
		return base_h

	var h := base_h
	var p := Vector2(x, z)

	# 1. Oval plateau (136 x 120m, height 19m) with steep stratified cliff rim
	var en := Vector2((x - CENTER.x) / RX, (z - CENTER.y) / RZ).length()
	var skirt_norm := CLIFF_SKIRT / 64.0
	if en <= 1.0:
		h = PLATEAU_H
	elif en < 1.0 + skirt_norm:
		var t := smoothstep(1.0 + skirt_norm, 1.0, en)
		# Subtle horizontal strata ledges on the cliff face
		var strata := sin(t * TAU * 4.0) * 0.025 * (1.0 - absf(t * 2.0 - 1.0))
		h = lerpf(base_h, PLATEAU_H, clampf(t + strata, 0.0, 1.0))

	# 2. Inner keep raised dais (+2.5m) + south grand staircase ramp
	var kx := absf(x - KEEP_CENTER.x)
	var kz := absf(z - KEEP_CENTER.y)
	if kx <= KEEP_HW + 2.0 and kz <= KEEP_HD + 2.0 and en <= 1.0:
		var edge_d := maxf(kx - KEEP_HW, kz - KEEP_HD)
		if edge_d <= 0.0:
			h = PLATEAU_H + KEEP_EXTRA_H
		else:
			var kt := smoothstep(2.0, 0.0, edge_d)
			h = lerpf(h, PLATEAU_H + KEEP_EXTRA_H, kt)
	# Grand staircase ramp on south side of inner keep (z from -118 to -111, |x - 295| <= 5.5)
	if absf(x - KEEP_CENTER.x) <= 6.2 and z >= -118.5 and z <= -110.5:
		var st := smoothstep(-110.5, -118.0, z)
		var sw := smoothstep(6.2, 4.8, absf(x - KEEP_CENTER.x))
		h = maxf(h, PLATEAU_H + KEEP_EXTRA_H * st * sw)

	# 3. Wide 24m curved earth ramp sweeping down from south gate to eastern plain
	var rc := ramp_closest(p)
	var r_dist := rc.x
	var r_t := rc.y
	if r_dist <= RAMP_HALF_W + RAMP_SKIRT:
		# Smooth S-curve profile from 19m down to plain (~0.4m)
		var ramp_y := lerpf(PLATEAU_H, base_h, smoothstep(0.02, 0.96, r_t))
		if r_dist <= RAMP_HALF_W:
			h = maxf(h, ramp_y)
		else:
			var side_t := smoothstep(RAMP_HALF_W + RAMP_SKIRT, RAMP_HALF_W, r_dist)
			h = maxf(h, lerpf(base_h, ramp_y, side_t))

	return h
