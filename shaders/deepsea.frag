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
vec3 scene(vec2 uv,vec2 p,float t){vec3 c=mix(vec3(.004,.018,.040),vec3(.012,.155,.235),pow(uv.y,1.5));vec2 s=p-vec2(-.18,1.35);float a=s.x/-s.y;float ry=noise(vec2(a*11.+t*.05,t*.06))*.6+noise(vec2(a*27.-t*.04,t*.09+4.))*.4;c+=vec3(.16,.52,.62)*pow(ry,2.4)*1.05*sm(-.65,1.1,p.y)*exp(-a*a*3.);
for(int i=0;i<3;i++){float k=float(i),z=9.+k*8.;vec2 q=p*z+vec2(sin(t*.10+k)*.4,-t*(.05+.03*k))+k*9.,id=floor(q),f=fract(q)-.5;vec2 h=hash2(id);float d=length(f-(h-.5)*.6)/z;c+=vec3(.45,.80,.88)*step(.60,h.x)*exp(-d*d*(90000.-20000.*k))*.45*(.4+h.y);}
for(int j=0;j<2;j++){float k=float(j);float S=k<.5?.145:.060;vec2 o=k<.5?vec2(.13+.02*sin(t*.12),-.24+.025*sin(t*.22)):vec2(-.29+.015*sin(t*.10+2.),-.10+.02*sin(t*.2+1.));vec2 q=rot(k<.5?.22:-.25)*(p-o)/S;float pu=1.+.06*sin(t*1.1+k*2.);q.x/=pu;float br=1.-.35*k;
float r=length(q*vec2(1.,1.15));float rimy=-.18+.05*sin(q.x*16.);float bell=sm(1.,.95,r)*sm(rimy-.05,rimy+.04,q.y);float sh=.14+.75*pow(clamp(r,0.,1.),5.)+.22*exp(-abs(q.y-rimy-.04)*16.);sh+=.16*pow(abs(sin(atan(q.x,q.y+.4)*9.)),6.);float gon=exp(-pow((length(vec2(abs(q.x)-.26,(q.y-.30)*1.2))-.15)/.05,2.));c+=(vec3(.42,.86,.96)*sh+vec3(1.,.62,.72)*gon*.45)*bell*.80*br;
float dn=max(rimy-q.y,0.);float te=0.;for(int i=0;i<7;i++){float m=float(i);float bx=-.78+m*.26;float x=bx*(1.-.12*dn)+.10*dn*sin(dn*2.3-t*.8+m*1.3);te+=exp(-abs(q.x-x)*mix(48.,34.,mod(m,2.)))*sm(2.2+.7*mod(m,3.),0.,dn);}for(int i=0;i<3;i++){float m=float(i);float x=(-.20+m*.20)+.12*dn*sin(dn*3.-t*.7+m*2.);te+=.8*exp(-abs(q.x-x)*(13.+7.*sin(dn*14.+m)))*sm(1.6,0.,dn);}c+=vec3(.40,.80,.92)*te*step(q.y,rimy)*.42*br;}
return 1.-exp(-c*1.2);}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
