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
vec3 sk=mix(vec3(1.,.640,.340),vec3(.300,.300,.470),sm(.16,.52,p.y));sk=mix(sk,vec3(.120,.130,.270),sm(.34,.62,p.y));vec2 s0=vec2(-.12,.235);vec3 c=sk+vec3(1.,.80,.45)*(disc(p-s0,.045)*.8+.35*exp(-length(p-s0)*7.));float cl=fbm(p*vec2(2.,9.)+vec2(t*.01,4.));c=mix(c,vec3(.93,.45,.36),sm(.50,.75,cl)*.45*sm(.1,.3,p.y)*sm(.52,.40,p.y));
float m=.17+.17*ridge(p.x*1.7+5.,3.)-.0;c=mix(c,vec3(.330,.230,.310),sm(.004,-.004,p.y-m));float m2=.10+.13*ridge(p.x*2.4+1.,6.);c=mix(c,vec3(.170,.140,.200),sm(.004,-.004,p.y-m2));
float hz=.115;if(p.y<hz){float z=hz-p.y;float pz=log(1.+z*9.);vec2 q=vec2((p.x+.05)/(z+.32),pz);float f=pz*4.6+1.7*noise(q*vec2(1.5,.9)+2.)+.55*sin(q.x*1.6+1.);float id=floor(f),fr=fract(f);float w=sm(.0,.03,fr)*1.;float bank=sm(.20,.13,fr);float cut=abs(fract(q.x*1.15+hash(vec2(id,1.))+.12*sin(f*2.))-.5);float bw=sm(.022,.012,cut);
float ry=.18+.55*hash(vec2(id,floor(q.x*1.15+hash(vec2(id,1.)))))*.5+z*.40;vec3 wa=mix(vec3(1.,.660,.360),vec3(.360,.340,.500),sm(.15,.75,ry));wa+=vec3(.9,.6,.3)*exp(-abs(p.x-s0.x)*9.)*(.35+.25*sin(p.y*260.+t*1.5+8.*noise(p*vec2(20.,60.))))*.6;wa*=.97+.05*sin(p.y*140.+t*.6);
vec2 g=vec2(q.x*30.,f*5.);vec2 gi=floor(g),gf=fract(g)-.5;float sd=sm(.10,.03,abs(gf.x+.10*sin(t*.8+gi.x)*gf.y))*sm(.42,.30,abs(gf.y))*step(.26,fr)*sm(.02,.12,z)*step(.5,hash(vec2(id,5.))+.25);wa=mix(wa,vec3(.120,.200,.090),sd*.85);
vec3 bk=mix(vec3(.080,.110,.060),vec3(.260,.260,.110),fr*4.*step(fr,.2))+.03*noise(p*200.);c=mix(wa,bk,max(bank,bw));}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
