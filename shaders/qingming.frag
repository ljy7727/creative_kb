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
vec3 c=mix(vec3(.905,.925,.895),vec3(.800,.855,.840),sm(0.,1.,p.y));const float H0=-.16;float my=p.y<H0?2.*H0-p.y:p.y;float wv=p.y<H0?.006*sin(p.y*90.+t*.8)*sm(0.,.2,H0-p.y):0.;float x=p.x+wv;vec3 r=c;
for(int i=0;i<3;i++){float k=float(i);float m=H0+(.36-.11*k)*pow(ridge(x*(1.4+.5*k)+k*3.+6.,k+1.),1.4);r=mix(r,mix(vec3(.700,.780,.750),vec3(.480,.600,.540),k*.5),sm(-.004,.006,m-my)*(.35+.65*sm(0.,.14,my-H0)));}
vec2 q=vec2(x+.13,my-H0);float top=.125-.95*q.x*q.x;float br=sm(-.002,.003,top-q.y)*step(-.36,q.x)*step(q.x,.36);float hole=sm(.002,-.003,length(q*vec2(1.,1.05))-.082);float h2=sm(.002,-.003,length((abs(q)-vec2(.19,0.))*vec2(1.,1.))-.040);vec3 st=mix(vec3(.560,.585,.560),vec3(.700,.720,.690),noise(vec2(q.x*40.,q.y*55.)));st*=1.-.22*sm(.012,.0,abs(q.y-top+.016))*step(q.y,top-.006);r=mix(r,st,br*(1.-hole)*(1.-h2));
float rail=sm(.0022,.0008,abs(q.y-top-.022))+step(abs(fract(q.x*26.)-.5),.09)*step(top,q.y)*step(q.y,top+.024);r=mix(r,vec3(.52,.55,.52),clamp(rail,0.,1.)*step(abs(q.x),.27));c=r;
if(p.y<H0){c=mix(c,vec3(.700,.790,.755),.42+.2*sm(0.,.6,H0-p.y));for(int i=0;i<7;i++){float k=float(i);float u=t*.14+hash(vec2(k,9.));vec2 h=hash2(vec2(floor(u)+k*3.,k));vec2 a=vec2(-.45+.9*h.x,H0-.08-.42*h.y);float rr=length((p-a)*vec2(1.,3.));c+=.13*exp(-pow((rr-fract(u)*.13)/.006,2.))*(1.-fract(u));}}
float tr=taper(p,vec2(.62,.33),vec2(.08,.405),.018,.004);c=mix(c,vec3(.250,.260,.220),sm(.002,-.002,tr));
for(int i=0;i<12;i++){float k=float(i);float x0=.10+.036*k+.01*sin(k*4.);float y0=.405-.13*(x0-.08);float L=.34+.40*hash(vec2(k,3.));float s=(y0-p.y)/L;if(s>0.&&s<1.){float xx=x0+s*s*(.045*sin(t*.55+k*.5)+.02*sin(t*1.1+k))-.02*s;float dx=p.x-xx;c=mix(c,vec3(.420,.520,.260),sm(.0022,.0006,abs(dx)));float ly=s*L/.026;float id=floor(ly),f=fract(ly);float sd=mod(id,2.)<.5?1.:-1.;vec2 e=vec2(dx*sd,-(f)*.026);vec2 lq=rot(-1.05)*e;c=mix(c,mix(vec3(.420,.590,.230),vec3(.640,.770,.360),hash(vec2(id,k))),leaf(lq,.031,.0044));}}
c+=.09*rain(p,t,70.,1.0);return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
