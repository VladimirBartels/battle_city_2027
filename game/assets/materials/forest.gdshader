shader_type spatial;
// Lambert: the default Burley diffuse turns negative on beveled edges that face away from the camera.
render_mode diffuse_lambert;

// Makes a varied forest from one tree. Tall trees and low bushes alternate, so the turret of a tank
// always shows between them. UV.x: 0 trunk, 1 crown.

uniform vec3 dark_color : source_color = vec3(0.32, 0.52, 0.2);
uniform vec3 light_color : source_color = vec3(0.56, 0.74, 0.32);

varying flat vec3 tint;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	vec2 place = floor(MODEL_MATRIX[3].xz / 0.5);
	bool is_tall = mod(place.x + place.y, 2.0) < 0.5;
	float a = hash(place + 1.7) * TAU;
	mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec3 size = is_tall ? vec3(1.0) : vec3(1.02, 0.68, 1.02);
	size *= 0.94 + 0.16 * hash(place + 5.1);
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
	VERTEX *= size;
	NORMAL = normalize(NORMAL / size);
	VERTEX.xz += (vec2(hash(place + 9.3), hash(place + 4.4)) - 0.5) * 0.08;
	VERTEX.x += sin(TIME * 1.3 + a) * 0.012 * smoothstep(0.2, 0.7, VERTEX.y);
	tint = UV.x > 0.5 ? mix(dark_color, light_color, hash(place + 2.6)) * COLOR.rgb : COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
