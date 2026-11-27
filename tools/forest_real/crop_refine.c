/* WL-B1 visual-only crop refinement. Build: cc -O2 -std=c99 crop_refine.c -lm -o crop_refine
 * Input CPCROP1 from terrain_cli; output raw FRData-compatible 1025 square maps.
 * Starting values: 0.5 droplets/cell, 34 degree talus, cap 0.3x / soft 1.5x.
 * Shape check is against Sim::tri in extension/visual_terrain.cpp, not bicubic.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#define N 1025
#define C (N*N)
static float *src,*sf,*h,*base,*flow,*talus,*delta,*slope;
static uint8_t *river;
static uint32_t m,seed;
static float cell,x0,z0;
static uint32_t rng=172;
static float minf(float a,float b){return a<b?a:b;}
static float maxf(float a,float b){return a>b?a:b;}
static float clamp(float a,float l,float r){return minf(r,maxf(l,a));}
static float smooth(float a,float b,float x){x=clamp((x-a)/(b-a),0,1);return x*x*(3-2*x);}
static float rnd(void){rng=rng*1664525u+1013904223u;return (rng>>8)*(1.f/16777216.f);}
static float fract(float x){return x-floorf(x);}
static float hash(float x,float y){float a=fract(x*.1031f),b=fract(y*.1031f),c=a;float d=a*(b+33.33f)+b*(c+33.33f)+c*(a+33.33f);a+=d;b+=d;c+=d;return fract((a+b)*c);}
static float noise(float x,float y){float i=floorf(x),j=floorf(y),u=smooth(0,1,fract(x)),v=smooth(0,1,fract(y));return (hash(i,j)*(1-u)+hash(i+1,j)*u)*(1-v)+(hash(i,j+1)*(1-u)+hash(i+1,j+1)*u)*v;}
static float cap(float x,float y,float z){float p=fract((y+.025f*x-.018f*z+10*noise(x/400,z/400))/47);return smooth(.10f,.14f,p)*(1-smooth(.60f,.64f,p))*smooth(342,375,y);}
static float at(int x,int z){x=(int)clamp(x,0,m-1);z=(int)clamp(z,0,m-1);return src[z*m+x];}
static float cubic(float a,float b,float c,float d,float t){return b+.5f*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a)));}
static float bicubic(float u,float v){int x=floorf(u),z=floorf(v);float row[4];for(int j=-1;j<3;j++)row[j+1]=cubic(at(x-1,z+j),at(x,z+j),at(x+1,z+j),at(x+2,z+j),u-x);return cubic(row[0],row[1],row[2],row[3],v-z);}
static float tri(float u,float v){u=clamp(u,0,m-1);v=clamp(v,0,m-1);int x=(int)minf(floorf(u),m-2),z=(int)minf(floorf(v),m-2);float a=u-x,b=v-z,h00=at(x,z),h10=at(x+1,z),h01=at(x,z+1),h11=at(x+1,z+1);return a>=b?h00+a*(h10-h00)+b*(h11-h10):h00+b*(h01-h00)+a*(h11-h01);}
static float bil(float *a,float x,float z){x=clamp(x,0,N-1.001f);z=clamp(z,0,N-1.001f);int i=(int)x,j=(int)z,k=j*N+i;float u=x-i,v=z-j;return (a[k]*(1-u)+a[k+1]*u)*(1-v)+(a[k+N]*(1-u)+a[k+N+1]*u)*v;}
static void splat(float *a,float x,float z,float v){int i=(int)x,j=(int)z,k=j*N+i;float u=x-i,w=z-j;a[k]+=v*(1-u)*(1-w);a[k+1]+=v*u*(1-w);a[k+N]+=v*(1-u)*w;a[k+N+1]+=v*u*w;}
static void write_map(const char *dir,const char *name,void *p,size_t size){char path[1024];snprintf(path,sizeof path,"%s/%s",dir,name);FILE *f=fopen(path,"wb");if(!f||fwrite(p,1,size,f)!=size||fclose(f)){perror(path);exit(2);}}
int main(int argc,char **argv){
 if(argc!=3){fprintf(stderr,"usage: crop_refine source.crop outdir\n");return 2;}
 FILE *f=fopen(argv[1],"rb");char magic[8];if(!f||fread(magic,1,8,f)!=8||memcmp(magic,"CPCROP1",8)){fprintf(stderr,"bad crop\n");return 2;}
 if(fread(&seed,4,1,f)!=1||fread(&m,4,1,f)!=1||fread(&cell,4,1,f)!=1||fread(&x0,4,1,f)!=1||fread(&z0,4,1,f)!=1||m<4||m>4096||!isfinite(cell)||cell<=0)return 2;
 if((m-4)*cell<1024){fprintf(stderr,"crop needs a two-cell halo (export SIZE=1048)\n");return 2;}
 src=calloc(m*m,4);sf=calloc(m*m,4);river=calloc(m*m,1);uint8_t *mat=calloc(m*m,1);
 if(fread(src,4,m*m,f)!=m*m||fread(sf,4,m*m,f)!=m*m||fread(mat,1,m*m,f)!=m*m||fread(river,1,m*m,f)!=m*m)return 2;
 fclose(f);
 // Two sim cells of source halo keep the entire 1024 m image inside the real sim grid.
 x0+=2*cell;z0+=2*cell;
 h=calloc(C,4);base=calloc(C,4);flow=calloc(C,4);talus=calloc(C,4);delta=calloc(C,4);slope=calloc(C,4);
 for(int z=0;z<N;z++)for(int x=0;x<N;x++){int k=z*N+x;float u=x/cell+2,v=z/cell+2;base[k]=tri(u,v);h[k]=bicubic(u,v);}
 for(int z=1;z<N-1;z++)for(int x=1;x<N-1;x++){int k=z*N+x;slope[k]=hypotf(base[k+1]-base[k-1],base[k+N]-base[k-N])*.5f;}
 /* Inertial droplets; local erosion/deposition conserve sediment until outflow. */
 for(int d=0;d<C/2;d++){
  float x=2+rnd()*(N-5),z=2+rnd()*(N-5),dx=0,dz=0,speed=1,water=1,sed=0;
  for(int t=0;t<48;t++){
   float old=bil(h,x,z),gx=(bil(h,x+.5f,z)-bil(h,x-.5f,z)),gz=(bil(h,x,z+.5f)-bil(h,x,z-.5f));
   dx=.2f*dx-.8f*gx;dz=.2f*dz-.8f*gz;float len=hypotf(dx,dz);if(len<1e-5f)break;dx/=len;dz/=len;
   float nx=x+dx,nz=z+dz;if(nx<2||nz<2||nx>N-3||nz>N-3)break;
   float dh=bil(h,nx,nz)-old,capacity=maxf(-dh,.01f)*speed*water*3;
   splat(flow,x,z,water);
   if(dh>0||sed>capacity){float dep=dh>0?minf(sed,dh):(sed-capacity)*.25f;splat(h,x,z,dep);splat(talus,x,z,dep);sed-=dep;}
   else{float resist=1.5f-1.2f*cap(x+x0,old,z+z0);float e=minf((capacity-sed)*.12f*resist,minf(-dh,.12f));splat(h,x,z,-e);sed+=e;}
   speed=sqrtf(maxf(.02f,speed*speed-dh*2));water*=.96f;x=nx;z=nz;
  }
 }
 /* Thermal transport is simultaneous to avoid sweep-direction bias; talus accumulates at the apron. */
 const int offsets[4]={-1,1,-N,N};
 for(int pass=0;pass<18;pass++){
  memset(delta,0,C*4);
  for(int z=1;z<N-1;z++)for(int x=1;x<N-1;x++){int k=z*N+x,b=k;float drop=.6745085f;for(int j=0;j<4;j++){int q=k+offsets[j];if(h[k]-h[q]>drop){drop=h[k]-h[q];b=q;}}if(b!=k){float move=minf((drop-.6745085f)*.16f,.6f);delta[k]-=move;delta[b]+=move;talus[b]+=move;}}
  for(int k=0;k<C;k++)h[k]+=delta[k];
 }
 float maxima[3]={0},worst_ratio=0;int counts[3]={0};
 for(int z=0;z<N;z++)for(int x=0;x<N;x++){int k=z*N+x,ix=(int)clamp(x/cell+2,0,m-1),iz=(int)clamp(z/cell+2,0,m-1);int wet=base[k]<.5f;for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){int a=(int)clamp(ix+i,0,m-1),b=(int)clamp(iz+j,0,m-1);if(river[b*m+a])wet=1;}
  int cls=wet?0:(slope[k]<=.9f?1:2);float budget=wet?.06f:.4f+9.6f*smooth(.9f,1.8f,slope[k]);
  h[k]=base[k]+budget*tanhf((h[k]-base[k])/budget);
  while(fabsf(h[k]-base[k])>budget)h[k]=nextafterf(h[k],base[k]);
  float err=fabsf(h[k]-base[k]);maxima[cls]=maxf(maxima[cls],err);counts[cls]++;worst_ratio=maxf(worst_ratio,err/budget);
 }
 uint32_t *control=calloc(C,4);uint8_t *color=calloc(C,4),*mask=calloc(C,4),*fl=calloc(C,1);float *phase=calloc(C,4);
 for(int z=0;z<N;z++)for(int x=0;x<N;x++){
  int k=z*N+x;float g=slope[k],n=noise((x+x0)/80,(z+z0)/80);float apron=0;for(int j=-10;j<=10;j+=2)for(int i=-10;i<=10;i+=2){int xx=(int)clamp(x+i,0,N-1),zz=(int)clamp(z+j,0,N-1);if(h[zz*N+xx]>h[k]+3)apron=maxf(apron,smooth(.7f,2,slope[zz*N+xx]));}
  float tal=clamp(talus[k]*2+apron*.8f,0,1)*(1-smooth(.7f,1.8f,g));float wash=smooth(1,4,log1pf(flow[k]))*(1-smooth(.4f,.85f,g));
  int b=g>.8391f?0:(tal>.25f?1:(wash>.3f?2:3));int ov=b==0?1:(b==1?2:(b==2?4:1));float blend=b==0?.08f:(b==1?.18f:(b==2?.32f:tal*.6f));
  control[k]=((uint32_t)b<<27)|((uint32_t)ov<<22)|((uint32_t)(blend*255)<<14);
  float tint=.87f+.18f*n;for(int c=0;c<3;c++)color[k*4+c]=(uint8_t)clamp(255*tint,0,255);color[k*4+3]=128;
  phase[k]=(h[k]+.025f*(x+x0)-.018f*(z+z0)+10*noise((x+x0)/400,(z+z0)/400))/47;
  mask[k*4]=(uint8_t)(tal*255);mask[k*4+1]=(uint8_t)(wash*255);mask[k*4+2]=(uint8_t)(fract(phase[k])*255);float upstream=flow[k];
  for(int j=-12;j<=12;j+=3)for(int i=-12;i<=12;i+=3){int xx=(int)clamp(x+i,0,N-1),zz=(int)clamp(z+j,0,N-1);if(h[zz*N+xx]>h[k]+2)upstream=maxf(upstream,flow[zz*N+xx]);}
  mask[k*4+3]=(uint8_t)(smooth(1,4,log1pf(upstream))*255);fl[k]=mask[k*4+1];
 }
 write_map(argv[2],"height.r32",h,C*4);write_map(argv[2],"sim.r32",base,C*4);write_map(argv[2],"control.u32",control,C*4);write_map(argv[2],"color.rgba8",color,C*4);write_map(argv[2],"flow.r8",fl,C);write_map(argv[2],"rules.rgba8",mask,C*4);write_map(argv[2],"strata.r32",phase,C*4);
 char meta[2048];snprintf(meta,sizeof meta,"seed %u\nsource_n %u\nsource_cell %.9g\norigin %.9g %.9g\nlocal_center %.9g %.9g\ndroplets %d\nthermal_passes 18\ntalus_deg 34\nmax_water %.9g count %d\nmax_walkable %.9g count %d\nmax_steep %.9g count %d\nmax_budget_ratio %.9g\n",seed,m,cell,x0,z0,x0+512,z0+512,C/2,maxima[0],counts[0],maxima[1],counts[1],maxima[2],counts[2],worst_ratio);write_map(argv[2],"meta.txt",meta,strlen(meta));puts(meta);
 return worst_ratio>1.001f?1:0;
}
