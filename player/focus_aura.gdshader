shader_type canvas_item;

// Red Mist aura, in the style of Gebura's Library of Ruina art: big flat flame shapes
// in two tones (bright red and dark red) with ragged edges, rising around her.
// Drawn on a copy of her sprite, right behind the real one, so she stays fully visible.

uniform vec4 bright_color : source_color = vec4(1.0, 0.1, 0.08, 0.95);
uniform vec4 dark_color : source_color = vec4(0.42, 0.02, 0.03, 0.85);
uniform float intensity = 1.0;              // 0 = invisible, 1 = full (tweened from the script)
uniform float expand = 90.0;                // extra space around the sprite, in texture pixels
uniform float reach = 45.0;                 // how far the flames go past her outline, in texture pixels
uniform float flame_height = 40.0;          // how much the flames are pulled upwards, in texture pixels
uniform float flame_speed = 0.35;
uniform float noise_scale = 1.6;            // bigger = smaller, busier flame shapes
uniform float bright_threshold = 0.72;      // raise it for less bright red, lower it for more
uniform float outer_threshold = 0.42;       // raise it for a tighter aura, lower it for a bigger one
uniform sampler2D noise_tex : repeat_enable, filter_linear;
// Part of the texture that holds the current frame (sprite sheets have many frames side by side)
uniform vec2 region_min = vec2(0.0, 0.0);
uniform vec2 region_max = vec2(1.0, 1.0);
// -1 when the sprite is drawn mirrored with flip_h (then its vertices go the other way)
uniform float flip_sign = 1.0;

void vertex() {
	// Make the quad bigger than the texture so the flames can go outside her outline
	// (corner is 0..1 inside the current frame, also when the texture is a sprite sheet)
	vec2 corner = (UV - region_min) / max(region_max - region_min, vec2(0.0001));
	vec2 grow = (corner * 2.0 - 1.0) * expand;
	VERTEX += vec2(grow.x * flip_sign, grow.y);
	UV += grow * TEXTURE_PIXEL_SIZE;
}

// 1 inside the texture area, 0 outside (so the edges of the image don't smear)
float inside(vec2 uv) {
	return step(region_min.x, uv.x) * step(uv.x, region_max.x) * step(region_min.y, uv.y) * step(uv.y, region_max.y);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;

	// Flames rise: sample the silhouette a bit lower, wobbling sideways with the noise
	float shape_noise = texture(noise_tex, UV / TEXTURE_PIXEL_SIZE / 250.0 * noise_scale + vec2(0.0, TIME * flame_speed)).r;
	vec2 sample_uv = UV + vec2((shape_noise - 0.5) * 0.7, 0.25 + shape_noise * 0.75) * flame_height * px;

	// Distance-like field: 1 on her body, fading out the further away from her outline
	float field = texture(TEXTURE, sample_uv).a * inside(sample_uv);
	for (int ring = 1; ring <= 4; ring++) {
		float ring_fraction = float(ring) / 4.0;
		float weight = 1.0 - ring_fraction * 0.7;
		for (int i = 0; i < 12; i++) {
			float angle = (float(i) + float(ring) * 0.5) * 6.2831853 / 12.0;
			vec2 offset = vec2(cos(angle), sin(angle)) * reach * ring_fraction * px;
			vec2 uv = sample_uv + offset;
			field = max(field, texture(TEXTURE, uv).a * inside(uv) * weight);
		}
	}

	// Break the field up into blotchy flame shapes
	float detail_noise = texture(noise_tex, UV / TEXTURE_PIXEL_SIZE / 250.0 * noise_scale * 1.8 + vec2(0.37, TIME * flame_speed * 1.4)).r;
	float value = field * (0.55 + 0.9 * detail_noise);

	// Two flat tones with slightly soft edges (like the LoR art)
	float outer = smoothstep(outer_threshold - 0.03, outer_threshold + 0.03, value);
	float inner = smoothstep(bright_threshold - 0.03, bright_threshold + 0.03, value);
	vec4 color = mix(dark_color, bright_color, inner);

	COLOR = vec4(color.rgb, color.a * outer * intensity);
}
