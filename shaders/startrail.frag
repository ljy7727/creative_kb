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
vec3 scene(vec2 uv,vec2 p,float t){vec3 c=mix(vec3(.055,.085,.15),vec3(.010,.018,.048),sm(.1,.75,uv.y));c+=vec3(.16,.10,.06)*exp(-max(p.y+.75,0.)*5.);vec2 q=p-vec2(.10,-.10);float r=length(q),a=atan(q.y,q.x);
for(int j=0;j<2;j++){float k=float(j),N=66.+k*37.,x=r*N,id=floor(x),f=fract(x)-.5;for(int i=0;i<2;i++){vec2 h=hash2(vec2(id,k*7.+float(i)*3.));float w=mod(a+t*.012-h.x*6.2832,6.2832);float L=.55+.5*h.y;float m=pow(hash(vec2(id,2.+k+float(i)*5.)),2.2);float on=sm(0.,.03,w)*sm(L,L-.25,w);vec3 tint=mix(vec3(1.,.78,.52),vec3(.62,.80,1.),hash(vec2(id,9.+k)));c+=tint*on*m*exp(-f*f*(16.-6.*m))*.80;}}
c+=vec3(1.,.95,.85)*(exp(-r*r*9000.)*1.2+exp(-r*40.)*.18);
float top=sm(.03,.12,p.y)*sm(-.02,-.24,p.x);c*=1.-.62*top;c*=1.-.70*sm(.09,.13,p.y)*sm(.27,.22,p.y)*sm(-.28,-.32,p.x);
float g=-.80+.07*ridge(p.x*2.+2.,3.);float tr=sm(.003,-.003,p.y-g);for(int i=0;i<11;i++){float k=float(i);float x=-.52+k*.105+.05*hash(vec2(k,1.));float h=.13+.26*pow(hash(vec2(k,4.)),1.5)+(k<2.?.18:0.);tr=max(tr,pine(p-vec2(x,g-.03+.0*k),h*.24,h));}
return mix(c,vec3(.006,.010,.017),tr);}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
