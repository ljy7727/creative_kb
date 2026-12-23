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
float petal(vec2 q){float r=length(q);float a=atan(q.x,q.y);float R=cos(a)*.5+.5;R=pow(R,.55)*(1.-.16*exp(-a*a*60.));return r/max(R,.02);}
vec3 flo(vec3 c,vec2 q,float s,float a){q=rot(a)*q/(s*1.3);float r=length(q);if(r>1.1)return c;float an=atan(q.y,q.x);float w=6.28318/5.;float f=mod(an+w*.5,w)-w*.5;float R=.62+.38*pow(max(cos(f*2.5),0.),.55);R-=.13*exp(-f*f*190.);float m=sm(R,R-.05,r);float sh=.86+.14*sm(.0,.7,r)-.10*sm(.10,.0,w*.5-abs(f))*sm(.9,.3,r);vec3 col=mix(vec3(.950,.690,.760),vec3(1.,.930,.940),sm(.05,.60,r))*sh;float st=exp(-pow((r-.30)/.05,2.))*pow(max(cos(an*9.),0.),6.);col=mix(col,vec3(.86,.55,.30),st);col=mix(col,vec3(.86,.45,.52),sm(.11,.04,r));return mix(c,col,m);}
vec3 scene(vec2 uv,vec2 p,float t){vec3 c=mix(vec3(.985,.930,.930),vec3(.930,.945,.965),sm(-.6,.9,p.y));for(int i=0;i<4;i++){float k=float(i);vec2 a=vec2(.10+.30*hash(vec2(k,1.)),-.42+.5*hash(vec2(k,5.)));c=mix(c,vec3(.985,.800,.835),.35*sm(.15,.05,length(p-a)));}
float sw=.008*sin(t*.35);vec2 q=p-vec2(sw*sm(.6,-.4,p.x),sw*1.2*sm(.6,-.4,p.x));q+=.010*(noise(q*16.)-.5);float d=seg(q,vec2(.62,.30),vec2(.30,.06))-.016;d=min(d,seg(q,vec2(.30,.06),vec2(.05,-.06))-.010);d=min(d,seg(q,vec2(.05,-.06),vec2(-.24,-.11))-.0055);d=min(d,seg(q,vec2(.36,.11),vec2(.24,-.22))-.007);d=min(d,seg(q,vec2(.24,-.22),vec2(.12,-.36))-.004);d=min(d,seg(q,vec2(.10,-.04),vec2(-.06,.07))-.004);
c=mix(c,mix(vec3(.300,.190,.180),vec3(.470,.340,.320),noise(q*vec2(50.,90.))),sm(.002,-.002,d));
c=flo(c,q-vec2(.37,.16),.070,.3);c=flo(c,q-vec2(.27,.02),.085,1.1);c=flo(c,q-vec2(.36,.02),.062,2.);c=flo(c,q-vec2(.12,-.03),.072,.7);c=flo(c,q-vec2(.05,-.12),.058,1.7);c=flo(c,q-vec2(-.06,.08),.052,.2);c=flo(c,q-vec2(-.13,-.09),.066,2.3);c=flo(c,q-vec2(-.25,-.12),.046,.9);c=flo(c,q-vec2(.27,-.16),.066,1.4);c=flo(c,q-vec2(.17,-.27),.056,.5);c=flo(c,q-vec2(.11,-.38),.040,1.9);
for(int i=0;i<10;i++){float k=float(i);float z=.5+hash(vec2(k,3.));float u=fract(t*.028*z+hash(vec2(k,6.)));vec2 a=vec2(-.60+1.2*hash(vec2(k,8.))-.30*u+.05*sin(t*.5+k*2.),.45-1.65*u);vec2 e=rot(t*(.35+.3*z)+k)*(p-a);e.x/=.35+.65*abs(cos(t*.6*z+k));float S=.022+.016*z;float bl=k>7.?.45:.07;if(k>7.)S*=2.2;float pe=petal((e+vec2(0.,S*.5))/S);c=mix(c,mix(vec3(.945,.660,.725),vec3(1.,.890,.905),clamp(e.y/S+.5,0.,1.)),sm(1.+bl,1.-bl,pe)*(k>7.?.55:.92)*sm(0.,.06,u)*sm(1.,.9,u));}return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
