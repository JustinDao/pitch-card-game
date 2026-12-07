shader_type canvas_item;

uniform vec2 mouse_uv = vec2(0.5, 0.5);
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(0.86, 0.95, 1.0, 1.0);

void fragment() {
	if (hover_amount <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		// Diagonal specular gloss band that tracks pointer position
		float shift = (mouse_uv.x - 0.5) * 0.95 + (mouse_uv.y - 0.5) * 0.55;
		float diag = (UV.x * 0.72 + UV.y * 0.48) - (0.60 + shift * 0.65);
		float band = exp(-diag * diag * 42.0) * 0.24;

		// Soft localized radial gloss directly under the cursor
		vec2 d = (UV - mouse_uv) * vec2(1.0, 1.45);
		float spot = exp(-dot(d, d) * 6.5) * 0.16;

		// Subtle edge rim catch-light biased toward the tilted edge
		vec2 edge = min(UV, vec2(1.0) - UV);
		float min_e = min(edge.x, edge.y);
		float rim = (1.0 - smoothstep(0.0, 0.055, min_e)) * 0.20;

		float alpha = clamp((band + spot + rim) * hover_amount, 0.0, 0.30);
		vec3 col = mix(vec3(1.0), tint_color.rgb, 0.45);
		COLOR = vec4(col, alpha);
	}
}
