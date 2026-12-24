shader_type spatial;
// Lambert: the default Burley diffuse turns negative on beveled edges that face away from the camera.
render_mode diffuse_lambert;

// Joins the cells of a brick wall into 0.5 m bricks laid in running bond.
// The mesh of a cell holds half a brick per course, UV.x is the course number. The joint between two halves
// is closed here by the position of the cell, so any remaining cell looks like a neatly cut brick.

const float CELL = 0.25;

uniform vec3 colors[4] : source_color;

varying flat vec3 tint;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	vec2 cell = floor(MODEL_MATRIX[3].xz / CELL);
	float course = floor(UV.x + 0.5);
	// 1: the brick continues to the right, -1: to the left.
	float joined = mod(cell.x + cell.y + course, 2.0) < 0.5 ? 1.0 : -1.0;
	if (VERTEX.x * joined > 0.0) {
		VERTEX.x = joined * CELL * 0.5;
	}
	// Both halves get the same number, and with it the same color and offset.
	vec3 brick = vec3(cell.x + min(joined, 0.0), cell.y, course);
	VERTEX.y += (hash(brick + 7.0) - 0.5) * 0.008;
	VERTEX.z += (hash(brick + 3.0) - 0.5) * 0.008;
	tint = colors[int(hash(brick) * 3.999)] * COLOR.r;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
}
