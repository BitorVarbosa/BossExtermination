// The sea's slow brightness wave (GDD §17.4: "one seamless deep-water tile, drawn beyond the grid too, with a slow
// brightness wave in its shader"): two long sine swells in world space brighten and darken the tile by a few percent,
// so the open sea breathes without its texture moving. TerrainLayers puts it on the sea drawn under the island and on
// the sea's shore tiles, so both breathe alike. GL Compatibility; shaders compile only in windowed runs.
shader_type canvas_item;

// How far the wave brightens or darkens the sea (a share of its colour).
uniform float amplitude = 0.06;
// The swells' speed (radians per second).
uniform float speed = 0.55;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float swell = sin(world_pos.x * 0.0031 + world_pos.y * 0.0019 + TIME * speed);
	swell += 0.6 * sin(world_pos.y * 0.0047 - world_pos.x * 0.0013 - TIME * speed * 0.7);
	COLOR.rgb *= 1.0 + amplitude * swell * 0.625;
}
