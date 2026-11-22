'use strict';
// Action generators for the action lab (A58). Each generator fills a Script with keys: limb tips, root, head, props, checks.
(function(root){
const K=ACTCORE,add=K.add,sub=K.sub,mul=K.mul,len=K.len,nrm=K.nrm,TAU=K.TAU,clamp=K.clamp;
const side=(B,id)=>(B.limbById[id]&&B.limbById[id].side)||1;
const reachOf=(B,id)=>{const l=B.limbById[id];return !l?1:l.kind==='soft'?l.L*(l.stretch||1.5):l.a+l.b;};
const lsh=(B,id)=>B.limbById[id]?B.limbById[id].sh:B.head?B.head.N:[0,1,0];
const res=(P,B)=>{if(typeof P==='string')return P==='@m'?B.main:P==='@o'?B.off:P==='@k'?B.kick:P==='@f'?B.foot:P==='@f2'?B.foot2:P==='@t'?'tail':P;if(Array.isArray(P))return P.map(x=>res(x,B));if(P&&typeof P==='object'){const o={};for(const k in P)o[k]=res(P[k],B);return o;}return P;};
function grips(B,P){const ids=P.ids||(P.o?[P.m,P.o]:[P.m]),hw=P.hw||.85*B.ir,z=!!P.ids;return ids.map((id,i)=>({id,off:z?[0,0,0]:ids.length>1?[0,0,(side(B,id)>0?1:-1)*hw]:(P.off||[0,0,0])}));}
// key every gripper at p+off
function ek(S,G,u,f,p,o,B){for(const g of G){const k=Object.assign({},o);if(g.id!=='mouth'&&B&&B.limbById[g.id]&&B.limbById[g.id].kind==='soft'&&S._ko)Object.assign(k,S._ko);S.e(g.id,u,f,add(p,g.off),k);}}
const hold=(S,B,G,u,p,o)=>ek(S,G,u,'b',p,o,B);
// ------------------------------------------------------------- walking: supports step in world space, the root moves forward linearly (treadmill loop)
function addGait(S,B,o){const T=S.T,D=o.D||B.gait.D,nc=o.nc||B.gait.nc,duty=o.duty||B.gait.duty,lift=o.lift==null?B.gait.lift:o.lift,ex=o.ex||[];S.root.cyc=false;S.walk={D,nc};
  for(let i=-2;i<=12;i++){const u=i*.1;S.r(u,{x:D*u});}
  let ids=B.gait.ids.slice();for(const l of B.limbs)if((l.kind==='leg'||l.sup)&&!ids.some(q=>q[0]===l.id))ids.push([l.id,null]);
  ids=ids.filter(q=>B.limbById[q[0]]&&!ex.includes(q[0]));const n=ids.length;ids.forEach((q,i)=>{if(q[1]==null)q[1]=(i*(n>6?.37:1/n))%1;});
  for(const [id,ph] of ids){const l=B.limbById[id],tr=S.tr[id];tr.cyc=false;const y0=l.rest[1]||0;
    for(let k=-2;k<nc+2;k++){const ts=(k+ph)/nc,te=ts+duty/nc,x=D*(ts+te)/2+l.rest[0];tr.add({u:ts,f:'w',p:[x,y0,l.rest[2]]});tr.add({u:te,f:'w',p:[x,y0,l.rest[2]],ar:lift*(l.kind==='soft'?1.2:1)});}}
  return ids;}
// ------------------------------------------------------------- pick up from the ground
function gGround(S,P,B){const G=grips(B,P),g=B.g,ir=B.ir,mouth=P.m==='mouth',ua=P.ua||.2,uc=P.uc||.38,ul=P.ul||.56,ud=P.ud||.8,ur=ud+.08,hov=P.hov==null?.16:P.hov,app=P.app||[0,0,0],hq=P.hold||B.item.q,g2=P.nudge?add(g,P.nudge):g;
  if(P.ko)S._ko=P.ko;S.prop('item','fruit',g,ir);S.ph={a:ua,i:uc,f:ul};
  S.r(ua*.55,{y:.03,p:-.05,x:-.04});S.r(ul,{});
  const g0=P.g0==null?0:P.g0,g1=P.g1==null?1:P.g1;
  for(const gr of G){const l=B.limbById[gr.id];
    if(mouth){S.e('mouth',ua,'w',add(add(g,app),[0,hov+.1,0]),{g:0});S.e('mouth',uc,'w',g2,{g:0});S.e('mouth',uc+.05,'w',g2,{g:1});S.e('mouth',ul,'h',[0,0,0],{g:1});S.e('mouth',ud,'h',[0,0,0],{g:1});S.e('mouth',ur,'w',add(g2,[0,.01,0]),{g:1});S.e('mouth',ur+.05,'w',add(g2,[0,.01,0]),{g:0});}
    else{const sl=l.sh,dir=nrm([g[0]-sl[0],0,g[2]-sl[2]]),R=reachOf(B,gr.id),ready=add(add(sl,mul(dir,.55*R)),[0,.12,0]),o={g:g0};
      const ko=S._ko||{};S.e(gr.id,ua*.5,'b',ready,Object.assign({g:g0,w:0},ko));
      S.e(gr.id,ua,'w',add(add(add(g,gr.off),app),[0,hov,0]),Object.assign({g:g0,w:0,ar:.03},ko));
      S.e(gr.id,uc,'w',add(g2,gr.off),Object.assign({g:g0,w:0},ko));S.e(gr.id,uc+.05,'w',add(g2,gr.off),Object.assign({g:g1,w:P.wr||0},ko));
      S.e(gr.id,ul,'b',add(hq,gr.off),Object.assign({g:g1,w:P.wr||0},ko));S.e(gr.id,ud,'b',add(hq,gr.off),Object.assign({g:g1,w:P.wr||0},ko));
      S.e(gr.id,ur,'w',add(add(g2,gr.off),[0,.012,0]),Object.assign({g:g1,w:P.wr||0},ko));S.e(gr.id,ur+.05,'w',add(add(g2,gr.off),[0,.012,0]),Object.assign({g:g0,w:0},ko));}
    S.contact(uc+.025,gr.id,'item',gr.off);}
  if(P.pin){const f=P.pin,l=B.limbById[f];S.e(f,ua*.6,'b',add(l.sh,[.2,-.2,0]),{g:.3,ar:0});S.e(f,uc-.1,'w',add(g,[-.18,.02,side(B,f)*.04]),{g:.2,ar:.1});S.e(f,ur+.1,'w',add(g,[-.18,.02,side(B,f)*.04]),{g:.2});}
  const looks=mouth?{}:{pt:.5,ex:.12};S.h(ua,{});S.h(uc,looks);S.h(ul,{pt:.18});S.h(ud,{pt:.1});
  S.att('item',uc+.05,G);S.att('item',ur+.02,'free',{blend:.06});
  if(P.nudge){const n=P.nudge;S.pp('item',0,{});S.pp('item',ua*.7,{});S.pp('item',ua+.1,{x:n[0],y:0,z:n[2]});S.pp('item',ur+.05,{x:n[0],y:0,z:n[2],sc:1});S.pp('item',ur+.1,{x:n[0],y:0,z:n[2],sc:0});S.pp('item',.95,{sc:0});S.pp('item',.99,{sc:1});}
  if(P.pass){const o2=P.pass;S.att('item',ul+.04,[{id:o2,off:[0,0,0]}],{blend:.1});S.e(o2,ul-.08,'b',add(B.item.q,[0,.0,0]),{g:0});S.e(o2,ul+.04,'b',B.item.q,{g:1});S.e(o2,ud,'b',B.item.q,{g:1});S.e(o2,ur,'b',B.item.q,{g:1});S.e(o2,ur+.05,'b',add(B.item.q,[.0,.0,0]),{g:0});S.contact(ul+.045,o2,'item');}
  S.wob('head','pt',.04,2,0,[ul,ud]);}
// ------------------------------------------------------------- pick a fruit from a branch above
function gBranch(S,P,B){const G=grips(B,P),br=B.item.br,ir=B.ir,mouth=P.m==='mouth',ua=P.ua||.2,uc=P.uc||.4,ul=P.ul||.6,ud=P.ud||.82,hq=P.hold||B.item.q;S._ko=P.ko||null;
  S.prop('item','fruit',br,ir);S.prop('branch','branch',br,0);S.ph={a:ua,i:uc,f:ul};const ud2=uc+.12;
  S.r(ua*.5,{y:-.02,p:.04,x:-.03});S.r(uc,{y:P.up==null?.04:P.up,p:P.pit==null?-.14:P.pit,x:.04});S.r(ul,{y:.01,p:-.04});
  for(const gr of G){const l=B.limbById[gr.id],sl=l?l.sh:null;
    if(mouth){S.e('mouth',ua,'w',add(br,[-.12,-.2,0]),{g:0});S.e('mouth',uc,'w',br,{g:0});S.e('mouth',uc+.05,'w',br,{g:1});S.e('mouth',uc+.12,'w',add(br,[.0,-.1,0]),{g:1});S.e('mouth',ul,'h',[0,0,0],{g:1});S.e('mouth',ud,'h',[0,0,0],{g:1});}
    else{const R=reachOf(B,gr.id),ko=S._ko||{},rdy=add(sl,[.3*R,.35*R,0]);S.e(gr.id,ua*.5,'b',rdy,Object.assign({g:0,w:0},ko));S.e(gr.id,ua,'w',add(add(br,gr.off),[-.08,-.16,0]),Object.assign({g:0,ar:.03,w:0},ko));
      S.e(gr.id,uc,'w',add(br,gr.off),Object.assign({g:0,w:0},ko));S.e(gr.id,uc+.05,'w',add(br,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,uc+.12,'w',add(add(br,gr.off),P.pull||[-.04,-.1,0]),Object.assign({g:1,w:P.wr||0},ko));
      S.e(gr.id,ul,'b',add(hq,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ud,'b',add(hq,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ud+.1,'b',add(hq,gr.off),Object.assign({g:0,w:0},ko));}
    S.contact(uc+.025,gr.id,'item',gr.off);}
  S.att('item',uc+.05,G,{blend:.05});S.att('item',ud+.05,'gone');S.pp('item',ud+.02,{sc:1});S.pp('item',ud+.07,{sc:0});S.pp('item',.945,{sc:0});S.pp('item',.99,{sc:1});S.att('item',.945,'free',{blend:.01});
  S.pp('branch',0,{});S.pp('branch',uc+.1,{rl:0});S.pp('branch',uc+.14,{rl:.08});S.pp('branch',uc+.22,{rl:-.06});S.pp('branch',uc+.3,{rl:.035});S.pp('branch',uc+.4,{rl:-.015});S.pp('branch',uc+.5,{rl:0});
  S.h(ua,{});S.h(uc,{pt:-.35,ex:.15});S.h(ul,{pt:.15});S.h(ud,{pt:.05});if(P.rear)ACTGEN2.REAR(S,B,.12,.62,P.rear);if(P.flap){for(const id of ['Wn','Wf'])if(B.limbById[id]){const sg=side(B,id);S.e(id,.16,'b',add(B.limbById[id].sh,[.0,.5,sg*.7]),{g:0});S.e(id,.64,'b',add(B.limbById[id].sh,[.0,.5,sg*.7]),{g:0});S.wob(id,'v',[0,.4,0],4,sg>0?0:0,[.2,.6]);}}if(P.hop){const h=P.hop;S.air.push([h[0],h[1]]);hop(S,B,h[0],h[1],h[2]||0,h[3]||.22);}}
// ------------------------------------------------------------- hop: all legs leave the ground (declared airborne window)
function hop(S,B,u0,u1,dx,h,ex,ret){ex=ex||[];const um=(u0+u1)/2,ur=ret==null?(dx?Math.max(u1+.2,.74):0):ret;S.r(u0-.04,{y:-.07,p:.03});S.r(um,{x:dx*.5,y:h,p:-.02});S.r(u1,{x:dx});S.r(u1+.05,{x:dx,y:-.05});S.r(u1+.12,{x:dx});if(dx&&ur){S.r(ur,{x:dx});S.r(ur+.12,{x:0});}else S.r(u1+.2,{});
  for(const l of B.limbs)if((l.kind==='leg'||l.sup)&&!ex.includes(l.id)){const r=l.rest,t=S.tr[l.id],y=r[1]||0,tuck=l.kind==='leg'?[r[0]+.1,.28+(l.sh[1]-.62),r[2]]:[l.sh[0]+(r[0]-l.sh[0])*.35,l.sh[1]-.12,l.sh[2]+(r[2]-l.sh[2])*.35];t.add({u:u0-.05,f:'w',p:[r[0],y,r[2]]});t.add({u:u0,f:'w',p:[r[0],y,r[2]]});t.add({u:um,f:'b',p:tuck});t.add({u:u1,f:'w',p:[r[0]+dx,y,r[2]]});t.add({u:u1+.12,f:'w',p:[r[0]+dx,y,r[2]]});
    if(dx&&ur){t.add({u:ur,f:'w',p:[r[0]+dx,y,r[2]]});t.add({u:ur+.12,f:'w',p:[r[0],y,r[2]],ar:.07});}}}
// ------------------------------------------------------------- bring to the mouth and eat
function gEat(S,P,B){const G=grips(B,P),ir=B.ir,mouth=P.m==='mouth',ub=P.ub||.4,hq=P.hold||B.item.q,mq=P.mq||add(B.mouthRef,[-.05,-.02,0]),ch=P.chew==null?3:P.chew;S._ko=P.ko||null;S.ph={a:.2,i:ub,f:.55};
  const free=P.src==='free';const g=B.g;S.prop('item','fruit',free?g:hq,ir);
  if(!free){for(const gr of G){const l=B.limbById[gr.id],ko=S._ko||{};S.e(gr.id,0,'b',add(hq,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,.12,'b',add(hq,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ub-.1,'b',add(add(mq,P.mqo||[.1,-.03,0]),gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ub,'b',add(mq,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ub+.04,'b',add(mq,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ub+.14,'b',add(hq,gr.off),Object.assign({g:.2,w:0},ko));S.e(gr.id,.5,'b',add(hq,gr.off),Object.assign({g:.2,w:0},ko));S.e(gr.id,.9,'b',add(hq,gr.off),Object.assign({g:1,w:P.wr||0},ko));}}
  // mouth meets the item
  const mt=free?g:null;if(free&&P.toss){const cp=add(B.mouthRef,[-.12,.0,0]),off=sub(cp,g);S.pp('item',0,{});S.pp('item',ub-.34,{});S.pp('item',ub-.2,{x:off[0]*.2,y:off[1]+.3,z:off[2]*.2});S.pp('item',ub,{x:off[0],y:off[1],z:off[2]});S.pp('item',ub+.02,{x:off[0],y:off[1],z:off[2]});
    S.e('mouth',ub-.3,'h',[0,0,0],{g:1});S.e('mouth',ub-.1,'h',[-.1,.05,0],{g:0});S.e('mouth',ub,'w',cp,{g:0});S.e('mouth',ub+.03,'w',cp,{g:1});S.e('mouth',ub+.14,'h',[0,0,0],{g:1});S.h(ub-.12,{pt:-.35,ex:.05});S.contact(ub,'mouth','item');}
  else if(free){S.e('mouth',ub-.2,'w',add(g,[0,.2,0]),{g:1});S.e('mouth',ub-.1,'w',add(g,[0,.14,0]),{g:P.sniff?1:0});S.e('mouth',ub-.02,'w',g,{g:0});S.e('mouth',ub+.02,'w',g,{g:1});S.e('mouth',ub+.12,'h',[0,0,0],{g:1});S.contact(ub,'mouth','item');if(P.sniff)S.wob('head','pt',.07,4,0,[ub-.2,ub-.04],.03);}
  else{S.e('mouth',.1,'h',[0,0,0],{g:1});S.e('mouth',ub-.1,'l',[0,0,0],{id:G[0].id,g:0});S.e('mouth',ub,'l',[0,0,0],{id:G[0].id,g:0});S.e('mouth',ub+.04,'l',[0,0,0],{id:G[0].id,g:1});S.e('mouth',ub+.14,'h',[0,0,0],{g:1});
    for(const gr of G)S.contact(ub,gr.id,'item',gr.off);S.contact(ub+.04,'mouth','item');}
  if(P.toss){const tu=P.toss;S.e('mouth',tu-.04,'h',[0,0,0],{g:1});}
  if(!free){S.att('item',ub+.04,'mouth');S.att('item',.93,G,{blend:.01});}else{S.att('item',ub+.03,'mouth');S.att('item',.94,'free',{blend:.01});S.pp('item',.945,{sc:0,x:0,y:0,z:0});}
  for(let i=0;i<=ch;i++)S.pp('item',ub+.06+i*.07,{sc:1-i/(ch+1)*.9-.1*(i>0?1:0)});S.pp('item',ub+.06+ch*.07+.04,{sc:0});S.pp('item',.93,{sc:0});S.pp('item',.985,{sc:1});
  S.h(0,{});S.h(ub-.08,{pt:P.dip||.25,ex:P.ext||.08});S.h(ub+.1,{pt:.1});S.h(.85,{});S.wob('head','jaw',.4,ch*1.5,0,[ub+.06,ub+.06+ch*.07],.03);S.wob('head','pt',.05,ch*1.5,.25,[ub+.06,ub+.06+ch*.07],.03);
  const gu=ub+.06+ch*.07+.04;S.h(gu,{ex:0});S.h(gu+.05,{ex:.14,pt:-.15});S.h(gu+.14,{});S.wob('root','sq',.05,1,0,[gu,gu+.2],.04);}
// ------------------------------------------------------------- carry while walking
function gCarry(S,P,B){const G=grips(B,P),ir=B.ir,mouth=P.m==='mouth',hq=P.hold||B.item.q;S._ko=P.ko||null;const used=G.map(g=>g.id);S.ph={a:0,i:0,f:1};
  S.prop('item','fruit',hq,ir);const ids=addGait(S,B,{D:P.D,nc:P.nc,duty:P.duty,lift:P.lift,ex:used});
  const bob=P.bob==null?.025:P.bob,nc=P.nc||B.gait.nc;S.wob('root','y',bob,nc*2,.25,[-1,2],.05);S.wob('root','p',P.pitch==null?.03:P.pitch,nc*2,0,[-1,2],.05);if(P.roll)S.wob('root','l',P.roll,nc,.25,[-1,2],.05);
  for(const gr of G){const ko=S._ko||{};if(mouth){S.e('mouth',0,'h',[0,0,0],{g:1});}else{S.e(gr.id,0,'b',add(hq,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,.5,'b',add(hq,gr.off),Object.assign({g:1,w:P.wr||0},ko));if(P.swing)S.wob(gr.id,'v',[0,P.swing,0],nc,0,[-1,2],.05);}}
  if(P.hy)S.h(0,{dy:P.hy,pt:P.hpt||0});if(P.hpt!=null&&!P.hy)S.h(0,{pt:P.hpt});
  if(P.hbob)S.wob('head','pt',P.hbob,nc*2,.1,[-1,2],.05);
  S.att('item',-.5+.51,G);// attached from the start
  for(const gr of G)S.contact(.3,gr.id,'item',gr.off);}
root.ACTGEN={res,grips,addGait,hop,ek,hold,side,reachOf,lsh,gGround,gBranch,gEat,gCarry};
})(typeof window!=='undefined'?window:globalThis);
