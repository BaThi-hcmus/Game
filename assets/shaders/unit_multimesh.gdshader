shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float lod_disable_dist = 85.0;

varying float v_hit_flash;
varying float v_tint_var;

vec3 rotate_x_around(vec3 p, vec3 pivot, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec3 d = p - pivot;
	return pivot + vec3(d.x, d.y * c - d.z * s, d.y * s + d.z * c);
}

vec3 rotate_x_dir(vec3 n, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec3(n.x, n.y * c - n.z * s, n.y * s + n.z * c);
}

void vertex() {
	float state = floor(INSTANCE_CUSTOM.x + 0.5);
	float phase = INSTANCE_CUSTOM.y;
	v_hit_flash = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;
	v_tint_var = 0.94 + seed * 0.12;

	// Bien the chieu cao nhe (95%..105%) de doi hinh trong tu nhien
	VERTEX *= (0.95 + seed * 0.10);

	float part_id = floor(UV.x + 0.5);
	vec3 pivot = vec3(UV.y, UV2.x, UV2.y);

	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = distance(CAMERA_POSITION_WORLD, inst_world);

	if (state > 2.5) {
		// DIE: nga toan than xuong mat dat quanh got chan
		float fall_ang = clamp(phase, 0.0, 1.0) * 1.50;
		vec3 ground_piv = vec3(0.0, 0.08, 0.0);
		VERTEX = rotate_x_around(VERTEX, ground_piv, fall_ang);
		NORMAL = rotate_x_dir(NORMAL, fall_ang);
	} else if (cam_dist < lod_disable_dist) {
		float ang = 0.0;
		if (state < 0.5) {
			// IDLE: tho nhe
			float breath = sin(TIME * 2.2 + seed * 6.2831);
			if (part_id < 0.5) {
				VERTEX.y += breath * 0.015;
			} else if (part_id == 2.0 || part_id == 3.0) {
				ang = breath * 0.05;
			}
		} else if (state < 1.5) {
			// RUN: vung tay chan theo pha chay
			float s = sin(TIME * 11.0 + phase);
			if (part_id == 4.0) {
				ang = s * 0.65;
			} else if (part_id == 5.0) {
				ang = -s * 0.65;
			} else if (part_id == 2.0) {
				ang = -s * 0.50;
			} else if (part_id == 3.0) {
				ang = s * 0.50;
			} else if (part_id == 0.0) {
				ang = -0.10;
			}
		} else {
			// ATTACK: vung tay phai chem / ban manh
			float swing = sin(clamp(phase, 0.0, 1.0) * 3.14159);
			if (part_id == 3.0) {
				ang = mix(-1.25, 0.90, clamp(phase, 0.0, 1.0));
			} else if (part_id == 2.0) {
				ang = 0.35 * swing;
			} else if (part_id == 0.0) {
				ang = -0.18 * swing;
			}
		}

		if (abs(ang) > 0.001) {
			VERTEX = rotate_x_around(VERTEX, pivot, ang);
			NORMAL = rotate_x_dir(NORMAL, ang);
		}
	}
}

void fragment() {
	vec3 base_col = COLOR.rgb * vec3(0.84, 0.82, 0.78) * v_tint_var;
	ALBEDO = mix(base_col, vec3(1.0, 0.90, 0.78), clamp(v_hit_flash, 0.0, 1.0));
	ROUGHNESS = 0.84;
	METALLIC = 0.08;
}
