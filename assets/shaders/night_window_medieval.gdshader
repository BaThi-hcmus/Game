shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night_emission : hint_range(0.0, 3.0) = 0.0;
uniform vec4 base_color : source_color = vec4(0.10, 0.085, 0.075, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.68, 0.28, 1.0);

varying vec3 v_local_pos;
varying vec3 v_world_normal;

void vertex() {
	v_local_pos = VERTEX;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Glow ONLY on vertical wall window recesses (Y 0.55..2.25m), never on roof ridges or floors!
	float is_wall = 1.0 - smoothstep(0.25, 0.45, abs(v_world_normal.y));
	float in_win_y = smoothstep(0.45, 0.65, v_local_pos.y) * (1.0 - smoothstep(2.10, 2.35, v_local_pos.y));
	float win_mask = is_wall * in_win_y;
	ALBEDO = base_color.rgb;
	EMISSION = glow_color.rgb * (night_emission * win_mask);
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}
