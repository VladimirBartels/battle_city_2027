shader_type spatial;
// Looks like toy_paint.tres, with tracks that run.
render_mode diffuse_lambert;

#include "res://game/assets/materials/tracks.gdshaderinc"

void vertex() {
	run_track(VERTEX, NORMAL, UV2, CUSTOM0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.5;
}
