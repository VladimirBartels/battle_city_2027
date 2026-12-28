// Moves the cleats of a tank around its tracks. Every shader that draws a tank calls run_track in vertex().
// The numbers come from cleats_around in tools/art/tanks.py, which places the cleats with the same formula.

// Distance driven forwards in tiles. The cleats move forwards along the top and backwards on the ground, as on a real
// tank. The picture repeats after every 0.2, TRACK_PERIOD in tanks.py.
instance uniform float track_shift = 0.0;

// `s`: way along the track from the front end of its top backwards. Returns the turn there, and in `middle` the point
// (y, z) that the cleat turns around. The second half of the way is the first one turned upside down.
// `s` may be below 0 or more than the whole way.
float follow_track(float s, float run, float radius, out vec2 middle) {
	float lap = run + PI * radius;
	float half_turns = floor(s / lap);
	s -= half_turns * lap;
	bool upper = mod(half_turns, 2.0) < 0.5;
	float along = min(s, run);
	middle = vec2(0.0, upper ? along - 0.5 * run : 0.5 * run - along);
	return (s - along) / radius + (upper ? 0.0 : PI);
}

// `place`: way along the track and height above it. `shape`: length of the straight part, radius of the ends, tiles of
// way per tile driven, Z of the middle. Everything but a cleat has zeros and stays where it is, meshes without them too.
void run_track(inout vec3 vertex, inout vec3 normal, vec2 place, vec4 shape) {
	if (shape.y > 0.0) {
		vec2 middle;
		float before = follow_track(place.x, shape.x, shape.y, middle);
		float angle = follow_track(place.x - track_shift * shape.z, shape.x, shape.y, middle);
		vertex.yz = middle + (shape.y + place.y) * vec2(cos(angle), sin(angle)) + vec2(shape.y, shape.w);
		float turn = angle - before;
		normal.yz = vec2(normal.y * cos(turn) - normal.z * sin(turn), normal.y * sin(turn) + normal.z * cos(turn));
	}
}
