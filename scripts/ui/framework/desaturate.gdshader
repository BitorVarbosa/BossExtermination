// Draws a slot icon desaturated (UI_DESIGN 3.5, Unavailable: a bound skill the hero no longer has). Applied by
// SlotView to its icon layer; GL Compatibility. In Godot 4 COLOR already holds the texture times the modulate.
shader_type canvas_item;

uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(COLOR.rgb, vec3(grey), amount), COLOR.a);
}
