// The fog of war as one quad (GDD §18.8 "Fog as one shader quad over R8 explored and visible textures"; §4.9): the
// WorldMap's explored and visible bytes are two R8 textures the size of the grid, uploaded as they are; one pair holds
// the state before the round and one the state after it, and [progress] cross-fades between them (DD's 0.12 s from the round's
// first beat). The quad multiplies what the world drew under it: an unexplored cell goes to black (the void), an
// explored cell out of view is dimmed by `fog_seen`, a cell in view is left as it is. Cells off the grid are
// unexplored. The quad is multiplied by the World's CanvasModulate like every world item, so FogLayer passes
// [inv_tint] (1 / the tint) to cancel it: the screen then shows tile × tint × fog_seen, never × tint². Hard cell edges,
// as DD's per-cell fog. GL Compatibility; shaders compile only in windowed runs.
shader_type canvas_item;
render_mode blend_mul;

uniform sampler2D explored_from : filter_nearest, repeat_disable;
uniform sampler2D visible_from : filter_nearest, repeat_disable;
uniform sampler2D explored_to : filter_nearest, repeat_disable;
uniform sampler2D visible_to : filter_nearest, repeat_disable;
// The grid's size in cells, and a cell's size in world pixels.
uniform vec2 grid_size = vec2(1.0, 1.0);
uniform float cell = 128.0;
// 0 = the state before the round, 1 = after it.
uniform float progress = 1.0;
// The dimming of an explored cell out of view (UiPalette.FOG_SEEN).
uniform vec4 seen : source_color = vec4(0.45, 0.43, 0.52, 1.0);
// 1 / the World tint, per channel (may exceed 1: the canvas modulation multiplies it back before the blend).
uniform vec4 inv_tint = vec4(1.0, 1.0, 1.0, 1.0);

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

// (void, dim) of a cell explored [e] and in view [v] (WorldMap bytes: 0 or 1, read as 0 or 1/255): unexplored (1, 0),
// explored out of view (0, 1), in view (0, 0).
vec2 state_of(float e, float v) {
	if (e < 0.5 / 255.0) {
		return vec2(1.0, 0.0);
	}
	if (v < 0.5 / 255.0) {
		return vec2(0.0, 1.0);
	}
	return vec2(0.0, 0.0);
}

void fragment() {
	vec2 c = floor(world_pos / cell);
	vec2 before = vec2(1.0, 0.0);
	vec2 after = vec2(1.0, 0.0);
	if (c.x >= 0.0 && c.y >= 0.0 && c.x < grid_size.x && c.y < grid_size.y) {
		vec2 uv = (c + 0.5) / grid_size;
		before = state_of(texture(explored_from, uv).r, texture(visible_from, uv).r);
		after = state_of(texture(explored_to, uv).r, texture(visible_to, uv).r);
	}
	vec2 s = mix(before, after, progress);
	vec3 factor = mix(vec3(1.0), seen.rgb, s.y) * (1.0 - s.x);
	COLOR = vec4(factor * inv_tint.rgb, 1.0);
}
