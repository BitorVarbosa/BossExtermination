// The dungeon's torchlight (milestone 20 step 5; DECISIONS JU12; ARCHITECTURE §39.6; UI_DESIGN 32.7, 31.6): the menu
// hall's light model on the map. WorldLight draws one rect over the floor, between the entity views and the fog, and
// this shader reads what the world drew under it (the terrain, the blood, every entity view, already × the biome's
// tint) and multiplies it by a light field: the ambient plus up to 16 point lights (the hero's, the wall torches, the
// casts' flashes, the stairs' and the champions' glows), each (1 - d/r)^falloff. As in the hall, the brightest channel
// of the light is cut into 7 bands (0 to band_top, 1.5) by the 4×4 Bayer matrix and the other channels are scaled with
// it, so the hue stays and only the brightness is banded; positions are canvas pixels of the world (VERTEX, never
// FRAGCOORD), so the dither stays pixel art at every UI scale.
//
// The fog stays the authority on what is seen (JU12): a cell the fog shows out of view, or unexplored, is left exactly
// as the world drew it (discarded here; the fog above dims or hides it), and a cell coming into view or leaving it takes
// the light with the fog's own cross-fade (the two masks and its progress). render_mode unshaded: the World's
// CanvasModulate (the biome tint) is already in the pixels read, so it must not multiply them a second time.
// GL Compatibility (GLSL ES 3.0). Shaders compile only in windowed runs: check it with a windowed screenshot run.
shader_type canvas_item;
render_mode unshaded;

// The most lights the field takes (DECISIONS JU12: the nearest 16 in view).
const int MAX_LIGHTS = 16;
// The light's brightness bands above 0 (7 levels: 0 to band_top).
const float BANDS = 6.0;
// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

// What the world drew under the rect.
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
// The cells the fog showed in view before its cross-fade and after it (R8, any value above 0 = in view), and how far
// the cross-fade is (0 the first, 1 the second).
uniform sampler2D shown_from : filter_nearest, repeat_disable;
uniform sampler2D shown_to : filter_nearest, repeat_disable;
uniform float shown_progress = 1.0;
// The floor's size in cells and a cell's size in canvas pixels.
uniform vec2 map_cells = vec2(1.0, 1.0);
uniform float cell_size = 32.0;
// The light where no source reaches (1 = the picture as drawn).
uniform float ambient = 0.75;
// The brightness of the top band (the light's brightest channel never goes past it).
uniform float band_top = 1.5;
// How many of the arrays below are used.
uniform int light_count = 0;
// Per light: x, y (world pixels), radius (pixels), falloff exponent.
uniform vec4 light_shape[16];
// Per light: rgb × intensity.
uniform vec4 light_tint[16];

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

// The Bayer threshold of a canvas pixel, in (0, 1).
float threshold(vec2 pixel) {
	int x = int(mod(pixel.x, 4.0));
	int y = int(mod(pixel.y, 4.0));
	return (BAYER[y * 4 + x] + 0.5) / 16.0;
}

void fragment() {
	vec2 pixel = floor(world_pos);
	vec2 uv = (floor(pixel / cell_size) + 0.5) / map_cells;
	float shown_before = texture(shown_from, uv).r > 0.0 ? 1.0 : 0.0;
	float shown_after = texture(shown_to, uv).r > 0.0 ? 1.0 : 0.0;
	float shown = mix(shown_before, shown_after, shown_progress);
	if (shown <= 0.0) {
		discard;
	}
	vec2 centre = pixel + vec2(0.5);
	vec3 light = vec3(ambient);
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 shape = light_shape[i];
		float t = 1.0 - length(centre - shape.xy) / max(shape.z, 1.0);
		if (t > 0.0) {
			light += light_tint[i].rgb * pow(t, shape.w);
		}
	}
	float th = threshold(pixel);
	float bright = max(light.r, max(light.g, light.b));
	float level = clamp(floor(bright * BANDS / band_top + th), 0.0, BANDS) * band_top / BANDS;
	vec3 lit = bright > 0.0 ? light * (level / bright) : vec3(0.0);
	lit = mix(vec3(1.0), lit, shown);
	vec4 base = texture(screen_texture, SCREEN_UV);
	COLOR = vec4(base.rgb * lit, 1.0);
}
