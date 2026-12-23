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
vec3 c=mix(vec3(.085,.135,.225),vec3(.020,.038,.090),sm(-.6,.8,p.y))+field(p,t)*.45*sm(.0,.5,p.y);vec2 o=vec2(.04,-.10);const float R=.285;vec2 q=p-o;float r=length(q);c+=vec3(.95,.72,.36)*(.30*exp(-max(r-R,0.)*7.)+.10*exp(-max(r-R,0.)*2.2));float mr=sm(.42,.68,fbm(q*5.5+vec2(3.,8.)));vec3 mc=mix(vec3(1.,.930,.720),vec3(.900,.740,.470),mr*.75);mc*=1.-.13*pow(r/R,3.);mc-=.05*(noise(q*60.)-.5);c=mix(c,mc,sm(R+.002,R-.002,r));
float cl=fbm(vec2(p.x*1.8+t*.02,p.y*7.+3.));c=mix(c,vec3(.200,.215,.310),sm(.50,.78,cl)*.62*sm(.10,-.30,p.y));
float sw=.008*sin(t*.45);vec2 e0=p-vec2(sw,sw*.8)*sm(-.6,.3,p.x);float b=min(taper(e0,vec2(-.62,-.52),vec2(-.18,-.33),.015,.009),min(taper(e0,vec2(-.18,-.33),vec2(.12,-.20),.009,.005),taper(e0,vec2(-.18,-.33),vec2(.14,-.40),.007,.003)));b=min(b,taper(e0,vec2(-.40,-.43),vec2(-.34,-.12),.007,.003));c=mix(c,vec3(.075,.060,.060),sm(.002,-.002,b));
for(int i=0;i<15;i++){float k=float(i);vec2 a;float an;if(k<8.){a=mix(vec2(-.45,-.45),vec2(.13,-.195),k/7.);an=mod(k,2.)<.5?1.25-.1*k:-.45+.02*k;}else if(k<12.){a=mix(vec2(-.12,-.345),vec2(.14,-.40),(k-8.)/3.);an=mod(k,2.)<.5?-.9:.35;}else{a=mix(vec2(-.38,-.32),vec2(-.34,-.12),(k-12.)/2.);an=1.2+.9*(k-13.);}an+=.05*sin(t*.6+k);vec2 e=rot(-an)*(e0-a);e.y+=e.x*e.x*.5;float L=.115+.03*hash(vec2(k,4.));vec3 g=mix(vec3(.035,.105,.085),vec3(.110,.215,.140),step(0.,e.y)*.5+.4*hash(vec2(k,2.)));g+=.10*sm(.0018,.0004,abs(e.y));c=mix(c,g,leaf(e,L,.021));}
for(int i=0;i<22;i++){float k=float(i);vec2 cn=k<8.?vec2(-.20,-.315):(k<15.?vec2(.0,-.255):(k<19.?vec2(-.36,-.24):vec2(.03,-.375)));vec2 a=cn+.036*vec2(sin(k*2.4),cos(k*3.1))*(.4+.6*hash(vec2(k,3.)));vec2 e=rot(k)*(e0-a);float rr=length(e)/.0135;float an=atan(e.y,e.x);float P=.60+.40*abs(cos(an*2.));c=mix(c,mix(vec3(.93,.58,.12),vec3(1.,.84,.38),sm(.1,.8,rr)),sm(P,P-.18,rr));}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
