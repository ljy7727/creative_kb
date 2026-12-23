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
vec3 c=mix(vec3(.930,.955,.860),vec3(.800,.905,.850),uv.y);for(int i=0;i<6;i++){float k=float(i);vec2 h=hash2(vec2(k,12.));c=blob(c,p,vec2(-.5+h.x,-.6+1.0*h.y)+.02*vec2(sin(t*.1+k),cos(t*.12+k)),.10+.08*hash(vec2(k,3.)),vec3(.985,1.,.900),.35);}
float sw=.012*sin(t*.5);vec2 q=p-vec2(sw*sm(.6,-.4,p.x),sw);float b=min(taper(q,vec2(.60,.36),vec2(.24,.26),.017,.010),min(taper(q,vec2(.24,.26),vec2(-.10,.27),.010,.006),taper(q,vec2(-.10,.27),vec2(-.34,.20),.006,.002)));
for(int i=0;i<11;i++){float k=float(i);vec2 a=vec2(.44-.075*k,.31-.05*sin(k*.6)-.03*sm(5.,10.,k));float an=mod(k,2.)<.5?-.55-.2*sin(k):-2.3+.3*sin(k*2.);if(mod(k,3.)>1.5)an=-3.6;an+=.06*sin(t*.6+k);vec2 e=rot(an)*(q-a);e.y+=e.x*e.x*.9;float L=.15+.04*hash(vec2(k,2.));float m=leaf(e,L,L*.27);vec3 g=mix(vec3(.200,.420,.150),vec3(.480,.690,.260),hash(vec2(k,7.))*.7+.3*step(0.,e.y));g+=.10*sm(.0022,.0004,abs(e.y));g-=.05*sm(.12,.02,abs(fract((e.x+abs(e.y)*-.8)*46.)-.5));c=mix(c,g,m);}
c=mix(c,mix(vec3(.300,.200,.150),vec3(.460,.330,.250),noise(q*vec2(40.,120.))),sm(.002,-.002,b));
for(int i=0;i<8;i++){float k=float(i);vec2 a=vec2(.33-.082*k,.26);vec2 e=vec2(a.x+.045*sin(k*2.7)+.012*sin(t*.7+k*.6),.02-.15*hash(vec2(k,5.))-.05*mod(k,2.));float R=.044+.008*hash(vec2(k,8.));vec2 md=mix(a,e,.5)+vec2(.016,.012);c=mix(c,vec3(.450,.560,.220),sm(.0026,.0006,min(seg(q,a,md),seg(q,md,e+vec2(0.,R*.8)))));vec2 s=(q-e)/R;s.y-=.10*exp(-s.x*s.x*9.)*step(0.,s.y);float r=length(s);if(r<1.05){float z=sqrt(max(1.-r*r,0.));vec3 nn=vec3(s,z);float df=max(dot(nn,normalize(vec3(-.5,.65,.6))),0.);vec3 col=mix(vec3(.420,.015,.050),vec3(.900,.090,.110),df);col+=vec3(.35,.08,.05)*pow(1.-z,3.)*.6;col+=vec3(1.,.93,.90)*(.85*sm(.20,.10,length((s-vec2(-.34,.40))*vec2(1.,1.5)))+.15*sm(.4,.1,length(s-vec2(.4,-.45))));c=mix(c,col,sm(1.,.95,r));}}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
