shader_type canvas_item;

// PixelFX impacts/hit-flash timing, applied to the current eight-way pose.
uniform float elapsed = 0.5;

void fragment() {
	if (elapsed < 0.058) {
		COLOR.rgb = vec3(1.0);
	} else if (elapsed < 0.125) {
		float value = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
		COLOR.rgb = mix(vec3(0.65, 0.06, 0.10), vec3(1.0, 0.60, 0.54), value);
	} else if (elapsed < 0.158) {
		vec2 d = TEXTURE_PIXEL_SIZE;
		float edge = min(min(texture(TEXTURE, UV + vec2(d.x,0.0)).a, texture(TEXTURE, UV - vec2(d.x,0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0,d.y)).a, texture(TEXTURE, UV - vec2(0.0,d.y)).a));
		COLOR.rgb = mix(vec3(1.0), COLOR.rgb, edge);
	} else if (elapsed < 0.36) {
		COLOR.rgb = mix(COLOR.rgb, vec3(0.83,0.16,0.19), 0.55*(0.36-elapsed)/0.202);
	}
}
