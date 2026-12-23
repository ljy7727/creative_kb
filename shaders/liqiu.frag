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
vec3 c=mix(vec3(.965,.905,.800),vec3(.840,.885,.875),sm(-.4,.9,p.y));float hz=-.36+.10*ridge(p.x*1.6+2.,5.);c=mix(c,vec3(.890,.800,.660),sm(.10,-.10,p.y-hz)*.8);c-=.010*(noise(p*vec2(90.,300.))-.5);
for(int i=0;i<7;i++){float k=float(i);bool big=i==6;float u=big?0.:fract(t*.030+hash(vec2(k,2.)));vec2 a=big?vec2(.02+.045*sin(t*.42),-.13+.035*cos(t*.84)):vec2(-.45+.9*hash(vec2(k,5.))+.07*sin(t*.5+k*2.),.42-1.15*u);float S=big?.235:.026+.022*hash(vec2(k,3.));float an=big?.45+.32*sin(t*.42+.6):t*.3+k*2.;vec2 q=rot(an)*(p-a)/S;q.x/=big?.88+.12*cos(t*.42):.45+.5*abs(cos(t*.5+k));vec2 qs=rot(an)*(p-a+vec2(-.035,.055))/S;
for(int s=0;s<2;s++){if(s==0&&!big)continue;vec2 w=(s==0)?qs:q;if(dot(w,w)>1.5)continue;float r=length(w),th=atan(w.x,w.y);float R=0.;for(int j=0;j<5;j++){float m=float(j)-2.;float d=th-m*.86;d=mod(d+3.14159,6.28318)-3.14159;float Lb=1.-.16*abs(m)*abs(m)*.55;R=max(R,Lb*(1.-pow(min(abs(d)/.62,1.),1.25)*.62));}R*=1.-.035*pow(abs(sin(th*17.)),3.);R=mix(R,.30,sm(2.35,3.10,abs(th)));if(s==0){c*=1.-.16*sm(R+.13,R-.13,r);}else{float m=sm(R,R-(big?.012:.06),r);float v=0.;for(int j=0;j<5;j++){float mm=(float(j)-2.)*.86;vec2 dr=vec2(sin(mm),cos(mm));float al=dot(w,dr),pe=abs(dot(w,vec2(dr.y,-dr.x)));if(al>0.){v=max(v,sm(.020,.004,pe*(1.+al)));float sv=abs(fract((al-pe*.9)*6.5)-.5);v=max(v,sm(.07,.01,sv)*sm(.30,.04,pe)*.45*step(pe,al*.40));}}float tn=fbm(w*2.6+k*3.);vec3 col=mix(vec3(.800,.420,.110),vec3(.950,.720,.250),tn);col=mix(col,vec3(.560,.620,.250),sm(.52,.70,fbm(w*1.8+9.))*.55*sm(.9,.2,r));col=mix(col,vec3(.600,.230,.070),sm(.72,1.0,r/R)*.55);col=mix(col,vec3(1.,.870,.550),v*.6);c=mix(c,col,m*(big?1.:.75));float st=taper(w,vec2(0.,-.02),vec2(-.10,-.72),.016,.012);c=mix(c,vec3(.560,.300,.110),sm(.012,-.002,st)*(big?1.:.6));}}}
return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
