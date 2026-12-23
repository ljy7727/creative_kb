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
float n=fbm(p*vec2(2.6,4.2)+vec2(t*.02,0.)),n2=fbm(p*vec2(5.,8.)-vec2(t*.03,2.)+n);float f=fract(t/11.),I=exp(-f*5.5)*sm(0.,.02,f)+.16;float cl=sm(.05,.40,p.y+.18*(n-.5));
vec3 c=mix(vec3(.150,.175,.205),vec3(.045,.052,.085),sm(-.3,.7,p.y));vec3 cc=mix(vec3(.030,.035,.060),vec3(.170,.175,.235),n2*.9);c=mix(c,cc,cl);vec2 lo=vec2(.12,.20);float gl=exp(-length((p-lo)*vec2(1.,1.2))*4.);c+=vec3(.46,.45,.66)*gl*I*(.35+n2)*1.0;
float y=clamp((p.y+.42)/.62,0.,1.);float bx=.12+.10*(noise(vec2(p.y*7.,3.))-.5)+.045*(noise(vec2(p.y*24.,8.))-.5)+.018*(noise(vec2(p.y*70.,5.))-.5);float on=step(-.42,p.y)*sm(.24,.12,p.y);float d=abs(p.x-bx);c+=vec3(.92,.90,1.)*on*I*(sm(.0042,.0008,d)*1.1+.30*exp(-d*55.));
float b2=bx+(p.y-.02)*-.75+.05*(noise(vec2(p.y*30.,1.))-.5);float d2=abs(p.x-b2);c+=vec3(.85,.85,1.)*step(-.20,p.y)*step(p.y,.02)*I*sm(.0028,.0006,d2)*.7;
float g=-.42+.035*sin(p.x*4.+1.);float gd=sm(.004,-.004,p.y-g);c=mix(c,mix(vec3(.060,.055,.045),vec3(.022,.022,.022),sm(0.,.4,g-p.y))+vec3(.03,.03,.045)*I+.02*noise(p*vec2(70.,120.)),gd);
for(int i=0;i<6;i++){float k=float(i);float x=-.40+.165*k+.03*sin(k*3.);float h=.11+.07*hash(vec2(k,2.));float y0=-.46-.05*hash(vec2(k,6.));float sw=.010*sin(t*.7+k);vec2 a=vec2(x,y0),b=vec2(x+.012+sw,y0+h);vec3 gc=mix(vec3(.30,.50,.14),vec3(.70,.90,.38),sm(y0,y0+h,p.y))*(.75+.6*I);c=mix(c,gc,sm(.002,-.002,taper(p,a,b,.0060,.0038)));c=mix(c,gc*1.05,leaf(rot(-.75)*(p-b),.080,.017));c=mix(c,gc*.88,leaf(rot(-2.35)*(p-b),.070,.015));}
c+=vec3(.30,.33,.40)*rain(p,t,58.,1.7)*.30;return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
