shader_type canvas_item;

// Fade the exploration ground into the parchment beyond the open region.
uniform float atlas = 0.0;

void fragment() {
	if (atlas > 0.0) {
		vec2 edge = min(UV, 1.0 - UV) / TEXTURE_PIXEL_SIZE;
		float fringe = 55.0 * sin(UV.x * 43.0) + 60.0 * sin(UV.y * 37.0);
		float blend = smoothstep(90.0, 840.0, min(edge.x, edge.y) + fringe);
		COLOR.a = mix(1.0, blend, atlas);
		vec3 parchment = COLOR.rgb * vec3(0.67, 0.66, 0.58) + vec3(0.31, 0.265, 0.18);
		COLOR.rgb = mix(COLOR.rgb, parchment, atlas);
	}
}
