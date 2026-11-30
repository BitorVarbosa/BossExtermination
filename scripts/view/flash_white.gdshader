// The flash_white canvas shader of the entity views (UI_DESIGN 8.2, 11.3; DECISIONS P6): the hit flash (amount 1 -> 0
// in white, or the hit's element colour since milestone 20 step 5), the 40 % element-colour flash of a cast pulse, and
// the 1-px silhouette outline of a hovered or aimed entity. GL Compatibility; owned by the world view (M11), set by
// EntityView on its look node.
//
// Addition (milestone 20 step 5; DECISIONS JU13; ARCHITECTURE §39.6; UI_DESIGN 32.7): the entity's everyday look, so
// one material carries every per-sprite effect (a sprite takes one material; the dissolve still swaps its own in):
// - the status tint: a share (30 %) of the body's texels, picked by the 4×4 Bayer matrix, takes the condition's colour
//   at the texel's own brightness (poison green, chill blue, the burn's orange flickering by a shifting pattern), or
//   its grey (stunned, petrified);
// - the sneaking party's crisp 50 % Bayer pattern in place of the old 60 % alpha;
// - a Rare or better pile's glint, a 1-px diagonal sweeping across the drawing (rarity_glint.gdshader's line).
// Every pattern is measured in the drawing's own texels (drawn 1:1, so canvas pixels at every UI scale), so it moves
// with the sprite instead of crawling over it.
shader_type canvas_item;

// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

// The flash colour (white for hits, the element colour for cast pulses).
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// How much of the flash colour replaces the sprite's colour (0 = none).
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// The silhouette outline; alpha 0 draws none.
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// The status tint: the share of texels it takes (0 none), its colour, grey instead of the colour, and the shift of its
// pattern in texels (the burn's flicker).
uniform float status_share = 0.0;
uniform vec4 status_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool status_grey = false;
uniform vec2 status_shift = vec2(0.0, 0.0);
// The sneaking party's pattern: half the texels drawn.
uniform bool sneak = false;
// Addition (milestone 22 step 3, the user's change to DECISIONS LV15: "maybe a shader on their body as well"): a
// boss's glow: a 1-px rim and a fainter 2-px ring of its colour round the silhouette and its edge texels tinted,
// pulsing on TIME (held still under Reduce flashing). 0 draws none.
uniform float boss_glow = 0.0;
uniform vec4 boss_glow_color : source_color = vec4(1.0, 0.3, 0.22, 1.0);
uniform bool boss_still = false;
// The pile's glint: how far it has crossed the drawing (0 to 1), below 0 none.
uniform float glint = -1.0;
// BE (GDD §16.3 "Pixel-art AA"): sample sharp-bilinear (the view sets a linear filter while its springs rotate or
// scale it): at rest the texel centres land as nearest would; rotated or scaled, texel edges blend over one screen
// pixel instead of doubling rows.
uniform bool sharp = false;
// BE: the Bayer patterns' cell in texels (2: one DD texel of the 128-px art, two physical pixels at UI factor ×2).
uniform float block = 2.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

// The Bayer threshold of a texel, in (0, 1).
float threshold(vec2 texel) {
	vec2 cell = floor(texel / max(block, 1.0));
	int x = int(mod(cell.x, 4.0));
	int y = int(mod(cell.y, 4.0));
	return (BAYER[y * 4 + x] + 0.5) / 16.0;
}

float luma(vec3 rgb) {
	return dot(rgb, vec3(0.299, 0.587, 0.114));
}

// The sharp-bilinear UV of [uv] on a texture of [size] texels.
vec2 sharp_uv(vec2 uv, vec2 size) {
	vec2 p = uv * size;
	vec2 fw = max(fwidth(p), vec2(0.00001));
	vec2 f = clamp((fract(p) - 0.5) / fw, -0.5, 0.5);
	return (floor(p) + 0.5 + f) / size;
}

void fragment() {
	vec4 base = COLOR;
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 suv = UV;
	if (sharp) {
		suv = sharp_uv(UV, size);
		base = texture(TEXTURE, suv) * v_modulate;
	}
	vec2 texel = floor(suv * size);
	// The drawing's own pixels (its texture's alpha, whatever the view's fade).
	bool body = texture(TEXTURE, suv).a >= 0.5;
	if (body && status_share > 0.0 && threshold(texel + status_shift) < status_share) {
		float y = luma(base.rgb);
		if (status_grey) {
			base.rgb = vec3(y);
		} else {
			base.rgb = clamp(status_color.rgb * (y / max(luma(status_color.rgb), 0.05)), 0.0, 1.0);
		}
	}
	if (body && glint >= 0.0) {
		float diagonal = texel.x + (size.y - 1.0 - texel.y);
		float front = mix(-1.0, size.x + size.y + 1.0, glint);
		if (diagonal >= front - 1.0 && diagonal < front) {
			base.rgb = mix(base.rgb, vec3(1.0), 0.7);
		}
	}
	float boss_pulse = boss_still ? 0.8 : 0.6 + 0.4 * sin(TIME * 2.4);
	if (boss_glow > 0.0 && body) {
		vec2 bp = TEXTURE_PIXEL_SIZE;
		float inside = texture(TEXTURE, UV + vec2(bp.x, 0.0)).a + texture(TEXTURE, UV - vec2(bp.x, 0.0)).a
				+ texture(TEXTURE, UV + vec2(0.0, bp.y)).a + texture(TEXTURE, UV - vec2(0.0, bp.y)).a;
		if (inside < 3.5) {
			base.rgb = mix(base.rgb, boss_glow_color.rgb, 0.45 * boss_pulse * boss_glow);
		}
	}
	base.rgb = mix(base.rgb, flash_color.rgb, amount);
	if (sneak && body && threshold(texel) >= 0.5) {
		base.a = 0.0;
	}
	if (outline_color.a > 0.0 && !body) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float around = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
				+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		if (around > 0.5) {
			base = vec4(outline_color.rgb, outline_color.a * v_modulate.a);
		}
	} else if (boss_glow > 0.0 && !body && !sneak) {
		// The boss's rim: 1 px round its silhouette, then a fainter dithered ring 2 px out (a hovered boss keeps the
		// hover's outline above).
		vec2 px = TEXTURE_PIXEL_SIZE;
		float near = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
				+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		float far = texture(TEXTURE, UV + vec2(2.0 * px.x, 0.0)).a + texture(TEXTURE, UV - vec2(2.0 * px.x, 0.0)).a
				+ texture(TEXTURE, UV + vec2(0.0, 2.0 * px.y)).a + texture(TEXTURE, UV - vec2(0.0, 2.0 * px.y)).a
				+ texture(TEXTURE, UV + px).a + texture(TEXTURE, UV - px).a
				+ texture(TEXTURE, UV + vec2(px.x, -px.y)).a + texture(TEXTURE, UV + vec2(-px.x, px.y)).a;
		if (near > 0.5) {
			base = vec4(boss_glow_color.rgb, boss_glow * boss_pulse * v_modulate.a);
		} else if (far > 0.5 && threshold(texel) < 0.5) {
			base = vec4(boss_glow_color.rgb, 0.55 * boss_glow * boss_pulse * v_modulate.a);
		}
	}
	COLOR = base;
}
