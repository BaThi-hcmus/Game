class_name AtmosphereController
extends Node

var theme: ArtThemeResource = null
var sun_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var sky_mat: ProceduralSkyMaterial = null

var _last_sky_bake_t: float = -10.0
var sky_bake_count: int = 0
var current_night_factor: float = 0.0


func setup(
	p_theme: ArtThemeResource,
	p_sun: DirectionalLight3D,
	p_world_env: WorldEnvironment,
	p_sky_mat: ProceduralSkyMaterial
) -> void:
	theme = p_theme
	sun_light = p_sun
	world_env = p_world_env
	sky_mat = p_sky_mat
	_configure_static_env()


func _configure_static_env() -> void:
	if theme == null:
		return
	if sun_light != null:
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun_light.directional_shadow_split_1 = theme.directional_shadow_split_1
		sun_light.directional_shadow_blend_splits = true
		sun_light.shadow_blur = 3.2
		sun_light.shadow_bias = 0.035
		sun_light.shadow_normal_bias = 1.35
	if world_env != null and world_env.environment != null:
		var e := world_env.environment
		e.tonemap_mode = theme.tonemap_mode_id as Environment.ToneMapper
		e.adjustment_enabled = theme.adjust_enabled
		e.adjustment_saturation = theme.adjust_saturation
		e.adjustment_contrast = theme.adjust_contrast
		e.adjustment_brightness = theme.adjust_brightness
		e.tonemap_exposure = theme.tonemap_exposure
		e.tonemap_white = theme.tonemap_white
		e.background_mode = Environment.BG_SKY
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		e.fog_density = theme.fog_density
		e.fog_sky_affect = theme.fog_sky_affect


func apply_day_baseline(fog_allowed: bool = true) -> void:
	_configure_static_env()
	apply_cycle(0.35, true, fog_allowed)


func apply_cycle(time_t: float, force_sky_bake: bool = false, fog_allowed: bool = true) -> void:
	if theme == null:
		return
	var t := fposmod(time_t, 1.0)
	current_night_factor = DayNight.night_factor(t)

	var l_col: Color
	var l_en: float
	var l_pitch: float
	var l_yaw: float
	var amb_col: Color
	var amb_en: float
	var fog_col: Color
	var s_top: Color
	var s_hor: Color

	if t < 0.20 or t >= 0.80:
		# Night
		l_col = theme.night_moon_color
		l_en = theme.night_moon_energy
		l_pitch = theme.night_moon_pitch_deg
		l_yaw = theme.night_moon_yaw_deg
		amb_col = theme.night_ambient_color
		amb_en = theme.night_ambient_energy
		fog_col = theme.night_fog_color
		s_top = theme.night_sky_top_color
		s_hor = theme.night_sky_horizon_color
	elif t < 0.26:
		# Night -> Dawn
		var k := smoothstep(0.20, 0.26, t)
		l_col = theme.night_moon_color.lerp(theme.dawn_sun_color, k)
		l_en = lerpf(theme.night_moon_energy, theme.dawn_sun_energy, k)
		l_pitch = lerpf(theme.night_moon_pitch_deg, theme.dawn_sun_pitch_deg, k)
		l_yaw = lerpf_angle_deg(theme.night_moon_yaw_deg, theme.dawn_sun_yaw_deg, k)
		amb_col = theme.night_ambient_color.lerp(theme.dawn_ambient_color, k)
		amb_en = lerpf(theme.night_ambient_energy, theme.dawn_ambient_energy, k)
		fog_col = theme.night_fog_color.lerp(theme.dawn_fog_color, k)
		s_top = theme.night_sky_top_color.lerp(theme.dawn_sky_top_color, k)
		s_hor = theme.night_sky_horizon_color.lerp(theme.dawn_sky_horizon_color, k)
	elif t < 0.33:
		# Dawn -> Day
		var k := smoothstep(0.26, 0.33, t)
		l_col = theme.dawn_sun_color.lerp(theme.day_sun_color, k)
		l_en = lerpf(theme.dawn_sun_energy, theme.day_sun_energy, k)
		l_pitch = lerpf(theme.dawn_sun_pitch_deg, theme.day_sun_pitch_deg, k)
		l_yaw = lerpf_angle_deg(theme.dawn_sun_yaw_deg, theme.day_sun_yaw_deg, k)
		amb_col = theme.dawn_ambient_color.lerp(theme.day_ambient_color, k)
		amb_en = lerpf(theme.dawn_ambient_energy, theme.day_ambient_energy, k)
		fog_col = theme.dawn_fog_color.lerp(theme.day_fog_color, k)
		s_top = theme.dawn_sky_top_color.lerp(theme.day_sky_top_color, k)
		s_hor = theme.dawn_sky_horizon_color.lerp(theme.day_sky_horizon_color, k)
	elif t < 0.67:
		# Day (gentle sun sweep across afternoon-angled arc to keep dramatic medieval shadows)
		var day_u := (t - 0.33) / 0.34
		var arch := sin(day_u * PI)
		l_col = theme.day_sun_color
		l_en = theme.day_sun_energy
		l_pitch = theme.day_sun_pitch_deg - 4.0 * arch
		l_yaw = lerpf(theme.day_sun_yaw_deg - 6.0, theme.day_sun_yaw_deg + 36.0, day_u)
		amb_col = theme.day_ambient_color
		amb_en = theme.day_ambient_energy
		fog_col = theme.day_fog_color
		s_top = theme.day_sky_top_color
		s_hor = theme.day_sky_horizon_color
	elif t < 0.74:
		# Day -> Dusk
		var k := smoothstep(0.67, 0.74, t)
		l_col = theme.day_sun_color.lerp(theme.dusk_sun_color, k)
		l_en = lerpf(theme.day_sun_energy, theme.dusk_sun_energy, k)
		l_pitch = lerpf(theme.day_sun_pitch_deg, theme.dusk_sun_pitch_deg, k)
		l_yaw = lerpf_angle_deg(theme.day_sun_yaw_deg + 36.0, theme.dusk_sun_yaw_deg, k)
		amb_col = theme.day_ambient_color.lerp(theme.dusk_ambient_color, k)
		amb_en = lerpf(theme.day_ambient_energy, theme.dusk_ambient_energy, k)
		fog_col = theme.day_fog_color.lerp(theme.dusk_fog_color, k)
		s_top = theme.day_sky_top_color.lerp(theme.dusk_sky_top_color, k)
		s_hor = theme.day_sky_horizon_color.lerp(theme.dusk_sky_horizon_color, k)
	else:
		# Dusk -> Night (0.74 .. 0.80)
		var k := smoothstep(0.74, 0.80, t)
		l_col = theme.dusk_sun_color.lerp(theme.night_moon_color, k)
		l_en = lerpf(theme.dusk_sun_energy, theme.night_moon_energy, k)
		l_pitch = lerpf(theme.dusk_sun_pitch_deg, theme.night_moon_pitch_deg, k)
		l_yaw = lerpf_angle_deg(theme.dusk_sun_yaw_deg, theme.night_moon_yaw_deg, k)
		amb_col = theme.dusk_ambient_color.lerp(theme.night_ambient_color, k)
		amb_en = lerpf(theme.dusk_ambient_energy, theme.night_ambient_energy, k)
		fog_col = theme.dusk_fog_color.lerp(theme.night_fog_color, k)
		s_top = theme.dusk_sky_top_color.lerp(theme.night_sky_top_color, k)
		s_hor = theme.dusk_sky_horizon_color.lerp(theme.night_sky_horizon_color, k)

	if sun_light != null:
		sun_light.light_color = l_col
		sun_light.light_energy = l_en
		sun_light.rotation_degrees = Vector3(l_pitch, l_yaw, 0.0)

	if world_env != null and world_env.environment != null:
		var e := world_env.environment
		if e.tonemap_mode != theme.tonemap_mode_id:
			e.tonemap_mode = theme.tonemap_mode_id as Environment.ToneMapper
		if e.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		if e.reflected_light_source != Environment.REFLECTION_SOURCE_DISABLED:
			e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		e.ambient_light_color = amb_col
		e.ambient_light_energy = amb_en
		e.fog_enabled = fog_allowed
		e.fog_light_color = fog_col
		e.fog_density = theme.fog_density

	# Throttle ProceduralSkyMaterial updates to eliminate 60Hz sky cubemap re-bakes on gl_compatibility
	var dt_wrap := absf(fposmod(t - _last_sky_bake_t + 0.5, 1.0) - 0.5)
	if sky_mat != null and (force_sky_bake or _last_sky_bake_t < 0.0 or dt_wrap >= theme.sky_update_step_t):
		_last_sky_bake_t = t
		sky_bake_count += 1
		sky_mat.sky_top_color = s_top
		sky_mat.sky_horizon_color = s_hor
		sky_mat.ground_bottom_color = theme.dirt_wet_color
		sky_mat.ground_horizon_color = fog_col


static func lerpf_angle_deg(a_deg: float, b_deg: float, weight: float) -> float:
	var diff := fposmod(b_deg - a_deg + 180.0, 360.0) - 180.0
	return a_deg + diff * weight
