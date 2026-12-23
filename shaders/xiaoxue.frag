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
vec3 c=mix(vec3(.520,.480,.560),vec3(.130,.190,.330),sm(-.25,.65,p.y));float m=-.10+.32*ridge(p.x*1.6+9.,7.);c=mix(c,mix(vec3(.360,.390,.520),vec3(.250,.310,.450),sm(-.2,.1,p.y)),sm(.004,-.004,p.y-m));float sn=sm(.45,.7,noise(p*vec2(18.,36.)))*sm(m-.12,m,p.y);c=mix(c,vec3(.62,.66,.78),sn*step(p.y,m)*.5);
float g1=-.22+.05*sin(p.x*3.4+.8);for(int i=0;i<12;i++){float k=float(i);float x=-.52+.095*k;float h=.10+.10*hash(vec2(k,5.));c=mix(c,vec3(.130,.185,.270),pine(p-vec2(x,g1-.02+.0*k),h*.26,h)*step(.13,abs(x-.10)));}c=mix(c,vec3(.560,.610,.740),sm(.005,-.005,p.y-g1));
vec2 o=vec2(.10,-.30);vec2 q=p-o;vec3 warm=vec3(1.,.700,.300);float g2=-.31+.05*sin(p.x*2.6-1.2);c=mix(c,mix(vec3(.700,.740,.840),vec3(.430,.490,.640),sm(0.,-.55,p.y-g2)),sm(.005,-.005,p.y-g2));
float bx=step(abs(q.x),.115)*step(-.03,q.y)*step(q.y,.085);c=mix(c,vec3(.235,.165,.140)*(1.-.18*sm(.08,.02,abs(fract(q.y*48.)-.5))),bx);float rf=.085+.095*(1.-abs(q.x)/.155);float ro=step(abs(q.x),.155)*step(.070+.0*q.x,q.y)*sm(.003,-.003,q.y-rf);float rl=.070+.088*(1.-abs(q.x)/.155);c=mix(c,vec3(.180,.130,.130),step(abs(q.x),.150)*step(.070,q.y)*step(q.y,rl));c=mix(c,vec3(.860,.890,.950),ro*step(rl-.012,q.y));
float ch=step(abs(q.x-.070),.014)*step(.11,q.y)*step(q.y,.205);c=mix(c,vec3(.260,.190,.170),ch*step(rf-.004,q.y));c=mix(c,vec3(.88,.91,.96),step(abs(q.x-.070),.017)*step(.198,q.y)*step(q.y,.210));
vec2 w1=q-vec2(-.055,.028);vec2 w2=q-vec2(.060,.028);float wi=step(max(abs(w1.x)-.024,abs(w1.y)-.022),0.)+step(max(abs(w2.x)-.024,abs(w2.y)-.022),0.);float mu=min(min(abs(w1.x),abs(w1.y)),min(abs(w2.x),abs(w2.y)));float fl=.94+.06*sin(t*1.3)*sin(t*.7);c=mix(c,mix(vec3(1.,.80,.42),vec3(.25,.15,.10),sm(.0035,.002,min(max(abs(w1.x),0.),abs(w1.y))*step(abs(w1.x),.03)+step(.03,abs(w1.x))*min(abs(w2.x),abs(w2.y)))),wi*fl);
c+=warm*fl*(.32*exp(-length(w1*vec2(1.,1.1))*13.)+.32*exp(-length(w2*vec2(1.,1.1))*13.));c+=warm*fl*.26*exp(-length((q-vec2(0.,-.09))*vec2(1.,2.6))*7.)*step(p.y,g2+.03);
for(int i=0;i<7;i++){float k=float(i);float u=fract(t*.05+k/7.);vec2 a=o+vec2(.070+.05*u*sin(t*.2+u*4.)+.09*u*u,.21+.26*u);c=mix(c,vec3(.66,.67,.76),.26*(1.-u)*sm(.03+.045*u,.0,length(p-a)));}
for(int i=0;i<3;i++){float k=float(i);float h=.27-.04*k;vec2 a=vec2(i==0?-.36:(i==1?.41:-.24),-.45-.03*k);float pn=pine(p-a,h*.27,h);c=mix(c,mix(vec3(.075,.120,.185),vec3(.80,.85,.93),sm(.50,.70,noise(p*vec2(40.,70.)))*.75),pn);}
c=mix(c,vec3(.95,.96,1.),snowf(p,t*.7)*.80);return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
