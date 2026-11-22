'use strict';
// Action generators, part 2 (A58): attacks, grapples, finishers, displays (befriend, intimidate, observe) and reactions (hit, stagger).
(function(root){
const K=ACTCORE,G=ACTGEN,add=K.add,sub=K.sub,mul=K.mul,len=K.len,nrm=K.nrm,TAU=K.TAU,clamp=K.clamp,side=G.side,reachOf=G.reachOf,grips=G.grips,ek=G.ek;
const kbOf=(tc,kb)=>{const d=Math.hypot(tc[0],tc[2])||1;return {x:tc[0]/d*kb,z:tc[2]/d*kb};};
const typeOf=(B,id)=>id==='mouth'?'mouth':B.limbById[id].kind;
// ---- a target reacts to a hit (flash, squash, knock back, then walks back)
function tgtHit(S,B,tc,ui,kb,o){o=o||{};const k=kbOf(tc,kb),ret=o.ret||.84;S.pp('tgt',0,{});S.pp('tgt',ui,{});S.pp('tgt',ui+.045,{x:k.x,z:k.z,pt:o.pt==null?.14:o.pt,sq:.7,fl:1});S.pp('tgt',ui+.17,{x:k.x*.96,z:k.z*.96,fl:.3,sq:0,pt:.05});S.pp('tgt',ret-.2,{x:k.x*.55,z:k.z*.55});S.pp('tgt',.97,{});}
// ---- strike with a limb, the head (bite / ram), a soft tail or a leg
function aStrike(S,P,B){const w=P.w,ui=P.ui||.36,ua=P.ua||.2,tc=P.tpos||B.tc,tr=B.trad,kb=P.kb==null?.3:P.kb,dep=P.depth==null?.62:P.depth,lun=P.lunge==null?.18:P.lunge,hp=[tc[0]-tr*dep+(P.hx||0),tc[1]+(P.dy||0),tc[2]+(P.dz||0)+(P.tpos?-.0:0)];
  if(P.tpos){const d=nrm([tc[0],0,tc[2]]);hp[0]=tc[0]-d[0]*tr*dep;hp[2]=tc[2]-d[2]*tr*dep;}
  S.prop('tgt','prey',tc,tr);S.ph={a:ua,i:ui,f:ui+.2};const tw=P.tw||0;
  if(P.hop){ACTGEN.hop(S,B,ui-.2,ui+.02,lun,P.hop);S.r(ua,{p:-.07,w:tw});S.r(ui,{p:.12});}else{S.r(ua*.5,{x:-.03,y:.02,p:-.04});S.r(ua,{x:-(P.back==null?.1:P.back),p:-.07,y:.03,w:tw});S.r(ui-.06,{x:-.02});S.r(ui,{x:lun,p:.09,y:-.02,w:-tw*.7});S.r(ui+.1,{x:lun*.75,p:.05,w:-tw*.4});S.r(Math.min(.92,ui+.36),{x:lun*.12});}
  const kind=w==='mouth'?'mouth':B.limbById[w].kind==='soft'?'soft':B.limbById[w].kind==='leg'?'leg':'arm';
  if(kind==='mouth'){const ram=!!P.ram,gw=ram?1:0;S.e('mouth',ua,'h',[-.14,.14,0],{g:gw});S.e('mouth',ui-.08,'h',[-.16,.16,0],{g:gw});S.e('mouth',ui-.02,'w',hp,{g:gw});S.e('mouth',ui+.02,'w',hp,{g:1});S.e('mouth',ui+.12,'w',add(hp,[.05,-.03,0]),{g:1});S.e('mouth',ui+.32,'h',[0,0,0],{g:1});
    S.h(ua,{pt:-.15});S.h(ui,{pt:.12});S.h(ui+.3,{});}
  else{const l=B.limbById[w],sl=l.sh,R=reachOf(B,w),s=side(B,w),path=P.path||'jab',gw=P.gw==null?.9:P.gw,gi=P.gi==null?.9:P.gi,ko=P.ko||{};
    const W={jab:add(sl,[-.05,.05,s*.12]),hook:add(sl,[.15*R,.1*R,s*.7*R]),over:add(sl,[0,.85*R,s*.05]),sweep:add(sl,[.2*R,-.1*R,s*.85*R]),up:add(sl,[.25*R,-.75*R,s*.1]),kick:add(sl,[-.25,.0,s*.1]),tail:add(sl,[-.4,.25,-s*.85]),kickb:add(sl,[.3,.1,s*.1])}[path];
    const M={hook:add(sl,[.45*R,.12*R,s*.6*R]),over:add(sl,[.25*R,.7*R,s*.05]),sweep:add(sl,[.45*R,0,s*.5*R]),kick:add(sl,[.3,.12,s*.1]),tail:add(sl,[-.5,.25,0]),kickb:add(sl,[0,.15,s*.1])}[path];
    const F={jab:[.22,-.04,0],over:[.12,-.2,0],up:[.1,.4,0],kick:[.2,.04,0],kickb:[-.2,.05,0]}[path],FB={hook:add(sl,[.55*R,0,-s*.35*R]),sweep:add(sl,[.5*R,.05,-s*.55*R]),tail:add(sl,[.1,.2,s*.95])}[path];
    const gk=(u,f,p,g,ar)=>S.e(w,u,f,p,Object.assign({g,ar:ar||0},ko));
    gk(ua*.55,'b',add(W,mul(sub(sl,W),.0)),gw);gk(ua,'b',W,gw);gk(ui-.09,'b',W,gw);if(M)gk(ui-.04,'b',M,gw);gk(ui,'w',hp,gi);
    if(F)gk(ui+.07,'w',add(hp,F),gi);else gk(ui+.07,'b',FB,gi);gk(ui+.15,F?'w':'b',F?add(hp,F):FB,gi);gk(Math.min(.9,ui+.32),'b',add(sl,[.12*R,-.3*R,s*.15*R]),.5);
    if(P.dbl){const u2=ui+.22;gk(ui+.12,'b',add(sl,[0,.03,s*.1]),gw);gk(u2,'w',hp,gi);gk(u2+.06,'w',add(hp,F||[.1,0,0]),gi);S.hit(u2,w);S.r(u2,{x:lun*.9,p:.08});S.fx.push({k:'burst',u:u2,at:hp});}
    if(kind==='leg'){S.r(ua,{x:-.12,p:-.1,y:.05});}}
  if(P.pinLegs){for(const id of P.pinLegs){const l=B.limbById[id],sd=side(B,id);S.e(id,ua,'b',add(l.sh,[.3,.15,sd*.05]),{g:.3});S.e(id,ui-.05,'w',add(tc,[-tr*.45,tr*.95,sd*tr*.45]),{g:.3});S.e(id,.8,'w',add(tc,[-tr*.45,tr*.95,sd*tr*.45]),{g:.3});S.e(id,.9,'b',add(l.sh,[.3,.15,sd*.05]),{g:.3});S.contact(ui,id,'tgt',[-tr*.45,tr*.95,sd*tr*.45]);}}
  S.hit(ui+(kind==='mouth'?.02:0),w,{});S.fx.push({k:'burst',u:ui,at:hp});tgtHit(S,B,tc,ui,kb,{});S.pp('tgt',ui+.045,{x:kbOf(tc,kb).x,z:kbOf(tc,kb).z,pt:.14,sq:.7,fl:1});}
// ---- grab and hold the target (grapple), then bite or crush
function holdSet(B,P,tr){const ids=P.o?[P.m,P.o]:[P.m];return ids.map((id,i)=>({id,off:id==='mouth'?[-tr*.7,.05,0]:ids.length>1?[-tr*.35,.05,(side(B,id)>0?1:-1)*tr*.82]:[-tr*.62,.1*tr,side(B,id)*.0]}));}
function aGrapple(S,P,B){const tc=P.tpos||B.tc,tr=B.trad,G=holdSet(B,P,tr),ug=P.ug||.3,uh=P.uh||.5,bites=P.bites||[.62,.76],ur=P.ur||.88,mouth0=P.m==='mouth',ua=ug-.14,lift=P.lift==null?1:P.lift,Hc=P.hc||add(B.mouthRef,[tr*.8,-.05+(lift?0:-.1),0]);
  S.prop('tgt','prey',tc,tr);S.ph={a:ua,i:ug,f:uh};S._ko=P.ko||null;const ko=S._ko||{};
  if(P.hop){ACTGEN.hop(S,B,ug-.22,ug-.02,P.lunge==null?.14:P.lunge,P.hop);S.r(ug,{p:.1});S.r(uh,{p:lift?-.05:.04});}else{S.r(ua,{x:-.08,p:-.05,y:.02});S.r(ug,{x:P.lunge==null?.14:P.lunge,p:.06});S.r(uh,{x:.02,p:lift?-.05:.04});S.r(ur,{x:0});}if(P.drag)S.r(ur,{x:-P.drag*.6});
  const hcw=lift?Hc:add(tc,[-.2,.0,0]);
  for(const gr of G){const l=B.limbById[gr.id];
    if(gr.id==='mouth'){const hp=add(tc,gr.off);S.e('mouth',ua,'h',[-.1,.1,0],{g:0});S.e('mouth',ug-.03,'w',hp,{g:0});S.e('mouth',ug+.03,'w',hp,{g:1});
      if(lift){S.e('mouth',uh,'h',[.0,.1,0],{g:1});S.e('mouth',ur,'h',[.02,.1,0],{g:1});S.e('mouth',ur+.03,'h',[0,0,0],{g:0});}else{S.e('mouth',uh,'w',add(hp,[-.08,0,0]),{g:1});S.e('mouth',ur,'w',add(hp,[-.08-(P.drag||0),0,0]),{g:1});S.e('mouth',ur+.03,'w',add(hp,[-.06,.04,0]),{g:0});}
      S.wob('head','pt',.1,P.shake||3,0,[uh,ur-.04]);if(lift)S.h(uh,{pt:-.25,ex:.1});S.h(ur,{pt:-.1});}
    else{const sl=l.sh,R=reachOf(B,gr.id),dir=nrm([tc[0]-sl[0],0,tc[2]-sl[2]]);S.e(gr.id,ua*.5,'b',add(add(sl,mul(dir,.55*R)),[0,.12,0]),Object.assign({g:0,w:0},ko));S.e(gr.id,ug-.05,'w',add(add(tc,gr.off),[-.06,.05,0]),Object.assign({g:0,w:0},ko));S.e(gr.id,ug,'w',add(tc,gr.off),Object.assign({g:0,w:0},ko));S.e(gr.id,ug+.05,'w',add(tc,gr.off),Object.assign({g:1,w:P.wr||0},ko));
      const tipHold=lift?add(Hc,gr.off):add(add(tc,gr.off),[-.04,-.02,0]);S.e(gr.id,uh,lift?'b':'w',tipHold,Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ur,lift?'b':'w',add(tipHold,lift?[0,0,0]:[-(P.drag||0),0,0]),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,ur+.05,lift?'b':'w',add(tipHold,[0,0,0]),Object.assign({g:0,w:0},ko));
      if(P.shakeArm)S.wob(gr.id,'v',P.shakeArm,P.shake||3,0,[uh,ur-.03]);}
    S.contact(ug+.025,gr.id,'tgt',gr.off);}
  if(!mouth0){bites.forEach((ub,i)=>{S.e('mouth',ub-.07,'h',[-.03,.04,0],{g:0});S.e('mouth',ub,'h',[.05,-.01,0],{g:1});S.e('mouth',ub+.05,'h',[0,0,0],{g:1});S.hit(ub,'mouth',{on:'held'});S.fx.push({k:'burst',u:ub,at:'mouth'});});S.h(uh-.05,{pt:.1});}
  else bites.forEach(ub=>{S.hit(ub,'mouth',{on:'held'});});
  S.att('tgt',ug+.05,G,{blend:.08});S.att('tgt',ur+.02,'free',{blend:.16});
  const k=kbOf(tc,.0);S.pp('tgt',0,{});S.pp('tgt',uh,{rl:.15});S.pp('tgt',ur,{rl:-.1,sq:.4});S.pp('tgt',ur+.12,{fl:0,sq:0});S.pp('tgt',.97,{});bites.forEach(ub=>{S.pp('tgt',ub,{fl:1,sq:.4});S.pp('tgt',ub+.05,{fl:.3});});S.wob('p:tgt','rl',.1,4,0,[uh,ur-.03]);S.fx.push({k:'burst',u:ug+.02,at:add(tc,gr0(G))});}
const gr0=G=>G[0].off;
// ---- finishers: throw, slam, crush, flame, pounce
function aFinish(S,P,B){const type=P.type,tc=P.tpos||B.tc,tr=B.trad;
  if(type==='flame')return flame(S,P,B);if(type==='pounce')return pounce(S,P,B);
  const G=holdSet(B,P,tr),ug=P.ug||.26,ul=P.ul||.42,ur=P.ur||.6,mouth0=P.m==='mouth',ua=ug-.13,Hc=P.hc||add(B.mouthRef,[tr*.9,.1,0]),ko=P.ko||{};
  S.prop('tgt','prey',tc,tr);S.ph={a:ua,i:ur,f:ur+.15};S._ko=P.ko||null;
  const lun=P.lunge==null?.14:P.lunge;S.r(ua,{x:-.1,p:-.06,y:.02});S.r(ug,{x:lun,p:.06});
  for(const gr of G){const l=B.limbById[gr.id];
    if(gr.id==='mouth'){const hp=add(tc,gr.off);S.e('mouth',ua,'h',[-.1,.1,0],{g:0});S.e('mouth',ug-.03,'w',hp,{g:0});S.e('mouth',ug+.03,'w',hp,{g:1});}
    else{const sl=l.sh,R=reachOf(B,gr.id),dir=nrm([tc[0]-sl[0],0,tc[2]-sl[2]]);S.e(gr.id,ua*.5,'b',add(add(sl,mul(dir,.55*R)),[0,.12,0]),Object.assign({g:0,w:0},ko));S.e(gr.id,ug-.05,'w',add(add(tc,gr.off),[-.06,.05,0]),Object.assign({g:0,w:0},ko));S.e(gr.id,ug,'w',add(tc,gr.off),Object.assign({g:0,w:0},ko));S.e(gr.id,ug+.05,'w',add(tc,gr.off),Object.assign({g:1,w:P.wr||0},ko));}
    S.contact(ug+.025,gr.id,'tgt',gr.off);}
  const kid=(gr,u,f,p,o)=>{if(gr.id==='mouth')return;S.e(gr.id,u,f,add(p,gr.off),Object.assign({g:1,w:P.wr||0},ko,o||{}));};
  if(type==='throw'||type==='toss'){const sl0=B.limbById[G[0].id]&&B.limbById[G[0].id].sh||B.head.N,R=G[0].id==='mouth'?1:reachOf(B,G[0].id),s=side(B,G[0].id);
    const backP=add(sl0,[-.25*R+.1,.4*R,s*.65*R]),fwdP=add(sl0,[.7*R,.45*R,-s*.15*R]);
    for(const gr of G){if(gr.id==='mouth'){S.e('mouth',ul,'h',[-.15,.35,s*.0],{g:1});S.e('mouth',ur-.04,'h',[-.2,.45,0],{g:1});S.e('mouth',ur,'h',[.3,.1,0],{g:1});S.e('mouth',ur+.04,'h',[.35,.05,0],{g:0});S.e('mouth',ur+.2,'h',[0,0,0],{g:0});}
      else{kid(gr,ul,'b',backP);kid(gr,ur-.04,'b',backP);kid(gr,ur,'b',fwdP);kid(gr,ur+.05,'b',add(fwdP,[.15*R,-.1*R,0]),{g:0,w:0});}}
    S.r(ul,{x:-.05,w:-.5,p:-.08,l:s*.1,y:.01});S.r(ur-.04,{x:-.05,w:-.55});S.r(ur,{x:.12,w:.35,p:.1});S.r(ur+.12,{x:.05,w:.1});
    if(mouth0)S.h(ul,{pt:-.4,ex:.1});S.h(ur,{pt:.25,ex:.2});
    S.att('tgt',ug+.05,G,{blend:.08});S.att('tgt',ur+.01,'free',{blend:.04});
    const d=nrm([tc[0],0,tc[2]]),dist=P.fly||1.5;S.pp('tgt',0,{});S.pp('tgt',ur,{x:-1.0,y:.9,pt:0});S.pp('tgt',ur+.07,{x:-.5,y:1.15,pt:.5,rl:.7});S.pp('tgt',ur+.14,{x:.2,y:.9,pt:1,rl:1.4});S.pp('tgt',ur+.22,{x:dist*.9,y:.1,pt:1.6,rl:2.2,sq:.4,fl:1});S.pp('tgt',ur+.27,{x:dist,y:0,pt:1.5,rl:2.4,sq:0,fl:.5});S.pp('tgt',ur+.4,{x:dist,y:0,pt:.6,rl:.4,fl:0});S.pp('tgt',.9,{x:dist*.35,pt:0,rl:0});S.pp('tgt',.98,{});
    S.hit(ur+.22,'tgt',{landing:true});S.fx.push({k:'burst',u:ur+.22,at:add(tc,[dist*.9,-tr*.5,0])});}
  else if(type==='slam'){const sl0=B.limbById[G[0].id]&&B.limbById[G[0].id].sh,R=reachOf(B,G[0].id),us=P.us||.64;
    for(const gr of G){if(gr.id==='mouth'){S.e('mouth',ul,'h',[-.1,.4,0],{g:1});S.e('mouth',us-.05,'h',[-.12,.5,0],{g:1});S.e('mouth',us,'w',add(tc,gr.off),{g:1});S.e('mouth',us+.04,'w',add(tc,gr.off),{g:0});S.e('mouth',us+.2,'h',[0,0,0],{g:0});}
      else{kid(gr,ul,'b',add(sl0,[.15*R,.95*R,0]));kid(gr,us-.05,'b',add(sl0,[.1*R,1*R,0]));S.e(gr.id,us,'w',add(tc,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,us+.05,'w',add(tc,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,us+.07,'w',add(tc,gr.off),Object.assign({g:0,w:0},ko));}}
    S.r(ul,{x:-.06,p:-.12,y:.04});S.r(us-.05,{x:-.08,p:-.14,y:.05});S.r(us,{x:.12,p:.12,y:-.05});S.r(us+.12,{x:.05,p:.04});
    S.att('tgt',ug+.05,G,{blend:.08});S.att('tgt',us+.02,'free',{blend:.02});S.ph={a:ua,i:us,f:us+.15};
    S.pp('tgt',0,{});S.pp('tgt',us,{});S.pp('tgt',us+.03,{sq:.9,fl:1});S.pp('tgt',us+.12,{sq:.4,fl:.5});S.pp('tgt',us+.3,{sq:0,fl:0});S.pp('tgt',.97,{});
    S.hit(us,'tgt',{ground:true});S.fx.push({k:'burst',u:us,at:add(tc,[0,-tr*.6,0])});}
  else if(type==='crush'){const uk=P.uk||.56;
    for(const gr of G){if(gr.id==='mouth'){S.e('mouth',ul,'w',add(tc,gr.off),{g:1});S.e('mouth',uk+.12,'w',add(tc,gr.off),{g:1});S.e('mouth',uk+.15,'w',add(tc,add(gr.off,[0,0,0])),{g:0});}
      else{const tight=add(mul(gr.off,.55),[0,0,0]);S.e(gr.id,ul,'w',add(tc,gr.off),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,uk,'w',add(tc,tight),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,uk+.12,'w',add(tc,tight),Object.assign({g:1,w:P.wr||0},ko));S.e(gr.id,uk+.2,'w',add(tc,gr.off),Object.assign({g:0,w:0},ko));}}
    S.r(ul,{y:-.03,p:.05});S.r(uk,{y:-.06,p:.08,x:.06});S.r(uk+.14,{y:-.02});S.ph={a:ua,i:uk,f:uk+.14};
    S.wob('root','sq',.05,6,0,[ul,uk+.1],.04);S.pp('tgt',0,{});S.pp('tgt',ul,{});S.pp('tgt',uk,{sq:.75,fl:.6});S.pp('tgt',uk+.12,{sq:.9,fl:1});S.pp('tgt',uk+.3,{sq:.2,fl:.2});S.pp('tgt',.97,{});S.wob('p:tgt','x',.015,10,0,[ul,uk+.1],.03);
    S.att('tgt',ug+.05,G,{blend:.08});S.att('tgt',uk+.22,'free',{blend:.1});S.hit(uk+.1,G[0].id,{on:'held'});S.fx.push({k:'burst',u:uk+.1,at:tc});}}
function flame(S,P,B){const tc=P.tpos||B.tc,tr=B.trad,a=P.a||.28,b=P.b||.72,im=(a+b)/2;S.prop('tgt','prey',tc,tr);S.ph={a:a-.12,i:im,f:b};
  const mo=B.mouthRef,d=sub(tc,mo),pitch=Math.atan2(-d[1],Math.hypot(d[0],d[2])),yaw=Math.atan2(-d[2],d[0]);
  S.r(a-.12,{x:-.1,p:-.1,y:.04});S.r(a,{x:-.04,p:-.08,sq:.08});S.r(im,{x:-.02,p:-.04,sq:.04});S.r(b,{x:.0});S.r(b+.1,{});
  S.h(a-.12,{pt:-.3,ex:-.15});S.h(a,{pt:pitch,ex:-.1,yw:yaw,jaw:.7});S.h(b,{pt:pitch,yw:yaw,jaw:.7,ex:-.1});S.h(b+.1,{});S.wob('head','jaw',.15,6,0,[a,b]);
  for(const l of B.limbs)if(l.grp==='A'&&l.id!=='x'&&P.arms!==false){const s=side(B,l.id);S.e(l.id,a-.06,'b',add(l.sh,[.0,.2,s*.6]),{g:.9});S.e(l.id,b,'b',add(l.sh,[.0,.2,s*.6]),{g:.9});}
  S.fx.push({k:'flame',a,b,range:P.range||2.5*Math.max(.5,B.view.h/2.45)});S.hit(im,'flame',{range:P.range||2.5*Math.max(.5,B.view.h/2.45)});
  S.pp('tgt',0,{});S.pp('tgt',a+.1,{});S.pp('tgt',a+.2,{fl:1,sq:.15,x:.06});S.pp('tgt',b,{fl:.8,sq:.1,x:.12,pt:.2});S.pp('tgt',b+.14,{fl:.2,x:.1});S.pp('tgt',.94,{x:.03});S.pp('tgt',.99,{});S.wob('p:tgt','z',.025,8,0,[a+.1,b]);}
function pounce(S,P,B){const tc=P.tpos||B.tc,tr=B.trad,u0=P.u0||.22,u1=P.u1||.42,um=(u0+u1)/2,uh=P.uh||.44,dx=P.dx||.55,h=P.h||.5,w=P.w,hp=[tc[0]-tr*.55,tc[1]+tr*.35,tc[2]];S.prop('tgt','prey',tc,tr);S.ph={a:u0,i:u1,f:u1+.18};
  S.r(u0-.08,{y:-.1,p:-.1,x:-.06});S.r(u0,{y:-.05,p:-.05});S.r(um,{x:dx*.55,y:h,p:.05});S.r(u1,{x:dx,y:0,p:.14});S.r(u1+.06,{x:dx,y:-.05,p:.08});S.r(u1+.2,{x:dx});S.r(.7,{x:dx*.6});S.r(.85,{x:0,y:-.04});
  for(const l of B.limbs)if(l.kind==='leg'&&(l.grp==='R'||!B.limbs.some(q=>q.kind==='leg'&&q.grp==='R'))){const r=l.rest,t=S.tr[l.id];t.add({u:u0-.08,f:'w',p:[r[0],0,r[2]]});t.add({u:u0,f:'w',p:[r[0],0,r[2]]});t.add({u:um,f:'b',p:[r[0]+.1,.22+(l.sh[1]-.62),r[2]]});t.add({u:u1,f:'w',p:[r[0]+dx,0,r[2]]});t.add({u:.62,f:'w',p:[r[0]+dx,0,r[2]]});t.add({u:.7,f:'w',p:[r[0]+dx*.6,0,r[2]],ar:.1});t.add({u:.78,f:'w',p:[r[0]+dx*.6,0,r[2]]});t.add({u:.86,f:'w',p:[r[0],0,r[2]],ar:.1});}
  for(const l of B.limbs)if(l.kind==='leg'&&l.grp==='F'){const r=l.rest,t=S.tr[l.id];t.add({u:u0-.08,f:'w',p:[r[0],0,r[2]]});t.add({u:u0,f:'w',p:[r[0],0,r[2]]});t.add({u:um,f:'b',p:[r[0]+.2,.28+(l.sh[1]-.62),r[2]]});t.add({u:u1,f:'w',p:[r[0]+dx,0,r[2]]});t.add({u:.62,f:'w',p:[r[0]+dx,0,r[2]]});t.add({u:.7,f:'w',p:[r[0]+dx*.6,0,r[2]],ar:.1});t.add({u:.78,f:'w',p:[r[0]+dx*.6,0,r[2]]});t.add({u:.86,f:'w',p:[r[0],0,r[2]],ar:.1});}
  if(w==='mouth'){S.e('mouth',u0,'h',[-.1,.1,0],{g:0});S.e('mouth',u1-.04,'w',hp,{g:0});S.e('mouth',u1+.01,'w',hp,{g:1});S.e('mouth',u1+.14,'w',add(hp,[0,-.05,0]),{g:1});S.e('mouth',.66,'h',[0,0,0],{g:1});}
  else{const l=B.limbById[w],s=side(B,w),R=reachOf(B,w);S.e(w,u0,'b',add(l.sh,[-.1,.1,s*.1]),{g:.9});S.e(w,um,'b',add(l.sh,[.4*R,.3*R,s*.1]),{g:0});S.e(w,u1,'w',hp,{g:.9});S.e(w,u1+.14,'w',add(hp,[0,-.05,0]),{g:.9});S.e(w,.66,'b',add(l.sh,[.1*R,-.3*R,s*.15*R]),{g:.5});}
  S.hit(u1,w,{});S.fx.push({k:'burst',u:u1,at:hp});S.pp('tgt',0,{});S.pp('tgt',u1,{});S.pp('tgt',u1+.04,{sq:.65,fl:1,pt:.1});S.pp('tgt',u1+.2,{sq:.3,fl:.3,x:.1});S.pp('tgt',.78,{x:.04});S.pp('tgt',.95,{});}
// ---- friend / target reactions for the display rows
function friend(S,B,r){const f=B.fr;S.prop('fr','friend',f.c,f.r);const u0=r.u0==null?.5:r.u0,mode=r.mode||'relax';
  if(mode==='relax'){S.pp('fr',0,{x:.14,rx:0,pt:-.12});S.pp('fr',u0,{x:.14,rx:0,pt:-.12});S.pp('fr',u0+.15,{x:-.12,rx:1,pt:.05});S.pp('fr',.93,{x:-.12,rx:1,pt:.05});S.pp('fr',.99,{x:.14,rx:0,pt:-.12});S.wob('p:fr','x',.012,7,0,[.04,u0],.04);
    if(r.mir){const m=r.mir;S.wob('p:fr',m.comp||'y',m.amp||.05,m.cyc,m.ph||0,[u0+.16,.92],.05);S.wob('p:fr','pt',.12,m.cyc,m.ph||0,[u0+.16,.92],.05);}
    S.fx.push({k:'hearts',a:u0+.12,b:.93});}
  else if(mode==='flee'){S.pp('fr',0,{x:0,rx:0});S.pp('fr',r.u0,{x:0,rx:0});S.pp('fr',r.u0+.1,{x:.45,rx:-1,sq:.4,pt:-.3,fl:.0});S.pp('fr',.85,{x:.45,rx:-1,pt:-.2});S.pp('fr',.98,{x:0,rx:0});S.wob('p:fr','x',.02,9,0,[r.u0+.1,.85]);}
  else if(mode==='idle'){S.pp('fr',0,{});S.wob('p:fr','pt',.06,1,0,[.05,.95]);S.wob('p:fr','y',.01,2,0,[.05,.95]);}}
// ---- layered displays: sing, dance, charm, pose, intimidate, observe
const REAR=(S,B,u0,u1,amt)=>{const ua=u0,pk=(u0+u1)/2;S.r(ua-.08,{y:-.03,p:.05});S.r(ua+.1,{p:-amt,y:.06,x:-.06});S.r(u1-.1,{p:-amt,y:.06,x:-.06});S.r(u1+.06,{});
  for(const l of B.limbs)if(l.kind==='leg'&&l.grp==='F'){const t=S.tr[l.id],r=l.rest,s=side(B,l.id);t.add({u:ua-.08,f:'w',p:[r[0],0,r[2]]});t.add({u:ua+.05,f:'w',p:[r[0],0,r[2]],ar:.05});t.add({u:ua+.16,f:'b',p:[l.sh[0]+.25,l.sh[1]-.18,l.sh[2]+s*.05]});t.add({u:u1-.1,f:'b',p:[l.sh[0]+.25,l.sh[1]-.18,l.sh[2]+s*.05]});t.add({u:u1+.04,f:'w',p:[r[0],0,r[2]],ar:.05});}};
const LIMB_BASE={up:(l,R,s)=>[.15*R,.85*R,s*.1*R],out:(l,R,s)=>[.1*R,.35*R,s*.85*R],fwd:(l,R,s)=>[.8*R,.2*R,s*.1],wide:(l,R,s)=>[.1*R,.55*R,s*.8*R],down:(l,R,s)=>[.2*R,-.6*R,s*.3*R],cross:(l,R,s)=>[.55*R,.1*R,-s*.2*R],chest:(l,R,s)=>[.5*R,.05*R,s*.05],hug:(l,R,s)=>[.45*R,-.1*R,-s*.3*R]};
function gLayers(S,P,B){S.ph=P.ph||{a:.2,i:.45,f:.7};friend(S,B,P.fr||{u0:.5,mode:'idle'});if(P.fr&&P.fr.mode==='flee')S.prop('fr','friend',B.fr.c,B.fr.r);
  for(const L of P.L){const w=L.w||P.win||[.1,.9],f=L.fade==null?.08:L.fade;
    switch(L.k){
    case 'head':S.wob('head',L.c,L.amp,L.cyc,L.ph||0,w,f);break;
    case 'headkey':S.h(L.u,L.o);break;
    case 'root':S.wob('root',L.c,L.amp,L.cyc,L.ph||0,w,f);break;
    case 'rootkey':S.r(L.u,L.o);break;
    case 'limbs':{for(const id of L.ids){const l=B.limbById[id];if(!l)continue;const R=reachOf(B,id),s=side(B,id),base=L.base?LIMB_BASE[L.base](l,R,s):null,ko=L.ko||{};
        if(base){const p=add(l.sh,base),ph=L.alt&&s<0?.5:0;S.e(id,w[0]-.02,'b',l.rest&&!l.sup?l.rest:p,Object.assign({g:L.g==null?.4:L.g},ko));S.e(id,w[0]+.1,'b',p,Object.assign({g:L.g==null?.4:L.g},ko));S.e(id,w[1]-.08,'b',p,Object.assign({g:L.g==null?.4:L.g},ko));S.e(id,w[1]+.05,'b',l.rest&&!l.sup?l.rest:p,Object.assign({g:.3},ko));}
        if(L.amp){const sgn=L.alt&&s<0?-1:1;S.wob(id,'v',L.amp.map(a=>a*sgn*(L.mirror&&s<0?-1:1)),L.cyc,(L.ph||0)+(L.alt&&s<0?.5:0),w,f);}}break;}
    case 'spread':{for(const id of L.ids){const l=B.limbById[id];if(!l)continue;const R=reachOf(B,id),s=side(B,id),p=add(l.sh,LIMB_BASE[L.base||'wide'](l,R,s));S.e(id,w[0],'b',l.rest,{g:.2});S.e(id,w[0]+.12,'b',p,{g:0});S.e(id,w[1]-.05,'b',p,{g:0});S.e(id,w[1]+.07,'b',l.rest,{g:.3});}break;}
    case 'rear':REAR(S,B,w[0],w[1],L.amt);break;
    case 'steps':{const n=L.n||4,span=(w[1]-w[0])/n;for(const id of L.ids){const l=B.limbById[id];if(!l)continue;const r=l.rest,t=S.tr[id],ph=(L.alt&&(l.side<0))?.5:0;t.add({u:0,f:'w',p:[r[0],r[1]||0,r[2]]});for(let i=0;i<n;i++){const u0=w[0]+(i+ph)*span;if(u0+span*.6>w[1])break;t.add({u:u0,f:'w',p:[r[0],r[1]||0,r[2]]});t.add({u:u0+span*.18,f:'w',p:[r[0],r[1]||0,r[2]],ar:L.h||.1});t.add({u:u0+span*.5,f:'w',p:[r[0],r[1]||0,r[2]]});}}}break;
    case 'hop':{const n=L.n||2,span=(w[1]-w[0])/n;for(let i=0;i<n;i++){const a=w[0]+i*span;ACTGEN.hop(S,B,a+span*.15,a+span*.75,0,L.h||.2);}}break;
    case 'tint':S.wob('root','tn',L.amp||.5,L.cyc,L.ph||0,w,f);S.r(w[0]-.05,{tn:0});break;
    case 'fx':S.fx.push(Object.assign({},L.fx));break;
    case 'item':{const hq=L.at||B.item.q;S.prop('item','fruit',hq,B.ir);for(const id of L.ids){if(id==='mouth'){S.e('mouth',w[0],'h',[0,0,0],{g:1});S.e('mouth',w[0]+.12,'b',L.at,{g:1});S.e('mouth',w[1],'b',L.at,{g:1});S.e('mouth',w[1]+.1,'h',[0,0,0],{g:1});continue;}S.e(id,w[0],'b',B.limbById[id].rest||B.limbById[id].sh,{g:.9});S.e(id,w[0]+.12,'b',L.at,{g:.9});S.e(id,w[1],'b',L.at,{g:.9});S.e(id,w[1]+.1,'b',B.limbById[id].rest||B.limbById[id].sh,{g:.3});}
      S.att('item',w[0]+.02,L.ids.map(id=>({id,off:[0,0,0]})));S.att('item',w[1]+.04,'free',{blend:.06});S.pp('item',0,{sc:0});S.pp('item',w[0]-.05,{sc:0});S.pp('item',w[0]+.02,{sc:1});S.pp('item',w[1]+.02,{sc:1});S.pp('item',w[1]+.09,{sc:0});S.pp('item',.99,{sc:0});}break;
    case 'mouth':{S.e('mouth',L.u,L.f||'h',L.p||[0,0,0],{g:L.g==null?1:L.g});break;}
    case 'limbkey':S.e(L.id,L.u,L.f||'b',L.p,L.o||{});break;
    }}
  S.react=P.fr&&P.fr.mode==='relax'?{u0:P.fr.u0==null?.5:P.fr.u0}:null;}
// ---- take a hit: the target (an attacker dummy) lunges and strikes; the creature flinches
function gHit(S,P,B){const tc=B.tc,tr=B.trad,ui=P.ui||.3,ua=ui-.12,hb=B.hb,bc=B.c,kb=P.kb==null?.38:P.kb,ax=Math.max(tr+hb*.5+.1,.8);S.prop('tgt','prey',tc,tr);S.ph={a:ua,i:ui,f:ui+.22};
  const dx=-(tc[0]-(bc[0]+hb*.82+tr));S.pp('tgt',0,{});S.pp('tgt',ua,{x:.08,pt:-.12});S.pp('tgt',ui,{x:dx,pt:.16});S.pp('tgt',ui+.06,{x:dx+.06,pt:.1});S.pp('tgt',ui+.3,{x:dx*.6});S.pp('tgt',.8,{x:.0});S.pp('tgt',.97,{});
  S.hit(ui,'self',{by:'tgt',reach:hb});S.fx.push({k:'burst',u:ui,at:add(bc,[hb*.85,.1,0])});
  const sty=P.style||'back';const k=kb;
  S.r(ui-.02,{});
  if(sty==='back'){S.r(ui+.04,{x:-k,p:-.16,y:.0,l:.05,sq:-.08});S.r(ui+.2,{x:-k*.6,p:-.06});S.r(.78,{x:-k*.1});S.h(ui+.03,{pt:-.35,ex:-.2,jaw:.7});S.h(ui+.3,{pt:-.08});}
  else if(sty==='duck'){S.r(ui+.03,{x:-.1,y:-.14,p:.15,sq:-.1});S.r(ui+.22,{x:-.06,y:-.1,p:.1});S.r(.78,{});S.h(ui+.03,{pt:.45,ex:-.3,jaw:.4});S.h(ui+.3,{pt:.3});}
  else if(sty==='spin'){S.r(ui+.04,{x:-k*.6,w:.5,l:.12,p:-.08,sq:-.06});S.r(ui+.2,{x:-k*.3,w:.25});S.r(.78,{w:.05});S.h(ui+.03,{yw:.6,pt:-.2,jaw:.5});S.h(ui+.3,{yw:.2});}
  else{S.r(ui+.04,{x:-.1,y:-.1,p:.12,sq:-.15});S.r(ui+.2,{x:-.06,y:-.07,p:.1,sq:-.12});S.r(.78,{sq:-.03});S.h(ui+.03,{pt:.5,ex:-.4,jaw:.2});S.h(ui+.3,{pt:.4});}
  S.r(ui+.01,{tn:1});S.r(ui+.2,{tn:.25});S.r(ui+.34,{tn:0});S.r(ui,{tn:.6});
  // limbs pull in
  for(const l of B.limbs)if((l.kind==='arm'||l.kind==='soft')&&!l.sup&&l.id!=='tail'||P.pullAll&&l.kind==='soft'&&l.sup){const R=reachOf(B,l.id),s=side(B,l.id);if(l.sup)continue;const p=add(l.sh,LIMB_BASE.hug(l,R,s));S.e(l.id,ui-.02,'b',l.rest||l.sh,{g:.3});S.e(l.id,ui+.06,'b',p,{g:.9});S.e(l.id,ui+.26,'b',p,{g:.7});S.e(l.id,.8,'b',l.rest||l.sh,{g:.3});}
  S.wob('p:tgt','pt',.0,1,0,[.0,.0]);}
// ---- stagger / knockback: pushed back, steps back, recovers
function gStagger(S,P,B){const tc=B.tc,tr=B.trad,ui=P.ui||.22,hb=B.hb,k=P.kb==null?.55:P.kb,bc=B.c;S.prop('tgt','prey',tc,tr);S.ph={a:ui-.1,i:ui,f:ui+.25};const dx=-(tc[0]-(bc[0]+hb*.82+tr));
  S.pp('tgt',0,{});S.pp('tgt',ui-.1,{x:.06});S.pp('tgt',ui,{x:dx,pt:.2});S.pp('tgt',ui+.08,{x:dx+.1,pt:.1});S.pp('tgt',ui+.34,{x:dx*.5});S.pp('tgt',.8,{});S.pp('tgt',.97,{});S.hit(ui,'self',{by:'tgt',reach:hb});S.fx.push({k:'burst',u:ui,at:add(bc,[hb*.85,.1,0])});
  const legs=B.limbs.filter(l=>l.kind==='leg'||l.sup),sty=P.style||'steps';
  S.r(ui,{});S.r(ui+.06,{x:-k*.7,p:-.2,y:.03,sq:-.1,tn:.8,w:(P.yw||0)*.6});S.r(ui+.16,{x:-k*.9,p:-.12,l:.08+(P.roll||0),w:P.yw||0});S.r(ui+.34,{x:-k,p:-.04,y:-.03-(P.dip||0),w:(P.yw||0)*.5});S.r(ui+.5,{x:-k*.9,p:.05});S.r(.8,{x:-k*.15});S.r(.9,{x:-.0});S.r(ui+.2,{tn:.2});S.r(ui+.34,{tn:0});
  S.h(ui+.04,{pt:-.4,ex:-.2,jaw:.6});S.h(ui+.3,{pt:-.1});S.h(.7,{});
  legs.forEach((l,i)=>{const t=S.tr[l.id],r=l.rest,y=r[1]||0,order=(i%2)*.06+(l.grp==='R'?.07:0),a=ui+.1+order,dx1=-k*.95;t.add({u:0,f:'w',p:[r[0],y,r[2]]});t.add({u:a,f:'w',p:[r[0],y,r[2]]});t.add({u:a+.1,f:'w',p:[r[0]+dx1,y,r[2]],ar:.1});t.add({u:.64+order,f:'w',p:[r[0]+dx1,y,r[2]]});t.add({u:.74+order,f:'w',p:[r[0],y,r[2]],ar:.1});});
  for(const l of B.limbs)if((l.kind==='arm'||l.kind==='soft')&&!l.sup&&l.id!=='tail'){const R=reachOf(B,l.id),s=side(B,l.id),p=add(l.sh,LIMB_BASE.out(l,R,s));S.e(l.id,ui,'b',l.rest||l.sh,{g:.3});S.e(l.id,ui+.1,'b',p,{g:0});S.e(l.id,ui+.4,'b',p,{g:.2});S.e(l.id,.8,'b',l.rest||l.sh,{g:.3});}}
// ---- hit the branch so the fruit falls, then catch it
function gShake(S,P,B){const br=B.item.br,ir=B.ir,w=P.w,ua=P.ua||.16,uc=P.uc||.32,uk=P.uk||.54,cm=P.c==='mouth',cp=cm?add(B.mouthRef,[P.cdx==null?.0:P.cdx,.0,0]):(P.cp||B.item.q),ko=P.ko||{};S.prop('item','fruit',br,ir);S.prop('branch','branch',br,0);S.ph={a:ua,i:uc,f:uk};
  const off=sub(cp,br);S.pp('item',0,{});S.pp('item',uc,{});S.pp('item',uc+.04,{y:.03});S.pp('item',uc+.12,{x:off[0]*.5,y:off[1]*.35+.1,z:off[2]*.5});S.pp('item',uk,{x:off[0],y:off[1],z:off[2]});S.pp('item',uk+.04,{x:off[0],y:off[1],z:off[2]});
  S.pp('item',.9,{x:off[0],y:off[1],z:off[2],sc:1});S.pp('item',.93,{x:off[0],y:off[1],z:off[2],sc:0});S.pp('item',.95,{sc:0});S.pp('item',.99,{sc:1});
  S.r(ua,{p:-.08,y:.03});S.r(uc,{p:-.16,y:.05,x:.05});S.r(uk,{p:-.04});
  const hit=add(br,[-.14,-.12,0]);
  if(w==='mouth'){S.e('mouth',ua,'h',[-.1,.15,0],{g:1});S.e('mouth',uc-.02,'w',hit,{g:1});S.e('mouth',uc+.03,'w',add(hit,[.04,.02,0]),{g:1});S.e('mouth',uc+.14,'h',[0,.05,0],{g:1});}
  else{const l=B.limbById[w],sl=l.sh,R=reachOf(B,w),s=side(B,w);S.e(w,ua*.5,'b',add(sl,[.3*R,.2*R,s*.3*R]),Object.assign({g:.8},ko));S.e(w,ua,'b',add(sl,[.25*R,.4*R,s*.5*R]),Object.assign({g:.8},ko));S.e(w,uc,'w',hit,Object.assign({g:.8},ko));S.e(w,uc+.06,'w',add(hit,[.1,.06,s*-.05]),Object.assign({g:.8},ko));S.e(w,uc+.2,'b',add(sl,[.3*R,.1*R,s*.4*R]),Object.assign({g:.4},ko));}
  S.contact(uc,w,'item',sub(hit,br));
  // catcher
  if(cm){S.e('mouth',uk-.18,'h',[.0,.12,0],{g:0});S.e('mouth',uk-.02,'b',cp,{g:0});S.e('mouth',uk+.03,'b',cp,{g:1});S.e('mouth',uk+.12,'h',[0,0,0],{g:1});S.h(uk-.1,{pt:-.25});S.h(uk+.2,{});}
  else{const id=P.c,l=B.limbById[id],R=reachOf(B,id);S.e(id,uk-.2,'b',add(l.sh,[.3*R,.2*R,0]),Object.assign({g:0},ko));S.e(id,uk-.02,'b',cp,Object.assign({g:0},ko));S.e(id,uk+.03,'b',cp,Object.assign({g:1,w:P.wr||0},ko));S.e(id,uk+.12,'b',cp,Object.assign({g:1,w:P.wr||0},ko));S.e(id,.86,'b',cp,Object.assign({g:1,w:P.wr||0},ko));S.e(id,.9,'b',l.rest||l.sh,Object.assign({g:.3,w:0},ko));}
  S.att('item',uk+.03,cm?'mouth':[{id:P.c,off:[0,0,0]}],{blend:.04});S.att('item',.945,'free',{blend:.01});
  S.contact(uk+.03,cm?'mouth':P.c,'item');
  S.pp('branch',0,{});S.pp('branch',uc,{rl:0});S.pp('branch',uc+.03,{rl:.14});S.pp('branch',uc+.12,{rl:-.11});S.pp('branch',uc+.22,{rl:.07});S.pp('branch',uc+.34,{rl:-.03});S.pp('branch',uc+.46,{rl:0});
  S.fx.push({k:'burst',u:uc,at:hit});}
root.ACTGEN2={aStrike,aGrapple,aFinish,gLayers,gHit,gStagger,friend,LIMB_BASE,REAR};
Object.assign(root.ACTGEN,{aStrike,aGrapple,aFinish,gLayers,gHit,gStagger,gShake});
})(typeof window!=='undefined'?window:globalThis);
