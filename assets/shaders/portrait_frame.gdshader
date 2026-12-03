shader_type canvas_item;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float shield_glow : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hit_color : source_color = vec4(1.0, 0.22, 0.30, 1.0);
uniform vec4 shield_color : source_color = vec4(0.22, 0.78, 0.98, 1.0);

void fragment() {
	vec2 edge_d = min(UV, vec2(1.0) - UV);
	float edge = min(edge_d.x, edge_d.y);
	float pulse = 0.75 + 0.25 * sin(TIME * 3.2);
	float ward_rim = (1.0 - smoothstep(0.0, 0.13, edge)) * shield_glow * pulse;

	vec3 col = mix(shield_color.rgb, mix(hit_color.rgb, vec3(1.0), 0.35), step(0.01, hit_flash));
	float alpha = clamp(max(ward_rim * 0.72, hit_flash * 0.68), 0.0, 0.85);
	COLOR = vec4(col, alpha);
}
