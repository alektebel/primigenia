'use strict';
// Bodies for the action lab (A58). Coordinates: body frame, +x forward, +y up, +z the creature's right (towards the camera). Rest pose = standing, root offset 0.
(function(root){
const K=ACTCORE,add=K.add,sub=K.sub,mul=K.mul;
const mir=(l,z)=>Object.assign({},l,{sh:[l.sh[0],l.sh[1],-l.sh[2]],rest:l.rest?[l.rest[0],l.rest[1],-l.rest[2]]:l.rest,pole:l.pole?[l.pole[0],l.pole[1],-l.pole[2]]:l.pole,side:-1,id:z});
function pair(idN,idF,l){const n=Object.assign({side:1,id:idN},l);return [n,mir(n,idF)];}
const leg=(o)=>Object.assign({kind:'leg',rad:.07},o),arm=(o)=>Object.assign({kind:'arm',rad:.06},o),soft=(o)=>Object.assign({kind:'soft',rad:.06,stretch:1.5},o);
// ------------------------------------------------------------------ starter B family
function starterB(variant){
  const arms=variant==='grasper'?pair('An','Af',arm({sh:[.5,.93,.4],a:.5,b:.5,pole:[0,.2,1],rest:[.7,.5,.5],type:'hand',rad:.055,grp:'A',g0:.4})):variant==='smasher'?pair('An','Af',arm({sh:[.5,.93,.4],a:.46,b:.46,pole:[0,.2,1],rest:[.66,.5,.52],type:'club',rad:.09,grp:'A',g0:.5})):[];
  const B={name:variant==='grasper'?'starter B + arm_grasper (hands)':variant==='smasher'?'starter B + arm_smasher (club arms)':'starter B (no arms)',key:variant==='grasper'?'sb-grasper':variant==='smasher'?'sb-smasher':'sb',cls:variant==='grasper'?'hand':variant==='smasher'?'club':'mouth',
    color:'#6fa89a',accent:'#e0b35e',belly:'#a8c9b0',flash:'#ffe08a',c:[0,.78,0],
    blobs:[{p:[0,.8,0],r:[.74,.44,.47]},{p:[.05,.64,0],r:[.55,.3,.4],m:'belly'},{p:[-.5,.84,0],r:[.4,.4,.42]},{p:[-.05,1.17,0],r:[.46,.07,.11],m:'accent'}],
    head:{c:[1,.92,0],r:[.34,.29,.29],N:[.62,.9,0],m:[.32,-.08,0],nl:.5,eyes:[[.18,.1,.17,.07],[.18,.1,-.17,.07]],kind:'snout'},
    limbs:[].concat(
      pair('Fn','Ff',leg({sh:[.42,.62,.31],a:.34,b:.38,pole:[-1,.3,0],rest:[.5,0,.36],grp:'F',type:'foot'})),
      pair('Rn','Rf',leg({sh:[-.45,.62,.31],a:.34,b:.38,pole:[1,.3,0],rest:[-.42,0,.36],grp:'R',type:'foot'})),
      arms,[soft({id:'tail',sh:[-.78,.86,0],L:.75,rad:.075,d0:[-1,.35,0],rest:[-1.4,.75,0],stretch:1.35,grp:'T',tip:'tail'})]),
    item:{r:.11,g:[1.2,.11,.2],br:[1.0,1.6,.12],q:[1.05,.8,0]},tg:{c:[2.05,.4,0],r:.4},fr:{c:[2.05,.36,0],r:.34},hb:.7,view:{cx:.85,cy:.85,h:2.45},
    mouthRef:[1.32,.84,0],main:variant?'An':'mouth',off:variant?'Af':null,kick:'Rn',gait:{ids:[['Rn',0],['Fn',.25],['Rf',.5],['Ff',.75]],duty:.72,lift:.1,D:1.4,nc:2}};
  if(!variant){B.main='mouth';}
  return B;}
// ------------------------------------------------------------------ knuckle-walker ape
function ape(){
  const B={name:'knuckle-walker (ape-like)',key:'ape',cls:'hand',color:'#8a6a52',accent:'#c9a37a',belly:'#a98468',flash:'#ffd27a',c:[0,1,0],
    blobs:[{p:[.25,1.18,0],r:[.5,.5,.55]},{p:[-.38,.88,0],r:[.42,.38,.42]},{p:[-.05,.95,0],r:[.55,.38,.45],m:'belly'},{p:[.05,1.52,0],r:[.38,.18,.3]}],
    head:{c:[.82,1.28,0],r:[.27,.26,.25],N:[.55,1.25,0],m:[.25,-.09,0],nl:.3,eyes:[[.18,.07,.14,.05],[.18,.07,-.14,.05]],kind:'ape'},
    limbs:[].concat(pair('An','Af',arm({sh:[.3,1.28,.52],a:.66,b:.66,pole:[0,.2,1],rest:[.75,.1,.58],type:'hand',rad:.075,grp:'A',sup:true,g0:.3})),
      pair('Rn','Rf',leg({sh:[-.42,.72,.34],a:.4,b:.4,pole:[1,.2,0],rest:[-.5,0,.4],grp:'R',type:'foot',rad:.085}))),
    item:{r:.11,g:[1.0,.11,.2],br:[.95,2.35,.1],q:[.85,1,0]},tg:{c:[2.1,.42,0],r:.42},fr:{c:[2.1,.4,0],r:.36},hb:.75,view:{cx:.85,cy:1.0,h:3.0},
    mouthRef:[1.07,1.2,0],main:'An',off:'Af',lean:1.8,leanMax:.7,gait:{ids:[['Rn',0],['An',.25],['Rf',.5],['Af',.75]],duty:.74,lift:.12,D:1.5,nc:2}};
  return B;}
// ------------------------------------------------------------------ octopus: 8 soft arms around the underside
function octopus(){
  const limbs=[];for(let k=0;k<8;k++){const a=(k+.5)*Math.PI/4,cx=Math.cos(a),cz=Math.sin(a);limbs.push(soft({id:'a'+k,sh:[cx*.22,.36,cz*.22],L:.95,rad:.075,d0:[cx*.8,-.6,cz*.8],rest:[cx*1.0,.03,cz*1.0],sup:true,type:'tent',side:cz>0?1:-1,grp:'A',stretch:1.5,ang:a,g0:0}));}
  const B={name:'octopus (8 soft tentacles)',key:'octopus',cls:'tent',color:'#c0574a',accent:'#f0b36a',belly:'#e9a98f',flash:'#fff2a8',c:[0,.5,0],
    blobs:[{p:[-.28,.78,0],r:[.4,.36,.32]},{p:[.12,.56,0],r:[.32,.28,.3]},{p:[0,.38,0],r:[.34,.1,.34],m:'belly'}],
    head:null,mouth:[.3,.32,0],eyes:[[.3,.66,.2,.085],[.3,.66,-.2,.085]],limbs,
    item:{r:.1,g:[1.3,.1,.2],br:[1.0,1.25,.05],q:[.38,.36,0]},tg:{c:[1.95,.4,0],r:.4},fr:{c:[1.95,.36,0],r:.34},hb:.6,view:{cx:.7,cy:.65,h:2.2},
    mouthRef:[.3,.32,0],main:'a0',off:'a7',tent:['a0','a7','a1','a6'],lean:.3,gait:{ids:[],duty:.5,lift:.1,D:.9,nc:2}};
  return B;}
// ------------------------------------------------------------------ crab-like
function crab(){
  const limbs=[].concat(pair('An','Af',arm({sh:[.5,.42,.42],a:.55,b:.55,pole:[0,.9,.5],rest:[.95,.5,.5],type:'pinc',rad:.075,grp:'A',g0:.2})));
  for(const [x,id] of [[.3,'1'],[0,'2'],[-.3,'3']])limbs.push(...pair('L'+id+'n','L'+id+'f',leg({sh:[x,.38,.45],a:.3,b:.34,pole:[0,1,.4],rest:[x+.05,0,.85],grp:'L',type:'foot',rad:.045})));
  const B={name:'crab-like (pincers)',key:'crab',cls:'pinc',color:'#c1583c',accent:'#f1c27a',belly:'#e8a98a',flash:'#fff0a0',c:[0,.4,0],
    blobs:[{p:[0,.47,0],r:[.62,.2,.5]},{p:[.1,.34,0],r:[.45,.12,.38],m:'belly'}],head:null,mouth:[.6,.3,0],eyes:[[.52,.66,.17,.06],[.52,.66,-.17,.06]],stalks:true,limbs,
    item:{r:.1,g:[1.25,.1,.3],br:[1.0,1.25,.1],q:[.78,.34,0]},tg:{c:[2.0,.42,0],r:.4},fr:{c:[2.0,.38,0],r:.34},hb:.62,view:{cx:.8,cy:.6,h:2.1},
    mouthRef:[.6,.3,0],main:'An',off:'Af',lean:.4,gait:{ids:[['L1n',0],['L2f',.15],['L3n',.3],['L1f',.5],['L2n',.65],['L3f',.8]],duty:.6,lift:.07,D:1.2,nc:3}};
  return B;}
// ------------------------------------------------------------------ raptor bird-like: biped, talons, wings, long neck, beak
function raptor(){
  const limbs=[].concat(pair('Rn','Rf',leg({sh:[0,.9,.24],a:.5,b:.52,pole:[1,.2,0],rest:[.1,0,.26],grp:'R',type:'talon',rad:.06})),
    pair('Wn','Wf',arm({sh:[.05,1.26,.3],a:.42,b:.46,pole:[0,.5,1],rest:[-.5,1.12,.34],type:'wing',rad:.05,grp:'W',g0:0})),
    [soft({id:'tail',sh:[-.5,1.05,0],L:.7,rad:.1,d0:[-1,.1,0],rest:[-1.15,1.02,0],stretch:1.3,grp:'T'})]);
  const B={name:'raptor (bird-like, talons)',key:'raptor',cls:'bird',color:'#8a5f3a',accent:'#e6c14f',belly:'#d9bf8f',flash:'#fff3b0',c:[0,1,0],
    blobs:[{p:[0,1.08,0],r:[.55,.38,.34],rz:.22},{p:[.1,.96,0],r:[.42,.24,.28],m:'belly'},{p:[-.7,1.02,0],r:[.4,.07,.2]}],
    head:{c:[.72,1.72,0],r:[.19,.16,.15],N:[.38,1.35,0],m:[.27,-.05,0],nl:.35,eyes:[[.08,.05,.11,.045],[.08,.05,-.11,.045]],kind:'beak',neck:true},
    limbs,item:{r:.1,g:[.85,.1,.12],br:[.95,2.0,.1],q:[.75,1.4,.05]},tg:{c:[1.95,.4,0],r:.38},fr:{c:[1.95,.38,0],r:.32},hb:.6,view:{cx:.7,cy:1.0,h:2.8},
    mouthRef:[.99,1.67,0],main:'mouth',off:null,foot:'Rn',foot2:'Rf',lean:1.2,leanMax:.5,gait:{ids:[['Rn',0],['Rf',.5]],duty:.55,lift:.2,D:1.6,nc:2}};
  return B;}
// ------------------------------------------------------------------ mantis-like: raptorial forelegs, four walking legs
function mantis(){
  const limbs=[].concat(pair('An','Af',arm({sh:[.22,1.55,.19],a:.6,b:.55,pole:[0,.9,.7],rest:[.55,1.62,.26],type:'mant',rad:.05,grp:'A',g0:0})),
    pair('Fn','Ff',leg({sh:[.05,1,.18],a:.55,b:.62,pole:[1,.6,0],rest:[.35,0,.45],grp:'F',type:'foot',rad:.04})),pair('Rn','Rf',leg({sh:[-.3,.98,.16],a:.55,b:.62,pole:[1,.6,0],rest:[-.55,0,.45],grp:'R',type:'foot',rad:.04})));
  const B={name:'mantis-like (raptorial strike-and-hold)',key:'mantis',cls:'mant',color:'#7ca85a',accent:'#d4e08a',belly:'#a9c883',flash:'#fff6a0',c:[0,1.1,0],
    blobs:[{p:[.18,1.4,0],r:[.14,.42,.13]},{p:[-.55,.97,0],r:[.75,.17,.17],rz:.1},{p:[.05,1.05,0],r:[.2,.14,.16],m:'belly'}],
    head:{c:[.4,1.88,0],r:[.15,.14,.17],N:[.22,1.7,0],m:[.12,-.13,0],nl:.22,eyes:[[.07,.05,.13,.075],[.07,.05,-.13,.075]],kind:'tri'},
    limbs,item:{r:.1,g:[.85,.1,.2],br:[.85,2.3,.1],q:[.7,1.55,0]},tg:{c:[1.7,.4,0],r:.38},fr:{c:[1.7,.38,0],r:.32},hb:.55,view:{cx:.5,cy:1.05,h:2.9},
    mouthRef:[.52,1.75,0],main:'An',off:'Af',lean:2,leanMax:.75,gait:{ids:[['Fn',0],['Rf',0],['Ff',.5],['Rn',.5]],duty:.6,lift:.14,D:1.3,nc:2}};
  return B;}
// ------------------------------------------------------------------ elephant-like: trunk + prehensile tail
function trunkBody(){
  const limbs=[].concat(pair('Fn','Ff',leg({sh:[.72,1.2,.42],a:.62,b:.64,pole:[1,0,0],rest:[.78,0,.46],grp:'F',type:'foot',rad:.14})),pair('Rn','Rf',leg({sh:[-.72,1.2,.42],a:.62,b:.64,pole:[1,0,0],rest:[-.7,0,.46],grp:'R',type:'foot',rad:.14})),
    [soft({id:'trunk',sh:[1.74,1.62,0],L:1.9,rad:.17,d0:[.35,-1,0],rest:[2.12,.4,0],stretch:1.5,type:'trunk',g0:.3,c0:1}),
     soft({id:'tail',sh:[-.98,1.7,0],L:1.1,rad:.06,d0:[-1,-.5,0],rest:[-1.35,1.0,0],stretch:1.4,type:'ptail',g0:0})]);
  const B={name:'elephant-like (trunk + prehensile tail)',key:'trunk',cls:'trunk',color:'#8f9aa3',accent:'#e8dcc0',belly:'#aab3ba',flash:'#fff0b0',c:[0,1.6,0],
    blobs:[{p:[0,1.68,0],r:[1,.72,.62]},{p:[.1,1.35,0],r:[.8,.4,.5],m:'belly'}],
    head:{c:[1.3,1.7,0],r:[.52,.52,.46],N:[.9,1.75,0],m:[.42,-.36,0],nl:.2,eyes:[[.38,.18,.3,.06],[.38,.18,-.3,.06]],kind:'ele',ears:true,tusks:true},
    limbs,item:{r:.18,g:[2.5,.18,.3],br:[2.3,3.1,.1],q:[2.0,1.28,0]},tg:{c:[3.6,.65,0],r:.62},fr:{c:[3.6,.6,0],r:.5},hb:1.0,view:{cx:1.2,cy:1.6,h:4.5},
    mouthRef:[1.72,1.34,0],main:'trunk',off:'tail',lean:.4,gait:{ids:[['Fn',0],['Rf',.25],['Ff',.5],['Rn',.75]],duty:.75,lift:.1,D:1.6,nc:2}};
  return B;}
// ------------------------------------------------------------------ chameleon-like: ballistic tongue, curled prehensile tail
function cham(){
  const limbs=[].concat(pair('Fn','Ff',leg({sh:[.28,.36,.12],a:.24,b:.27,pole:[0,.7,1],rest:[.3,0,.3],grp:'F',type:'foot',rad:.03})),pair('Rn','Rf',leg({sh:[-.28,.36,.12],a:.24,b:.27,pole:[0,.7,1],rest:[-.3,0,.3],grp:'R',type:'foot',rad:.03})),
    [soft({id:'tongue',sh:[.82,.64,0],L:.3,rad:.03,d0:[1,0,0],rest:[.95,.62,0],stretch:4,type:'tongue',g0:0,c0:1,n:26}),
     soft({id:'tail',sh:[-.46,.5,0],L:1.1,rad:.05,d0:[-1,-.2,0],rest:[-.58,.55,.0],stretch:1.2,type:'ctail',g0:0,w0:1,rho0:.075,tn0:1.5,ax0:[0,0,1],c0:1})]);
  const B={name:'chameleon-like (ballistic tongue)',key:'cham',cls:'tongue',color:'#7cb04e',accent:'#e8b03c',belly:'#c8d890',flash:'#ff9ad0',c:[0,.5,0],
    blobs:[{p:[0,.55,0],r:[.46,.27,.17]},{p:[0,.45,0],r:[.4,.18,.14],m:'belly'},{p:[0,.84,0],r:[.3,.05,.04],m:'accent'}],
    head:{c:[.62,.68,0],r:[.23,.2,.15],N:[.38,.62,0],m:[.22,-.04,0],nl:.12,eyes:[[.08,.14,.15,.075],[.08,.14,-.15,.075]],kind:'cham'},
    limbs,item:{r:.06,g:[1.5,.06,.15],br:[1.2,1.0,.05],q:[.9,.62,0]},tg:{c:[1.8,.3,0],r:.28},fr:{c:[1.8,.28,0],r:.24},hb:.42,view:{cx:.7,cy:.5,h:1.6},
    mouthRef:[.84,.64,0],main:'tongue',off:null,lean:.6,leanMax:.4,gait:{ids:[['Fn',0],['Rf',0],['Ff',.5],['Rn',.5]],duty:.65,lift:.06,D:.9,nc:3}};
  return B;}
function buildBodies(){const L=[starterB(''),starterB('grasper'),starterB('smasher'),ape(),octopus(),crab(),raptor(),mantis(),trunkBody(),cham()];
  for(const B of L){B.limbById={};for(const l of B.limbs)B.limbById[l.id]=l;B.g=B.item.g;B.ir=B.item.r;B.tc=B.tg.c;B.trad=B.tg.r;}return L;}
root.ACTBODIES={buildBodies};
})(typeof window!=='undefined'?window:globalThis);
