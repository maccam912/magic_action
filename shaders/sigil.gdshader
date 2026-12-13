shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec4 tint : source_color;
uniform float form;
uniform float intensity = 1.0;
uniform float progress;
uniform float seed_value;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform vec4 lookup;
uniform bool grounded = true;
uniform bool lane = false;
uniform bool hostile = false;
uniform float lift;
varying vec2 world;
void vertex(){
	world=VERTEX.xz;
	if (grounded) VERTEX.y=textureLod(relief, (world-lookup.xy)*lookup.zw, 0.0).r+lift;
}
float hash(vec2 p){
	p=fract(p*vec2(.1031,.11369));
	p+=dot(p,p.yx+19.19);
	return fract((p.x+p.y)*p.x);
}
float noise(vec2 p){
	vec2 k=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(k),hash(k+vec2(1,0)),f.x),mix(hash(k+vec2(0,1)),hash(k+vec2(1)),f.x),f.y);
}
float edge(float d,float w){
	return 1.0-smoothstep(w,w+.012,abs(d));
}
void fragment(){
	vec2 q=UV*2.-1.;
	float t=TIME+seed_value, r=length(q), a=atan(q.y,q.x+.00001);
	float alpha=0., bright=1.;
	vec3 base=tint.rgb;
	if(form<0.5){
		float grain=noise(world*1.1+.6*noise(world*3.+t*.28));
		float s=r+grain*.25+.04*sin(a*6.);
		float waves=pow(abs(sin(25.*r-2.4*t+grain*9.)),8.);
		alpha=(1.-smoothstep(.93,1.,s))*(.58+.28*grain);
		bright=.32+.34*waves+.7*edge(s-.947,.009)+.18*grain;
		if(hostile){
			float crack=edge(fract(a*1.91+grain*.16)-.5,.012);
			bright+=crack+.85*waves;
			base=mix(base,vec3(1.,.035,.018),edge(s-.923,.028));
		}
	} else if(form<1.5){
		if(lane) r=max(abs(q.x),abs(q.y));
		float band=edge(r-.91,.018);
		float wave=edge(r-.91*progress,.014);
		alpha=(1.-smoothstep(.92,.96,r))*(.23+band+.38*wave+.14*step(r,.91*progress));
		bright=1.2+band*3.+wave;
	} else if(form<2.5){
		float sparks=smoothstep(.86,.98,cos(16.*a+t))*edge(r-.83,.065);
		float lines=edge(r-.95,.007)+edge(r-.73,.006)+edge(r-.89,.012);
		float diamond=edge(max(abs(q.x),abs(q.y))-.62,.01);
		alpha=min(1.,lines+sparks+diamond+.15*(1.-r));
		bright=2.4;
	} else if(form<3.5){
		float s=noise(vec2(7.*a,4.*r-t*4.));
		float rim=edge(r-.83+.16*s,.018);
		float trail=pow(1.-abs(r-.8),3.);
		alpha=(rim+.85*trail*s+.15*(1.-r))*(1.-smoothstep(.86,1.,r));
		bright=1.+3.*s+2.*rim;
	} else {
		alpha=(1.-smoothstep(0.,1.,r))*.62;
		bright=.1;
	}
	ALBEDO=base*bright;
	ALPHA=clamp(alpha*intensity,0.,1.);
}
