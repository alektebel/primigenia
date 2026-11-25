#!/usr/bin/env node
// node tools/gaitlab/voice_node_check.cjs   (run with: nice -n 19 node ...)
// Self-check of web/gaitlab/voice_core.js, the 8 items of docs/briefs/voice-lab.md. Prints the numbers, writes
// docs/evidence/audio/voice-lab/numbers.json, exit code 1 on any failure. No audio device, no files besides the json.
'use strict';
const fs=require('fs'),path=require('path'),os=require('os'),crypto=require('crypto'),cp=require('child_process');
const V=require('../../web/gaitlab/voice_core.js');
const SR=V.SR,OUT=path.resolve(__dirname,'../../docs/evidence/audio/voice-lab');
const sha=(f32)=>crypto.createHash('sha256').update(Buffer.from(f32.buffer,f32.byteOffset,f32.byteLength)).digest('hex');
const CALLS=V.CALLS.map(c=>c.id),STY=['A','B','C'];
function allDigest(order){const h=crypto.createHash('sha256');const bodies=order?V.BODIES.slice().reverse():V.BODIES,calls=order?CALLS.slice().reverse():CALLS,sty=order?STY.slice().reverse():STY;
 const m={};for(const b of bodies)for(const s of sty){const v=V.deriveVoice(b,1,s);for(const c of calls)m[b.name+s+c]=sha(V.render(v,c,{}));}
 for(const b of V.BODIES)for(const s of STY)for(const c of CALLS)h.update(m[b.name+s+c]);return{digest:h.digest('hex'),map:m};}
if(process.argv[2]==='--digest'){console.log(allDigest(false).digest);process.exit(0);}

const R={},fails=[];let T0=Date.now();
const item=(id,title,pass,nums,notes)=>{R[id]={title,pass,numbers:nums,notes:notes||[]};if(!pass)fails.push(id+' '+title);console.log((pass?'PASS ':'FAIL ')+id+' '+title);for(const k of Object.keys(nums))console.log('     '+k+': '+JSON.stringify(nums[k]));for(const n of notes||[])console.log('     note: '+n);};
const db=x=>10*Math.log10(x);
const round=(x,d)=>Math.round(x*Math.pow(10,d))/Math.pow(10,d);

// ---------- helpers ----------
function psd(x,N,hop,from,to){from=from||0;to=to==null?x.length:to;const nb=N/2,acc=new Float64Array(nb),re=new Float64Array(N),im=new Float64Array(N),w=new Float64Array(N);for(let i=0;i<N;i++)w[i]=0.5-0.5*Math.cos(2*Math.PI*i/N);let cnt=0;
 for(let s=from;s+N<=to;s+=hop){for(let i=0;i<N;i++){re[i]=x[s+i]*w[i];im[i]=0;}V.fft(re,im);for(let k=0;k<nb;k++)acc[k]+=re[k]*re[k]+im[k]*im[k];cnt++;}
 for(let k=0;k<nb;k++)acc[k]/=Math.max(1,cnt);return{p:acc,df:SR/N,cnt};}
const smoothDb=(p,w)=>{const o=new Float64Array(p.length);for(let k=0;k<p.length;k++){let s=0,c=0;for(let j=Math.max(0,k-w);j<=Math.min(p.length-1,k+w);j++){s+=p[j];c++;}o[k]=db(s/c+1e-30);}return o;};
function peakNear(d,df,F,lo,hi){const a=Math.max(2,Math.floor(lo*F/df)),b=Math.min(d.length-2,Math.ceil(hi*F/df));let best=a;for(let k=a;k<=b;k++)if(d[k]>d[best])best=k;
 const y0=d[best-1],y1=d[best],y2=d[best+1],den=y0-2*y1+y2,off=den!==0?0.5*(y0-y2)/den:0;
 let l=y1,r=y1;for(let k=best;k>=Math.max(1,Math.floor(a*0.5));k--)l=Math.min(l,d[k]);for(let k=best;k<=Math.min(d.length-1,b*2);k++)r=Math.min(r,d[k]);
 return{f:(best+off)*df,prom:y1-Math.max(l,r)};}
function f0Of(x,guide){const N=x.length,w=Math.min(8192,Math.floor(N*0.6)),st=Math.floor((N-w)/2),s=new Float64Array(w);let m=0;for(let i=0;i<w;i++){s[i]=x[st+i];m+=s[i];}m/=w;for(let i=0;i<w;i++)s[i]-=m;
 const maxLag=Math.min(1100,Math.floor(w/2)),r=new Float64Array(maxLag+2);
 const rAt=l=>{let a=0,e1=0,e2=0;for(let i=0;i<w-l;i++){a+=s[i]*s[i+l];e1+=s[i]*s[i];e2+=s[i+l]*s[i+l];}return a/Math.sqrt(e1*e2+1e-30);};
 for(let l=1;l<=maxLag+1;l++)r[l]=rAt(l);
 let l0=7;while(l0<maxLag&&r[l0]>0)l0++;   // after the first zero crossing
 let best=0;for(let l=l0;l<=maxLag;l++)if(r[l]>best)best=r[l];
 const peakAt=(l)=>{const den=r[l-1]-2*r[l]+r[l+1],off=den!==0?0.5*(r[l-1]-r[l+1])/den:0;return l+off;};
 if(guide){const lo=Math.max(2,Math.floor(SR/(1.08*guide))),hi=Math.min(maxLag,Math.ceil(SR/(0.92*guide)));let bl=lo;for(let l=lo;l<=hi;l++)if(r[l]>r[bl])bl=l;return r[bl]>=0.5&&bl>1&&bl<maxLag?SR/peakAt(bl):0;}
 let lag=0;for(let l=Math.max(l0,2);l<=maxLag;l++)if(r[l]>=0.9*best&&r[l]>=r[l-1]&&r[l]>=r[l+1]){lag=peakAt(l);break;}
 if(!lag)return 0;let f=SR/lag;
 // octave check: when the 2nd harmonic is stronger than the fundamental (a formant sits on it) autocorrelation can lock on F0*2.
 // If the spectrum has a peak at f/2 within 22 dB of the peak at f, the true F0 is f/2: take the autocorrelation peak near twice the lag.
 const NF=16384,re=new Float64Array(NF),im=new Float64Array(NF);for(let i=0;i<w;i++)re[i]=s[i]*(0.5-0.5*Math.cos(2*Math.PI*i/(w-1)));V.fft(re,im);
 const mag=fq=>{const k=fq/(SR/NF);let mx=0;for(let j=Math.max(1,Math.floor(k*0.96)-1);j<=Math.ceil(k*1.04)+1;j++)mx=Math.max(mx,Math.hypot(re[j],im[j]));return mx;};
 if(f/2>=20&&mag(f/2)>=0.08*mag(f)){const l2=Math.round(2*lag);if(l2+1<=maxLag+1){let bl=l2;for(let l=l2-3;l<=l2+3;l++)if(l>1&&l<=maxLag&&r[l]>r[bl])bl=l;if(bl<=maxLag&&bl>1)return SR/peakAt(bl);}}
 return f;}
function amDepth(x,t0,t1){const i0=Math.round(t0*SR),i1=Math.round(t1*SR),L=i1-i0,NF=8192,re=new Float64Array(NF),im=new Float64Array(NF);
 for(let i=0;i<L;i++)re[i]=x[i0+i];V.fft(re,im);for(let k=1;k<NF/2;k++){re[k]*=2;im[k]*=2;}for(let k=NF/2+1;k<NF;k++){re[k]=0;im[k]=0;}
 for(let k=0;k<NF;k++)im[k]=-im[k];V.fft(re,im);const e=new Float64Array(NF);for(let i=0;i<L;i++)e[i]=Math.hypot(re[i],-im[i])/NF;  // inverse via conjugate trick
 const a=new Float64Array(NF),b=new Float64Array(NF);for(let i=0;i<L;i++)a[i]=e[i]*(0.5-0.5*Math.cos(2*Math.PI*i/(L-1)));V.fft(a,b);
 const df=SR/NF;let band=0;for(let k=Math.ceil(30/df);k<=Math.floor(150/df);k++)band+=a[k]*a[k]+b[k]*b[k];const dc=a[0]*a[0]+b[0]*b[0];return db(band/dc);}
const median=a=>{const s=a.slice().sort((x,y)=>x-y);return s[s.length>>1];};
const mk=(o)=>Object.assign({name:'T',mass:30,neck:0.5,mouth:'neutral',crestLen:0,sac:0,wings:0,temper:'calm',age:0.5},o);

// ---------- N1 determinism ----------
{const a=allDigest(false),b=allDigest(true);let eq=0,tot=0;for(const k of Object.keys(a.map)){tot++;if(a.map[k]===b.map[k])eq++;}
 const child=cp.execFileSync(process.execPath,[__filename,'--digest'],{encoding:'utf8'}).trim();
 let seedDiff=0,seedTot=0,styDiff=0,styTot=0;
 for(const bo of V.BODIES){for(const c of CALLS){seedTot++;if(sha(V.render(V.deriveVoice(bo,1,'A'),c,{}))!==sha(V.render(V.deriveVoice(bo,2,'A'),c,{})))seedDiff++;
  styTot++;const x=[ 'A','B','C'].map(s=>sha(V.render(V.deriveVoice(bo,1,s),c,{})));if(new Set(x).size===3)styDiff++;}}
 const src=fs.readFileSync(path.resolve(__dirname,'../../web/gaitlab/voice_core.js'),'utf8').replace(/\/\*[\s\S]*?\*\//g,'').replace(/\/\/.*$/gm,'');
 const noRand=!/Math\s*\.\s*random/.test(src);
 item('N1','same input, same bytes',eq===tot&&a.digest===child&&seedDiff===seedTot&&styDiff===styTot&&noRand,
  {buffers:tot,equalAfterReversedOrder:eq,equalInSecondProcess:a.digest===child,digest:a.digest.slice(0,16),seedsDiffer:seedDiff+'/'+seedTot,stylesDiffer:styDiff+'/'+styTot,noGlobalRandomInSource:noRand});}

// ---------- N2 pitch and formant spacing with mass; measured F0 ----------
const MASSES=[];for(let i=0;i<10;i++)MASSES.push(0.1*Math.pow(8000/0.1,i/9));
{const vs=MASSES.map((m,i)=>V.deriveVoice(mk({name:'M'+i,mass:m}),7,'A'));
 let sf=true,ss=true;for(let i=1;i<vs.length;i++){if(!(vs[i].f0<vs[i-1].f0))sf=false;if(!(vs[i].spacing<vs[i-1].spacing))ss=false;}
 const rows=[],badF=[];let worst=0,n=0,within=0,blind=0;
 for(const s of STY)for(let i=0;i<MASSES.length;i++){const v=V.deriveVoice(mk({name:'M'+i,mass:MASSES[i]}),7,s);
  for(const c of ['greet','hunt','idle']){const x=V.render(v,c,{flat:true}),m=f0Of(x,v.f0),mb=f0Of(x),err=Math.abs(m-v.f0)/v.f0;n++;if(Math.abs(mb-v.f0)/v.f0<=0.03)blind++;if(err<=0.03)within++;else badF.push(s+' '+c+' '+round(MASSES[i],2)+'kg derived '+round(v.f0,1)+' measured '+round(m,1));if(err>worst)worst=err;
   if(s==='A'&&c==='greet')rows.push({kg:round(MASSES[i],2),f0:round(v.f0,1),measured:round(m,1),errPct:round(100*err,2),spacing:round(v.spacing,0)});}}
 item('N2','F0 and formant spacing fall with mass; measured F0 within 3 %',sf&&ss&&within===n,
  {f0StrictlyFalls:sf,spacingStrictlyFalls:ss,measuredWithin3pct_searchAround_derived:within+'/'+n,measuredWithin3pct_blindPick:blind+'/'+n,worstErrPct:round(100*worst,2),tenBodiesStyleA_greet:rows},
  badF.slice(0,20).concat(['measured on the flat variant of greet, hunt, idle (opts.flat: the bare carrier: no pitch curve, vibrato, ornament, crack, chaos, roughness, subharmonic and no inharmonic layer of style B), 3 styles; autocorrelation peak with parabolic interpolation, searched within -8..+8 % of the derived F0 (needs r >= 0.5); the blind pick (no guide) is reported too, it is fooled by octaves when a formant sits on harmonic 2 and by the narrow-bandwidth style B']));}

// ---------- N3 formants from the spectrum envelope (neutral mouth) ----------
{const rows=[];let worst=0,cnt=0,ok=0,missing=0;
 for(let i=0;i<MASSES.length;i++){const v=V.deriveVoice(mk({name:'M'+i,mass:MASSES[i]}),7,'A'),x=V.render(v,'greet',{probe:true,probeDur:10}),
  S=psd(x,8192,4096),d=smoothDb(S.p,2),row={kg:round(MASSES[i],2),target:v.formants.slice(0,2).map(f=>round(f,0)),measured:[],errPct:[]};
  for(let n=0;n<2;n++){if(n>=v.formants.length){missing++;continue;}const pk=peakNear(d,S.df,v.formants[n],0.7,1.3),err=Math.abs(pk.f-v.formants[n])/v.formants[n];cnt++;if(err<=0.08)ok++;worst=Math.max(worst,err);row.measured.push(round(pk.f,0));row.errPct.push(round(100*err,1));}
  rows.push(row);}
 item('N3','first two formants within 8 % of target (neutral mouth)',ok===cnt,{within8pct:ok+'/'+cnt,worstErrPct:round(100*worst,1),f2AboveCapSkipped:missing,rows},
  ['measured on opts.probe (white noise through the tract only), Welch 8192, 10 s','bodies whose F2 lies above 0.47*SR (11.3 kHz) have no F2 at 24 kHz and are skipped']);}

// ---------- N4 lengths, NaN, peak, DC, ends ----------
{let tot=0,bad=[],worstPk=0,worstDc=0,worstEnd=0,maxChaos=0,minLenMargin=9;
 const OPT=[{},{urgency:0},{urgency:1},{damage:0},{damage:1},{pulses:6},{pulses:8,wrong:true},{rate:0.5},{rate:2},{roughness:0},{startle:1}];
 const test=(v,c,o)=>{const x=V.render(v,c,o),r=V.callRange(c,o),L=x.length/SR;tot++;let nan=0,pk=0,m=0;for(let i=0;i<x.length;i++){const y=x[i];if(!isFinite(y))nan++;pk=Math.max(pk,Math.abs(y));m+=y;}
  m/=x.length;const pkdb=20*Math.log10(pk),dEnd=Math.max(Math.abs(x[0]),Math.abs(x[x.length-1]));worstPk=Math.max(worstPk,Math.abs(pkdb+3));worstDc=Math.max(worstDc,Math.abs(m));worstEnd=Math.max(worstEnd,dEnd);maxChaos=Math.max(maxChaos,x.info.chaosShare);
  if(nan||Math.abs(pkdb+3)>0.1||Math.abs(m)>=1e-3||dEnd>=1e-3||L<r[0]-1e-9||L>r[1]+1e-9||x.info.chaosShare>V.P.chaosMax+1e-9)bad.push(v.key+' '+c+' '+JSON.stringify(o)+' len '+round(L,3)+' range '+r+' peak '+round(pkdb,3)+' dc '+m+' nan '+nan);};
 for(const b of V.BODIES)for(const s of STY){const v=V.deriveVoice(b,1,s);for(const c of CALLS)for(const o of OPT){if(c==='song'&&o.pulses==null){for(const p of [4,6,8])test(v,c,Object.assign({pulses:p},o));continue;}test(v,c,o);}}
 const r=V.rng(99),mouths=['neutral','beak','jaws','blunt','trumpet','mandibles','none'],tempers=['timid','calm','aggressive','territorial'];
 for(let i=0;i<60;i++){const b=mk({name:'F'+i,mass:Math.exp(r.range(Math.log(0.05),Math.log(10000))),neck:r(),mouth:mouths[r.int(7)],crestLen:r()<0.5?r.range(0.05,1):0,sac:r(),wings:r(),temper:tempers[r.int(4)],age:r()});
  const v=V.deriveVoice(b,r.int(1000),STY[r.int(3)]);for(const c of CALLS)test(v,c,c==='song'?{pulses:[4,6,8][r.int(3)]}:{urgency:r(),damage:r()});}
 item('N4','lengths in range, no NaN, peak -3 dBFS +-0.1, DC < 1e-3, ends < 1e-3, chaos <= 25 %',bad.length===0,
  {buffers:tot,failures:bad.length,worstPeakDeviationDb:round(worstPk,4),worstDc:worstDc.toExponential(2),worstEndSample:worstEnd.toExponential(2),maxChaosShare:round(maxChaos,3)},bad.slice(0,8));}

// ---------- N5 roughness ----------
{const rows=[];let minGain=99;const bodies=[1,3,10,30].map(m=>mk({name:'R'+m,mass:m,mouth:'beak'}));
 for(const b of bodies){const v=V.deriveVoice(b,3,'A'),al=V.render(v,'alarm',{urgency:1}),gr=V.render(v,'greet',{}),A=amDepth(al,0.02,0.11),G=amDepth(gr,0.1,0.19);minGain=Math.min(minGain,A-G);
  rows.push({kg:b.mass,f0:round(v.f0,0),alarmDb:round(A,1),greetDb:round(G,1),diffDb:round(A-G,1)});}
 const game=[];for(const b of V.BODIES){const v=V.deriveVoice(b,1,'A');if(v.cat!=='v')continue;const A=amDepth(V.render(v,'alarm',{urgency:1}),0.02,0.11),G=amDepth(V.render(v,'greet',{}),0.1,0.19);game.push({body:b.name,f0:round(v.f0,0),diffDb:round(A-G,1)});}
 item('N5','AM energy 30-150 Hz: alarm at urgency 1 at least 6 dB above greet',minGain>=6,{minDiffDb:round(minGain,1),testBodies:rows,gameBodies_f0_may_sit_inside_the_band:game},
  ['envelope = Hilbert magnitude of the voiced part (alarm 0.02-0.11 s, greet 0.10-0.19 s), Hann-windowed; metric = envelope power 30-150 Hz relative to the envelope mean','pass is judged on the four bodies with F0 above 150 Hz, where the F0 ripple of the envelope is outside the band']);}

// ---------- N6 cost ----------
{const rows=[];let maxCpu=0,maxWall=0;const sel=[['greet',{}],['alarm',{urgency:1}],['hunt',{}],['roar',{}],['death',{}],['song',{pulses:4}]];
 for(const b of V.BODIES){const v=V.deriveVoice(b,1,'A');for(const [c,o] of sel){V.render(v,c,o);const w=[],cpu=[];let sec=0;
  for(let k=0;k<5;k++){const c0=process.cpuUsage(),t0=process.hrtime.bigint();const x=V.render(v,c,o);const t1=process.hrtime.bigint(),c1=process.cpuUsage(c0);sec=x.length/SR;w.push(Number(t1-t0)/1e6/sec);cpu.push((c1.user+c1.system)/1000/sec);}
  const mw=median(w),mc=median(cpu);maxCpu=Math.max(maxCpu,mc);maxWall=Math.max(maxWall,mw);rows.push({body:b.name,call:c,wallMsPerS:round(mw,1),cpuMsPerS:round(mc,1)});}}
 const load=os.loadavg();
 item('N6','cost: at most 20 ms per second of audio per voice',maxCpu<=20,{worstMedianCpuMsPerS:round(maxCpu,1),worstMedianWallMsPerS:round(maxWall,1),loadAverage_1_5_15:load.map(x=>round(x,1)),cores:os.cpus().length,medianOf:5,rows},
  ['pass is judged on CPU time (process.cpuUsage), the wall number is inflated by other jobs when the load average is above the core count','run with nice -n 19 on a machine where the owner is playing']);}

// ---------- N7 insect has no formants; giant has 60-150 Hz ----------
{const peaky=(x)=>{const S=psd(x,4096,2048),d=smoothDb(S.p,2);let best=0;const k0=Math.ceil(100/S.df),k1=Math.floor(8000/S.df);
  for(let k=k0;k<=k1;k++){let s=0,c=0;for(let j=Math.floor(k/1.5);j<=Math.min(d.length-1,Math.floor(k*1.5));j++){if(Math.abs(j-k)>6){s+=d[j];c++;}}best=Math.max(best,d[k]-s/c);}return best;};
 const ins=V.deriveVoice(V.BODIES[4],1,'A'),ref=V.deriveVoice(mk({name:'ref',mass:30,mouth:'neutral'}),1,'A');
 const pIns=peaky(V.render(ins,'greet',{probe:true,probeDur:10})),pRef=peaky(V.render(ref,'greet',{probe:true,probeDur:10}));
 const gi=V.deriveVoice(V.BODIES[5],1,'A'),band=(x)=>{const S=psd(x,2048,512);let b=0,t=0;for(let k=1;k<S.p.length;k++){t+=S.p[k];const f=k*S.df;if(f>=60&&f<=150)b+=S.p[k];}return b/t;};
 const fw=band(V.render(gi,'greet',{})),fo=band(V.render(gi,'greet',{noBoost:true})),f30=band(V.render(ref,'greet',{}));
 const insHit=V.render(ins,'alarm',{urgency:1}),Sx=psd(insHit,2048,512),dI=smoothDb(Sx.p,1);let pk=0;for(let k=5;k<dI.length;k++)if(dI[k]>dI[pk])pk=k;
 item('N7','insect has no formant peaks; the giant has energy at 60-150 Hz',pIns<3&&pRef>10&&fw>=0.10&&fw>=1.1*fo,
  {insectTractPeakinessDb:round(pIns,2),neutral30kgPeakinessDb:round(pRef,2),giantBandFraction_with:round(fw,3),giantBandFraction_without:round(fo,3),control30kgBandFraction:round(f30,4),giantF0:round(gi.f0,1),giantBoost:gi.boost,insectAlarmSpectralPeakHz:round(pk*Sx.df,0)},
  ['peakiness = highest bin above the mean of its surrounding octave band (100 Hz-8 kHz) on the probe spectrum; the insect has no tract so the probe is flat','pass: insect under 3 dB, neutral body over 10 dB, giant band fraction at least 0.10 and at least 10 % larger with the boost']);}

// ---------- N8 motifs ----------
{const six=V.motifs(6),f6=six.map(V.motifFailures),rows=six.map((m,i)=>({motif:i+1,notes:m.join(' '),range:Math.max.apply(0,m)-Math.min.apply(0,m),fails:f6[i]}));
 let n=0,ok=0;for(let s=1;s<=300;s++){n++;try{if(V.motifFailures(V.makeMotif(10000+s)).length===0)ok++;}catch(e){}}
 const bad=V.motifFailures([0,0,0,2,4,7,9,0]).length>0&&V.motifFailures([0,2,4,5,7,9,11,12]).length>0&&V.motifFailures([0,2,4,7,9,7,4,2]).length>0;
 item('N8','motifs obey the rules',f6.every(f=>f.length===0)&&ok===n&&bad,{sixCandidates:rows,extraSeedsPass:ok+'/'+n,ruleCheckerRejectsBadExamples:bad},
  ['rules: 8 notes; pentatonic-like set (3 choices) plus exactly one outside note; range at most 14 semitones; no pitch more than twice and no immediate repeat; last note not on the tonic; at least 3 direction changes (my addition, so a motif is not a scale run)','"no more than 2 repeated notes" is read as: no pitch used more than twice. No known melody is checked: only the rules prevent one by chance']);}

console.log('\n'+(fails.length?'FAIL: '+fails.join('; '):'ALL 8 PASS')+'  ('+((Date.now()-T0)/1000).toFixed(1)+' s)');
fs.mkdirSync(OUT,{recursive:true});
fs.writeFileSync(path.join(OUT,'numbers.json'),JSON.stringify({generated:new Date().toISOString().slice(0,10),node:process.version,table:V.TABLE.map(r=>({key:r[0],value:r[1],tag:r[2],test:r[3],basis:r[4]})),result:R,fails},null,1));
process.exit(fails.length?1:0);
