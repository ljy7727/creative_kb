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
vec3 scene(vec2 uv,vec2 p,float t){vec3 c=mix(vec3(.985,.800,.600),vec3(.955,.900,.830),sm(-.2,.85,p.y));float sd=length(p-vec2(.25,.17));c=mix(c,vec3(1.,.965,.88),sm(.074,.070,sd));c+=vec3(.10,.06,.02)*exp(-sd*6.);
for(int i=0;i<4;i++){float k=float(i);vec2 a=k<.5?vec2(-.30,.045):(k<1.5?vec2(.24,-.06):(k<2.5?vec2(-.16,-.23):vec2(.42,-.52)));float w=k<.5?.55:(k<1.5?.50:(k<2.5?.62:1.1));float x=p.x-a.x;float crest=a.y-.34*w*(sqrt(x*x/w/w*3.+.004)-.063)*(x>0.?1.18:.85)+.010*sin(p.x*9.+k*2.);float in1=sm(.0022,-.0022,p.y-crest);if(in1<=0.)continue;float dy=a.y-p.y;float ed=a.x+.03+dy*.55+.11*sin(dy*7.5+k)*sm(0.,.25,dy);float sh=sm(-.004,.004+.05*dy,p.x-ed);
vec3 li=mix(vec3(.965,.735,.500),vec3(.985,.845,.670),k/3.),dk=mix(vec3(.800,.480,.300),vec3(.800,.530,.345),k/3.);vec2 q=vec2(p.x+dy*.6,p.y);float rp=sin((q.y*150.+sin(q.x*13.+k)*3.+noise(q*vec2(9.,16.))*7.))*.5+.5;vec3 s=mix(li+(rp-.5)*.030*sm(.02,.2,dy),dk,sh*sm(1.0,.25,dy));s=mix(s,li,sm(.25,.95,dy)*.55);s+=.05*exp(-abs(p.y-crest)*130.)*(1.-sh);s=mix(s,vec3(.985,.83,.66),.30*(1.-k/3.));c=mix(c,s,in1);
float bl=noise(vec2(p.x*16.-t*1.2,(p.y-crest)*60.));c=mix(c,vec3(1.,.90,.76),.35*pow(bl,2.)*exp(-abs(p.y-crest-.012)*70.)*sm(.3,-.1,abs(x)-.1));}return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
