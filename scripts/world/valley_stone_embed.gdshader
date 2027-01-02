shader_type canvas_item;
render_mode unshaded;

// Embed flat flagstones into mountain soil: soften outer cartoon dark-green
// silhouette lines and gently warm stone/moss hues toward the surrounding earth.
uniform vec3 soil_tint : source_color = vec3(0.56, 0.49, 0.39);
uniform float embed_strength : hint_range(0.0, 1.0) = 0.44;
uniform float edge_soften : hint_range(0.0, 1.0) = 0.85;
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	if (src.a <= 0.004) {
		discard;
	}
	vec2 px = TEXTURE_PIXEL_SIZE * 2.5;
	float a_min = src.a;
	a_min = min(a_min, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	a_min = min(a_min, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	a_min = min(a_min, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	a_min = min(a_min, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	a_min = min(a_min, texture(TEXTURE, UV + vec2(px.x, px.y) * 0.72).a);
	a_min = min(a_min, texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.72).a);
	a_min = min(a_min, texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.72).a);
	a_min = min(a_min, texture(TEXTURE, UV + vec2(-px.x, -px.y) * 0.72).a);

	float rim = 1.0 - smoothstep(0.15, 0.95, a_min);
	float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	// Detect dark olive outline near the outer silhouette and dissolve it into earth.
	float dark_outline = rim * (1.0 - smoothstep(0.16, 0.42, luma));

	vec3 rgb = src.rgb;
	// Calm overly bright green moss gaps toward mountain olive-earth.
	float green_excess = clamp((rgb.g - max(rgb.r, rgb.b)) * 3.0, 0.0, 1.0);
	rgb = mix(rgb, mix(rgb, soil_tint * 0.88, 0.55), green_excess * 0.65);
	// Warm the stone surface slightly so it matches the terrace slabs and earth.
	vec3 warmed = rgb * vec3(1.02, 0.96, 0.88);
	rgb = mix(rgb, mix(warmed, soil_tint, 0.16), embed_strength);
	// Lift dark rim outline toward dusty earth so slabs look seated in soil.
	rgb = mix(rgb, soil_tint * 0.94, dark_outline * 0.82);

	float alpha = src.a * mix(1.0, 0.14, dark_outline * edge_soften);
	alpha *= mix(1.0, 0.74, rim * edge_soften * 0.55);
	COLOR = vec4(rgb, alpha) * v_modulate;
}
