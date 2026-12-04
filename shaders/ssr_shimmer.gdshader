shader_type canvas_item;

uniform vec4 shine_color : source_color = vec4(1.0, 0.96, 0.85, 0.72);
uniform float shine_speed : hint_range(0.1, 3.0) = 0.75;
uniform float shine_width : hint_range(0.02, 0.35) = 0.14;
uniform float shine_angle : hint_range(-1.5, 1.5) = 0.65;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float sweep = fract(TIME * shine_speed) * 2.6 - 0.8;
	float diag = UV.x + UV.y * shine_angle;
	float dist = abs(diag - sweep);
	float shine = smoothstep(shine_width, 0.0, dist);
	vec3 final_rgb = mix(tex.rgb, shine_color.rgb, shine * shine_color.a);
	COLOR = vec4(final_rgb, tex.a);
}
