// V01 - Designed to work with a simple 1x1m quad and no lights

shader_type spatial;
render_mode unshaded;

#define USE_DEFAULT_BLUE_COLORS 0

group_uniforms colors;	
#if USE_DEFAULT_BLUE_COLORS
uniform vec3 base_color : source_color = vec3(0.64, 0.75, 0.85);
uniform vec3 shadow_color : source_color = vec3(0.51, 0.59, 0.69);
uniform vec3 bright_color : source_color = vec3(0.95, 0.99, 1.00);
uniform vec3 overlay_color : source_color = vec3(0.81, 0.90, 0.95);
#else
uniform vec3 base_color : source_color = vec3(0.64, 0.75, 0.48);
uniform vec3 shadow_color : source_color = vec3(0.51, 0.59, 0.39);
uniform vec3 bright_color : source_color = vec3(0.91, 0.99, 0.67);
uniform vec3 overlay_color : source_color = vec3(0.81, 0.90, 0.68);
#endif

group_uniforms shadow;	
uniform sampler2D noise_shadow : repeat_enable; // [x] Seamless, frequency = 0.03
uniform vec2 shadow_scale = vec2(1.0, 0.1);
uniform float shadow_start = 0.3;
uniform float shadow_end = 0.9;
uniform float shadow_pow = 2.0;
uniform float shadow_limit = 0.1;
uniform float shadow_speed = 0.125;

group_uniforms bright;	
uniform sampler2D noise_bright : repeat_enable; // [x] Seamless, frequency = 0.1
uniform vec2 bright_scale = vec2(1.0, 0.05);
uniform float bright_center = 0.25;
uniform float bright_size = 0.5;
uniform float bright_pow = 2.0;
uniform float bright_limit = 1.5;
uniform float bright_speed = 0.1;

group_uniforms overlay;	// overlay = foam
uniform sampler2D noise_overlay : repeat_enable; // [x] Seamless
uniform vec2 overlay_scale = vec2(1.0, 0.1);
uniform float overlay_pow = 200.0;
uniform float overlay_limit = 0.5;
uniform float overlay_speed = 0.2;
uniform float overlay_opacity = 0.5;

float centeredBell(float x) {
	// maps an input value x from [0.0, 1.0] to a smooth bell-shaped curve:
	// the output is 0.0 at either endpoint (0.0 or 1.0) and reaches 1.0 at the midpoint (0.5)	
    return sin(PI * x);
}

void fragment() {
	vec3 color = base_color.rgb;

	// highlights
	vec2 bright_uv = UV * bright_scale;
	bright_uv.y -= TIME * bright_speed;
	float bright_noise = texture(noise_bright, bright_uv).r;
	float bright_size_half = bright_size * 0.5;
	float bright_mask = centeredBell( smoothstep(bright_center - bright_size_half, bright_center + bright_size_half, UV.y) );
	float bright_mix = pow(bright_mask * (bright_noise + bright_mask), bright_pow);	
	color = mix(color, bright_color, step(bright_limit, bright_mix));

	// shadow 
	vec2 shadow_uv = UV * shadow_scale;
	shadow_uv.y -= TIME * shadow_speed;
	float shadow_noise = texture(noise_shadow, shadow_uv).r;
	float shadow_mask = smoothstep(shadow_start, shadow_end, UV.y);
	float shadow_mix = pow(shadow_noise * shadow_mask, shadow_pow);
	color = mix(color, shadow_color, step(shadow_limit, shadow_mix));

	// overlay/foam
	vec2 overlay_uv = UV * overlay_scale;
	overlay_uv.y -= TIME * overlay_speed;
	float overlay_noise = texture(noise_overlay, overlay_uv).r;
	overlay_noise = pow(centeredBell(overlay_noise), overlay_pow);
	color = mix(color, overlay_color, step(overlay_limit, overlay_noise) * overlay_opacity);

	ALBEDO = color;
}
