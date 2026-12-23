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
float taper(vec2 p,vec2 a,vec2 b,float r0,float r1){vec2 q=p-a,d=b-a;float h=clamp(dot(q,d)/dot(d,d),0.,1.);return length(q-d*h)-mix(r0,r1,h);}
float leaf(vec2 p,float L,float w){float x=p.x/L;if(x<0.||x>1.)return 0.;return sm(.0025,-.0015,abs(p.y)-w*pow(4.*x*(1.-x),.8)*(1.-.25*x));}
float disc(vec2 p,float r){return sm(.0022,-.0022,length(p)-r);}
float rain(vec2 p,float t,float s,float v){vec2 q=vec2(p.x+p.y*.10,p.y)*vec2(s,s*.085);q.y+=t*v+hash(vec2(floor(q.x),3.))*9.;vec2 id=floor(q),f=fract(q);float h=hash(id);return step(.62,h)*sm(.09,.0,abs(f.x-.5))*sm(.0,.3,f.y)*sm(.62,.55,f.y);}
float snowf(vec2 p,float t){float m=0.;for(int i=0;i<4;i++){float k=float(i),z=17.-k*4.;vec2 q=p*z+vec2(sin(t*.25+k+p.y*2.)*.35,t*(.28+.10*k))+k*7.,id=floor(q),f=fract(q)-.5;vec2 h=hash2(id);float R=.05+.05*h.y;m=max(m,step(.45,h.x)*sm(R,R*(.7-.17*k),length(f-(h-.5)*.55))*(.9-.12*k));}return m*(1.-.86*sm(.38,.50,p.y));}
vec3 blob(vec3 c,vec2 p,vec2 a,float R,vec3 col,float k){float d=length(p-a);return mix(c,col,k*sm(R,R*.72,d));}
vec3 scene(vec2 uv,vec2 p,float t){
vec3 c=mix(vec3(.130,.070,.120),vec3(.028,.030,.075),sm(-.5,.6,p.y));for(int i=0;i<9;i++){float k=float(i);vec2 h=hash2(vec2(k,41.));vec2 a=vec2(-.55+1.1*h.x,-.62+.60*h.y);float R=.035+.045*hash(vec2(k,5.));c+=mix(vec3(1.,.42,.18),vec3(1.,.70,.32),hash(vec2(k,7.)))*(.10+.03*sin(t*.4+k*2.))*sm(R,R*.8,length(p-a));}
for(int i=0;i<4;i++){float k=float(i);vec2 a=i==0?vec2(-.34,.17):(i==1?vec2(.37,.22):(i==2?vec2(.16,.02):vec2(-.12,-.20)));float S=i==0?.075:(i==1?.070:(i==2?.105:.150));float sw=.05*sin(t*.55+k*1.3);float top=1.3;vec2 q=p-vec2(a.x,top);q=rot(-sw*.12)*q;q-=vec2(0.,a.y-top);float ds=1.-(i<2?.35:0.);c=mix(c,vec3(.32,.16,.12),sm(.0022,.0008,abs(q.x))*step(S*.8,q.y)*sm(.62,.38,p.y)*.8);
c+=vec3(1.,.300,.120)*exp(-length(q)/S*1.55)*.55*ds;vec2 e=q/S;float r=length(e*vec2(.86,1.10));if(r<1.){float z=sqrt(1.-r*r);float hy=sqrt(max(1.-e.y*e.y*1.21,.02));float u=e.x*.86/hy;float rb=asin(clamp(u,-1.,1.))/PI*11.;float ri=sm(.10,.03,abs(fract(rb)-.5));float fl=.94+.06*sin(t*1.7+k*3.);vec3 L=mix(vec3(.560,.030,.030),vec3(1.,.330,.120),pow(z,1.3));L=mix(L,vec3(1.,.730,.330),pow(max(1.-length(e-vec2(0.,-.10))*1.15,0.),1.3)*.95);L*=1.-.30*ri;L=mix(L,vec3(.95,.70,.28),sm(.05,.02,abs(abs(e.y)-.70))*.5);c=mix(c,L*fl*ds+c*(1.-ds)*.3,sm(1.,.975,r));}
float cp=step(abs(e.x),.40)*step(abs(abs(e.y)-.92),.075);c=mix(c,mix(vec3(.560,.330,.080),vec3(.980,.780,.340),.5+.5*cos(e.x*4.))*ds,cp);float sn=step(abs(e.x),.43-.0*e.y)*sm(.02,-.02,e.y-1.06-.05*cos(e.x*3.6))*step(.985,e.y);c=mix(c,vec3(.93,.94,.98)*ds,sn);
float ty=-(e.y+1.0);if(ty>0.&&ty<1.05){float tx=e.x-.10*sin(t*.8+k)*ty*ty;float wd=ty<.22?.035:(.075+.06*ty);float st=.65+.35*sin(tx*95.);c=mix(c,mix(vec3(.780,.090,.060),vec3(1.,.36,.18),st)*ds*(ty<.22?.8:1.),sm(wd,wd-.02,abs(tx)));c=mix(c,vec3(.95,.74,.30)*ds,step(abs(ty-.24),.035)*step(abs(tx),.09));}}
c=mix(c,vec3(.97,.96,1.),snowf(p,t*.8)*.72);return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
