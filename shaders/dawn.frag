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
vec3 scene(vec2 uv,vec2 p,float t){const float R=1.75;vec2 q=p-vec2(0.,-1.74);float l=length(q),d=l-R;float sa=.17;vec2 sd=vec2(sin(sa),cos(sa));float ca=dot(q/l,sd);float near=exp(-(1.-ca)*26.);
vec3 c=vec3(.004,.006,.013)+field(p,t)*sm(0.,.05,d)*(1.-.8*near);
if(d<0.){float z=sqrt(max(1.-l*l/R/R,0.));vec3 n=vec3(q/R,z);vec2 g=rot(.3)*(n.xy/(.4+n.z))*7.+vec2(t*.010,0.);float land=fbm(g*.9+3.);float cl=fbm(g*2.3+11.);float town=pow(noise(g*7.),3.)*pow(noise(g*2.1+4.),2.)*sm(.42,.60,land);float dots=pow(noise(g*30.),3.);
vec3 s=mix(vec3(.006,.013,.026),vec3(.014,.022,.030),sm(.42,.55,land));s+=vec3(.05,.065,.085)*sm(.45,.85,cl)*.7;s+=vec3(1.,.66,.30)*town*(dots*5.+.35)*2.6*(1.-.6*sm(.5,.8,cl))*sm(.0,.22,z);
s+=vec3(.16,.36,.72)*exp(d*17.)*(.18+1.5*near);s+=vec3(1.,.50,.20)*exp(d*42.)*near*.9;c=s;}
else{c+=vec3(.20,.50,1.)*exp(-d*44.)*(.22+1.5*near);c+=vec3(.75,.88,1.)*exp(-d*190.)*(.25+1.6*near);}
vec2 s=p-(vec2(0.,-1.74)+sd*(R+.006));float o=length(s);float hide=sm(-.012,.004,d);c+=vec3(1.,.95,.86)*(exp(-o*o*2600.)*2.2*hide+exp(-o*13.)*.55+.10*exp(-o*3.6));c+=vec3(1.,.72,.42)*exp(-abs(s.y)*75.-abs(s.x)*5.)*.35;return 1.-exp(-c*1.3);}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
