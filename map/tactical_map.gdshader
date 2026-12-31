shader_type canvas_item;
// The ground of the tactical map (tactical_map.gd): hill shading with the light from the north-west and height lines, from the heights of the hill.

uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec4 view;          // the part of the world shown: x, z, width, depth in metres
uniform vec2 land_from;     // x, z of the first height
uniform float land_n;       // heights along one side, 1 m apart
uniform float line_m = 2.0; // metres between two height lines

float height(vec2 q) {
	return texture(heights, (q - land_from + 0.5) / land_n).r;
}

void fragment() {
	vec2 q = view.xy + UV * view.zw;
	vec2 in_land = q - land_from;
	if (in_land.x < 0.0 || in_land.y < 0.0 || in_land.x > land_n - 1.0 || in_land.y > land_n - 1.0) {
		COLOR = vec4(0.13, 0.14, 0.11, 1.0);
	} else {
		float h = height(q);
		vec2 g = vec2(height(q + vec2(1.5, 0.0)) - height(q - vec2(1.5, 0.0)), height(q + vec2(0.0, 1.5)) - height(q - vec2(0.0, 1.5))) / 3.0;
		float light = dot(normalize(vec3(-g.x * 1.6, 1.0, -g.y * 1.6)), normalize(vec3(-0.6, 0.75, -0.45)));
		vec3 c = vec3(0.50, 0.52, 0.37) * clamp(0.42 + 0.78 * light, 0.35, 1.2);
		float s = h / line_m;
		float metres_a_pixel = max(view.z * fwidth(UV.x), 1e-5);
		float d = abs(fract(s + 0.5) - 0.5) * line_m / max(length(g), 1e-3) / metres_a_pixel;   // pixels to the nearest height line
		float fifth = step(abs(mod(floor(s + 0.5), 5.0)), 0.5);
		c = mix(c, vec3(0.27, 0.22, 0.14), (1.0 - smoothstep(0.3, 1.2, d / (1.0 + 0.6 * fifth))) * (0.28 + 0.22 * fifth));
		COLOR = vec4(c, 1.0);
	}
}
