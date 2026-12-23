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
vec3 c=vec3(.958,.935,.888)+(noise(p*vec2(70.,320.))*.5+noise(p*vec2(300.,80.))*.5-.5)*.024;vec2 q=p+.007*(vec2(noise(p*14.),noise(p*14.+5.))-.5);float w=.0;float b=min(taper(q,vec2(.60,-.60),vec2(.24,-.36),.026,.018),taper(q,vec2(.24,-.36),vec2(.14,-.12),.018,.011));b=min(b,min(taper(q,vec2(.14,-.12),vec2(.27,.12),.010,.005),taper(q,vec2(.27,.12),vec2(.20,.32),.005,.002)));b=min(b,min(taper(q,vec2(.20,-.27),vec2(-.10,-.22),.011,.006),taper(q,vec2(-.10,-.22),vec2(-.38,-.08),.006,.002)));b=min(b,min(taper(q,vec2(.14,-.12),vec2(-.06,.10),.007,.004),taper(q,vec2(-.06,.10),vec2(-.18,.28),.004,.0015)));b=min(b,min(taper(q,vec2(-.10,-.22),vec2(-.26,-.38),.005,.002),taper(q,vec2(.27,.12),vec2(.42,.22),.004,.0015)));
float dry=noise(q*vec2(60.,160.));c=mix(c,vec3(.120,.105,.100),sm(.0025,-.0015,b)*(.70+.30*sm(.25,.55,dry)));float cnt=mod(t*1.4+27.,92.);
for(int i=0;i<9;i++){float k=float(i);vec2 a=i==0?vec2(.20,.30):(i==1?vec2(-.17,.26):(i==2?vec2(.38,.20):(i==3?vec2(.25,.09):(i==4?vec2(-.04,.07):(i==5?vec2(-.34,-.09):(i==6?vec2(.12,-.13):(i==7?vec2(-.10,-.21):vec2(-.25,-.37))))))));float S=.074+.010*hash(vec2(k,3.));vec2 e=(p-a)/S;float r=length(e);if(r<1.15){float an=atan(e.x,e.y)+k*.3;float w9=6.28318/9.;float id=floor(mod(an,6.28318)/w9);float f=(fract(mod(an,6.28318)/w9)-.5)*2.;float R=.72+.28*sqrt(max(1.-f*f,0.));float m=sm(R,R-.04,r)*sm(.16,.20,r);float ln=max(sm(.055,.015,abs(r-R)),sm(.07,.02,(1.-abs(f))*r*w9*.5)*step(r,R)*step(.18,r));float o=k*9.+id;float fi=sm(o,o+1.,cnt);vec3 red=mix(vec3(.700,.090,.100),vec3(.880,.270,.240),sm(.2,1.,r)+.25*(noise(e*6.+k)-.5));c=mix(c,vec3(.975,.958,.920),m*.92);c=mix(c,red,m*fi*.93);c=mix(c,vec3(.300,.110,.110),ln*.62);c=mix(c,vec3(.250,.120,.080),sm(.030,.012,abs(r-.13))*.7);float st=sm(.05,.02,abs(r-.38))*pow(abs(cos(an*4.5)),18.);c=mix(c,vec3(.85,.62,.22),st*.9);}}
vec2 s=abs(p-vec2(-.375,-.545));float se=sm(.002,-.002,max(s.x,s.y)-.024);return c;}
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
