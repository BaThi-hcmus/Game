class_name ArtThemeResource
extends Resource

@export_group("Camera")
@export_range(20.0, 75.0, 0.5) var camera_fov: float = 32.0
@export var camera_near: float = 0.2
@export var camera_far: float = 420.0
@export_range(-180.0, 180.0, 1.0) var camera_default_yaw_deg: float = 36.0
@export_range(-75.0, -20.0, 0.5) var camera_default_pitch_deg: float = -44.0
@export_range(-80.0, -20.0, 0.5) var camera_min_pitch_deg: float = -70.0
@export_range(-75.0, -15.0, 0.5) var camera_max_pitch_deg: float = -22.0
@export var camera_default_dist: float = 58.0
@export var camera_min_dist: float = 22.0
@export var camera_max_dist: float = 135.0
@export var camera_zoom_step: float = 4.0
@export_range(0.1, 0.8, 0.05) var directional_shadow_split_1: float = 0.35
@export var shadow_max_dist_high: float = 145.0
@export var shadow_max_dist_medium: float = 128.0
@export var small_deco_vis_high: float = 145.0
@export var small_deco_vis_medium: float = 128.0
@export var large_prop_vis_dist: float = 205.0
@export var cliff_vis_dist: float = 250.0
@export var mountain_vis_dist: float = 275.0

@export_group("Palette - General")
@export var grass_moss_color: Color = Color("#556035")
@export var grass_dry_color: Color = Color("#7a6a32")
@export var grass_ochre_color: Color = Color("#866030")
@export var dirt_color: Color = Color("#4a3c2e")
@export var dirt_wet_color: Color = Color("#382e24")
@export var stone_wall_color: Color = Color("#726b63")
@export var stone_mortar_color: Color = Color("#56514a")
@export var wall_moss_color: Color = Color("#414c2b")
@export var cliff_rock_color: Color = Color("#5e5a52")
@export var cliff_dark_color: Color = Color("#3f3c3a")
@export var wood_color: Color = Color("#5c402a")
@export var wood_dark_color: Color = Color("#3b291c")
@export var plaster_wall_color: Color = Color("#8c7b68")
@export var roof_slate_color: Color = Color("#4a3b33")
@export var roof_moss_color: Color = Color("#453d34")
@export var pine_foliage_color: Color = Color("#2e3b27")
@export var water_day_deep_color: Color = Color("#2f5556")
@export var water_day_shallow_color: Color = Color("#6b654d")
@export var water_night_deep_color: Color = Color("#0f1e33")
@export var water_night_shallow_color: Color = Color("#465b6e")
@export var territory_border_color: Color = Color(0.72, 0.59, 0.27, 0.38)

@export_group("Atmosphere - Cycle & Tonemap")
@export var day_night_enabled: bool = true
@export_range(0.0, 40.0, 0.1) var day_night_speed_scale: float = 1.0
@export_range(0.005, 0.1, 0.005) var sky_update_step_t: float = 0.025
@export_range(0.5, 2.0, 0.05) var tonemap_exposure: float = 1.0
@export_range(0.8, 4.0, 0.05) var tonemap_white: float = 1.15
## Environment.ToneMapper: 0 linear, 1 reinhard, 2 filmic, 3 aces
@export_range(0, 3, 1) var tonemap_mode_id: int = 2
@export var adjust_enabled: bool = false
@export_range(0.5, 2.0, 0.01) var adjust_saturation: float = 1.0
@export_range(0.5, 2.0, 0.01) var adjust_contrast: float = 1.0
@export_range(0.5, 2.0, 0.01) var adjust_brightness: float = 1.0
@export var fog_density: float = 0.0018
@export_range(0.0, 1.0, 0.05) var fog_sky_affect: float = 0.25

@export_group("Atmosphere - Dawn")
@export var dawn_sun_color: Color = Color("#e8864c")
@export var dawn_sun_energy: float = 0.72
@export var dawn_sun_pitch_deg: float = -18.0
@export var dawn_sun_yaw_deg: float = -112.0
@export var dawn_ambient_color: Color = Color("#473942")
@export var dawn_ambient_energy: float = 0.32
@export var dawn_fog_color: Color = Color("#5c4d4e")
@export var dawn_sky_top_color: Color = Color("#4d5263")
@export var dawn_sky_horizon_color: Color = Color("#8a685b")

@export_group("Atmosphere - Day")
@export var day_sun_color: Color = Color("#ffe3bc")
@export var day_sun_energy: float = 0.94
@export var day_sun_pitch_deg: float = -40.0
@export var day_sun_yaw_deg: float = -68.0
@export var day_ambient_color: Color = Color("#6b7985")
@export var day_ambient_energy: float = 0.50
@export var day_fog_color: Color = Color("#6d787d")
@export var day_sky_top_color: Color = Color("#6c7c87")
@export var day_sky_horizon_color: Color = Color("#6d787d")

@export_group("Atmosphere - Dusk")
@export var dusk_sun_color: Color = Color("#e8864c")
@export var dusk_sun_energy: float = 0.75
@export var dusk_sun_pitch_deg: float = -16.0
@export var dusk_sun_yaw_deg: float = 42.0
@export var dusk_ambient_color: Color = Color("#473942")
@export var dusk_ambient_energy: float = 0.32
@export var dusk_fog_color: Color = Color("#5c4d4e")
@export var dusk_sky_top_color: Color = Color("#3e4457")
@export var dusk_sky_horizon_color: Color = Color("#7d5a52")

@export_group("Atmosphere - Night")
@export var night_moon_color: Color = Color("#8fa8d8")
@export var night_moon_energy: float = 0.30
@export var night_moon_pitch_deg: float = -38.0
@export var night_moon_yaw_deg: float = -52.0
@export var night_ambient_color: Color = Color("#1d2b3a")
@export var night_ambient_energy: float = 0.42
@export var night_fog_color: Color = Color("#162230")
@export var night_sky_top_color: Color = Color("#121c29")
@export var night_sky_horizon_color: Color = Color("#1a2736")

@export_group("Terrain & Splatmap")
@export var terrain_macro_noise_scale: float = 22.0
@export var terrain_mid_noise_scale: float = 3.5
@export var terrain_detail_noise_scale: float = 0.45
@export var terrain_slope_rock_threshold: float = 0.22
@export_range(0.0, 1.0, 0.02) var terrain_roughness: float = 0.92
@export var splatmap_resolution: int = 256
@export var road_width_meters: float = 4.8
@export var building_dirt_margin_meters: float = 3.2
@export var camp_dirt_radius_meters: float = 9.0

@export_group("Triplanar Materials")
@export var triplanar_stone_scale: float = 0.55
@export var triplanar_wood_scale: float = 1.4
@export var triplanar_cliff_scale: float = 0.25
@export var wall_moss_height_meters: float = 0.85
@export_range(0.0, 1.0, 0.05) var wall_ao_strength: float = 0.45
@export var detail_fade_start_dist: float = 45.0
@export var detail_fade_end_dist: float = 95.0

@export_group("MultiMesh Scatter")
@export var pine_forest_cluster_density: float = 1.6
@export var pine_scale_min: float = 0.80
@export var pine_scale_max: float = 1.38
@export var grass_tuft_density: float = 5.5
@export var bush_density: float = 0.9
@export var rock_cluster_density: float = 0.45
@export var camp_prop_density: float = 1.2
@export var reed_shore_density: float = 2.4
@export var scatter_plot_chunk_size: float = 20.0

@export_group("Night Fire & Lights")
@export var fire_core_color: Color = Color("#ffb45a")
@export var fire_ground_glow_color: Color = Color("#e07a2b")
@export var fire_omni_color: Color = Color("#ffa64d")
@export_range(1, 8, 1) var max_active_omni_lights: int = 5
@export var omni_light_range: float = 12.5
@export var omni_light_attenuation: float = 1.25
@export var omni_light_energy: float = 2.15
@export var fire_ground_glow_radius: float = 8.5
@export var fire_flicker_speed: float = 7.5
@export var fire_particle_cull_dist: float = 75.0
