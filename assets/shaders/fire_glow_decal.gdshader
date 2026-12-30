shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 glow_color : source_color = vec4(0.88, 0.48, 0.17, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float falloff = pow(max(0.0, 1.0 - r), 2.35);
	ALBEDO = glow_color.rgb * falloff * intensity;
	ALPHA = falloff * clamp(intensity, 0.0, 1.0);
}
