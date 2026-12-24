shader_type spatial;
// Lambert: the default Burley diffuse turns negative on beveled edges that face away from the camera.
render_mode diffuse_lambert;

// Water drawn in world coordinates, so half tiles join without seams. UV.x: 0 surface, 1 shore rim.

uniform vec3 deep_color : source_color = vec3(0.14, 0.55, 0.74);
uniform vec3 light_color : source_color = vec3(0.27, 0.71, 0.85);
uniform vec3 foam_color : source_color = vec3(0.88, 0.97, 1.0);

varying vec2 place;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = place;
	float swell = sin(p.x * 2.6 + p.y * 1.3 + TIME * 0.6) + sin(p.y * 4.1 - p.x * 1.7 - TIME * 0.5);
	vec3 color = mix(deep_color, light_color, smoothstep(-1.2, 1.4, swell));
	// Short crests, one or none per slot, drifting slowly.
	float line = floor(p.y / 0.19);
	float x = p.x + hash(vec2(line, 3.0)) * 5.0 + TIME * (0.05 + 0.05 * hash(vec2(line, 8.0)));
	float slot = floor(x / 0.62);
	float key = hash(vec2(slot, line) + 50.0);
	vec2 d = vec2(fract(x / 0.62) - 0.5, fract(p.y / 0.19) - 0.5) * vec2(0.62, 0.19);
	d.y += cos(d.x * 14.0) * 0.012;
	float half_length = 0.05 + 0.13 * fract(key * 7.0);
	d.x = max(abs(d.x) - half_length, 0.0);
	float width = fwidth(p.y);
	float crest = (1.0 - smoothstep(0.012 - width * 0.5, 0.012 + width, length(d))) * step(key, 0.55);
	color = mix(color, foam_color, crest * 0.85);
	color = mix(color, foam_color, step(0.5, UV.x) * 0.8);
	ALBEDO = color;
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
}
