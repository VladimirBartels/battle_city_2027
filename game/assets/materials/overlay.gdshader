shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

// A see-through coat: the protection bubble, and the `material_overlay` of a tank that flashes or is frozen.
// It moves the cleats like the material under it, so that it lies on them.

#include "res://game/assets/materials/tracks.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 top_color : source_color = vec3(1.0);
// The tone mapping darkens plain colors, so they are brightened here.
uniform float light = 1.5;
// How much the coat covers: everywhere, at the outline, on surfaces that face up.
uniform float cover : hint_range(0.0, 1.0) = 0.0;
uniform float edge_cover : hint_range(0.0, 1.0) = 0.0;
uniform float edge_power = 2.5;
uniform float top_cover : hint_range(0.0, 1.0) = 0.0;
// Seconds for one flash, half of it without the coat. 0: always on. 3600 s, when TIME restarts, must be a multiple.
uniform float period = 0.0;

varying float up;

void vertex() {
	run_track(VERTEX, NORMAL, UV2, CUSTOM0);
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
	float top = smoothstep(0.55, 0.95, up);
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), edge_power);
	float shown = period > 0.0 ? smoothstep(-0.35, 0.35, sin(TIME / period * TAU)) : 1.0;
	ALBEDO = mix(color, top_color, top) * light;
	ALPHA = clamp(max(cover, top_cover * top) + edge_cover * edge, 0.0, 1.0) * shown;
}
