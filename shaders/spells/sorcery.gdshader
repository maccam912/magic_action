// Each ridge has a lit centre and two individually shaded edges.
// Only the vertex stage samples terrain. Timings follow game time and pause.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D relief : filter_linear, repeat_disable;
uniform vec4 lookup;
uniform vec4 tint : source_color;
uniform vec3 source_point;
uniform float progress;
uniform float radius;
uniform int school;
uniform int mode;
uniform bool muted;

varying vec4 paint;

float hash(float n) { return fract(sin(n*13.218+2.31)*1234.18); }

void vertex() {
	float u=VERTEX.x, side=VERTEX.y, j=VERTEX.z;
	float t=progress, v=1.-t;
	float seed=hash(j), other=hash(j+20.);
	float a=j*2.4+dot(MODEL_MATRIX[3].xz,vec2(.23,.48));
	float scale=muted ? .66 : 1.;
	float edge=abs(side);
	float arc=max(0.,sin(PI*u));
	float value=.5+1.4*(1.-edge);
	float alpha=1.-smoothstep(.51,1.,t);
	vec3 col=tint.rgb;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	vec3 p=vec3(0.);
	if(mode==1) {
		// A fading filament connects the actual endpoints, with a bright
		// knot that runs along it. Lightning splits into crooked filaments.
		vec3 dest=vec3(0.,.95,0.);
		vec3 travel=dest-source_point;
		vec3 across=cross(travel,INV_VIEW_MATRIX[2].xyz);
		across=length(across)>.01 ? normalize(across) : right;
		float h=exp(-60.*pow(abs(u-t*1.32),2.));
		float w=radius*(.49+1.04*h)*v*(.26+.74*sqrt(arc));
		float q=u;
		if(school==2 && j>0.) {
			q=seed*.55+.09+u*.27;
			w*=.39*(1.-u);
		}
		p=mix(source_point,dest,q);
		if(school==2) {
			float bend=hash(floor(32.*q)+floor(t*8.)*47.)-.5;
			p+=across*(bend*sin(PI*q)*.87);
			if(j>0.) p+=(right*(other-.5)*2.+up*(seed-.45)*1.9)*u;
		} else {
			float twist=TAU*(j/3.+u-t);
			if(j>0.) {
				p+=arc*(across*cos(twist)+up*sin(twist))*(school==3 ? .56 : .23);
				w*=.42;
			}
			p.y+=arc*(school==8 ? .1 : .4);
		}
		p+=across*w*side;
		alpha*=.28+.72*v;
		value+=1.8*h;
	} else if(mode==2) {
		// A falling coal with comet tails and a fan of molten splinters.
		vec3 travel=vec3(-3.7,13.,-1.2);
		p=travel*(1.-t*t)+vec3(0.,.54,0.);
		vec3 dir=right*cos(a)+up*sin(a);
		if(j<6.) {
			p+=dir*(u-.5)*1.68+vec3(0.,.1*seed,0.);
			p+=(up*cos(a)-right*sin(a))*arc*side*.52;
			col=mix(vec3(.26,.023,.009),col,edge);
		} else {
			p+=dir*(.48*arc+.36*other)+travel*u*(.17+.27*seed);
			p+=right*side*(1.-u)*(.12+.15*other)*smoothstep(0.,.18,u);
			col=mix(col,vec3(.53,.049,.017),u*.84);
			value=1.91*(1.-u);
		}
		alpha=1.-u*.63;
	} else if(j>=20.) {
		// The outer ripple marks reach, the echo follows the impact.
		// Undertow contracts while the other schools spread outwards.
		bool inner=j>=24.;
		a=(u+mod(j,4.))*(TAU*.25);
		float grow=school==7 ? 1.-.88*t*t : 1.-.79*v*v*v;
		float wave=sin(8.*a+t*5.)*.019+cos(13.*a-t*8.)*.011;
		if(school==2 || school==4 || school==5) wave=.053*abs(sin(a*10.));
		float size=radius*grow*(inner ? .76+.123*t-wave : .942+wave);
		float width=inner ? .068 : (side<0. ? .18 : .055);
		p.xz=vec2(cos(a),sin(a))*(size+width*side);
		vec2 world=p.xz+MODEL_MATRIX[3].xz;
		p.y=textureLod(relief,(world-lookup.xy)*lookup.zw,0.).r-MODEL_MATRIX[3].y+.112;
		value=1.27-.54*edge;
		alpha*=inner ? .24+.39*cos(9.*a-8.*t) : .76-.67*edge;
		alpha=max(0.,alpha);
	} else {
		float grow=1.-v*v*v;
		float rho=radius*(.22+.78*grow)*(.53+.46*other);
		float height=0.;
		float width=.084*arc;
		float crest=sin(PI*t);
		float relief_scale=min(1.,radius*.46);
		if(school==0) {
			// Curl the tips of the flames as the hot air rises.
			height=(.14+1.8*u*(.51+seed))*crest+t*t*1.17;
			a+=.23*u*u+.09*sin(7.*u+7.*t+j);
			rho*=.69+.24*u;
			width=(.075+.26*other)*(1.-u)*(.37+.91*arc);
			col=mix(vec3(1.,.75,.12),vec3(.97,.04,.004),u);
			value*=1.4-.87*u;
		} else if(school==1) {
			if(j<6.) {
				// Breakers crest in a series of staggered crescents.
				a=j*1.047+1.3*u+t*.81;
				rho=radius*(.21+.76*grow-.09*arc);
				height=.15+arc*crest*(.76+.18*sin(a*12.));
				width=.23*arc;
				col=mix(col,vec3(.9,1.,1.),u*u);
			} else {
				height=(1.-t)*(2.4+other*3.)+u*.86;
				width=.048*arc;
			}
		} else if(school==2) {
			rho*=u;
			height=(1.-u)*(1.-u)*2.1+.18+hash(u*128.+floor(9.*t)+j)*.38;
			a+=.34*hash(j+64.*u+floor(t*8.));
			width=.082*(1.-u*.86);
			alpha*=(.42+.48*hash(floor(t*12.)+j))*smoothstep(0.,.36,u);
		} else if(school==3 || school==7) {
			bool sink=school==7;
			a+=sink ? -3.6*(u+t) : 2.43*(u+t*1.89);
			float ring=sink ? (1.-.84*t)*(1.-u*.89) : .27+.71*grow;
			rho=radius*ring*(.55+.46*seed);
			height=.16+(.19+other*1.36)*(sink ? u : arc*crest);
			width=(.053+.081*other)*arc;
			alpha*=.74;
			if(sink) col=mix(col,vec3(.09,.008,.19),.5*u+.48*edge);
		} else if(school==4 || school==5) {
			// Faceted ice blades and ochre slabs first thrust up through
			// the ground, then break back into it from the outside in.
			bool rock=school==5;
			float lift=smoothstep(0.,.27+seed*.2,t)*(1.-smoothstep(.52,1.,t));
			height=u*(rock ? 1.23 : 2.26)*(.55+.68*seed)*lift;
			rho+=u*lift*(.28+.49*other);
			width=(rock ? .31*(1.-smoothstep(.91,1.,u)) : .186*(1.-u*u))*lift;
			if(rock) height+=side*(seed-.5)*.39*u*lift;
			col=mix(col*(rock ? .19 : .55),col,u);
			value=side<0. ? .51 : (side>0. ? 1.16 : 1.92);
		} else if(school==6) {
			// Hooked vines sprout paired leaves.
			a+=.29*sin(u*5.+j)+t*.25;
			rho*=.9+.15*sin(u*4.);
			height=(.14+u*(1.13+seed))*grow;
			width=.061*(1.-u)+.193*pow(abs(sin(u*9.4)),6.);
			col=mix(vec3(.04,.15,.03),col,u);
		} else if(school==9) {
			a=j*.6283;
			if(j<10.) rho=radius*grow*u;
			else { a+=u*.6283; rho=radius*grow*(1.-.139*arc); }
			height=.16+crest*(.84-.69*u);
			width=.046;
		} else {
			rho*=.72+.26*u;
			height=.19+crest*(.3+1.47*other)+u*.61;
			width=.084*(1.-abs(u*2.-1.));
		}
		vec2 radial=vec2(cos(a),sin(a));
		p.xz=radial*rho;
		vec2 world=p.xz+MODEL_MATRIX[3].xz;
		p.y=textureLod(relief,(world-lookup.xy)*lookup.zw,0.).r-MODEL_MATRIX[3].y;
		p.y+=.07+height*scale*relief_scale;
		if((school==1 && j<6.) || school==3 || school==7 || school==9) {
			p.y+=width*side*scale*.15;
			p.xz+=radial*width*side*scale*.97;
		} else {
			p+=right*width*side*scale;
			p.z+=width*(1.-edge)*scale*.68;
		}
	}
	paint=vec4(col*value,alpha*(1.-.56*edge)*scale);
	VERTEX=p;
}

void fragment() {
	ALBEDO=paint.rgb;
	ALPHA=paint.a;
}
