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
vec3 c=mix(vec3(.030,.130,.115),vec3(.050,.215,.190),sm(-.7,.8,p.y));c+=.012*sin(p.y*70.+4.*noise(p*vec2(5.,16.)+t*.15));vec3 lp=vec3(0.);
for(int i=0;i<7;i++){float k=float(i);vec2 a=i==0?vec2(-.36,.20):(i==1?vec2(.38,.10):(i==2?vec2(-.30,-.14):(i==3?vec2(.42,-.22):(i==4?vec2(.05,-.42):(i==5?vec2(-.42,-.52):vec2(.34,-.60))))));float R=.15+.035*k;a+=.006*vec2(sin(t*.3+k),cos(t*.25+k*2.));vec2 q=(p-a)*vec2(1.,2.0);float r=length(q)/R,an=atan(q.y,q.x);float ed=1.+.035*sin(an*5.+k)+.02*sin(an*11.);float notch=sm(.05,.09,abs(mod(an-1.2-k+3.14159,6.28318)-3.14159)+(.0)*r);float m=sm(ed,ed-.03,r)*max(notch,sm(.12,.06,r));c*=1.-.35*sm(1.35,.9,length((p-a+vec2(0.,.03))*vec2(1.,2.))/R);float vn=pow(abs(sin(an*9.+k)),14.)*sm(.05,.2,r);vec3 g=mix(vec3(.050,.270,.180),vec3(.170,.470,.280),sm(.1,1.,r)*.6+.25*q.y/R+.2);g=mix(g,vec3(.40,.66,.42),vn*.30);g+=.10*sm(.05,.0,abs(r-ed+.03));c=mix(c,g*(.62+.06*k),m);
vec2 dq=p-a-vec2(.03*sin(t*.35+k*2.),.012*cos(t*.3+k));float dr=length(dq*vec2(1.,1.35))/.014;if(m>.5){c=mix(c,g*1.25+.12,sm(1.,.85,dr)*.8);c+=.75*sm(.35,.1,length((dq-vec2(-.004,.004))/.014));}}
vec2 b=vec2(.03+.006*sin(t*.4),-.20);c=mix(c,vec3(.160,.380,.200),sm(.0095,.0065,abs(p.x-b.x-.02*sin((p.y-b.y)*5.)))*step(p.y,b.y)*sm(-.60,-.45,p.y));
for(int i=0;i<15;i++){float k=float(i);float an,L,W;float ly;if(k<6.){an=-1.32+k*.528;L=.255;W=.052;ly=0.;}else if(k<11.){an=-.86+(k-6.)*.43;L=.290;W=.056;ly=1.;}else{an=-.48+(k-11.)*.32;L=.245;W=.056;ly=2.;}an+=.012*sin(t*.5+k);vec2 e=rot(1.5708-an)*(p-b);float bend=an*.55;e.y-=bend*e.x*e.x*1.1;float m=leaf(e,L,W);float u=clamp(e.x/L,0.,1.);vec3 col=mix(vec3(1.,.930,.900),vec3(.960,.470,.590),pow(u,1.7));col*=.80+.10*ly+.10*sm(-W,W,e.y);col-=.10*pow(abs(sin(e.y/W*7.)),8.)*u*.6;col=mix(col,vec3(.86,.34,.48),sm(.0035,.0,W*pow(max(4.*u*(1.-u),0.),.8)*(1.-.25*u)-abs(e.y))*.55);c=mix(c,col,m);}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
