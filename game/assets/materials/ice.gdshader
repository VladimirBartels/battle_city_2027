shader_type spatial;
// Lambert: the default Burley diffuse turns negative on beveled edges that face away from the camera.
render_mode diffuse_lambert;

// Ice drawn in world coordinates, so half tiles join without seams. UV.x: 0 surface, 1 frosted rim.

uniform vec3 color : source_color = vec3(0.66, 0.85, 0.95);
uniform vec3 shine_color : source_color = vec3(0.97, 1.0, 1.0);
uniform vec3 crack_color : source_color = vec3(0.5, 0.72, 0.85);

varying vec2 place;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float stroke(vec2 p, vec2 from, vec2 to, float width, float blur) {
	vec2 along = to - from;
	float t = clamp(dot(p - from, along) / dot(along, along), 0.0, 1.0);
	return 1.0 - smoothstep(width - blur, width + blur, length(p - from - along * t));
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float blur = max(fwidth(place.x), 0.002) * 0.7;
	vec2 tile = floor(place);
	vec2 p = place - tile;
	float a = hash(tile + 0.3);
	float b = hash(tile + 6.1);
	// Two slanted shines and one branching crack per tile, both stay inside the tile.
	vec2 start = vec2(0.16 + 0.3 * a, 0.58 + 0.2 * b);
	float shine = stroke(p, start, start + vec2(0.32, -0.36), 0.028, blur);
	shine = max(shine, stroke(p, start + vec2(0.13, 0.04), start + vec2(0.3, -0.15), 0.014, blur));
	vec2 middle = vec2(0.3 + 0.4 * b, 0.3 + 0.4 * a);
	float crack = stroke(p, middle, vec2(0.1 + 0.2 * a, 0.12 + 0.3 * b), 0.007, blur);
	crack = max(crack, stroke(p, middle, vec2(0.75 + 0.18 * b, 0.35 + 0.3 * a), 0.007, blur));
	crack = max(crack, stroke(p, middle, vec2(0.35 + 0.3 * a, 0.88), 0.007, blur));
	vec3 result = mix(color, crack_color, crack * 0.6 * step(0.35, fract(a * 9.0)));
	result = mix(result, shine_color, shine * 0.85);
	ALBEDO = mix(result, shine_color, step(0.5, UV.x) * 0.7);
	ROUGHNESS = 0.2;
	SPECULAR = 0.5;
}
