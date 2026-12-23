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
float rowt(vec2 p,float N,float s,float b,float H){float m=0.;float x=p.x*N,id=floor(x);for(int j=-1;j<=1;j++){float i=id+float(j);float h=hash(vec2(i,s));m=max(m,pine(vec2((x-i-.5-(h-.5)*.6)/N,p.y-b+.03*h),H*(.6+.6*h)*.23,H*(.6+.6*h)));}return m;}
vec3 scene(vec2 uv,vec2 p,float t){vec3 c=mix(vec3(.900,.935,.955),vec3(.780,.865,.915),sm(-.3,1.,p.y));float m=-.14+.30*ridge(p.x*1.7+7.,4.);c=mix(c,vec3(.770,.850,.895),sm(.004,-.004,p.y-m)*sm(-.55,.05,p.y));
float g1=-.17+.05*sin(p.x*4.+1.),g2=-.27+.06*sin(p.x*3.+3.),g3=-.40+.07*sin(p.x*3.6-.6);
c=mix(c,vec3(.640,.750,.805),rowt(p,17.,1.,g1-.02,.15));c=mix(c,vec3(.900,.938,.958),sm(.006,-.006,p.y-g1));
c=mix(c,vec3(.400,.540,.610),rowt(p,9.5,5.,g2-.02,.24));c=mix(c,vec3(.935,.960,.975),sm(.006,-.006,p.y-g2));
float r=rowt(p,4.6,8.,g3-.02,.40);float sn=sm(.45,.75,noise(p*vec2(34.,60.)))*r;c=mix(c,mix(vec3(.150,.275,.335),vec3(.86,.92,.95),sn*.75),r);c=mix(c,mix(vec3(.975,.988,.995),vec3(.880,.925,.950),sm(0.,-.5,p.y-g3)),sm(.005,-.005,p.y-g3));
for(int i=0;i<4;i++){float k=float(i),z=15.-k*3.6;vec2 q=p*z+vec2(sin(t*.25+k+p.y*2.)*.35,t*(.30+.10*k))+k*7.,id=floor(q),f=fract(q)-.5;vec2 h=hash2(id);float d=length(f-(h-.5)*.55);float R=.055+.05*h.y;c=mix(c,vec3(1.),step(.45,h.x)*sm(R,R*(.75-.18*k),d)*(.9-.13*k));}return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
