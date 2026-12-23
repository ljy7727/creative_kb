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
vec3 scene(vec2 uv,vec2 p,float t){const float R=.335;vec2 q=p-vec2(0.,.33);float r=length(q);vec2 d=q/r;float s=max(r-R,0.);vec3 c=vec3(.007,.009,.016)+field(p,t)*.55*sm(.05,.4,s);
vec2 e=rot(.35)*d;float eq=.35+.65*pow(abs(e.x),1.6);float n=noise(d*3.2+vec2(t*.02,1.)),n2=noise(d*13.+4.),n3=noise(d*46.+vec2(9.,s*3.));float ray=.35+.65*n*.9+.55*(n2-.5)+.34*(n3-.5);ray=max(ray,.05);
float br=1.+.05*sin(t*.35);float k=8.6-4.6*eq*br;float I=.80*exp(-s*k*1.25)*pow(ray,1.3)*1.5+1.0*exp(-s*30.)+.55*exp(-s*110.);c+=vec3(.86,.92,1.)*I*step(R,r)*.92;
float an=atan(d.y,d.x);float pr=exp(-pow((an+2.2)/.05,2.))+.7*exp(-pow((an-2.75)/.035,2.));c+=vec3(1.,.22,.28)*pr*exp(-s*90.)*step(R,r)*1.2;
vec2 b=q-R*vec2(.72,.694);float o=length(b);c+=vec3(1.,.97,.90)*(exp(-o*o*3800.)*2.+exp(-o*20.)*.45);c+=vec3(1.)*.22*exp(-abs(dot(b,vec2(.72,-.694)))*8.-abs(dot(b,vec2(.694,.72)))*150.);
c*=mix(.0,1.,sm(R-.003,R+.002,r))+.0;c+=vec3(1.,.97,.9)*exp(-o*o*3800.)*.8;return 1.-exp(-c*1.45);}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
