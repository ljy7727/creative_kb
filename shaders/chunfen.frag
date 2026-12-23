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
vec3 c=mix(vec3(.945,.965,.950),vec3(.600,.800,.905),sm(-.1,1.,p.y));float cl=fbm(p*vec2(2.2,5.)+vec2(t*.012,1.));c=mix(c,vec3(1.),sm(.52,.78,cl)*.75);
float m=.02+.20*ridge(p.x*1.6+3.,1.);c=mix(c,vec3(.560,.700,.720),sm(.004,-.004,p.y-m)*.9);float m2=-.03+.10*ridge(p.x*2.6+8.,4.);c=mix(c,vec3(.350,.530,.420),sm(.004,-.004,p.y-m2));
float g=-.04+.02*sin(p.x*3.);if(p.y<g){float z=g-p.y;float row=1./(z+.07);float w=.5+.5*sin((p.x-.12)*row*7.+.8);float fl=.55*noise(p*vec2(95.,130.)+vec2(0.,sin(t*.8+p.x*7.)*.6))+.45*noise(rot(.7)*p*230.);float gr=sm(.80,.98,w)*sm(.05,.2,z);vec3 y=mix(vec3(.900,.690,.060),vec3(1.,.900,.270),fl);y=mix(y,vec3(.480,.600,.140),sm(.44,.18,fl)*.75);c=mix(y,vec3(.330,.500,.170),gr*.85);c=mix(c,vec3(.93,.86,.50),exp(-z*16.)*.6);c*=1.-.10*sm(.4,1.,z);}
for(int i=0;i<5;i++){float k=float(i);float u=t*.05+k*.21;vec2 a=vec2(-.75+1.5*fract(u),.20+.10*sin(k*2.3)-.13*sin(fract(u)*3.14159)*(1.+.3*k)+.07);float S=.115-.017*k;vec2 q=rot(.35*cos(fract(u)*3.14)-.1)*(p-a)/S;float fp=.75+.30*sin(t*2.2+k*2.);float s=leaf(q+vec2(.42,0.),.86,.085);vec2 w1=rot(-2.15*fp)*(q-vec2(.10,.02));w1.y-=w1.x*w1.x*.45;s=max(s,leaf(w1,.92,.085));vec2 w2=rot(2.35*fp)*(q-vec2(.10,-.02));w2.y+=w2.x*w2.x*.45;s=max(s,leaf(w2,.80,.085));s=max(s,leaf(rot(2.90)*(q+vec2(.30,0.)),.50,.030));s=max(s,leaf(rot(-2.90)*(q+vec2(.30,0.)),.50,.030));c=mix(c,vec3(.060,.085,.140),s);c=mix(c,vec3(.70,.25,.16),disc((q-vec2(.33,-.02))*S,.05*S));}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
