shader_type canvas_item;

// Reveal only the patch covering the traveller. All exteriors and trees
// share the same world-space focus, independent of camera movement.
uniform vec2 traveller;
varying vec2 delta;
varying float in_front;

void vertex() {
	delta = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - traveller;
	in_front = step(traveller.y, MODEL_MATRIX[3].y);
}

void fragment() {
	float radius = length((delta + vec2(0.0, 51.0)) / vec2(42.0, 76.0));
	COLOR.a *= 1.0 - in_front * 0.88 * (1.0 - smoothstep(0.64, 1.55, radius));
}
