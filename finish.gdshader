shader_type spatial;
render_mode cull_disabled;
uniform sampler2D steel : source_color, filter_linear_mipmap;
uniform float levels[16];
uniform float coverage[8];
uniform int face_index;
uniform bool unsafe_angle;
uniform bool inspect;

void fragment() {
	int row = UV2.y < 0.5 ? 0 : 1;
	int zone = int(clamp(floor(UV2.x * 8.0), 0.0, 7.0));
	float polish = levels[zone + 8 * row];
	float scratches = sin(UV.y*370.0 + UV.x*18.0) * 0.018;
	vec3 base = texture(steel, UV).rgb * COLOR.rgb;
	float bevel = smoothstep(0.52, 0.86, UV.y);
	vec3 finish = mix(base*0.85, vec3(0.82,0.87,0.90), polish*bevel);
	finish += scratches*bevel*(1.0-polish);
	if (inspect) {
		finish = mix(vec3(0.42,0.18,0.08), vec3(0.14,0.67,0.52), polish);
		finish *= 0.75+0.25*smoothstep(0.0,0.035,fract(UV2.x*8.0));
	}
	if (face_index == row && coverage[zone] > 0.0) {
		vec3 mark = unsafe_angle ? vec3(0.92,0.12,0.025) : vec3(0.1,0.74,0.55);
		finish = mix(finish, mark, bevel*0.7);
	}
	ALBEDO = finish;
	ROUGHNESS = 0.78-0.39*polish*bevel;
	METALLIC = 0.24;
}
