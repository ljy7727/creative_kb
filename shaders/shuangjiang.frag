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
vec3 c=mix(vec3(.905,.900,.880),vec3(.765,.820,.855),sm(-.6,.9,p.y));float hz=-.28+.16*ridge(p.x*1.8+4.,2.);c=mix(c,vec3(.800,.835,.850),sm(.06,-.06,p.y-hz)*.8);
float sw=.007*sin(t*.4);vec2 q=p-vec2(sw,sw)*sm(.6,-.4,p.x);float b=min(taper(q,vec2(.62,.18),vec2(.28,.22),.022,.014),taper(q,vec2(.28,.22),vec2(-.02,.13),.014,.009));b=min(b,min(taper(q,vec2(-.02,.13),vec2(-.24,.17),.009,.005),taper(q,vec2(-.24,.17),vec2(-.44,.08),.005,.002)));b=min(b,min(taper(q,vec2(.28,.22),vec2(.14,.36),.008,.003),taper(q,vec2(.10,.165),vec2(.03,-.08),.007,.004)));b=min(b,min(taper(q,vec2(.36,.21),vec2(.33,-.02),.007,.004),taper(q,vec2(-.14,.15),vec2(-.24,-.03),.005,.003)));b=min(b,taper(q,vec2(-.02,.13),vec2(-.10,.30),.005,.0015));
c=mix(c,mix(vec3(.210,.170,.160),vec3(.380,.320,.300),noise(q*vec2(40.,120.))),sm(.002,-.002,b));float bt=sm(.0035,.0,abs(b+.001));
for(int i=0;i<6;i++){float k=float(i);vec2 a=i==0?vec2(.03,-.145):(i==1?vec2(.33,-.09):(i==2?vec2(-.25,-.09):(i==3?vec2(.17,.075):(i==4?vec2(-.40,.02):(i==5?vec2(.44,.09):vec2(.18,-.27))))));float R=i==0?.086:(i==1?.078:(i==2?.070:(i==6?.066:.058)));a.x+=.006*sin(t*.6+k);if(i==6)c=mix(c,vec3(.25,.20,.19),sm(.0045,.0025,seg(q,vec2(.20,.20),a+vec2(0.,R*.8))));if(i==4||i==3||i==5)c=mix(c,vec3(.25,.20,.19),sm(.0045,.0025,seg(q,a+vec2(0.,R*.8),a+vec2(.0,R+.05))));
vec2 s=(q-a)/R;s.y*=1.14;s.x*=.95;float an=atan(s.y,s.x);float r=length(s)*(1.+.018*cos(an*4.));if(r<1.02){float z=sqrt(max(1.-r*r,0.));vec3 nn=vec3(s,z);float df=max(dot(nn,normalize(vec3(-.45,.60,.66))),0.);vec3 col=mix(vec3(.600,.170,.035),vec3(.985,.500,.110),pow(df,.8));col+=vec3(.20,.10,.02)*pow(1.-z,3.);col+=.42*sm(.26,.06,length((s-vec2(-.36,.30))*vec2(1.,1.3)));float fr=sm(.15,.95,s.y+.35*(noise(s*9.+k*4.)-.5))*sm(.30,.62,noise(s*34.+k));col=mix(col,vec3(.960,.970,.985),fr*.72);c=mix(c,col,sm(1.,.965,r));vec2 e=s-vec2(0.,.60);e.y*=2.1;float er=length(e),ea=atan(e.y,e.x);float P=.40+.14*cos(ea*4.);c=mix(c,mix(vec3(.350,.330,.190),vec3(.780,.800,.770),sm(.0,.35,e.y+.2*noise(s*20.))),sm(P,P-.06,er));}}
float up=sm(.55,.75,noise(q*vec2(90.,90.)));c=mix(c,vec3(.965,.975,.985),sm(.004,-.001,b)*(.25+.5*up)*step(0.,b+.012)*sm(-.012,-.001,b));
for(int i=0;i<3;i++){float k=float(i);vec2 a=i==0?vec2(.13,.35):(i==1?vec2(-.10,.29):vec2(-.43,.085));vec2 e=rot(k*1.1-.4+.08*sin(t*.7+k))*(q-a);e.y+=e.x*e.x*1.2;c=mix(c,mix(vec3(.640,.210,.070),vec3(.850,.420,.130),noise(e*50.)),leaf(e,.10,.024));}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
