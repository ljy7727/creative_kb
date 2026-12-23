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
vec3 scene(vec2 uv,vec2 p,float t){float h=uv.y;
vec3 c=mix(vec3(.050,.085,.125),vec3(.008,.014,.034),sm(.12,.62,h));c+=vec3(.10,.085,.05)*exp(-max(p.y+.66,0.)*7.);
vec2 m=rot(-.95)*(p-vec2(.10,-.15));float n=fbm(m*vec2(3.,5.)+3.),n2=fbm(m*vec2(6.,13.)+9.);float band=exp(-m.y*m.y*20.);
c+=band*(vec3(.16,.17,.24)*n+vec3(.20,.15,.11)*exp(-m.y*m.y*90.)*n)*(1.25-1.5*sm(.42,.72,n2)*exp(-m.y*m.y*70.));
c+=field(p,t)*(1.+band)+field(p*1.7+3.,t)*band*.7;
for(int i=0;i<3;i++){float k=float(i),T=7.+k*3.7,u=t/T+k*.37,id=floor(u),f=fract(u)*T;vec2 a=vec2(-.15+.75*hash(vec2(id,k)),.55-.55*hash(vec2(k+3.,id))),v=normalize(vec2(-.85,-.55+.12*k));float s=f*1.05;vec2 e=a+v*s;float L=.30*min(1.,f*3.);vec2 w=p-e;float x=dot(w,-v),y=abs(w.x*v.y-w.y*v.x);float fade=sm(0.,.12,f)*sm(1.0,.55,f);float tr=step(0.,x)*sm(L,0.,x)*exp(-y*y/(.0000012+.000006*max(1.-x/L,.02)));c+=vec3(.82,.92,1.)*fade*(tr*tr*.95+exp(-dot(w,w)*42000.)*1.1);}
float r1=-.72+.20*ridge(p.x*2.1+4.,1.),r2=-.90+.24*ridge(p.x*2.9+9.,5.);c=mix(c,vec3(.022,.036,.050),sm(.003,-.003,p.y-r1));c=mix(c,vec3(.006,.010,.015),sm(.003,-.003,p.y-r2));return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
