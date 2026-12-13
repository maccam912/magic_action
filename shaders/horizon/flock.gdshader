shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 air : source_color;
varying float dist;
void vertex() {
	// Each vertex stores the centre of its bird. Only the wing tips bend.
	vec3 center=vec3(UV.x,UV.y,UV2.x);
	vec3 local=VERTEX-center;
	float t=TIME+center.z*1.9;
	float bank=.07*sin(t*.28);
	float beat=sin(t*6.85+center.y)*smoothstep(.0,.36,sin(t*.84));
	local.y+=abs(local.x)*(.26+.57*beat)+bank*local.x;
	vec3 path=vec3(sin(t*.125)*14.,2.*sin(t*.4),cos(t*.125)*10.);
	vec3 tangent=normalize(vec3(cos(t*.125)*14.,0.,-sin(t*.125)*10.));
	VERTEX=center+path+vec3(tangent.z,0.,-tangent.x)*local.x+vec3(0.,local.y,0.)+tangent*local.z;
	dist=distance(CAMERA_POSITION_WORLD,(MODEL_MATRIX*vec4(VERTEX,1.)).xyz);
}
void fragment() {
	ALBEDO=mix(vec3(.003,.004,.008),air*.55,smoothstep(10.,205.,dist));
}
