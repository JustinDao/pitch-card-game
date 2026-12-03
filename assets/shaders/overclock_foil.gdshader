shader_type canvas_item;

uniform vec4 foil_color_a : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform vec4 foil_color_b : source_color = vec4(0.22, 0.82, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float speed : hint_range(0.1, 4.0) = 1.15;

void fragment() {
	float t = TIME * speed;
	float diag = UV.x * 0.85 + UV.y * 0.55;

	// Primary and secondary diagonal holographic sweep bands
	float sweep1 = sin((diag - t * 0.55) * 9.424778);
	float band1 = smoothstep(0.62, 0.99, sweep1);

	float sweep2 = sin((diag * 1.7 + t * 0.35) * 6.283185);
	float band2 = smoothstep(0.78, 1.0, sweep2) * 0.55;

	// Subtle inner energy rim near edges of the emblem/card
	vec2 edge_dist = min(UV, vec2(1.0) - UV);
	float min_edge = min(edge_dist.x, edge_dist.y);
	float rim = (1.0 - smoothstep(0.0, 0.09, min_edge)) * (0.35 + 0.25 * sin(t * 2.4));

	vec3 col = mix(foil_color_a.rgb, foil_color_b.rgb, clamp(UV.x * 0.6 + 0.4 * sin(t), 0.0, 1.0));
	float alpha = clamp((band1 * 0.22 + band2 * 0.14 + rim * 0.28) * intensity, 0.0, 0.55);
	COLOR = vec4(col, alpha);
}
