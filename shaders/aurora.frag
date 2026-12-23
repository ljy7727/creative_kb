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
vec3 scene(vec2 uv,vec2 p,float t){float H=-.40;float w=step(p.y,H);vec2 q=p;if(w>.5){q.y=2.*H-p.y;q.x+=.012*(noise(vec2(p.x*8.,p.y*70.+t*.5))-.5)*(1.+(H-p.y)*3.);}
vec3 c=mix(vec3(.020,.060,.085),vec3(.006,.012,.034),sm(-.4,.7,q.y))+field(q,t)*(1.-w*.6);
for(int i=0;i<3;i++){float k=float(i);float x=q.x*(1.5+.35*k)+k*2.7;float b=-.17+.13*k+.13*sin(x*1.9+t*.07+k)+.07*sin(x*4.3-t*.10);float y=q.y-b-q.x*(.25-.22*k);float ray=.40+.60*noise(vec2(x*11.+sin(x*3.+t*.12),t*.10+k*5.));ray*=.75+.5*noise(vec2(x*42.,t*.16+k));float I=sm(-.035,.035,y)*exp(-max(y,0.)*(3.9+k))*ray*(.35+.9*noise(vec2(x*1.5-t*.05,k*4.)));vec3 col=mix(vec3(.18,1.,.55),vec3(.42,.26,.90),sm(.05,.50,y));c+=col*I*(.95-.22*k);}
float m=H+.02+.27*pow(ridge(q.x*2.3+5.,2.),1.5)+.05*sm(.1,.5,abs(q.x));float inm=sm(.003,-.003,q.y-m);float sn=sm(.35,.75,ridge(q.x*9.+q.y*14.,7.))*sm(H,H+.16,q.y);c=mix(c,mix(vec3(.010,.024,.034),vec3(.10,.19,.20),sn*.7),inm);if(w>.5){c*=.55;c+=vec3(.004,.012,.018);}c+=vec3(.05,.11,.11)*exp(-abs(p.y-H)*55.)*.7;c*=1.-.45*sm(-.86,-.95,p.y);return 1.-exp(-c*1.25);}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
