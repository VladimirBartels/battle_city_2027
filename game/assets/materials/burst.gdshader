shader_type spatial;
render_mode unshaded, shadows_disabled;

// A whole effect in one mesh and one draw call: the vertex stage moves the pieces, `progress` is the time.
// Every vertex knows its piece. UV: birth and death. UV2.x: when the piece is largest, UV2.y: 1 keeps the size.
// CUSTOM0: center, turns. CUSTOM1: way over the whole life, drop. Vertex colors are half the light (tools/art/effects.py).

instance uniform float progress : hint_range(0.0, 1.0) = 0.0;

vec3 turn(vec3 v, vec3 axis, float angle) {
	return v * cos(angle) + cross(axis, v) * sin(angle) + axis * dot(axis, v) * (1.0 - cos(angle));
}

void vertex() {
	float life = (progress - UV.x) / (UV.y - UV.x);
	float peak = UV2.x;
	float grow = 1.0 - pow(1.0 - clamp(life / peak, 0.0, 1.0), 2.0);
	float shrink = 1.0 - pow(clamp((life - peak) / (1.0 - peak), 0.0, 1.0), 2.0);
	float size = life < 0.0 || life >= 1.0 ? 0.0 : mix(grow * shrink, 1.0, UV2.y);
	float t = clamp(life, 0.0, 1.0);
	vec3 way = CUSTOM1.xyz;
	vec3 axis = normalize(vec3(way.z, 0.35, -way.x));
	float angle = CUSTOM0.w * TAU * t;
	VERTEX = turn(VERTEX, axis, angle) * size + (CUSTOM0.xyz + way * (1.0 - (1.0 - t) * (1.0 - t))) * step(0.0001, size);
	VERTEX.y -= CUSTOM1.w * t * t * step(0.0001, size);
	NORMAL = turn(NORMAL, axis, angle);
	COLOR.rgb *= 2.0 * (0.8 + 0.2 * NORMAL.y);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
