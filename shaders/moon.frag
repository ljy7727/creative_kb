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
vec2 cra(vec2 g,float s){vec2 q=g*s,b=floor(q),o=vec2(0.);for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){vec2 id=b+vec2(i,j);vec2 h=hash2(id+s);float R=.13+.36*pow(hash(id+5.5),2.5);vec2 d=q-id-.2-.6*h;float l=length(d)/R;if(l<1.5&&h.x>.25){float pr=l<1.?-1.5*l*l*sm(1.04,.86,l):1.25*sm(1.5,1.,l);o+=d/max(length(d),.001)*pr*.8;}}return o;}
vec3 scene(vec2 uv,vec2 p,float t){const float R=.80;vec2 q=p-vec2(.10,-.72);float r=length(q)/R;vec3 c=vec3(.007,.007,.009)+field(p,t)*.8;if(r<1.){vec3 n=vec3(q/R,sqrt(1.-r*r));vec2 g=n.xy/(.55+n.z)*1.5+vec2(t*.002,0.);
vec2 k=cra(g,2.1)+cra(g+3.3,5.3)*.75+cra(g+7.1,13.)*.5;float f=fbm(g*2.3+1.4);float mare=sm(.46,.62,f);k*=1.-.55*mare;float fine=noise(g*60.);k+=(fine-.5)*.16;
float a=.62+.22*sin(t*.03);vec3 L=normalize(vec3(-cos(a)*1.05,.50,sin(a)*.62));vec3 m=normalize(n+vec3(-k*.42,0.));float df=max(dot(m,L),0.)*sm(-.02,.16,dot(n,L));float alb=mix(.92,.52,mare)*(.86+.28*fbm(g*11.));c=mix(c,vec3(1.,.985,.96)*pow(df,.85)*alb*1.12+.006,sm(1.,.996,r));}return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
