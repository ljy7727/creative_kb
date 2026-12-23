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
vec3 scene(vec2 uv,vec2 p,float t){float fi=noise(p*vec2(80.,300.))*.5+noise(p*vec2(300.,70.))*.5;vec3 pa=vec3(.955,.935,.890)+(fi-.5)*.022;vec3 c=pa;float sd=length(p-vec2(.27,.085));c=mix(c,vec3(.760,.175,.105),sm(.060,.056,sd+.004*noise(p*60.))*.92);
for(int i=0;i<5;i++){float k=float(i);float b=.02-.115*k;float A=.36-.02*k;float s=1.5+.42*k;float r=ridge(p.x*s+k*5.3+1.,k*3.+2.);float y=b+A*(pow(r,1.7)-.18)*1.15;float d=y-p.y;float e=sm(-.0025,.0035,d);float dep=.20+.60*k/4.;float tone=exp(-max(d,0.)*(7.8-.6*k));float br=.72+.56*noise(vec2(p.x*22.+d*20.,d*46.+k*8.));float ink=dep*tone*br;float mist=fbm(vec2(p.x*2.4+t*.018*(1.+k*.4),p.y*5.+k*3.));ink*=1.-.65*sm(.40,.70,mist)*sm(.02,.16,d);c=mix(c,vec3(.115,.125,.130),e*clamp(ink,0.,.92));c=mix(c,pa,e*(1.-tone)*.55);}
for(int i=0;i<3;i++){float k=float(i);vec2 a=vec2(-.10+.055*k+.012*t-floor((.012*t+.45)/1.2)*1.2,.12+.018*sin(k*2.));vec2 q=p-a;float w=.010+.003*sin(t*1.6+k);float y=abs(q.x)*.55-abs(q.x)*abs(q.x)*22.-(w-.010)*abs(q.x)*60.;c=mix(c,vec3(.12),sm(.0026,.0008,abs(q.y-y))*step(abs(q.x),.017)*.8);}return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
