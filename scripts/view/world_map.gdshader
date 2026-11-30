// The World Map's terrain quad (GDD §14.2, §14.9; WorldMapTexture): one pixel per cell, drawn at a whole pitch with
// nearest filtering. Explored cells show their terrain colour (dimmed out of view), unexplored land the island's
// silhouette, unexplored sea the stage colour. The colour texture's alpha is 1 on land, 0 on the sea; the masks are
// the WorldMap's explored and visible bytes (0 or 1) as R8 textures.
shader_type canvas_item;

uniform sampler2D colors : filter_nearest, repeat_disable;
uniform sampler2D explored : filter_nearest, repeat_disable;
uniform sampler2D seen : filter_nearest, repeat_disable;
uniform vec4 silhouette : source_color = vec4(0.07, 0.2, 0.12, 1.0);
uniform vec4 void_color : source_color = vec4(0.016, 0.047, 0.031, 1.0);
uniform float out_of_view = 0.75;
uniform float dim = 1.0;

void fragment() {
	vec4 cell = texture(colors, UV);
	float known = texture(explored, UV).r;
	float lit = texture(seen, UV).r;
	vec3 rgb;
	if (known > 0.0) {
		rgb = cell.rgb * (lit > 0.0 ? 1.0 : out_of_view);
	} else {
		rgb = cell.a > 0.5 ? silhouette.rgb : void_color.rgb;
	}
	COLOR = vec4(rgb * dim, 1.0);
}
