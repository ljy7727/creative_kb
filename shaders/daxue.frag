#version 460 core
// 由 tool/build_scenes.py 生成，不要手改。
#include <flutter/runtime_effect.glsl>
precision highp float;
uniform vec2 uRes;
uniform float uTime;
out vec4 fragColor;
#define PI 3.14159265
float sm(float a,float b,float x){float k=clamp((x-a)/(b-a),0.,1.);return k*k*(3.-2.*k);}
float hash(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
vec2 hash2(vec2 p){float n=hash(p);return vec2(n,hash(p+n+17.1));}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}
float fbm(vec2 p){float v=0.,a=.5;for(int i=0;i<5;i++){v+=a*noise(p);p=rot(.5)*p*2.03+7.1;a*=.5;}return v;}
vec3 field(vec2 p,float t){vec3 c=vec3(0.);for(int i=0;i<3;i++){float k=float(i),s=22.+k*21.;vec2 q=p*s+k*13.7,id=floor(q),f=fract(q)-.5;vec2 h=hash2(id+k*5.1);float on=step(h.x,.16+.10*k);vec2 o=(hash2(id+2.3)-.5)*.66;float d=length(f-o)/s,m=pow(hash(id+8.8),6.);float tw=.8+.2*sin(t*(.4+h.y*1.3)+h.y*50.);vec3 tint=mix(vec3(1.,.80,.62),vec3(.68,.80,1.),hash(id+4.4));float core=exp(-d*d/(.0000016+.000007*m));c+=on*tw*(.16+m)*core*mix(vec3(1.),tint,.6)*(1.-.2*k);}return c;}
float pine(vec2 p,float w,float h){float u=p.y/h;if(u<0.||u>1.)return 0.;float s=1.-fract(u*8.+.15);float e=(1.-u)*w*(.42+.58*s)+.0015;return sm(.004,-.002,abs(p.x)-e);}
float ridge(float x,float s){float v=0.,a=.5;for(int i=0;i<5;i++){v+=a*noise(vec2(x,s));x=x*2.07+3.1;a*=.5;}return v;}
float seg(vec2 p,vec2 a,vec2 b){vec2 q=p-a,d=b-a;return length(q-d*clamp(dot(q,d)/dot(d,d),0.,1.));}
float stars(vec2 p,float cells,float density,float t){vec2 q=p*cells,i=floor(q),f=fract(q)-.5;vec2 h=hash2(i);if(h.x>density)return 0.;vec2 o=(hash2(i+3.7)-.5)*.7;float d=length(f-o),m=pow(hash(i+9.2),4.);float tw=.75+.25*sin(t*(.6+h.y*1.6)+h.y*40.);return tw*(.25+m)*sm(.09+.1*m,0.,d);}
float taper(vec2 p,vec2 a,vec2 b,float r0,float r1){vec2 q=p-a,d=b-a;float h=clamp(dot(q,d)/dot(d,d),0.,1.);return length(q-d*h)-mix(r0,r1,h);}
float leaf(vec2 p,float L,float w){float x=p.x/L;if(x<0.||x>1.)return 0.;return sm(.0025,-.0015,abs(p.y)-w*pow(4.*x*(1.-x),.8)*(1.-.25*x));}
float disc(vec2 p,float r){return sm(.0022,-.0022,length(p)-r);}
float rain(vec2 p,float t,float s,float v){vec2 q=vec2(p.x+p.y*.10,p.y)*vec2(s,s*.085);q.y+=t*v+hash(vec2(floor(q.x),3.))*9.;vec2 id=floor(q),f=fract(q);float h=hash(id);return step(.62,h)*sm(.09,.0,abs(f.x-.5))*sm(.0,.3,f.y)*sm(.62,.55,f.y);}
float snowf(vec2 p,float t){float m=0.;for(int i=0;i<4;i++){float k=float(i),z=17.-k*4.;vec2 q=p*z+vec2(sin(t*.25+k+p.y*2.)*.35,t*(.28+.10*k))+k*7.,id=floor(q),f=fract(q)-.5;vec2 h=hash2(id);float R=.05+.05*h.y;m=max(m,step(.45,h.x)*sm(R,R*(.7-.17*k),length(f-(h-.5)*.55))*(.9-.12*k));}return m*(1.-.86*sm(.38,.50,p.y));}
vec3 blob(vec3 c,vec2 p,vec2 a,float R,vec3 col,float k){float d=length(p-a);return mix(c,col,k*sm(R,R*.72,d));}
vec3 scene(vec2 uv,vec2 p,float t){
vec3 c=mix(vec3(.330,.420,.560),vec3(.075,.115,.215),sm(-.3,.8,p.y));vec2 mo=p-vec2(-.24,.20);c=mix(c,vec3(.085,.12,.22),sm(.28,.5,p.y)*.7);c+=vec3(.75,.82,.95)*(disc(mo,.050)*.55+.14*exp(-length(mo)*6.));
for(int i=0;i<3;i++){float k=float(i);float r=ridge(p.x*(1.5+.5*k)+k*6.+3.,k*2.+1.);float m=.06-.16*k+.34*pow(r,1.4)-.06;float d=m-p.y;float r2=noise(vec2(p.x*24.+d*30.,d*18.+k*5.));vec3 s=mix(vec3(.250,.330,.470),vec3(.780,.840,.930),sm(.35,.65,r2+.25*sm(.14,0.,d)));s=mix(s,vec3(.420,.510,.650),sm(.05,.30,d)*.8);c=mix(c,mix(s,vec3(.330,.420,.560),.45-.2*k),sm(-.003,.004,d));}
vec2 q=p-vec2(.13,-.44);for(int i=0;i<6;i++){float k=float(i);float w=.118-.0145*k;float h=.078-.0045*k;float y0=.0+k*.080-k*(k-1.)*.0023;vec2 e=q-vec2(0.,y0);float bd=step(abs(e.x),w*.62)*step(0.,e.y)*step(e.y,h);vec3 wl=vec3(.190,.105,.110);wl=mix(wl,vec3(1.,.690,.330),step(abs(abs(e.x)-w*.26),w*.095)*step(.012,e.y)*step(e.y,h*.62)*(.75+.12*sin(t*.8+k)));c=mix(c,wl,bd);float x=abs(e.x);float ry=h*.66+.030*pow(max(1.-x/w,0.),1.2)+.022*pow(x/w,4.);float rb=h*.60+.020*pow(x/w,3.);float ro=step(x,w)*step(rb,e.y)*sm(.002,-.002,e.y-ry-.012);c=mix(c,vec3(.085,.095,.140),ro);c=mix(c,vec3(.900,.930,.985),step(x,w)*sm(.002,-.001,e.y-ry-.014)*step(ry-.002,e.y));}
float sp=taper(q,vec2(0.,.425),vec2(0.,.53),.007,.001);c=mix(c,vec3(.10,.10,.14),sm(.002,-.001,sp));c=mix(c,vec3(.12,.12,.16),disc(q-vec2(0.,.445),.011));
float g=-.445+.035*sin(p.x*3.+2.);c=mix(c,mix(vec3(.780,.840,.930),vec3(.380,.460,.610),sm(0.,-.5,p.y-g)),sm(.006,-.006,p.y-g));for(int i=0;i<7;i++){float k=float(i);float x=-.50+.16*k;float h=.13+.13*hash(vec2(k,3.));vec2 a=vec2(x,-.51-.04*hash(vec2(k,8.)));c=mix(c,mix(vec3(.120,.175,.260),vec3(.88,.92,.98),sm(.36,.60,noise(p*vec2(36.,64.)))*.9),pine(p-a,h*.29,h)*step(.09,abs(x-.13)));}
c=mix(c,vec3(1.),snowf(p,t*1.15));c=mix(c,vec3(1.),snowf(p*1.7+4.,t*1.0)*.6);return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
