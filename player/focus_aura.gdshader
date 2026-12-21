shader_type canvas_item;
render_mode blend_add;

// Red aura that hugs Gebura's silhouette. Drawn on a copy of her sprite, behind the real one.
// It grows the sprite's shape outwards (dilation) and wobbles it upwards with noise so it looks like flames.

uniform vec4 aura_color : source_color = vec4(1.0, 0.15, 0.08, 1.0);
uniform float intensity = 1.0;              // 0 = invisible, 1 = full (tweened from the script)
uniform float expand = 30.0;                // extra space around the sprite, in texture pixels
uniform float thickness = 14.0;             // how far the aura reaches past her outline, in texture pixels
uniform float flame_height = 12.0;          // how much the flames are pulled upwards, in texture pixels
uniform float flicker_speed = 1.6;
uniform sampler2D noise_tex : repeat_enable, filter_linear;

void vertex() {
	// Make the quad bigger than the texture so the aura can go outside her outline
	vec2 grow = (UV * 2.0 - 1.0) * expand;
	VERTEX += grow;
	UV += grow * TEXTURE_PIXEL_SIZE;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;

	// Scrolling noise: sampling a bit lower makes the shape rise like flames
	float noise_value = texture(noise_tex, UV * 2.5 + vec2(0.0, TIME * flicker_speed)).r;
	vec2 sample_uv = UV + vec2((noise_value - 0.5) * 0.8, noise_value) * flame_height * px;

	// Dilate: take the strongest alpha in a ring around this pixel
	float alpha = 0.0;
	for (int i = 0; i < 12; i++) {
		float angle = float(i) * 6.2831853 / 12.0;
		vec2 direction = vec2(cos(angle), sin(angle));
		for (int ring = 1; ring <= 2; ring++) {
			vec2 uv = sample_uv + direction * thickness * (float(ring) * 0.5) * px;
			if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
				alpha = max(alpha, texture(TEXTURE, uv).a);
			}
		}
	}

	// Uneven brightness so it doesn't look like a flat sticker
	float flicker = mix(0.55, 1.0, texture(noise_tex, UV * 4.0 - vec2(0.0, TIME * flicker_speed * 1.7)).r);

	COLOR = vec4(aura_color.rgb, alpha * flicker * intensity * aura_color.a);
}
