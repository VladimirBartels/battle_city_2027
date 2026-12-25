shader_type spatial;
// Lambert like toy_paint.
render_mode diffuse_lambert;

// Replaces toy_paint on an enemy that has taken stars. Only the paint gets a new color, tracks, the tips of guns and marks keep theirs.
// UV.x: brightness of the main paint of this type, 0 on parts without paint, see finish_enemy in tools/art/tanks.py.
// So all types have the same red, while their second paint and the baked shade keep their distance to it.

uniform vec3 color : source_color = vec3(1.0, 0.0, 0.0);

void fragment() {
	float shade = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)) / max(UV.x, 0.001);
	ALBEDO = UV.x > 0.001 ? color * shade : COLOR.rgb;
	ROUGHNESS = 0.5;
}
