/* voice_core.js: creature voice synthesis, pure JS, no DOM, runs in node and in the browser.
 * V0 of docs/plans/audio.md (A139), brief docs/briefs/voice-lab.md.
 *   deriveVoice(body, seed, style) -> voice      render(voice, call, opts) -> Float32Array (24 kHz mono, peak -3 dBFS)
 * Deterministic from (body, seed, style, call, opts): own seeded generator, no global random source.
 *
 * NUMBERS (one table). Tags: [S] starting value, [C] computed from stated inputs, [code] read in the repo.
 * Test: N1..N8 = tools/gaitlab/voice_node_check.cjs items, T6 = plan test T6 (owner listening), P = page check.
 * key          value   tag   test  basis
 */
const TABLE = [
 ['sr',24000,'S','N4','24 kHz mono (plan 4.3)'],
 ['peakDb',-3,'S','N4','peak exactly -3 dBFS (brief)'],
 ['fadeMs',5,'S','N4','fades at both ends (brief)'],
 ['f0Ref',220,'S','N2/T6','F0 = 220 Hz (M/30 kg)^-0.40 (plan 4.1, Charlton and Reby 2016 sign)'],
 ['f0Exp',-0.40,'S','N2/T6','between -0.5 (measured, 72 mammals) and -1/3 (geometric)'],
 ['f0Min',25,'S','N2','clamp (plan 4.1)'],
 ['f0Max',3000,'S','N2','clamp (plan 4.1)'],
 ['f0Indiv',0.06,'S','N1','individual pitch +-6 % (plan 4.1)'],
 ['tractIndiv',0.04,'S','N1','individual tract +-4 % (plan 4.1)'],
 ['tractRef',0.17,'S','N2/N3','tract 0.17 m at 70 kg (plan 4.1, from memory [U])'],
 ['tractRefMass',70,'S','N2','kg'],
 ['tractExp',1/3,'C','N2','length ~ M^(1/3)'],
 ['neckMin',0.7,'S','N3','neck factor 0.7..1.8 (plan 4.1)'],
 ['neckMax',1.8,'S','N3','neck factor 0.7..1.8 (plan 4.1)'],
 ['cAir',350,'S','N3','speed of sound used by the plan, m/s'],
 ['nForm',5,'S','N3','five formants F_n = (2n-1) c/(4L)'],
 ['fCapFrac',0.47,'C','N3','formants above 0.47*SR (11.3 kHz) are dropped; bodies under ~0.15 kg lose F2'],
 ['bwBase',20,'S','N3','formant bandwidth = (20 + 0.07 F) Hz, scaled by style'],
 ['bwFrac',0.07,'S','N3','see above'],
 ['beakF',0.20,'S','N3','beak: F2,F3 +20 % (plan 4.1)'],
 ['bluntF2',0.85,'S','T6','blunt snout: F2 x0.85'],
 ['bluntF3',0.90,'S','T6','blunt snout: F3 x0.90'],
 ['trumpetL',1.25,'S','T6','trumpet snout: tract x1.25 and a nasal zero'],
 ['gapeF1',0.60,'S','T6','gape moves F1 by +-0.6*mouthGape*0.5'],
 ['crestBw',0.10,'S','T6','crest resonance c/(2 Lc), bandwidth 10 %'],
 ['amLo',30,'S','N5','roughness AM 30..150 Hz (plan 4.1, Arnal 2015)'],
 ['amHi',150,'S','N5','see above'],
 ['chaosMax',0.25,'S','N4','chaos share of a call at most 25 % (plan 4.1, Terrade 2025)'],
 ['boostBelowF0',60,'S','N7','harmonics at 60-150 Hz when F0 < 60 Hz and M > 5 t (plan 4.1)'],
 ['boostLo',60,'S','N7','Hz'],
 ['boostHi',150,'S','N7','Hz'],
 ['boostMass',5000,'S','N7','kg'],
 ['boostGain',1.0,'S','N7','level of the added harmonics, relative'],
 ['boomMassMin',0.1,'S','T6','closed-mouth boom only above about dove size (plan 4.1)'],
 ['boomSac',0.4,'S','T6','sac value from which calm calls are booms'],
 ['hatchAge',0.25,'S','T6','age under this: voice cracks (plan 4.1)'],
 ['elderAge',0.75,'S','T6','age over this: more breath, slower vibrato'],
 ['beat',1.2,'code','N4','befriend beat 1.2 s (plan 4.4)'],
 ['roarWind',0.6,'code','N4','roar clock 0.6 / 0.1 / 0.6 s = 6/1/6 ticks (plan 4.2)'],
 ['roarPeak',0.1,'code','N4','see above'],
 ['roarTail',0.6,'code','N4','see above'],
 ['costMsPerS',20,'S','N6','render cost at most 20 ms per second of audio per voice (plan 4.3)']
];
(function(root,factory){ if(typeof module==='object'&&module.exports)module.exports=factory(); else root.VOICECORE=factory(); })(typeof self!=='undefined'?self:this,function(){
'use strict';
const P={}; for(const r of TABLE)P[r[0]]=r[1];
const SR=P.sr, PI=Math.PI, TWO=2*PI, HALF=PI/2, BLK=32;
const clamp=(x,a,b)=>x<a?a:x>b?b:x;

/* ---------- seeded generator ---------- */
function hash32(s){let h=2166136261>>>0;for(let i=0;i<s.length;i++){h^=s.charCodeAt(i);h=Math.imul(h,16777619)>>>0;}return h>>>0;}
function rng(seed){let a=(seed>>>0)||1;
 const f=()=>{a=(a+0x6D2B79F5)>>>0;let t=a;t=Math.imul(t^(t>>>15),t|1);t^=t+Math.imul(t^(t>>>7),t|61);return((t^(t>>>14))>>>0)/4294967296;};
 f.range=(lo,hi)=>lo+(hi-lo)*f(); f.g=()=>(f()+f()+f()+f()-2)*1.7320508; f.int=n=>Math.floor(f()*n); return f;}

/* ---------- FFT, spectrogram (shared with the page and the check) ---------- */
function fft(re,im){const n=re.length;
 for(let i=1,j=0;i<n;i++){let b=n>>1;for(;j&b;b>>=1)j^=b;j^=b;if(i<j){let t=re[i];re[i]=re[j];re[j]=t;t=im[i];im[i]=im[j];im[j]=t;}}
 for(let len=2;len<=n;len<<=1){const ang=-TWO/len,wr=Math.cos(ang),wi=Math.sin(ang),h=len>>1;
  for(let i=0;i<n;i+=len){let cr=1,ci=0;for(let k=0;k<h;k++){const a=i+k,b=a+h,tr=re[b]*cr-im[b]*ci,ti=re[b]*ci+im[b]*cr;re[b]=re[a]-tr;im[b]=im[a]-ti;re[a]+=tr;im[a]+=ti;const nr=cr*wr-ci*wi;ci=cr*wi+ci*wr;cr=nr;}}}}
function spectrogram(x,win,hop){win=win||512;hop=hop||128;const nb=win/2,nf=Math.max(1,Math.floor((x.length-win)/hop)+1),db=new Float32Array(nf*nb);
 const re=new Float64Array(win),im=new Float64Array(win),w=new Float64Array(win);for(let i=0;i<win;i++)w[i]=0.5-0.5*Math.cos(TWO*i/win);
 for(let f=0;f<nf;f++){for(let i=0;i<win;i++){re[i]=(x[f*hop+i]||0)*w[i];im[i]=0;}fft(re,im);for(let k=0;k<nb;k++)db[f*nb+k]=10*Math.log10(re[k]*re[k]+im[k]*im[k]+1e-12);}
 return{frames:nf,bins:nb,db,hop,win};}

/* ---------- tables ---------- */
const TEMPER={
 timid:{pitch:1.15,rough:-0.10,dur:0.85,att:1.3,chaos:-0.05,breath:0.7},
 calm:{pitch:1,rough:0,dur:1,att:1,chaos:0,breath:1},
 aggressive:{pitch:0.85,rough:0.20,dur:1.10,att:0.55,chaos:0.05,breath:0.8},
 territorial:{pitch:0.95,rough:0.10,dur:1.25,att:0.8,chaos:0,breath:1}};
const MOUTH_GAPE={neutral:0.6,beak:0.4,jaws:1.0,blunt:0.5,trumpet:0.3};
// styles: same body, same F0/formants/lengths; different source tilt, inharmonicity, ornament (brief)
const STYLES={
 A:{name:'natural',tilt:8,inh:0,vibDepth:0.020,curveExag:1,ornAmt:0.7,bwMul:1,breath:1,jit:0.006,shim:0.04,subh:0},
 B:{name:'alien colour',tilt:22,inh:0.12,vibDepth:0.012,curveExag:0.8,ornAmt:1,bwMul:0.45,breath:0.6,jit:0.002,shim:0.02,subh:0.15},
 C:{name:'stylised',tilt:5,inh:0,vibDepth:0.045,curveExag:1.8,ornAmt:1.8,bwMul:1.7,breath:0.3,jit:0.001,shim:0.01,subh:0}};
const CALLS=[
 {id:'greet',label:'greet',key:'q'},{id:'alarm',label:'alarm',key:'w'},{id:'pain',label:'pain',key:'e'},{id:'song',label:'song',key:'r'},
 {id:'hunt',label:'hunt',key:'t'},{id:'sentinel_calm',label:'sentinel calm',key:'y'},{id:'sentinel_urgent',label:'sentinel urgent',key:'u'},
 {id:'roar',label:'roar',key:'i'},{id:'idle',label:'idle',key:'o'},{id:'death',label:'death',key:'p'}];
// masses: Hatchling 36 kg = docs/godot/HATCHLING.md:3; Garfio 194 kg = docs/godot/PLAN-feel.md:68; the rest [S]
const BODIES=[
 {name:'Hatchling',mass:36,neck:0.4,mouth:'beak',crestLen:0,sac:0,wings:0,temper:'timid',age:0.1,note:'36 kg: docs/godot/HATCHLING.md:3'},
 {name:'Starter B',mass:120,neck:0.5,mouth:'beak',crestLen:0.25,sac:0.2,wings:0.5,temper:'calm',age:0.5,note:'adult, 120 kg [S] (the 36 kg hatchling is test_flight.gd:506)'},
 {name:'Garfio',mass:194,neck:0.3,mouth:'jaws',crestLen:0.3,sac:0,wings:0,temper:'aggressive',age:0.6,note:'194 kg: docs/godot/PLAN-feel.md:68'},
 {name:'Zanco',mass:160,neck:0.95,mouth:'blunt',crestLen:0,sac:0.5,wings:0,temper:'timid',age:0.5,note:'160 kg [S]; zanco.json has a pico part, the brief says blunt snout'},
 {name:'Insect',mass:1.5,neck:0.2,mouth:'none',crestLen:0,sac:0,wings:1,temper:'calm',age:0.5,note:'1.5 kg [S]; no lungs, stridulates'},
 {name:'Giant',mass:8000,neck:0.6,mouth:'trumpet',crestLen:0,sac:0.3,wings:0,temper:'territorial',age:0.9,note:'8 t [S] (Merodeador is 6247 kg, PLAN-feel.md:65)'}];
const MEANINGS=[{call:'greet',label:'Hello'},{call:'alarm',label:'Danger'},{call:'pain',label:'Hurt'},{call:'hunt',label:'Hunting you'},{call:'roar',label:'Challenge'},{call:'death',label:'Dying'}];

/* ---------- motifs (rules in the brief, Tab 4) ---------- */
const SETS=[[0,2,4,7,9],[0,3,5,7,10],[0,2,3,7,8]];
function motifFailures(m){const f=[];if(m.length!==8)f.push('length');
 const mn=Math.min.apply(0,m),mx=Math.max.apply(0,m);if(mx-mn>14)f.push('range '+(mx-mn)+' > a ninth');
 const cnt={};for(const x of m)cnt[x]=(cnt[x]||0)+1;if(Object.values(cnt).some(c=>c>2))f.push('a pitch used more than twice');
 for(let i=1;i<m.length;i++)if(m[i]===m[i-1])f.push('immediate repeat');
 const pc=m.map(x=>((x%12)+12)%12);
 let ok=false;for(const S of SETS){const out=pc.filter(p=>S.indexOf(p)<0);if(out.length===1&&out.every(p=>p===out[0]))ok=true;}
 if(!ok)f.push('not a pentatonic-like set with exactly one outside note');
 if(pc[7]===0)f.push('ends on the tonic');
 let turns=0;for(let i=2;i<m.length;i++)if((m[i]-m[i-1])*(m[i-1]-m[i-2])<0)turns++;if(turns<3)f.push('too few direction changes (runs like a scale)');
 return f;}
function makeMotif(seed){const r=rng(hash32('motif|'+seed));
 for(let tries=0;tries<5000;tries++){
  const S=SETS[r.int(SETS.length)],outs=[];for(let p=1;p<12;p++)if(S.indexOf(p)<0)outs.push(p);
  const o=outs[r.int(outs.length)],pool=[];for(let p=0;p<=14;p++)if(S.indexOf(p%12)>=0)pool.push(p);
  const oi=1+r.int(6),m=[];let cur=pool[r.int(5)+1];
  for(let i=0;i<8;i++){if(i===oi){let oo=o;if(r.int(2)&&o+12<=14)oo=o+12;m.push(oo);cur=oo;continue;}
   const cand=pool.filter(p=>Math.abs(p-cur)<=5&&p!==cur);cur=cand[r.int(cand.length)];m.push(cur);}
  if(motifFailures(m).length===0)return m;}
 throw new Error('no motif for seed '+seed);}
function motifs(n,baseSeed){const a=[];for(let i=0;i<n;i++)a.push(makeMotif((baseSeed||2026)+i));return a;}
const DEFAULT_MOTIF=makeMotif(2026);

/* ---------- voice from body ---------- */
function deriveVoice(body,seed,style){
 style=style||'A';const sty=STYLES[style];if(!sty)throw new Error('style '+style);seed=seed|0;
 const r=rng(hash32('v|'+body.name+'|'+seed));   // same for the three styles of one body
 const M=clamp(body.mass,0.01,20000),T=TEMPER[body.temper||'calm']||TEMPER.calm;
 const nf=P.neckMin+(P.neckMax-P.neckMin)*clamp(body.neck==null?0.5:body.neck,0,1);
 const indP=1+P.f0Indiv*r.range(-1,1),indT=1+P.tractIndiv*r.range(-1,1);
 const vibRate=r.range(4.5,6.5),orn=r.int(8);
 const mouth=body.mouth||'neutral',cat=mouth==='none'?'s':mouth==='mandibles'?'c':'v';
 const f0=clamp(P.f0Ref*Math.pow(M/30,P.f0Exp)*indP*T.pitch,P.f0Min,P.f0Max);
 let L=P.tractRef*Math.pow(M/P.tractRefMass,P.tractExp)*nf*indT;if(mouth==='trumpet')L*=P.trumpetL;
 const cap=P.fCapFrac*SR,formants=[];
 if(cat==='v')for(let n=1;n<=P.nForm;n++){let F=(2*n-1)*P.cAir/(4*L);
  if(mouth==='beak'&&n>=2&&n<=3)F*=1+P.beakF;if(mouth==='blunt'){if(n===2)F*=P.bluntF2;if(n===3)F*=P.bluntF3;}
  if(F<cap)formants.push(F);}
 const crestF=cat==='v'&&body.crestLen>0?P.cAir/(2*body.crestLen):0;
 const zeroF=mouth==='trumpet'&&formants.length>1?formants[0]*1.7:0;
 const lungs=cat==='v';
 const boomOk=lungs&&(body.sac||0)>=P.boomSac&&M>=P.boomMassMin;
 const age=body.age==null?0.5:body.age;
 return{key:body.name+'|'+seed+'|'+style,name:body.name,seed,style,sty,M,mouth,cat,lungs,temper:body.temper||'calm',T,age,wings:body.wings||0,
  f0,L,spacing:P.cAir/(2*L),formants,crestF,zeroF,boomOk,vibRate:vibRate*(age>P.elderAge?0.7:1),ornament:orn,
  breath:(0.06+(age>P.elderAge?0.10:0)+(age<P.hatchAge?0.03:0))*sty.breath*T.breath,
  boost:M>=P.boostMass&&f0<P.boostBelowF0};}

/* ---------- call plans ---------- */
function pl(a,u){const n=a.length;if(u<=a[0][0])return a[0][1];for(let i=1;i<n;i++){if(u<=a[i][0]){const t=(u-a[i-1][0])/((a[i][0]-a[i-1][0])||1);return a[i-1][1]+(a[i][1]-a[i-1][1])*t;}}return a[n-1][1];}
function callRange(call,o){o=o||{};const beat=o.beat||P.beat;
 switch(call){case'greet':return[0.3,0.6];case'alarm':return[0.45,1.9];case'pain':return[0.2,0.5];case'hunt':return[0.6,1.2];
 case'sentinel_calm':return[0.18,0.22];case'sentinel_urgent':return[0.7,2.0];case'roar':return[1.25,1.35];case'idle':return[0.35,0.45];case'death':return[0.8,2.0];
 case'song':{const p=o.pulses||4,nl=o.noteLen||Math.min(0.72,beat*0.6);return[(p-1)*beat+nl-0.01,(p-1)*beat+nl+0.01];}}
 throw new Error('call '+call);}
function planCall(v,call,o){
 const T=v.T,sty=v.sty,flat=!!o.flat,M=v.M,notes=[],ex=sty.curveExag;
 const mk=(t0,dur,x)=>{const n=Object.assign({t0,dur,pitch:[[0,1],[1,1]],amp:1,ampc:null,att:0.01,rel:0.05,gape:[[0,0.5],[1,0.5]],rough:0,amF:60,chaos:0,subh:0,breath:1,vib:1,mode:'folds',hiss:0,tilt:1,noExag:false},x);
  if(!n.noExag&&!flat)n.pitch=n.pitch.map(([u,m])=>[u,Math.max(0.2,1+(m-1)*ex)]);if(flat)n.pitch=[[0,1],[1,1]];
  n.att*=T.att;notes.push(n);return n;};
 const rus=()=>{if(v.wings>0.3&&v.cat==='v')mk(0,0.12,{mode:'hiss',amp:0.25,att:0.01,rel:0.08,hiss:1});};
 switch(call){
 case'greet':{const d=clamp(0.42*Math.pow(M/30,0.06)*T.dur,0.3,0.6);
  if(v.boomOk)mk(0,d,{mode:'boom',pitch:[[0,0.9],[1,1.1]],att:0.08,rel:0.15});
  else mk(0,d,{pitch:[[0,0.88],[0.35,1],[1,1.22]],att:0.05,rel:0.10,gape:[[0,0.2],[0.6,0.7],[1,0.4]]});
  rus();break;}
 case'alarm':{const u=clamp(o.urgency==null?0.5:o.urgency,0,1),np=3+Math.round(2*u),pl_=0.30-0.15*u,gap=0.14-0.08*u;
  for(let i=0;i<np;i++)mk(i*(pl_+gap),pl_,{pitch:[[0,1.15+0.1*u],[0.2,1.3+0.15*u],[1,1.0]],att:0.006,rel:0.04,rough:0.15+0.65*u,amF:45+75*u,chaos:P.chaosMax*u,subh:0.4*u,gape:[[0,0.3],[0.25,0.9],[1,0.5]]});
  rus();break;}
 case'pain':{const dm=clamp(o.damage==null?0.5:o.damage,0,1),d=clamp((0.2+0.3*dm)*T.dur,0.2,0.5);
  mk(0,d,{pitch:[[0,1.3],[0.15,1.45],[1,0.7]],att:0.01,rel:0.08,rough:0.3+0.5*dm,amF:50+40*dm,chaos:0.10+0.15*dm,subh:0.3*dm,gape:[[0,0.8],[1,0.5]]});break;}
 case'hunt':{const d=clamp(0.9*T.dur,0.6,1.2);
  mk(0,d,{pitch:[[0,0.75],[0.7,0.8],[1,0.95]],att:0.12,rel:0.12,rough:0.3,amF:35+35*0.5,chaos:0.08,ampc:[[0,0.6],[0.5,1],[1,0.8]],gape:[[0,0.2],[0.8,0.9],[1,0.6]]});break;}
 case'sentinel_calm':{
  if(v.boomOk)mk(0,0.2,{mode:'boom',pitch:[[0,1.02],[1,0.96]],att:0.04,rel:0.09});
  else mk(0,0.2,{pitch:[[0,1.02],[1,0.96]],att:0.03,rel:0.08,breath:1.8,tilt:0.6});break;}
 case'sentinel_urgent':{const rate=clamp(o.rate||1,0.5,2);let t=0;
  for(let i=0;i<6;i++){mk(t,0.12,{pitch:[[0,1.1+0.04*i],[1,1.0+0.04*i]],att:0.004,rel:0.03,rough:0.5,amF:70,chaos:0.15,gape:[[0,0.4],[0.3,0.8],[1,0.5]]});t+=0.12+0.2*Math.pow(0.75,i)/rate;}break;}
 case'roar':{const a=P.roarWind,b=P.roarPeak,c=P.roarTail,tt=a+b+c;
  mk(0,tt,{pitch:[[0,0.7],[a/tt,1],[(a+b)/tt,1.02],[1,0.55]],ampc:[[0,0.12],[a/tt,0.7],[(a+b)/tt,1],[1,0.6]],att:0.15,rel:0.3,rough:0.55,amF:55,chaos:0.2,subh:0.25,
   gape:[[0,0.1],[a/tt,0.8],[(a+b)/tt,1],[1,0.3]]});break;}
 case'idle':mk(0,0.4,{pitch:[[0,0.95],[0.4,1.05],[1,0.9]],att:0.05,rel:0.12,breath:1.5,tilt:0.7,gape:[[0,0.3],[1,0.3]]});break;
 case'death':{const d=clamp(0.8+0.25*Math.log10(M/0.1),0.8,2.0);
  mk(0,d,{pitch:[[0,1.1],[0.1,1.15],[1,0.45]],ampc:[[0,0.8],[0.15,1],[1,0.2]],att:0.02,rel:0.35,rough:0.2,amF:40,chaos:0.15,breath:3,gape:[[0,0.8],[1,0.2]]});break;}
 case'song':{const p=o.pulses||4,beat=o.beat||P.beat,m=o.motif||DEFAULT_MOTIF,nl=o.noteLen||Math.min(0.72,beat*0.6),wi=Math.min(2,p-1);
  for(let i=0;i<p;i++){const wr=o.wrong&&i===wi,pm=Math.pow(2,(m[i]-(wr?0.7:0))/12);
   mk(i*beat,nl,{noExag:true,pitch:[[0,pm*0.96],[0.15,pm],[1,pm]],att:0.05,rel:0.12,rough:wr?0.5:0,amF:60,chaos:wr?0.12:0,vib:1,gape:[[0,0.3],[0.5,0.6],[1,0.4]]});}break;}
 default:throw new Error('call '+call);}
 // temper, roughness slider, source category
 const rs=o.roughness==null?1:o.roughness;
 for(const n of notes){
  if(n.rough>0)n.rough=clamp(n.rough+T.rough,0,0.95);
  if(n.chaos>0)n.chaos=clamp(n.chaos+T.chaos,0,P.chaosMax);
  n.rough*=rs;n.chaos*=rs;n.subh*=rs;
  if(flat){n.chaos=0;n.vib=0;n.rough=0;n.subh=0;}
  if(v.cat!=='v'&&(n.mode==='folds'||n.mode==='boom')){
   n.mode=v.cat==='s'?'strid':'click';
   n.chirpRate=call==='song'?2:3+9*(n.rough+n.chaos);n.duty=call==='song'?0.8:0.55;
   n.hiss=Math.min(1,(call==='pain'||call==='roar'||call==='death'||call==='hunt'?0.35:0.1)+2*n.chaos);}
  if(o.f0)n.f0Override=o.f0;}
 return notes;}

/* ---------- synthesis ---------- */
const ORN={p:1,a:1,b:1,v:1};
function orn(k,u,amt,t){ORN.p=1;ORN.a=1;ORN.b=1;ORN.v=1;
 switch(k){case 1:if(u<0.14)ORN.p=1-0.25*amt*(1-u/0.14);break;case 2:if(u>0.86)ORN.p=1-0.2*amt*((u-0.86)/0.14);break;
 case 3:if(u>0.72&&Math.sin(t*TWO*14)>0)ORN.p=1+0.12*amt;break;case 4:if(u>0.4&&u<0.7)ORN.v=1+2*amt;break;
 case 5:if(u>0.28&&u<0.34)ORN.a=1-0.8*amt;break;case 6:ORN.p=1-0.08*amt*u;break;case 7:if(u>0.7)ORN.b=1+3*amt;break;}}
function resCoef(F,B,i,rt){const c=-Math.exp(-TWO*B/SR),b=2*Math.exp(-PI*B/SR)*Math.cos(TWO*F/SR);rt.A[i]=1-b-c;rt.Bc[i]=b;rt.Cc[i]=c;}

function synthNote(v,n,rt,out,i0,N){
 const rng_=rt.rng,sty=v.sty,mode=n.mode,dur=N/SR,probe=rt.probe,flat=rt.flat;
 const att=Math.min(Math.max(n.att,rt.startle*0.12),0.6*dur),rel=Math.min(n.rel,0.6*dur);
 const nb=Math.ceil(N/BLK);
 // chaos segments (union counted per block)
 const cmask=new Uint8Array(nb);
 if(n.chaos>0&&!probe){const target=Math.floor(n.chaos*nb);let cnt=0;for(let tries=0;tries<60&&cnt<target;tries++){const Ls=rng_.range(0.02,0.06),s0=rng_.range(0,Math.max(0,dur-Ls));
  for(let b=Math.floor(s0*SR/BLK);b<=Math.min(nb-1,Math.floor((s0+Ls)*SR/BLK))&&cnt<target;b++)if(!cmask[b]){cmask[b]=1;cnt++;}}}
 let cb=0;for(let b=0;b<nb;b++)cb+=cmask[b];rt.chaosBlocks+=cb;rt.totalBlocks+=nb;
 // cracks (hatchling)
 const cracks=[];if(!flat&&!probe&&v.age<P.hatchAge&&mode==='folds'&&dur>0.25){const k=1+rng_.int(2);for(let i=0;i<k;i++){const s0=rng_.range(0.2,0.8)*dur;cracks.push([s0,s0+rng_.range(0.03,0.06),rng_.range(0,1)<0.5?rng_.range(1.35,1.7):rng_.range(0.6,0.75)]);}}
 const A=rt.A,Bc=rt.Bc,Cc=rt.Cc,z1=rt.z1,z2=rt.z2;z1.fill(0);z2.fill(0);
 const base=(n.f0Override||v.f0);
 const inh=flat?0:sty.inh,ornAmt=sty.ornAmt,ok=flat||probe?0:v.ornament,jit=sty.jit+0.01*n.rough,shim=sty.shim;
 const Tp=v.temper==='aggressive'?0.36:0.40,Tn=0.16,vibD=flat||probe?0:sty.vibDepth*n.vib*(v.age>P.elderAge?0.7:1);
 let ph=rng_(),vph=0,gPrev=0,lp=0,nPrev=0,cyc=0,cycJ=1,cycA=1,subA=1,q1=0,q2=0,q3=0,amPh=rng_()*TWO;
 let re=0,im=0,nl=0,phT=0,bp1=0,bp2=0,chJ=1,fPrev=base;
 // boom / strid / click / hiss setup
 let bz1=0,bz2=0,bA=0,bB=0,bC=0;
 if(mode==='boom'){const fb=clamp(base*1.4,40,1500);const B=fb*0.5,c=-Math.exp(-TWO*B/SR),b=2*Math.exp(-PI*B/SR)*Math.cos(TWO*fb/SR);bA=1-b-c;bB=b;bC=c;}
 let hA=0,hB=0,hC=0;
 if(mode==='hiss'||n.hiss>0){const fh=clamp(v.f0*5,2500,8000),B=fh*0.6,c=-Math.exp(-TWO*B/SR),b=2*Math.exp(-PI*B/SR)*Math.cos(TWO*fh/SR);hA=1-b-c;hB=b;hC=c;}
 const tau=mode==='click'?0.0008:0.0015,decay=Math.exp(-1/(tau*SR));
 let t=0;
 for(let b=0;b<nb;b++){
  const j0=b*BLK,j1=Math.min(N,j0+BLK),u=(j0+BLK/2)/N,tm=j0/SR;
  orn(ok,u,ornAmt,tm);
  let pm=pl(n.pitch,u)*ORN.p;
  for(let c=0;c<cracks.length;c++)if(tm>=cracks[c][0]&&tm<cracks[c][1])pm*=cracks[c][2];
  const inChaos=cmask[b]===1;
  if(inChaos&&(b&1)===0)chJ=1+0.16*rng_.g();
  if(!inChaos)chJ=1;
  vph+=v.vibRate*BLK/SR;const vibM=1+vibD*ORN.v*Math.sin(TWO*vph)*clamp((tm-0.1)/0.15,0,1);
  const f=clamp(base*pm*vibM*(inChaos?chJ:1),8,6000),ampcB=n.ampc?pl(n.ampc,u):1,ampB=n.amp*ampcB*ORN.a;
  const ba=v.breath*n.breath*ORN.b*(v.age>P.elderAge?1:1);
  let nF=0,zA=0,zB=0,zC=0,la=0;
  if(mode==='folds'){
   const g=probe?0.5:pl(n.gape,u),dg=g-0.5,mg=MOUTH_GAPE[v.mouth]||0.5,fs=v.formants;
   if(v.cat==='v'){for(let i=0;i<fs.length;i++){let F=fs[i];if(i===0&&!probe)F*=1+P.gapeF1*mg*dg;if(F<P.fCapFrac*SR){resCoef(F,Math.max(25,(P.bwBase+P.bwFrac*F)*sty.bwMul),nF,rt);nF++;}}
    if(v.crestF&&!probe){resCoef(v.crestF,v.crestF*P.crestBw,nF,rt);nF++;}
    if(v.zeroF&&!probe){const Fz=v.zeroF,Bz=100,c=-Math.exp(-TWO*Bz/SR),bb=2*Math.exp(-PI*Bz/SR)*Math.cos(TWO*Fz/SR),a=1-bb-c;zA=1/a;zB=-bb/a;zC=-c/a;}}
   la=1-Math.exp(-TWO*clamp(f*sty.tilt*n.tilt,1200,10000)/SR);
  }
  let sRate=0,sCs=1,sSn=0;
  if(mode==='strid'||mode==='click'){sRate=mode==='strid'?clamp(v.f0*0.12*pm,30,220):6+28*(0.4+n.rough+pm*0.3);
   const fc=mode==='strid'?clamp(v.f0*4*pm,1500,9500):clamp(v.f0*3*pm,1200,6000),th=TWO*fc/SR;sCs=Math.cos(th);sSn=Math.sin(th);}
  const rough=n.rough,amF=n.amF,subh=n.subh;
  for(let j=j0;j<j1;j++){
   let s=0;const tt=j/SR;
   if(mode==='folds'){
    let dp=f/SR*cycJ*((cyc&1)&&subh>0?1+0.06*subh:1);
    ph+=dp;
    if(ph>=1){ph-=1;cyc++;cycJ=1/(1+jit*rng_.g());cycA=1+shim*rng_.g();subA=(cyc&1)?1-subh:1;}
    if(probe)s=rng_.g()*0.3;
    else{
     const g=ph<Tp?0.5*(1-Math.cos(PI*ph/Tp)):ph<Tp+Tn?Math.cos(HALF*(ph-Tp)/Tn):0;
     s=(g-gPrev)/dp*0.1*cycA*subA;gPrev=g;
     if(inh>0){q1+=dp*2.76;q2+=dp*5.40;q3+=dp*8.93;q1-=Math.floor(q1);q2-=Math.floor(q2);q3-=Math.floor(q3);
      s+=inh*(Math.sin(TWO*q1)+0.7*Math.sin(TWO*q2)+0.5*Math.sin(TWO*q3));}
     lp+=la*(s-lp);s=lp;
     const bn=rng_()*2-1;s+=ba*(0.25+0.75*g)*(bn-nPrev)*0.5;nPrev=bn;
     if(inChaos)s+=0.45*(rng_()*2-1);
    }
    let x=s;
    for(let k=0;k<nF;k++){const y=A[k]*x+Bc[k]*z1[k]+Cc[k]*z2[k];z2[k]=z1[k];z1[k]=y;x=y;}
    if(zA!==0){const y=zA*x+zB*bz1+zC*bz2;bz2=bz1;bz1=x;x=y;}
    s=x;
   }else if(mode==='boom'){
    ph+=f/SR;ph-=Math.floor(ph);
    const x=Math.sin(TWO*ph)+0.18*Math.sin(2*TWO*ph)+0.04*Math.sin(3*TWO*ph)+0.01*(rng_()*2-1);
    s=bA*x+bB*bz1+bC*bz2;bz2=bz1;bz1=s;
   }else if(mode==='strid'||mode==='click'){
    phT+=sRate/SR*(1+0.1*rng_.g()*(1+4*n.rough)*(mode==='click'?3:1));
    if(phT>=1){phT-=1;const a=0.7+0.3*rng_();re+=a;if(mode==='click')nl=a;}
    const nr=decay*(re*sCs-im*sSn),ni=decay*(re*sSn+im*sCs);re=nr;im=ni;
    s=re;if(nl>0){s+=nl*(rng_()*2-1)*0.5;nl*=0.9;}
    if(n.chirpRate>0){const gp=(tt*n.chirpRate)%1;const e=0.12;s*=clamp(Math.min(gp/e,(n.duty-gp)/e),0,1);}
    if(n.hiss>0){const w=rng_()*2-1,y=hA*w+hB*bp1+hC*bp2;bp2=bp1;bp1=y;s=s*(1-0.5*n.hiss)+n.hiss*y*0.8;}
   }else if(mode==='white'){s=rng_.g()*0.3;
   }else{ // hiss
    const w=rng_()*2-1,y=hA*w+hB*bp1+hC*bp2;bp2=bp1;bp1=y;s=y;
   }
   // envelope
   const ta=j/SR,tr=dur-ta;
   let env=ampB;
   if(att>0&&ta<att)env*=Math.sin(HALF*ta/att);
   if(rel>0&&tr<rel)env*=Math.sin(HALF*Math.max(0,tr)/rel);
   if(rough>0){amPh+=TWO*amF/SR;env*=1-rough*(0.5-0.5*Math.sin(amPh));}
   out[i0+j]+=s*env;
  }
 }
}

function render(v,call,o){
 o=o||{};
 const rt={rng:rng(hash32('r|'+v.key+'|'+call+'|'+(o.variant|0))),probe:!!o.probe,flat:!!o.flat,startle:clamp(o.startle||0,0,1),
  A:new Float64Array(12),Bc:new Float64Array(12),Cc:new Float64Array(12),z1:new Float64Array(12),z2:new Float64Array(12),chaosBlocks:0,totalBlocks:0};
 let notes;
 if(o.probe){const d=o.probeDur||6;notes=[{t0:0,dur:d,pitch:[[0,1],[1,1]],amp:1,ampc:null,att:0.001,rel:0.001,gape:[[0,0.5],[1,0.5]],rough:0,amF:60,chaos:0,subh:0,breath:1,vib:0,mode:v.cat==='v'?'folds':'white',hiss:0,tilt:1}];}
 else notes=planCall(v,call,o);
 let total=0;for(const n of notes)total=Math.max(total,n.t0+n.dur);
 const N=Math.max(2,Math.round(total*SR)),x=new Float64Array(N);
 for(const n of notes){const i0=Math.round(n.t0*SR),len=Math.min(Math.round(n.dur*SR),N-i0);if(len>0)synthNote(v,n,rt,x,i0,len);}
 // over 5 t: harmonics at 60-150 Hz so the body is felt
 if(v.boost&&!o.noBoost&&!o.probe){let pk=0;for(let i=0;i<N;i++)pk=Math.max(pk,Math.abs(x[i]));
  const ks=[];for(let k=1;k<=12;k++){const fk=k*v.f0;if(fk>=P.boostLo&&fk<=P.boostHi)ks.push(k);}
  const nn=notes.filter(n=>n.mode==='folds'||n.mode==='boom');
  for(const n of nn){const i0=Math.round(n.t0*SR),len=Math.min(Math.round(n.dur*SR),N-i0),att=Math.min(n.att,0.3*n.dur),rl=Math.min(n.rel,0.3*n.dur);let bph=0;
   for(let j=0;j<len;j++){const tm=j/SR,u=j/len;bph+=v.f0*pl(n.pitch,u)/SR;let e=n.amp*(n.ampc?pl(n.ampc,u):1);
    if(tm<att)e*=Math.sin(HALF*tm/att);const tr=len/SR-tm;if(tr<rl)e*=Math.sin(HALF*tr/rl);
    let s=0;for(const k of ks)s+=Math.sin(TWO*k*bph)/k;
    x[i0+j]+=pk*P.boostGain*e*s*0.5;}}}
 // finish: fades, exact zero mean, peak -3 dBFS
 const nF=Math.min(Math.round(P.fadeMs*SR/1000),N>>1),w=new Float64Array(N).fill(1);
 for(let i=0;i<nF;i++){const g=0.5-0.5*Math.cos(PI*i/nF);w[i]=g;w[N-1-i]=g;}
 let sw=0,sx=0;for(let i=0;i<N;i++){if(!isFinite(x[i]))x[i]=0;x[i]*=w[i];sw+=w[i];sx+=x[i];}
 const dc=sx/sw;let pk=0;for(let i=0;i<N;i++){x[i]-=dc*w[i];const a=Math.abs(x[i]);if(a>pk)pk=a;}
 const k=pk>0?Math.pow(10,P.peakDb/20)/pk:0,out=new Float32Array(N);for(let i=0;i<N;i++)out[i]=x[i]*k;
 let roughMax=0;for(const n of notes)roughMax=Math.max(roughMax,n.rough);
 out.info={call,seconds:N/SR,chaosShare:rt.totalBlocks?rt.chaosBlocks/rt.totalBlocks:0,roughMax,notes:notes.length};
 return out;}

return{SR,TABLE,P,BODIES,CALLS,STYLES,TEMPER,MEANINGS,SETS,deriveVoice,render,callRange,motifs,makeMotif,motifFailures,DEFAULT_MOTIF,fft,spectrogram,rng,hash32,clamp};
});
