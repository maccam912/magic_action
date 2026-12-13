shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 fire : source_color;
uniform vec3 air : source_color;
uniform vec3 light_dir;
uniform vec3 current : source_color;
uniform float tide_y = -5.5;
varying vec3 wp;
varying vec3 n;
varying float range;
varying vec3 haze;

void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	vec3 to_point=wp-CAMERA_POSITION_WORLD;
	range=length(to_point);
	vec3 view=to_point/max(.001,range);
	float warmth=exp(-length(view-light_dir)*3.4);
	haze=mix(air*.73,air*1.35+fire*(.15+.41*warmth),smoothstep(65.,620.,range));
	haze+=fire*(.035*warmth);
}

void fragment() {
	vec3 normal = n;
	if (dot(normal,CAMERA_POSITION_WORLD-wp)<0.) normal=-normal;
	vec2 coords=vec2(wp.x+wp.z*.75,wp.y-wp.z*.57);
	float surface=texture(grain,coords*.115).r;
	float broad=texture(grain,coords*.016).r;
	float haze_depth=1.-exp(-range*(.00175 + .00112*smoothstep(375.,710.,range)));
	float spray=(1.-smoothstep(tide_y+1.,tide_y+16.+range*.12,wp.y+3.*broad));
	haze_depth+=spray*min(.28,range*.002);
	float light=max(0.,dot(normal,normalize(vec3(.57,.58,-.54))));
	float ambient=.24+.25*max(.0,normal.y);
	float weather=.21+.96*surface+.47*broad;
	vec3 col=COLOR.rgb*weather*(vec3(.82,.93,1.)*ambient+fire*light*1.71);
	if (UV.y>.1){
		// Local coordinates aligned with falling water.
		float ribbon=texture(grain,vec2(UV.x*.13,wp.y*.009+TIME*.13)).r;
		float waves=texture(grain,vec2(UV.x*.68,wp.y*.033+TIME*.32)).r;
		float foot=1.-smoothstep(tide_y,tide_y+5.,wp.y);
		col=current*(.05+pow(ribbon,3.)*1.35+waves*.25+1.25*foot*foot);
		col+=vec3(.085)*waves;
	} else {
		col+=COLOR.rgb*UV.x*(.84+.13*sin(TIME*2.+wp.x+wp.z));
	}
	// Make the floating veils sit just above the tidemark and near roofs.
	float wind=texture(grain,vec2(wp.x*.008+wp.z*.0085+TIME*.002,wp.y*.013)).r;
	haze_depth+=smoothstep(.55,.86,wind)*smoothstep(.0,115.,range)*.062;
	ALBEDO=mix(col,haze,clamp(haze_depth,.0,1.));
}
