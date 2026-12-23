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
vec3 bk(vec2 p,float t){vec3 c=mix(vec3(.030,.042,.066),vec3(.010,.016,.032),sm(-.7,.6,p.y));c+=vec3(.10,.06,.035)*exp(-pow((p.y+.18)/.28,2.));for(int i=0;i<15;i++){float k=float(i);vec2 h=hash2(vec2(k,3.));vec2 a=vec2(-.55+1.1*h.x,-.50+.58*h.y);float R=.045+.055*hash(vec2(k,7.));vec3 col=k<6.?vec3(1.,.62,.26):(k<10.?vec3(1.,.27,.20):(k<13.?vec3(.36,.68,1.):vec3(.55,1.,.82)));float d=length(p-a);c+=col*(.36+.05*sin(t*.3+k*2.))*(sm(R,R-.012,d)*.8+.45*sm(.010,.0,abs(d-R+.008)));}return c;}
vec3 scene(vec2 uv,vec2 p,float t){vec2 n=vec2(0.);float m=0.;for(int i=0;i<2;i++){float s=i==0?13.:25.;vec2 q=p*s+float(i)*5.3,id=floor(q),f=fract(q)-.5;vec2 h=hash2(id);float R=(.10+.22*pow(hash(id+6.),2.))*step(h.x,.62-.30*sm(.1,.4,p.y));vec2 d=(f-(h.yx-.5)*.5)*vec2(1.,.86);float l=length(d);if(l<R){n=d/R;m=1.;}}
vec2 g=vec2(p.x*7.,p.y*1.6),id=floor(g);float h=hash(vec2(id.x,3.));g.y+=t*(.035+.05*h)+h*7.;id=floor(g);vec2 f=fract(g)-.5;float x=.28*sin(id.y*3.+id.x*2.+f.y*2.5)*.8;float on=step(.45,hash(id+1.));float y0=-.30;vec2 d=vec2((f.x-x)/7.,(f.y-y0)/1.6);float l=length(d*vec2(1.,.80));if(on>.5&&l<.021){n=d/.021;m=1.;}float trail=on*sm(.010,.004,abs(d.x))*step(0.,d.y)*sm(.45,.0,d.y);
vec3 b=bk(p,t)*.80;b=mix(b,bk(p*1.02,t)*1.05,trail*.6);if(m>.5){float z=1.-dot(n,n);vec3 r=bk(vec2(p.x-n.x*.34,-p.y*.4-.18-n.y*.30),t);b=r*1.30*(.40+.60*sm(0.,.5,z))+vec3(.75,.85,1.)*.50*pow(max(1.-length(n-vec2(-.35,.42))*2.1,0.),2.);}return b;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
