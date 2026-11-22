'use strict';
// Primigenia action lab core (A58): pure simulation, no DOM, no three.js. Used by web/gaitlab/actions.html and tools/gaitlab/actions_check.cjs.
// Units are metres, +x forward, +y up, +z towards the camera (the creature's right side). All animation is a function of the loop phase u in [0,1).
(function(root){
const TAU=Math.PI*2,PI=Math.PI;
const clamp=(x,a,b)=>x<a?a:x>b?b:x,lerp=(a,b,t)=>a+(b-a)*t,sm=u=>{u=clamp(u,0,1);return u*u*(3-2*u);};
const add=(a,b)=>[a[0]+b[0],a[1]+b[1],a[2]+b[2]],sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]],mul=(a,s)=>[a[0]*s,a[1]*s,a[2]*s];
const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2],cr=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const len=a=>Math.hypot(a[0],a[1],a[2]),dist=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1],a[2]-b[2]),nrm=a=>{const l=Math.hypot(a[0],a[1],a[2])||1;return [a[0]/l,a[1]/l,a[2]/l];};
const vl=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t];
function rotM(yaw,pit,roll){const cy=Math.cos(yaw),sy=Math.sin(yaw),cz=Math.cos(-pit),sz=Math.sin(-pit),cx=Math.cos(roll),sx=Math.sin(roll);
  const a0=[cz,-sz*cx,sz*sx],a1=[sz,cz*cx,-cz*sx],a2=[0,sx,cx];
  return [cy*a0[0]+sy*a2[0],cy*a0[1]+sy*a2[1],cy*a0[2]+sy*a2[2],a1[0],a1[1],a1[2],-sy*a0[0]+cy*a2[0],-sy*a0[1]+cy*a2[1],-sy*a0[2]+cy*a2[2]];}
const mv=(M,v)=>[M[0]*v[0]+M[1]*v[1]+M[2]*v[2],M[3]*v[0]+M[4]*v[1]+M[5]*v[2],M[6]*v[0]+M[7]*v[1]+M[8]*v[2]];
const mm=(A,B)=>{const o=new Array(9);for(let i=0;i<3;i++)for(let j=0;j<3;j++)o[i*3+j]=A[i*3]*B[j]+A[i*3+1]*B[3+j]+A[i*3+2]*B[6+j];return o;};
function frameM(f,up){f=nrm(f);let r=cr(f,up);if(len(r)<1e-5)r=[0,0,1];r=nrm(r);const u=cr(r,f);return [f[0],u[0],r[0],f[1],u[1],r[1],f[2],u[2],r[2]];}
// ---- monotone cubic (PCHIP): never overshoots, holds exactly flat between equal keys (planted feet stay planted)
function slopeAt(ts,ys,i){const n=ts.length;if(i<=0||i>=n-1)return 0;const h0=ts[i]-ts[i-1],h1=ts[i+1]-ts[i],d0=(ys[i]-ys[i-1])/h0,d1=(ys[i+1]-ys[i])/h1;if(d0*d1<=0)return 0;const w1=2*h1+h0,w2=h1+2*h0;return (w1+w2)/(w1/d0+w2/d1);}
function herm(y0,y1,m0,m1,h,s){const s2=s*s,s3=s2*s;return (2*s3-3*s2+1)*y0+(s3-2*s2+s)*h*m0+(-2*s3+3*s2)*y1+(s3-s2)*h*m1;}
function pchipAt(ts,ys,t){const n=ts.length;if(t<=ts[0])return ys[0];if(t>=ts[n-1])return ys[n-1];let i=0;while(i<n-2&&t>=ts[i+1])i++;const h=ts[i+1]-ts[i];return herm(ys[i],ys[i+1],slopeAt(ts,ys,i),slopeAt(ts,ys,i+1),h,(t-ts[i])/h);}
function uniq(E){for(let i=1;i<E.length;i++)if(E[i].u<=E[i-1].u+1e-5)E[i].u=E[i-1].u+1e-5;return E;}
// ---- scalar-vector channel with cyclic keys
class Chan{constructor(n,def){this.n=n;this.def=def.slice();this.k=[];this.cyc=true;this.ts=null;}
  add(u,v){this.k.push({u,v:v.slice()});}
  prep(){if(!this.k.length){this.ts=null;return;}let K=this.k.slice().sort((a,b)=>a.u-b.u),E;
    if(this.cyc){if(K[0].u>1e-6)K.unshift({u:0,v:this.def.slice()});E=[];for(const s of [-1,0,1])for(const k of K)E.push({u:k.u+s,v:k.v});}else E=K;
    uniq(E);this.ts=E.map(k=>k.u);this.ys=[];for(let c=0;c<this.n;c++)this.ys.push(E.map(k=>k.v[c]));}
  at(u,o){if(!this.ts){for(let c=0;c<this.n;c++)o[c]=this.def[c];return o;}for(let c=0;c<this.n;c++)o[c]=pchipAt(this.ts,this.ys[c],u);return o;}}
// ---- effector track: keys {u,f,id,p,g,w,c,ar,av,ax,tn,rad,sd}. f: 'w' world, 'b' body frame, 'l' limb target + p
class Track{constructor(id){this.id=id;this.k=[];this.cyc=true;this.E=null;}
  add(k){this.k.push(k);}
  prep(rest){let K=this.k.slice().sort((a,b)=>a.u-b.u);if(this.cyc&&(!K.length||K[0].u>1e-6))K.unshift(Object.assign({u:0},rest));
    let pg=0,pw=0,pc=1;for(const k of K){if(k.g===undefined)k.g=pg;if(k.w===undefined)k.w=pw;if(k.c===undefined)k.c=pc;pg=k.g;pw=k.w;pc=k.c;}
    let E;if(this.cyc){E=[];for(const s of [-1,0,1])for(const k of K)E.push(Object.assign({},k,{u:k.u+s}));}else E=K.map(k=>Object.assign({},k));
    uniq(E);E.forEach(k=>{k.sg=k.f+(k.id||'');});
    const ts=E.map(k=>k.u);this.ts=ts;this.G=E.map(k=>k.g);this.W=E.map(k=>k.w);this.C=E.map(k=>k.c);
    for(let i=0;i<E.length;i++){const k=E[i];k.m=[0,0,0];const a=E[i-1],b=E[i+1];if(a&&b&&a.sg===k.sg&&b.sg===k.sg){const h0=k.u-a.u,h1=b.u-k.u;for(let c=0;c<3;c++){const d0=(k.p[c]-a.p[c])/h0,d1=(b.p[c]-k.p[c])/h1;k.m[c]=(d0*d1<=0)?0:((2*h1+h0)+(h1+2*h0))/((2*h1+h0)/d0+(h1+2*h0)/d1);}}}
    this.E=E;}
  // returns {w:world pos, g, wr, c, planted, key}
  at(u,F,o){const E=this.E,n=E.length;let i=0;if(u<=E[0].u)i=0;else{while(i<n-2&&u>=E[i+1].u)i++;}const A=E[i],B=E[Math.min(i+1,n-1)],h=Math.max(1e-6,B.u-A.u),s=clamp((u-A.u)/h,0,1);
    let p;if(A.sg===B.sg){const l=[0,0,0];for(let c=0;c<3;c++)l[c]=herm(A.p[c],B.p[c],A.m[c],B.m[c],h,s);p=F(A,l);}else{p=vl(F(A,A.p),F(B,B.p),sm(s));}
    if(A.ar){const av=A.av||[0,1,0],b=A.ar*4*s*(1-s);p=[p[0]+av[0]*b,p[1]+av[1]*b,p[2]+av[2]*b];}
    o.p=p;o.g=pchipAt(this.ts,this.G,u);o.wr=pchipAt(this.ts,this.W,u);o.c=pchipAt(this.ts,this.C,u);o.key=A;
    o.planted=A.f==='w'&&B.f==='w'&&dist(A.p,B.p)<1e-7&&!A.ar;return o;}}
// ---- limb solvers
function ik2(S,P,a,b,pole,o){const d=sub(P,S),dd0=len(d),rmax=(a+b)*0.9995,rmin=Math.abs(a-b)+0.01,dd=clamp(dd0,rmin,rmax),dir=dd0>1e-9?mul(d,1/dd0):[1,0,0];
  const along=(a*a-b*b+dd*dd)/(2*dd),hh=Math.sqrt(Math.max(0,a*a-along*along));let pv=sub(pole,mul(dir,dot(pole,dir)));if(len(pv)<1e-6)pv=[0,1,0];pv=nrm(pv);
  o.knee=add(add(S,mul(dir,along)),mul(pv,hh));o.tip=add(S,mul(dir,dd));o.err=dist(o.tip,P);return o;}
const bez=(a,b,c,d,t)=>{const s=1-t,w0=s*s*s,w1=3*s*s*t,w2=3*s*t*t,w3=t*t*t;return [w0*a[0]+w1*b[0]+w2*c[0]+w3*d[0],w0*a[1]+w1*b[1]+w2*c[1]+w3*d[1],w0*a[2]+w1*b[2]+w2*c[2]+w3*d[2]];};
function polyLen(p){let l=0;for(let i=1;i<p.length;i++)l+=dist(p[i],p[i-1]);return l;}
// soft limb: bezier from the shoulder to the grip, optionally ending in a helix around the grip centre (coil / wrap)
function softCurve(S,p,L0,o){const rho=o.rho||0,c=o.c==null?1:o.c,w=o.w||0,N=o.n||22;let H0,t1,helix=[],hl=0;const toP=sub(p,S),d=len(toP),dir=d>1e-9?mul(toP,1/d):[1,0,0];
  if(w>0.002&&rho>0){const ax=nrm(o.ax||[0,1,0]);let a=sub(S,p);a=sub(a,mul(ax,dot(a,ax)));if(len(a)<1e-4)a=[1,0,0];const u1=nrm(a),u2=mul(cr(ax,u1),o.sd||1),tn=o.tn||1,tot=tn*TAU*w,pitch=o.pitch||2.2*(o.rad||.04),m=Math.max(2,Math.ceil(24*tn*w));
    const base=sub(p,mul(ax,pitch*tn*w/2));H0=add(base,mul(u1,rho));t1=nrm(add(u2,mul(ax,pitch/(TAU*rho))));
    for(let k=1;k<=m;k++){const ang=tot*k/m;helix.push(add(add(base,mul(ax,pitch*ang/TAU)),add(mul(u1,rho*Math.cos(ang)),mul(u2,rho*Math.sin(ang)))));}}
  else{H0=sub(p,mul(dir,rho));t1=dir;}
  const hlen=polyLen([H0].concat(helix)),target=Math.max(L0*c-hlen,0),d0=nrm(add(mul(o.d0||[0,-1,0],1),mul(dir,.9))),chord=dist(S,H0);
  const mk=h=>{const P1=add(S,mul(d0,h)),P2=sub(H0,mul(t1,h)),pts=[];for(let i=0;i<=N;i++)pts.push(bez(S,P1,P2,H0,i/N));return pts;};
  let best;if(target<=chord*1.0005)best=mk(0);else{let lo=0,hi=Math.max(L0,target)*1.6;for(let i=0;i<18;i++){const mid=(lo+hi)/2;if(polyLen(mk(mid))<target)lo=mid;else hi=mid;}best=mk((lo+hi)/2);}
  const pts=best.concat(helix);return {pts,len:polyLen(pts),stretch:polyLen(pts)/L0,helix:helix.length};}
// ---- script: all keys for one (body,row,variant) cell
const RC=['x','y','z','p','w','l','sq','tn'],HC=['ex','pt','yw','rl','dy','jaw'],PC=['x','y','z','pt','rl','sc','fl','rx','sq','yw'];
class Script{
  constructor(B,T,rowId){this.B=B;this.T=T;this.row=rowId;this.root=new Chan(8,[0,0,0,0,0,0,0,0]);this.head=new Chan(6,[0,0,0,0,0,0]);this.tr={};this.wobs=[];this.props={};this.contacts=[];this.hits=[];this.fx=[];this.ph={a:.2,i:.4,f:.55};this.walk=null;this.near=[];this.grip=[];this.air=[];this.react=null;
    for(const l of B.limbs){this.tr[l.id]=new Track(l.id);}this.tr.mouth=new Track('mouth');}
  r(u,o){const v=[0,0,0,0,0,0,0,0];for(let i=0;i<8;i++)v[i]=o[RC[i]]||0;this.root.add(u,v);return this;}
  h(u,o){const v=[0,0,0,0,0,0];for(let i=0;i<6;i++)v[i]=o[HC[i]]||0;this.head.add(u,v);return this;}
  e(id,u,f,p,o){const k=Object.assign({u,f,p:p.slice()},o||{});if(f==='l')k.id=(o&&o.id)||'';this.tr[id].add(k);return this;}
  // oscillators: ch 'root'|'head'|'p:propId'|limb id (vector amp added in the body frame)
  wob(ch,comp,amp,cyc,ph,w,fade){this.wobs.push({ch,comp,amp,cyc,ph:ph||0,w,fade:fade==null?.07:fade});return this;}
  prop(id,kind,home,r,o){const p=Object.assign({id,kind,home:home.slice(),r,ch:new Chan(10,[0,0,0,0,0,1,0,0,0,0]),ev:[]},o||{});this.props[id]=p;return p;}
  pp(id,u,o){const v=[0,0,0,0,0,1,0,0,0,0];for(let i=0;i<10;i++)if(o[PC[i]]!==undefined)v[i]=o[PC[i]];this.props[id].ch.add(u,v);return this;}
  att(id,u,to,o){this.props[id].ev.push(Object.assign({u,to:to,blend:.07},o||{}));return this;}
  contact(u,id,what,off){this.contacts.push({u,id,what,off:off||[0,0,0]});return this;}
  hit(u,id,o){this.hits.push(Object.assign({u,id},o||{}));return this;}
}
// ---- the pose solver
const MAXI=5;
function prepare(C){const S=C.S,B=C.B;S.root.prep();S.head.prep();
  for(const l of B.limbs){const t=S.tr[l.id];t.prep(restKey(B,l));}
  S.tr.mouth.prep({f:'h',p:[0,0,0],g:1});for(const id in S.props){S.props[id].ch.prep();S.props[id].ev.sort((a,b)=>a.u-b.u);}
  C.limbById={};for(const l of B.limbs)C.limbById[l.id]=l;C.prepped=false;
  // item/target attach offsets: positions of the grips at the event time, so nothing pops
  for(const id in S.props){const pr=S.props[id];let prev=null;pr.ev.forEach((ev,i)=>{const P=solve(C,ev.u,true);ev.pre=propBase(C,pr,P,ev.u,i===0?pr.ev.length-1:i-1,true);ev.off=null;const g=gripPos(C,P,ev);ev.off=ev.to==='free'||ev.to==='gone'?sub(ev.pre,freePos(pr,ev.u)):sub(ev.pre,g);});}
  C.prepped=true;return C;}
function restKey(B,l){if(l.kind==='leg'||l.sup)return {f:'w',p:[l.rest[0],l.rest[1]||0,l.rest[2]],g:l.g0==null?.35:l.g0};if(l.rest)return {f:'b',p:l.rest.slice(),g:l.g0==null?.35:l.g0,w:l.w0||0,c:l.c0==null?1:l.c0,rho:l.rho0,tn:l.tn0,ax:l.ax0};return {f:'b',p:l.sh.slice(),g:.35};}
function freePos(pr,u,o){const v=pr._v||(pr._v=[]);pr.ch.at(u,v);return [pr.home[0]+v[0],pr.home[1]+v[1],pr.home[2]+v[2]];}
function gripPos(C,P,ev){const to=ev.to;if(to==='free'||to==='gone')return null;const list=Array.isArray(to)?to:[{id:to,off:[0,0,0]}];let s=[0,0,0];for(const g of list){const t=g.id==='mouth'?P.mouth:P.limbs[g.id].tip;s=add(s,sub(t,g.off));}return mul(s,1/list.length);}
function stateAt(pr,u){const E=pr.ev;if(!E.length)return -1;let k=-1;for(let i=0;i<E.length;i++)if(E[i].u<=u)k=i;return k<0?E.length-1:k;}
function propBase(C,pr,P,u,k,noBlend){// position under event state k at time u (no blend with the previous state)
  const ev=pr.ev[k];if(!ev)return freePos(pr,u);if(ev.to==='gone')return freePos(pr,u);if(ev.to==='free'){const f=freePos(pr,u);return ev.off&&!noBlend?add(f,mul(ev.off,1-sm((((u-ev.u)%1+1)%1)/ev.blend))):f;}
  const g=gripPos(C,P,ev);if(!g)return freePos(pr,u);if(noBlend||!ev.off)return g;const tt=(((u-ev.u)%1)+1)%1;return add(g,mul(ev.off,1-sm(tt/ev.blend)));}
const NEU={x:0};
function solve(C,u,noProps){const S=C.S,B=C.B,P={u,limbs:{},props:{},fx:[]};
  const r0=S.root.at(u,[]),h0=S.head.at(u,[]);
  const wl={};for(const w of S.wobs){const a=w.w[0],b=w.w[1],env=sm((u-a)/w.fade)*sm((b-u)/w.fade);if(env<=0)continue;const val=env*Math.sin(TAU*(w.cyc*u+w.ph));
    if(w.ch==='root')r0[RC.indexOf(w.comp)]+=w.amp*val;else if(w.ch==='head')h0[HC.indexOf(w.comp)]+=w.amp*val;else if(w.ch.charAt(1)===':'&&w.ch.charAt(0)==='p'){(wl[w.ch]=wl[w.ch]||[]).push({comp:w.comp,v:w.amp*val});}
    else{wl[w.ch]=wl[w.ch]||[0,0,0];for(let c=0;c<3;c++)wl[w.ch][c]+=w.amp[c]*val;}}
  const c0=B.c,yaw=r0[4],roll=r0[5];let t=[r0[0],r0[1],r0[2]],lean=0;const pit0=r0[3];
  const mk=(tt,p0)=>{const R=rotM(yaw,p0,roll);return {R,t:tt,w:p=>{const q=mv(R,sub(p,c0));return [q[0]+c0[0]+tt[0],q[1]+c0[1]+tt[1],q[2]+c0[2]+tt[2]];},v:p=>mv(R,p)};};
  const hd=B.head,hv=hd?sub(hd.c,hd.N):null,hlen=hd?len(hv):0,keyedMouth=S.tr.mouth.k.length>0;
  const freeHead=tf=>{const ex=clamp(1+h0[0],.3,1+hd.nl/hlen),Nw=tf.w(hd.N),nv=tf.v(mv(rotM(h0[2],h0[1],0),mul(hv,ex)));const H=add(Nw,nv);H[1]+=h0[4];const Rh=mm(tf.R,rotM(h0[2],h0[1],h0[3]));return {Nw,H,Rh,mouth:add(H,mv(Rh,hd.m))};};
  const tgt={};let tf,tm=null,fh=null;
  const solveTargets=()=>{fh=hd?freeHead(tf):null;const F=(k,p)=>{if(k.f==='w')return p;if(k.f==='b')return tf.w(p);if(k.f==='h')return fh?add(fh.mouth,p):add(tf.w(B.mouth),p);if(k.f==='l'){const q=tgt[k.id];return q?add(q.p,p):p;}return p;};
    for(const l of B.limbs){const o=tgt[l.id]||(tgt[l.id]={});S.tr[l.id].at(u,F,o);if(wl[l.id])o.p=add(o.p,tf.v(wl[l.id]));}
    tm={};S.tr.mouth.at(u,F,tm);if(wl.mouth)tm.p=add(tm.p,tf.v(wl.mouth));};
  for(let it=0;it<MAXI;it++){tf=mk(t,pit0+lean);solveTargets();const cs=[];
    for(const l of B.limbs){const q=tgt[l.id];if(l.kind==='soft'){const sk=q.key||{},hel=(sk.tn||1)*TAU*(sk.rho||0)*q.wr;cs.push({sh:l.sh,p:q.p,rmax:Math.max(.15*l.L,(l.stretch||1.5)*l.L*.985-hel-(sk.rho||0)),rmin:0});}
      else cs.push({sh:l.sh,p:q.p,rmax:(l.a+l.b)*.975,rmin:l.kind==='leg'?.2*(l.a+l.b):Math.abs(l.a-l.b)+.01});}
    if(hd&&keyedMouth)cs.push({sh:hd.N,p:tm.p,rmax:(hlen+hd.nl+len(hd.m))*.97,rmin:0});
    let tt=t.slice();for(let sw=0;sw<8;sw++){const ft=mk(tt,pit0+lean);for(const c of cs){const d=sub(c.p,ft.w(c.sh)),dd=len(d);if(dd>c.rmax)tt=add(tt,mul(d,(dd-c.rmax)/dd));else if(dd<c.rmin&&dd>1e-6)tt=sub(tt,mul(d,(c.rmin-dd)/dd));}}
    lean=clamp(-(tt[1]-r0[1])*(B.lean==null?1.4:B.lean),-.12,B.leanMax||.55);t=tt;}
  tf=mk(t,pit0+lean);solveTargets();P.tf=tf;P.t=t;P.pit=pit0+lean;P.yaw=yaw;P.roll=roll;P.sq=r0[6];P.tint=r0[7];
  for(const l of B.limbs){const q=tgt[l.id],S0=tf.w(l.sh),o={S:S0,planted:q.planted,g:q.g,wr:q.wr,c:q.c,key:q.key,tgt:q.p};
    if(l.kind==='soft'){const sk=q.key||{},d=sub(q.p,S0),dd=len(d),rm=(l.stretch||1.5)*l.L;let p=q.p;o.err=0;if(dd>rm){p=add(S0,mul(d,rm/dd));o.err=dd-rm;}
      const sc=softCurve(S0,p,l.L,{rho:sk.rho||0,w:q.wr,tn:sk.tn||1,ax:sk.ax||[0,1,0],sd:sk.sd||(l.side||1),c:q.c,rad:l.rad,d0:tf.v(l.d0||[0,-1,0]),n:l.n||22,pitch:sk.pitch});
      o.tip=p;o.pts=sc.pts;o.stretch=sc.stretch;o.end=sc.pts[sc.pts.length-1];}
    else{ik2(S0,q.p,l.a,l.b,tf.v(l.pole),o);o.err=dist(o.tip,q.p);}
    P.limbs[l.id]=o;}
  if(hd){let H,Rh;const Nw=tf.w(hd.N);
    if(keyedMouth){const M=tm.p,fw=nrm(sub(M,Nw)),R0=frameM(fw,[0,1,0]);Rh=mm(R0,rotM(0,h0[1],h0[3]));let Hp=sub(M,mv(Rh,hd.m)),nv=sub(Hp,Nw);const mx=hlen+hd.nl,nl=len(nv);if(nl>mx){nv=mul(nv,mx/nl);Hp=add(Nw,nv);}H=Hp;}
    else{H=fh.H;Rh=fh.Rh;}
    const mouth=add(H,mv(Rh,hd.m));P.head={H,R:Rh,Nw,mouth,jaw:clamp(h0[5]+(keyedMouth?(1-tm.g)*.85:0),0,1)};P.mouth=mouth;P.mouthErr=keyedMouth?dist(mouth,tm.p):0;P.mouthTgt=tm.p;}
  else{P.mouth=tf.w(B.mouth);P.head={H:null,R:tf.R,Nw:null,mouth:P.mouth,jaw:clamp(h0[5]+(keyedMouth?(1-tm.g)*.85:0),0,1)};P.mouthErr=0;P.mouthTgt=tm.p;}
  if(noProps)return P;
  for(const id in S.props){const pr=S.props[id],k=stateAt(pr,u),v=pr.ch.at(u,[]),ev=pr.ev[k],w=wl['p:'+id];if(w)for(const q of w)v[PC.indexOf(q.comp)]+=q.v;
    const pos=ev?propBase(C,pr,P,u,k):freePos(pr,u);
    P.props[id]={pos:[pos[0]+(w?0:0),pos[1],pos[2]],pt:v[3],rl:v[4],sc:v[5],fl:v[6],rx:v[7],sq:v[8],yw:v[9],state:ev?ev.to:'free',held:!!ev&&ev.to!=='free'&&ev.to!=='gone',free:freePos(pr,u)};}
  P.fx=C.fxAt?C.fxAt(P,u):[];
  return P;}
function build(B,gen,Pm,row,name){const S=new Script(B,Pm.T||3,row);const C={B,S,name,P:Pm};gen(S,Pm,B);prepare(C);return C;}
root.ACTCORE={TAU,PI,clamp,lerp,sm,add,sub,mul,dot,cr,len,dist,nrm,vl,rotM,mv,mm,frameM,Chan,Track,Script,solve,prepare,build,softCurve,ik2,pchipAt,RC,HC,PC,stateAt,propBase,freePos};
})(typeof window!=='undefined'?window:globalThis);
