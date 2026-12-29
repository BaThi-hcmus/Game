shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 day_shore_mud_color : source_color = vec4(0.225, 0.195, 0.148, 1.0);
uniform vec4 day_shallow_color : source_color = vec4(0.365, 0.380, 0.295, 1.0);
uniform vec4 day_mid_color : source_color = vec4(0.205, 0.315, 0.325, 1.0);
uniform vec4 day_deep_color : source_color = vec4(0.105, 0.195, 0.235, 1.0);

uniform vec4 night_shore_mud_color : source_color = vec4(0.115, 0.155, 0.185, 1.0);
uniform vec4 night_shallow_color : source_color = vec4(0.205, 0.285, 0.355, 1.0);
uniform vec4 night_mid_color : source_color = vec4(0.110, 0.185, 0.265, 1.0);
uniform vec4 night_deep_color : source_color = vec4(0.045, 0.095, 0.168, 1.0);

uniform vec4 sky_sheen_day : source_color = vec4(0.45, 0.52, 0.55, 1.0);
uniform vec4 sky_sheen_night : source_color = vec4(0.30, 0.40, 0.52, 1.0);

uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 map_bounds = vec4(-200.0, -220.0, 480.0, 440.0);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 duv = clamp((wp - map_bounds.xy) / map_bounds.zw, vec2(0.001), vec2(0.999));

	// Per-pixel smooth depth [0..1] from TerrainView depth texture
	float raw_d = texture(depth_map, duv).r;
	vec3 n_macro = texture(tex_noise, wp / 24.0 + vec2(TIME * 0.002, TIME * 0.0015)).rgb;
	float d = clamp(raw_d + (n_macro.r - 0.5) * 0.07 * smoothstep(0.03, 0.35, raw_d), 0.0, 1.0);

	// 4-stop seamless shore-mud -> misty shallow -> mid -> deep lake gradient (matches refs/dem_trai_linh.png)
	vec3 c_mud = mix(day_shore_mud_color.rgb, night_shore_mud_color.rgb, night_factor);
	vec3 c_shallow = mix(day_shallow_color.rgb, night_shallow_color.rgb, night_factor);
	vec3 c_mid = mix(day_mid_color.rgb, night_mid_color.rgb, night_factor);
	vec3 c_deep = mix(day_deep_color.rgb, night_deep_color.rgb, night_factor);

	// Seamless 0..10cm wet mud feathering hides any polygon intersection line at WATER_Y
	vec3 water_col = mix(c_mud, c_shallow, smoothstep(0.0, 0.11, d));
	water_col = mix(water_col, c_mid, smoothstep(0.10, 0.42, d));
	water_col = mix(water_col, c_deep, smoothstep(0.36, 0.90, d));

	// Isotropic dual-rotated soft ripples (no horizontal bands, zero repeating grid wallpaper!)
	vec2 r_uv1 = (vec2(wp.x * 0.866 - wp.y * 0.5, wp.x * 0.5 + wp.y * 0.866) / 14.5) + vec2(TIME * 0.007, TIME * 0.005);
	vec2 r_uv2 = (vec2(wp.x * 0.643 + wp.y * 0.766, -wp.x * 0.766 + wp.y * 0.643) / 19.3) - vec2(TIME * 0.005, TIME * 0.006);
	float w1 = texture(tex_noise, r_uv1).g;
	float w2 = texture(tex_noise, r_uv2).b;
	float open_water = smoothstep(0.12, 0.55, d);
	float ripple = ((w1 + w2) * 0.5 - 0.5) * open_water;

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.8) * (0.18 + 0.82 * open_water);
	vec3 sheen = mix(sky_sheen_day.rgb, sky_sheen_night.rgb, night_factor);

	water_col = mix(water_col, sheen, fresnel * 0.22);
	water_col += sheen * (ripple * 0.035);

	ALBEDO = clamp(water_col, vec3(0.01), vec3(0.90));
	ROUGHNESS = clamp(mix(0.48, 0.20, open_water) - ripple * 0.03, 0.14, 0.65);
	METALLIC = 0.03;
}
