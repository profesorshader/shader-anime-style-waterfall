// V03 - Final version; opacity + foam (reading z-buffer)

shader_type spatial;

#define USE_DEFAULT_BLUE_COLORS 1
#define USE_CREATE_BRIGHT_MASK_FROM_UVS 1 // 0 = use Normal dot Light direction, 1 = use UV.y
#define USE_CREATE_SHADOW_MASK_FROM_UVS 0 // 0 = use Normal dot Light direction + SHADOWS, 1 = use UV.y (NO SHADOWS!)

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

group_uniforms colors;	
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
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
#if USE_CREATE_SHADOW_MASK_FROM_UVS	
uniform float shadow_start = 0.3;
uniform float shadow_end = 0.9;
#endif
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
uniform float foam_max_depth : hint_range(0.001, 1.0) = 0.1;

varying float foam_mask;

float centeredBell(float x) {
	// maps an input value x from [0.0, 1.0] to a smooth bell-shaped curve:
	// the output is 0.0 at either endpoint (0.0 or 1.0) and reaches 1.0 at the midpoint (0.5)	
	return sin(PI * x);
}

void fragment() {
	// read the depth 
	float raw_depth = texture(depth_texture, SCREEN_UV).r;

	// reconstruct position in view space
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 behind_view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	behind_view.xyz /= behind_view.w;

	// VERTEX is in view space in the fragment shader.
	// the camera looks along -Z, so negate Z to get positive distances
	float behind_distance = -behind_view.z;
	float this_distance = -VERTEX.z;

	// clamp the separation to zero if the visible geometry is in front
	float separation = max(behind_distance - this_distance, 0.0);

	// map 0 to white and max_depth to black.
	foam_mask = 1.0 - clamp(separation / foam_max_depth, 0.0, 1.0);

	// outputs
	ALBEDO = vec3(1.0);
	METALLIC = 0.0;
	ROUGHNESS = 1.0;	
	AO = 0.0;
	ALPHA = opacity; 
}

void light() {
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT);
	//vec3 v = normalize(VIEW);

	// toon diffuse (half lambert)
	float ndotl = (dot(n, l) + 1.0) * 0.5;
	float inv_ndotl = clamp(1.0 - ndotl, 0.0, 1.0);

	// source value for bright mask?
#if USE_CREATE_BRIGHT_MASK_FROM_UVS
	float bright_mask_filter = UV.y;
#else
	float bright_mask_filter = inv_ndotl;
#endif	

	// diffuse + attenuation
	float difsdw = ndotl * ATTENUATION;

	// source value for shadow mask?
#if USE_CREATE_SHADOW_MASK_FROM_UVS
	float shadow_mask_filter = UV.y;
#else
	float shadow_mask_filter = clamp(1.0 - difsdw, 0.0, 1.0);
#endif

	// color
	vec3 color = base_color.rgb;

	// highlights
	vec2 bright_uv = UV * bright_scale;
	bright_uv.y -= TIME * bright_speed;
	float bright_noise = texture(noise_bright, bright_uv).r;
	float bright_size_half = bright_size * 0.5;
	float bright_mask = centeredBell( smoothstep(bright_center - bright_size_half, bright_center + bright_size_half, bright_mask_filter) ); 
	float bright_mix = pow(bright_mask * (bright_noise + bright_mask), bright_pow);	
	color = mix(color, bright_color, step(bright_limit, bright_mix));	

	// shadow
	vec2 shadow_uv = UV * shadow_scale;
	shadow_uv.y -= TIME * shadow_speed;
	float shadow_noise = texture(noise_shadow, shadow_uv).r;
#if USE_CREATE_SHADOW_MASK_FROM_UVS	
	float shadow_mask = smoothstep(shadow_start, shadow_end, shadow_mask_filter); 	
#else
	float shadow_mask = shadow_mask_filter;	
#endif	
	float shadow_mix = pow(shadow_noise * shadow_mask, shadow_pow);
	float shadow_final = step(shadow_limit, shadow_mix);
	color = mix(color, shadow_color, shadow_final);

	// overlay/foam
	vec2 overlay_uv = UV * overlay_scale;
	overlay_uv.y -= TIME * overlay_speed;
	float overlay_noise = texture(noise_overlay, overlay_uv).r;
	overlay_noise = pow(centeredBell(overlay_noise), overlay_pow);
	overlay_noise += pow(foam_mask * shadow_noise, 0.5); // add foam 
	float overlay_mask = step(overlay_limit, overlay_noise);
	color = mix(color, overlay_color, overlay_mask * overlay_opacity);	

	// output diffuse light
	DIFFUSE_LIGHT = color; // vec3(distance_from_camera * 0.0001); // 
}
