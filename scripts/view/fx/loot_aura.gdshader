// The loot aura (milestone 21 step 3; DECISIONS MJ4; ARCHITECTURE §40.4; UI_DESIGN 33.4), amended (2026-11-14,
// DECISIONS UL18; UI_DESIGN 40.18): the floor glow retired; ground loot of Uncommon or better has a beacon behind it,
// a column of light in its rarity colour rising from its foot. LootAura draws one quad per pile in view through this
// shader, each quad's UV.x naming its pile's slot in the arrays below (the same value at its four corners); a fragment
// lights the pixels of that pile's beacon and discards the rest. Every pixel is opaque or clear (no blending): a pixel
// is lit when its world pixel's 4×4 Bayer threshold (the vignette's, the wipe's and the light's dither) is under the
// beacon's density there, so it is the house's dithered pixel art at every UI scale (positions are world pixels,
// VERTEX, never FRAGCOORD).
//
// The beacon is a column centred on the pile's foot point (26 px below its cell's top), its half width and full height
// by the pile's tier, its height now rising as the pile flares. Its density falls from its middle to its sides and from
// its foot to its top; its middle is drawn toward white; its pattern drifts up 1 px per drift step.
//
// render_mode unshaded: the beacon is light of its own, so the World's CanvasModulate (the biome tint) does not darken
// it; the light pass (WorldLight) still multiplies it and the fog above dims or hides it like the floor under it.
// GL Compatibility (GLSL ES 3.0). Shaders compile only in windowed runs: check it with a windowed screenshot run.
shader_type canvas_item;
render_mode unshaded;

// The most piles drawn at once (LootAura.MAX_AURAS).
const int MAX_AURAS = 32;
// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
// The beacon's density at its middle and foot, the share of it kept at its sides, and how much lighter toward white
// its middle is drawn.
const float BEAM_DENSITY = 0.8;
const float SIDE_KEEP = 0.25;
const float BEAM_LIGHT = 0.45;

// Per pile: the foot point's x and y (world pixels, on a pixel corner), the beacon's half width and full height.
uniform vec4 aura_shape[32];
// Per pile: the tier (1 Uncommon to 4 Legendary), the breath (unused), the beacon's height now in pixels (0: none) and
// its drift step (0 to 3).
uniform vec4 aura_look[32];
// Per pile: the rarity colour (rgb).
uniform vec4 aura_color[32];

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

// The Bayer threshold of a world pixel, in (0, 1).
float threshold(vec2 pixel) {
	int x = int(mod(pixel.x, 4.0));
	int y = int(mod(pixel.y, 4.0));
	return (BAYER[y * 4 + x] + 0.5) / 16.0;
}

void fragment() {
	int i = clamp(int(UV.x + 0.5), 0, MAX_AURAS - 1);
	vec4 shape = aura_shape[i];
	vec4 look = aura_look[i];
	vec3 base = aura_color[i].rgb;
	vec2 pixel = floor(world_pos);
	// The pixel's centre from the foot point (both on whole pixels and pixel corners: exact halves).
	vec2 d = pixel + vec2(0.5) - shape.xy;
	bool lit = false;
	vec3 color = base;
	if (look.z >= 1.0 && shape.z >= 1.0 && shape.w >= 1.0) {
		// Pixels above the foot: up 0 is the row just over it.
		float up = -d.y - 0.5;
		float across = abs(d.x);
		if (up >= 0.0 && up < look.z && across < shape.z) {
			float side = 1.0 - across / shape.z;
			float rise = 1.0 - up / shape.w;
			float density = BEAM_DENSITY * rise * (SIDE_KEEP + (1.0 - SIDE_KEEP) * side);
			if (threshold(pixel + vec2(0.0, look.w)) < density) {
				lit = true;
				color = mix(base, vec3(1.0), BEAM_LIGHT * side);
			}
		}
	}
	if (!lit) {
		discard;
	}
	COLOR = vec4(color, 1.0);
}
