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
const float H0=-.12;vec2 s0=vec2(.10,-.045);vec3 c=mix(vec3(1.,.600,.310),vec3(.610,.290,.340),sm(-.12,.30,p.y));c=mix(c,vec3(.150,.130,.270),sm(.12,.50,p.y));c+=vec3(1.,.72,.35)*.42*exp(-length(p-s0)*4.5);float cl=fbm(p*vec2(1.5,8.)+vec2(t*.010,2.)),c2=fbm(p*vec2(3.2,17.)+vec2(t*.014,7.));c=mix(c,vec3(1.,.500,.330),sm(.48,.72,cl)*.55*sm(-.1,.1,p.y)*sm(.44,.30,p.y));c=mix(c,vec3(.260,.150,.250),sm(.54,.74,c2)*.45*sm(.0,.3,p.y));c=mix(c,vec3(1.,.930,.700),disc(p-s0,.105));
if(p.y<H0){float z=H0-p.y;c=mix(vec3(.930,.480,.290),vec3(.120,.110,.210),sm(0.,.75,z));float wv=noise(vec2(p.x*7./(z+.12),log(z+.02)*26.+t*.7));float w2=noise(vec2(p.x*20./(z+.12),log(z+.02)*48.-t*.9));c+=vec3(.10,.05,.06)*(wv-.5);float pt=exp(-abs(p.x-s0.x)/(.07+z*.32));c+=vec3(1.,.70,.36)*pt*sm(.50,.72,wv*.6+w2*.45)*1.1*exp(-z*1.2);}
float bd=sm(.005,-.002,abs(p.y-H0));c=mix(c,vec3(.55,.25,.25),bd*.4);
for(int i=0;i<4;i++){float k=float(i);float S=i==0?.200:(i==1?.115:(i==2?.075:.055));vec2 a=vec2(i==0?-.20:(i==1?.30:(i==2?-.02:.42)),i==0?-.27:(i==1?-.175:-.140));a.x+=.03*sin(t*.03+k);a.y+=.003*sin(t*.8+k*2.);vec2 q=rot(.02*sin(t*.7+k))*(p-a)/S;vec3 dk=mix(vec3(.085,.055,.095),vec3(.46,.21,.23),i==0?0.:.18*k);float hu=sm(.012,-.012,max(abs(q.x)-(.50+.35*q.y),max(q.y-.03-.16*q.x*q.x,-.13-q.y)));float ma=sm(.012,.004,abs(q.x-.05))*step(0.,q.y)*step(q.y,1.12);float sy=(q.y-.16)/.90;float sw=.40*pow(max(1.-sy,0.),.45)*(1.-.10*sy);float sl=step(0.,sy)*step(sy,1.)*sm(.012,-.012,max(q.x-.03,-sw-q.x-.02));vec3 sc=mix(vec3(.330,.120,.100),vec3(.720,.330,.180),sy)*(1.-.28*sm(.10,.03,abs(fract(sy*6.)-.5)));sc=mix(sc,dk,i==0?.0:.6);c=mix(c,sc,sl);float s2=step(0.,sy)*step(sy,.62)*sm(.012,-.012,max(.09-q.x,q.x-.09-.27*pow(max(1.-sy/.62,0.),.6)));c=mix(c,sc*.85,s2);c=mix(c,dk,max(hu,ma));if(q.y<-.10&&q.y>-1.0){float rf=sm(.42,.2,abs(q.x+.08+.05*sin(q.y*24.+t*2.)))*sm(-1.,-.1,q.y);c=mix(c,dk,rf*.40);}}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
