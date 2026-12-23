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
float rp(float x){float f=.55+.45*noise(vec2(x*60.,2.));f*=.75+.25*noise(vec2(x*190.,5.));float b=sm(1.24,1.52,x)*.55+.45*sm(1.50,1.56,x);b*=1.-.93*sm(1.93,1.95,x)*sm(2.05,2.03,x);b*=1.-.3*sm(2.03,2.07,x);return b*f*sm(2.32,2.28,x);}
vec3 scene(vec2 uv,vec2 p,float t){const float R=.335;vec3 c=vec3(.007,.007,.011)+field(p,t);vec2 q=rot(.42)*(p-vec2(.22,-.18));float r=length(q)/R;vec3 L=normalize(vec3(-.62,.42,.62));L.xy=rot(.42)*L.xy;
vec2 d=vec2(q.x,q.y/.27)/R;float x=length(d);vec2 l2=normalize(vec2(L.x,.75));float al=dot(d,l2),pe=abs(d.x*l2.y-d.y*l2.x);float sh=1.-.95*sm(1.04,.94,pe)*step(al,0.);
float ro=rp(x);float gl=.92+.16*noise(vec2(atan(d.y,d.x)*5.+t*.06,x*9.));vec3 rc=mix(vec3(.78,.62,.42),vec3(.98,.90,.76),noise(vec2(x*22.,1.)))*sh*gl*.92;
if(r<1.){float z=sqrt(1.-r*r);vec3 n=vec3(q/R,z);float lat=n.y*.963-n.z*.27;float wob=.012*noise(vec2(n.x*5.+t*.03,lat*14.));float b=noise(vec2((lat+wob)*13.,3.)),b2=noise(vec2((lat+wob)*42.,8.));vec3 s=mix(vec3(.70,.51,.31),vec3(.97,.84,.62),b*.75+b2*.25);s=mix(s,vec3(.62,.60,.52),sm(.55,1.,abs(lat))*.6);
float df=max(dot(n,L),0.);float rs=1.-.62*sm(.05,.09,lat)*sm(.25,.20,lat);s*=pow(df,.75)*rs*1.12;c=mix(c,s,sm(1.,.988,r));}
float vis=(q.y<0.||r>1.)?1.:sm(1.,1.01,r);float o=clamp(ro*vis,0.,1.)*.95;c=mix(c,rc,o);return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
