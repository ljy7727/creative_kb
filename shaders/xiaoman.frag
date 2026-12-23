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
vec3 c=mix(vec3(.965,.930,.740),vec3(.780,.885,.850),sm(-.4,.9,p.y));c+=vec3(.10,.07,.0)*exp(-length(p-vec2(.22,.12))*4.);float g0=-.10+.05*noise(vec2(p.x*30.,2.))+.02*sin(p.x*3.+t*.2);c=mix(c,mix(vec3(.700,.740,.400),vec3(.850,.850,.540),noise(p*vec2(140.,18.))),sm(.05,-.05,p.y-g0)*.85);
for(int i=0;i<11;i++){float k=float(i);float b=k<5.?0.:1.;float x0=-.55+(k<5.?.27*k+.05:.21*(k-5.)+.03*sin(k*3.));float top=(k<5.?.05:-.02)+.22*hash(vec2(k,4.));float sc=k<5.?.72:1.;float h=(p.y+1.1)/(top+1.1);float w=.05*sin(t*.6+x0*3.)+.02*sin(t*1.3+k);float xx=x0+h*h*(w+.05*(hash(vec2(k,1.))-.3));float dx=(p.x-xx);float dk=k<5.?.35:0.;vec3 st=mix(vec3(.500,.600,.220),vec3(.850,.860,.560),dk);if(h<1.)c=mix(c,st,sm(.0036*sc,.0016*sc,abs(dx)));
float eL=.27*sc;float u=(top-p.y)/eL;float ax=abs(dx)/sc;if(u>-.62&&u<1.02){float aw=0.;for(int j=0;j<3;j++){float m=float(j);float s0=.12+.30*m;float up=(s0-u);if(up>0.&&up<.66){float xa=.018+up*.075+m*.004;aw=max(aw,sm(.0017,.0004,abs(ax-xa))*sm(.66,.4,up));}}c=mix(c,mix(vec3(.780,.750,.330),vec3(.90,.88,.62),dk),aw*.9);}
if(u>-.03&&u<1.03){float sd=dx>0.?0.:.5;float v=u*8.+sd;float id=floor(v),f=fract(v)-.5;float env=sm(-.03,.16,u)*sm(1.05,.75,u);vec2 e=vec2(ax-.0125*env,f*.034);e=rot(.42)*e;float r=length(e*vec2(1.,.52))/(.0112*env+.001);float md=length(vec2(ax*1.25,(fract(u*8.+.25)-.5)*.034*.5))/(.0098*env+.001);vec3 gc=mix(vec3(.500,.600,.170),vec3(.860,.820,.360),sm(1.,.1,r)*.8+.2*hash(vec2(id,k)));gc=mix(gc,vec3(.88,.88,.62),dk);c=mix(c,gc,sm(1.,.82,r));vec3 g2=mix(vec3(.560,.640,.200),vec3(.930,.880,.450),sm(1.,.1,md));c=mix(c,mix(g2,vec3(.88,.88,.62),dk),sm(1.,.8,md)*.9);}}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
