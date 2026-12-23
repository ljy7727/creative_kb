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
vec3 scene(vec2 uv,vec2 p,float t){vec3 fog=mix(vec3(.070,.145,.115),vec3(.020,.052,.046),sm(-.7,.9,p.y));fog+=vec3(.07,.12,.08)*exp(-pow(length((p-vec2(.08,-.42))*vec2(1.2,1.))/.42,2.));vec3 c=fog;
for(int i=0;i<4;i++){float k=float(i),N=11.-k*2.3;float x=p.x*N+k*3.7+.10*sin(p.y*2.3+k*2.),id=floor(x),f=fract(x)-.5;float h=hash(vec2(id,k));float w=(.045+.075*h)*(1.+.30*sm(-.35,-.95,p.y+.10*k));float d=abs(f-(h-.5)*.5+.02*noise(vec2(p.y*9.,id)));float tr=sm(w+.012*N/6.,w-.012*N/6.,d);float b=p.y-(.15+.6*h);float bx=(f-(h-.5)*.5);tr=max(tr,sm(.020,.006,abs(b-abs(bx)*.9))*step(abs(bx),.36)*.9);vec3 col=mix(fog*.80,vec3(.004,.012,.011),(k+.6)/3.6);c=mix(c,col,tr*step(.30,h));c=mix(c,fog*1.15,.16*fbm(vec2(p.x*2.5+t*.02+k,p.y*4.))*sm(.4,-.7,p.y)*(k<3.?1.:.4));}
float g=-.80+.05*ridge(p.x*3.,2.);float gr=noise(vec2(p.x*95.,1.))*.075+noise(vec2(p.x*38.,4.))*.05;c=mix(c,vec3(.005,.014,.012),sm(.006,-.006,p.y-g-gr));
for(int i=0;i<16;i++){float k=float(i);vec2 h=hash2(vec2(k,2.));vec2 a=vec2(-.45+.9*h.x,-.82+.52*h.y*h.y+.05*step(12.,k))+vec2(.05*sin(t*.21+k*2.)+.02*sin(t*.5+k),.035*cos(t*.17+k*3.));float bl=pow(.5+.5*sin(t*(.5+.3*h.y)+k*2.1),3.);float s=.6+.8*hash(vec2(k,9.));float d=length(p-a)/s;c+=vec3(.86,1.,.40)*bl*(exp(-d*d*42000.)*1.1+exp(-d*42.)*.36);}return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
