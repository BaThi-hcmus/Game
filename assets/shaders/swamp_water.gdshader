shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 day_shallow_mud_color : source_color = vec4(0.220, 0.215, 0.130, 1.0);
uniform vec4 day_mid_color : source_color = vec4(0.085, 0.145, 0.185, 1.0);
uniform vec4 day_deep_color : source_color = vec4(0.055, 0.105, 0.155, 1.0);

uniform vec4 night_shallow_mud_color : source_color = vec4(0.110, 0.145, 0.165, 1.0);
uniform vec4 night_mid_color : source_color = vec4(0.075, 0.120, 0.168, 1.0);
uniform vec4 night_deep_color : source_color = vec4(0.047, 0.086, 0.141, 1.0);

uniform vec4 algae_fresh_color : source_color = vec4(0.353, 0.471, 0.173, 1.0);
uniform vec4 algae_bright_color : source_color = vec4(0.471, 0.561, 0.220, 1.0);
uniform vec4 algae_dark_color : source_color = vec4(0.260, 0.325, 0.135, 1.0);

uniform vec4 sky_sheen_day : source_color = vec4(0.52, 0.62, 0.68, 1.0);
uniform vec4 sky_sheen_night : source_color = vec4(0.28, 0.38, 0.50, 1.0);

uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 map_bounds = vec4(-200.0, -220.0, 620.0, 500.0);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 duv = clamp((wp - map_bounds.xy) / map_bounds.zw, vec2(0.001), vec2(0.999));

	float raw_d = texture(depth_map, duv).r;
	vec3 n_macro = texture(tex_noise, wp / 26.0 + vec2(TIME * 0.0008, TIME * 0.0005)).rgb;
	vec3 n_mid = texture(tex_noise, (wp + vec2(19.3, -11.7)) / 8.5).rgb;
	vec3 n_fine = texture(tex_noise, (wp + vec2(-7.1, 23.4)) / 2.2).rgb;

	float d = clamp(raw_d + (n_macro.r - 0.5) * 0.08 * smoothstep(0.02, 0.35, raw_d), 0.0, 1.0);

	// Murky swamp water: brownish-olive silt in shallows -> dark slate-blue in deep channels
	vec3 c_shal = mix(day_shallow_mud_color.rgb, night_shallow_mud_color.rgb, night_factor);
	vec3 c_mid = mix(day_mid_color.rgb, night_mid_color.rgb, night_factor);
	vec3 c_deep = mix(day_deep_color.rgb, night_deep_color.rgb, night_factor);

	vec3 water_col = mix(c_shal, c_mid, smoothstep(0.04, 0.42, d));
	water_col = mix(water_col, c_deep, smoothstep(0.38, 0.88, d));

	// Subtle suspended silt swirls in shallow murky water
	float silt = (n_mid.g - 0.5) * 0.07 * (1.0 - smoothstep(0.15, 0.65, d));
	water_col += vec3(silt * 1.1, silt * 1.0, silt * 0.6);

	// Floating moss / algae / duckweed mats (dense near shores & shallows, open reflective channels in center)
	float algae_field = n_macro.g * 0.52 + n_mid.r * 0.33 + n_fine.b * 0.15;
	float shallow_bias = smoothstep(0.45, 0.04, d) * 0.18;
	float algae_mask = smoothstep(0.66, 0.72, algae_field + shallow_bias);

	vec3 algae_col = mix(algae_dark_color.rgb, algae_fresh_color.rgb, smoothstep(0.28, 0.65, n_mid.b));
	algae_col = mix(algae_col, algae_bright_color.rgb, smoothstep(0.55, 0.85, n_fine.r));
	// Dim algae naturally at night
	algae_col *= mix(1.0, 0.34, night_factor);

	// Open water sky reflection (Fresnel) & gentle isotropic ripples
	vec2 r_uv1 = (vec2(wp.x * 0.866 - wp.y * 0.5, wp.x * 0.5 + wp.y * 0.866) / 14.0) + vec2(TIME * 0.005, TIME * 0.003);
	vec2 r_uv2 = (vec2(wp.x * 0.643 + wp.y * 0.766, -wp.x * 0.766 + wp.y * 0.643) / 19.0) - vec2(TIME * 0.004, TIME * 0.005);
	float w1 = texture(tex_noise, r_uv1).g;
	float w2 = texture(tex_noise, r_uv2).b;
	float open_water = smoothstep(0.08, 0.50, d);
	float ripple = ((w1 + w2) * 0.5 - 0.5) * open_water;

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.4) * (0.38 + 0.62 * open_water);
	vec3 sheen = mix(sky_sheen_day.rgb, sky_sheen_night.rgb, night_factor);
	float sheen_mix = mix(0.56, 0.48, night_factor);

	water_col = mix(water_col, sheen, fresnel * sheen_mix);
	water_col += sheen * (ripple * 0.055);

	// Composite matte moss/algae mats over glossy reflective murky water
	vec3 final_col = mix(water_col, algae_col, algae_mask);

	ALBEDO = clamp(final_col, vec3(0.02), vec3(0.88));
	EMISSION = water_col * (night_factor * 0.25 * (1.0 - algae_mask));
	ROUGHNESS = mix(clamp(mix(0.32, 0.14, open_water) - ripple * 0.04, 0.10, 0.48), 0.88, algae_mask);
	METALLIC = mix(0.05, 0.0, algae_mask);
}
