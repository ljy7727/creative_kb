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
float flow(float rd,vec2 dir,float t){float v=0.;for(int i=0;i<2;i++){float f=fract(t*.05+.5*float(i));float w=1.-abs(2.*f-1.);vec2 e=rot(-f*5./pow(rd*3.,1.5))*dir;v+=w*(.6*noise(vec2(rd*46.,e.x*2.6+7.*float(i)))+.4*noise(vec2(rd*120.,e.y*4.+3.)));}return v;}
vec3 hot(float x){return vec3(1.,.50,.17)*x+vec3(.9,.75,.5)*x*x*.75;}
vec3 scene(vec2 uv,vec2 p,float t){const float R=.31;vec2 q=rot(.10)*(p-vec2(0.,.33));float r=length(q);vec3 c=vec3(.004,.003,.003)+field(p+normalize(q)*.03/r,t)*.7*sm(R,R+.15,r);
float dop=1.-.62*q.x/max(r,.1);vec2 dir=q/r;float s=(r-R)/R;
float up=sm(-.75,.75,dir.y);float arc=sm(.02,.12,s)*exp(-max(s-.12,0.)*4.6)*up;c+=hot(arc*(.35+1.1*flow(r*1.1,dir,t))*dop*.95);
float lo=exp(-pow((s-.10)/.05,2.))*(1.-up)*.35;c+=hot(lo*dop);
c+=vec3(1.,.86,.66)*exp(-abs(r-R*1.015)*230.)*.85*dop;c*=sm(R-.004,R+.004,r);
vec2 d=vec2(q.x,q.y/.43);float rd=length(d);float body=sm(.40,.47,rd)*exp(-(rd-.44)*3.3)*sm(1.35,.7,rd);float fl=flow(rd,d/rd,t);float front=q.y<0.?1.:sm(R-.004,R+.012,r);
float I=body*(.25+1.35*fl)*dop*front;c=c*(1.-clamp(body*front*.9,0.,1.)*step(q.y,0.))+hot(I*1.05);
c+=vec3(1.,.42,.12)*.05*exp(-abs(q.y)*5.)*exp(-abs(q.x)*1.5)*sm(R*.98,R*1.3,r);return 1.-exp(-c*1.5);}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
