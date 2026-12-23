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
const float H0=-.40;vec3 c=mix(vec3(.900,.895,.885),vec3(.740,.785,.815),sm(-.3,.9,p.y));c+=vec3(.055,.030,.0)*exp(-length(p-vec2(-.22,.02))*3.5);c=mix(c,vec3(.985,.965,.920),disc(p-vec2(-.26,.06),.040)*.85);float yy=p.y<H0?2.*H0-p.y:p.y;float rf=p.y<H0?1.:0.;vec2 w=vec2(p.x+rf*.006*sin(p.y*120.+t*.5),yy);
for(int i=0;i<2;i++){float k=float(i);float m=H0+.03+(.22-.09*k)*pow(ridge(w.x*(1.4+.7*k)+3.*k+8.,k+4.),1.4);c=mix(c,mix(vec3(.710,.750,.775),vec3(.580,.630,.660),k),sm(-.004,.006,m-yy)*(.25+.75*sm(0.,.10,yy-H0)));}
vec2 q=w-vec2(.14,H0+.005);q=rot(-.03)*q;float s=.165,d=1.;float sc=1.;vec2 z=q;for(int i=0;i<9;i++){float k=float(i);float L=s;float wd=.105*s;float bend=.05*sin(k*2.1)*s;d=min(d,taper(z,vec2(0.),vec2(bend,L),wd,wd*.66)/1.);z-=vec2(bend,L*(.88+.10*sin(k*1.7)));float sd=z.x>0.?1.:-1.;z.x=abs(z.x);float a=.40+.10*sin(k*1.3+1.)+.10*sd*sin(k*2.7)+.006*sin(t*.5+k*.8)*(k*.6);z=rot(-a)*z;s*=.765;}
float tr=sm(.0022,-.0012,d);c=mix(c,vec3(.165,.165,.180),tr*(1.-.45*rf));
if(rf>.5){float zz=H0-p.y;c=mix(c,vec3(.800,.835,.855),.38+.30*sm(.05,.5,zz));float ic=sm(.50,.53,fbm(p*vec2(3.,9.)+6.));c=mix(c,vec3(.925,.945,.955),ic*.50);c-=.10*sm(.012,.0,abs(fbm(p*vec2(3.,9.)+6.)-.515));}
float bk=sm(.006,-.002,abs(p.y-H0+.004+.004*sin(p.x*20.))-.006);c=mix(c,vec3(.430,.440,.430),bk*.8);
for(int i=0;i<5;i++){float k=float(i);vec2 a=vec2(-.32+.045*k+.05*sin(t*.03),.27-.018*abs(k-1.)-.006*k);vec2 e=p-a;float y=abs(e.x)*.5-e.x*e.x*18.+.002*sin(t*1.8+k);c=mix(c,vec3(.24),sm(.0024,.0008,abs(e.y-y))*step(abs(e.x),.014)*.75);}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
