// The menu hall's light pass (milestone 18 step 4; DECISIONS SK13; ARCHITECTURE §38.5; UI_DESIGN 31.6). It sits on the
// hall's tile layer (MenuHall's %Tiles) and on the dolls standing in it (use_parent_material), and multiplies every
// pixel by a light field: an ambient plus five point lights (three torches, the broad fill, the stairs' glow), each
// (1 - d/r)^falloff with its own vertical stretch. The brightest channel of the light is cut into 7 bands, 0 to
// band_top (1.5: a lit wall shows up to 1.5 times its drawing, as the approved mockups measure), by the 4×4 Bayer
// matrix; the other channels are scaled with it, so the hue stays and only the brightness is banded. Then the side veil
// darkens toward `void` in 4 dithered steps with the distance from the stairs' column (never lightening a pixel
// already darker than `void`). Everything is measured in canvas pixels of the hall (MODEL_MATRIX, not FRAGCOORD), so
// the dither stays pixel art at every UI scale.
// GL Compatibility (GLSL ES 3.0). Shaders compile only in windowed runs: check it with a windowed screenshot run.
shader_type canvas_item;
render_mode unshaded;

// The lights MenuHall passes, in this order: three torches, the fill, the stairs' glow.
const int LIGHTS = 5;
// The light's brightness bands above 0 (7 levels: 0 to band_top) and the veil's steps.
const float BANDS = 6.0;
const float VEIL_STEPS = 4.0;
// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

// The hall's top-left corner in canvas coordinates (its global position).
uniform vec2 hall_origin = vec2(0.0);
// The ambient light (already × the biome's tint).
uniform vec3 ambient = vec3(0.11, 0.11, 0.17);
// The brightness of the top band (the light's brightest channel never goes past it).
uniform float band_top = 1.5;
// Per light: x, y (hall pixels), radius, falloff exponent.
uniform vec4 light_shape[5];
// Per light: rgb × intensity (× the flicker or the breath), and the vertical distance's stretch in a.
uniform vec4 light_tint[5];
// The stairs' column centre (hall x), where the veil is measured from.
uniform float veil_x = 464.0;
// The veil starts this far from the column, is complete that far, and darkens at most this much.
uniform float veil_near = 130.0;
uniform float veil_far = 330.0;
uniform float veil_max = 0.6;
// The `void` token the veil darkens toward.
uniform vec3 veil_color = vec3(0.047, 0.043, 0.063);

varying vec2 hall_pos;

void vertex() {
	hall_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - hall_origin;
}

// The Bayer threshold of a canvas pixel, in (0, 1).
float threshold(vec2 pixel) {
	int x = int(mod(pixel.x, 4.0));
	int y = int(mod(pixel.y, 4.0));
	return (BAYER[y * 4 + x] + 0.5) / 16.0;
}

void fragment() {
	// In Godot 4 COLOR already holds the texture times the modulate.
	vec4 base = COLOR;
	vec2 pixel = floor(hall_pos);
	vec2 centre = pixel + vec2(0.5);
	vec3 light = ambient;
	for (int i = 0; i < LIGHTS; i++) {
		vec4 shape = light_shape[i];
		vec2 d = centre - shape.xy;
		d.y *= light_tint[i].a;
		float t = 1.0 - length(d) / max(shape.z, 1.0);
		if (t > 0.0) {
			light += light_tint[i].rgb * pow(t, shape.w);
		}
	}
	float th = threshold(pixel);
	float bright = max(light.r, max(light.g, light.b));
	float level = clamp(floor(bright * BANDS / band_top + th), 0.0, BANDS) * band_top / BANDS;
	vec3 lit = bright > 0.0 ? light * (level / bright) : vec3(0.0);
	vec3 rgb = base.rgb * lit;
	float side = clamp((abs(centre.x - veil_x) - veil_near) / max(veil_far - veil_near, 1.0), 0.0, 1.0);
	float veil = clamp(floor(side * VEIL_STEPS + th), 0.0, VEIL_STEPS) / VEIL_STEPS * veil_max;
	COLOR = vec4(min(rgb, mix(rgb, veil_color, veil)), base.a);
}
