shader_type canvas_item;

// Dark outline around Gebura so she stands out on any background (like the white Hana hall).

uniform vec4 outline_color : source_color = vec4(0.02, 0.0, 0.0, 1.0);
uniform float width = 5.0;   // in texture pixels (her textures are 3x, so this is under 2 screen pixels)

void fragment() {
	vec4 base = COLOR;
	vec2 step_size = TEXTURE_PIXEL_SIZE * width;
	float around = 0.0;
	around = max(around, texture(TEXTURE, UV + vec2(step_size.x, 0.0)).a);
	around = max(around, texture(TEXTURE, UV - vec2(step_size.x, 0.0)).a);
	around = max(around, texture(TEXTURE, UV + vec2(0.0, step_size.y)).a);
	around = max(around, texture(TEXTURE, UV - vec2(0.0, step_size.y)).a);
	around = max(around, texture(TEXTURE, UV + step_size * 0.7).a);
	around = max(around, texture(TEXTURE, UV - step_size * 0.7).a);
	around = max(around, texture(TEXTURE, UV + vec2(step_size.x, -step_size.y) * 0.7).a);
	around = max(around, texture(TEXTURE, UV + vec2(-step_size.x, step_size.y) * 0.7).a);
	vec4 outline = vec4(outline_color.rgb, outline_color.a * around);
	COLOR = mix(outline, base, base.a);
}
