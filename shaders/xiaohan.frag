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
vec3 c=mix(vec3(.030,.120,.225),vec3(.012,.038,.095),sm(-.6,.8,p.y));c+=vec3(.05,.16,.26)*exp(-length(p-vec2(.02,-.14))*3.2);
for(int j=0;j<7;j++){float J=float(j);bool big=j==6;float u=fract(t*.022+hash(vec2(J,2.)));vec2 o=big?vec2(.02,-.14):vec2(-.48+.96*hash(vec2(J,6.))+.03*sin(t*.3+J),.55-1.4*u);float S=big?.315:.034+.038*hash(vec2(J,4.));vec2 q=rot(big?t*.045:t*.2+J)*(p-o)/S;float r=length(q);if(r>1.12)continue;float a=atan(q.y,q.x);float w=1.047198;a=abs(mod(a+w*.5,w)-w*.5);vec2 e=r*vec2(cos(a),sin(a));float lw=big?.0085:.030;float px=big?.007:.05;
float d=e.y-lw*1.5*(1.-.45*e.x);d=max(d,e.x-1.);for(int i=0;i<6;i++){float k=float(i);float x0=.24+.125*k;float L=k<.5?.13:(k<1.5?.20:(k<2.5?.25:(k<3.5?.21:(k<4.5?.15:.08))));vec2 b=e-vec2(x0,0.);vec2 dr=vec2(.5,.866);float al=clamp(dot(b,dr),0.,L);float dd=length(b-dr*al)-lw*(1.15-.6*al/L);d=min(d,dd);if(big&&k>.5&&k<4.5){vec2 b2=b-dr*L*.55;float a2=clamp(b2.x,0.,L*.42);d=min(d,length(b2-vec2(a2,0.))-lw*.62);}}
float hx=e.x-.200;d=min(d,abs(hx)-lw*.9);float h2=e.x-.115;d=min(d,abs(h2)-lw*.6);float in1=sm(.0,-.02,hx);float hp=e.x+e.y*.577;d=min(d,abs(hp-.44)-lw*.55+step(.16,e.y)*1.);float m=sm(px,-px,d);float gl=.62+.38*sin(a*7.+r*9.-t*.6);float sp=pow(max(dot(normalize(q+.001),normalize(vec2(-.5,.8))),0.),3.);vec3 ic=mix(vec3(.430,.730,.930),vec3(.960,.990,1.),clamp(gl*.55+sp*.6,0.,1.));if(big){c+=vec3(.10,.24,.34)*exp(-max(d,0.)*26.)*.55;c=mix(c,c+vec3(.10,.20,.27),in1*.8);c=mix(c,ic,m*.96);c+=vec3(.9,.97,1.)*pow(noise(q*24.+t*.12),10.)*m*2.;}else c=mix(c,ic,m*.55*(1.-.85*sm(.36,.48,p.y)));}
for(int i=0;i<2;i++){float k=float(i),z=17.+k*13.;vec2 q=p*z+vec2(sin(t*.15+k),t*.12)+k*4.,id=floor(q),f=fract(q)-.5;vec2 h=hash2(id);c+=vec3(.6,.8,.95)*step(.55,h.x)*exp(-dot(f-(h-.5)*.6,f-(h-.5)*.6)*(260.-60.*k))*(.35+.35*sin(t*.8+h.y*30.))*(1.-.8*sm(.38,.50,p.y));}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
