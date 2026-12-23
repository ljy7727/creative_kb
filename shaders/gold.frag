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
vec2 vo(vec2 x,out vec2 id){vec2 n=floor(x),f=fract(x),mr=vec2(0.),mg=vec2(0.);float md=8.;for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){vec2 g=vec2(i,j);vec2 r=g+.12+.76*hash2(n+g+2.)-f;float d=dot(r,r);if(d<md){md=d;mr=r;mg=g;}}float e=8.;for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){vec2 g=mg+vec2(i,j);vec2 r=g+.12+.76*hash2(n+g+2.)-f;vec2 d=r-mr;if(dot(d,d)>.0001)e=min(e,dot(.5*(mr+r),normalize(d)));}id=n+mg;return vec2(e,md);}
vec3 scene(vec2 uv,vec2 p,float t){vec2 q=p+.035*vec2(fbm(p*7.)-.5,fbm(p*7.+9.)-.5)*2.;vec2 id;vec2 v=vo(q*2.5+vec2(3.4,1.35),id);float d=v.x/2.5;float h=hash(id);float gl=fbm(p*2.+h*7.);vec3 c=vec3(.020,.019,.021)+vec3(.018,.017,.020)*h;c+=vec3(.060,.062,.070)*pow(gl,2.)*sm(-.5,.9,p.y+p.x*.6+.3*sin(h*9.));c+=vec3(.10,.10,.11)*exp(-pow((p.x*.8+p.y*.5-.02+.10*(h-.5)+.02*sin(t*.1))/.045,2.))*.20;
float w=.0045+.0060*noise(p*9.);float m=sm(w+.0016,w-.0016,d);float bev=clamp(1.-d/w,0.,1.);float sheen=.5+.5*sin(p.x*5.-p.y*7.+t*.28+fbm(p*5.)*4.);vec3 go=mix(vec3(.42,.235,.070),vec3(.93,.690,.310),pow(bev,.6));go*=.55+.75*pow(sheen,2.);go+=vec3(1.,.90,.62)*pow(noise(p*85.),5.)*.8*sheen+vec3(1.,.88,.60)*pow(sheen,14.)*bev*.55;c*=1.-.55*sm(.030,.0,d);float cl=1.-.80*sm(-.02,.20,p.y);c=mix(c,go,m*cl);return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
