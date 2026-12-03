shader_type canvas_item;

uniform vec4 bg_dark : source_color = vec4(0.055, 0.075, 0.125, 1.0);
uniform vec4 top_accent : source_color = vec4(0.62, 0.31, 0.87, 1.0);
uniform vec4 bottom_accent : source_color = vec4(0.88, 0.48, 0.18, 1.0);
uniform float grid_opacity : hint_range(0.0, 0.3) = 0.055;

void fragment() {
	vec2 uv = UV;
	vec3 base = bg_dark.rgb;

	// Subtle rival (top) vs player (bottom) atmospheric corner washes
	float top_glow = (1.0 - smoothstep(0.0, 0.72, length((uv - vec2(0.5, 0.0)) * vec2(0.85, 1.35))));
	float bot_glow = (1.0 - smoothstep(0.0, 0.72, length((uv - vec2(0.5, 1.0)) * vec2(0.85, 1.35))));
	base += top_accent.rgb * top_glow * 0.11;
	base += bottom_accent.rgb * bot_glow * 0.11;

	// Faint tactical blueprint grid + center duel ring
	vec2 scaled = uv * vec2(28.0, 14.0);
	vec2 cell = abs(fract(scaled - 0.5) - 0.5);
	float line = 1.0 - smoothstep(0.0, 0.045, min(cell.x, cell.y));

	vec2 centered = (uv - vec2(0.5)) * vec2(1.8, 1.0);
	float dist = length(centered);
	float ring = (1.0 - smoothstep(0.0, 0.012, abs(dist - 0.34))) * (0.5 + 0.5 * sin(TIME * 1.2));

	vec3 grid_col = mix(top_accent.rgb, bottom_accent.rgb, uv.y);
	base += grid_col * (line * grid_opacity + ring * 0.08);

	// Soft dark outer vignette so foreground cards and text pop cleanly
	float vig = smoothstep(0.35, 0.95, length(uv - vec2(0.5)) * 1.25);
	base *= (1.0 - vig * 0.32);

	COLOR = vec4(base, 1.0);
}
