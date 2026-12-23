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
float pil(vec2 p,float n){float a=.10+.05*sin(p.y*5.),k=0.;vec2 q=p+vec2(n-.5,n*.5-.25)*.17;
float w1=.035+.13*sm(.12,-1.0,q.y);k=max(k,sm(w1+.025,w1-.02,abs(q.x+.20-a*.5))*sm(.11,.05,q.y));
float w2=.03+.12*sm(-.10,-1.0,q.y);k=max(k,sm(w2+.022,w2-.018,abs(q.x-.10+a*.3))*sm(-.10,-.19,q.y));
float w3=.02+.13*sm(-.28,-1.0,q.y);k=max(k,sm(w3+.02,w3-.016,abs(q.x-.35))*sm(-.27,-.36,q.y));return max(k,sm(-.62,-.95,q.y+.10*sin(p.x*7.)));}
vec3 scene(vec2 uv,vec2 p,float t){vec2 w=p*3.2+vec2(t*.012,-t*.008);float n=fbm(w),m=fbm(w*.8+n*1.6+5.);
vec3 bg=mix(vec3(.010,.022,.040),vec3(.10,.33,.36),sm(.25,.95,m)*sm(.95,-.1,p.y));bg+=vec3(.42,.34,.20)*exp(-length(p-vec2(-.02,.02))*4.2)*(.35+m);bg+=field(p,t)*1.2;
float d=pil(p,n),d2=pil(p+vec2(.012,.045),n);float rim=clamp(d-d2,0.,1.);float tex=fbm(p*9.+n*2.);
vec3 body=mix(vec3(.035,.018,.018),vec3(.30,.13,.065),tex*sm(-1.,.15,p.y));body+=vec3(1.,.66,.34)*rim*1.25*sm(-.9,.0,p.y);body+=vec3(.16,.30,.30)*pow(tex,3.)*.5;
vec3 c=mix(bg,body,sm(.15,.75,d));vec2 h=p-vec2(.20,.03);c+=vec3(1.,.93,.82)*(exp(-dot(h,h)*9000.)*1.3+.25*exp(-abs(h.x)*260.-abs(h.y)*20.)+.25*exp(-abs(h.y)*260.-abs(h.x)*20.));return 1.-exp(-c*1.55);}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
