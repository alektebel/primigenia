#!/usr/bin/env node
// NODE_PATH=/home/diego/Desarrollo/cpore-wt/_agent/node_modules nice -n 19 timeout 600 node tools/gaitlab/voice_capture.cjs [outDir]
// One page at a time, file://, SwiftShader only, Chrome muted (--mute-audio): nothing reaches the speakers.
// Page check + screenshots (JPG) at 1280 and 390 px of every tab, written to docs/evidence/audio/voice-lab/ with page_check.json.
// Runs the page from a packed folder (tools/gaitlab/voice_pack.cjs) so the self-contained claim is tested too.
const {chromium}=require('playwright');
const fs=require('fs'),path=require('path'),os=require('os'),cp=require('child_process'),{pathToFileURL}=require('url');
const root=path.resolve(__dirname,'../..'),out=path.resolve(process.argv[2]||path.join(root,'docs/evidence/audio/voice-lab'));
const chrome=process.env.CHROME||'/home/diego/.cache/ms-playwright/chromium-1243/chrome-linux64/chrome';
const pack=fs.mkdtempSync(path.join(os.tmpdir(),'voice-pack-'))+'/voice-lab';
cp.execFileSync(process.execPath,[path.join(__dirname,'voice_pack.cjs'),pack],{stdio:'ignore'});
const URL_=pathToFileURL(path.join(pack,'index.html')).href;
const TABS=['voices','free','scene','theme','picks'];
const R={packedFolder:pack,checks:{}};const ok=(k,v,d)=>{R.checks[k]={pass:!!v,detail:d};console.log((v?'PASS ':'FAIL ')+k+(d!==undefined?'  '+JSON.stringify(d):''));};
(async()=>{let browser;try{
 fs.mkdirSync(out,{recursive:true});
 browser=await chromium.launch({executablePath:chrome,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--mute-audio']});
 const errors=[],requests=[];
 const open=async(ctx)=>{const p=await ctx.newPage();p.on('pageerror',e=>errors.push(String(e)));p.on('console',m=>{if(m.type()==='error')errors.push(m.text());});p.on('request',r=>requests.push(r.url()));p.on('requestfailed',r=>errors.push('failed '+r.url()));
  await p.goto(URL_);await p.waitForFunction(()=>window.__ready,null,{timeout:60000});return p;};
 const shot=async(p,name,full)=>{await p.waitForTimeout(250);await p.screenshot({path:path.join(out,name),type:'jpeg',quality:82,fullPage:!!full});};
 const sizes=[{w:1280,h:900,tag:'1280'},{w:390,h:844,tag:'390'}];
 for(const sz of sizes){
  const ctx=await browser.newContext({viewport:{width:sz.w,height:sz.h}});const p=await open(ctx);
  // no sound before a click
  const pre=await p.evaluate(()=>({ctx:__voice.ctx()===null,started:__voice.started()}));if(sz.tag==='1280')ok('no audio context before the first click',pre.ctx&&pre.started===0,pre);
  // Voices
  await p.click('.play[data-bi="2"][data-c="alarm"]');await p.waitForTimeout(150);await p.click('.play[data-bi="5"][data-c="roar"]');await p.waitForTimeout(150);await p.click('.play[data-bi="0"][data-c="song"]');
  await p.waitForTimeout(300);await shot(p,'voices_'+sz.tag+'.jpg',false);
  // Free body
  await p.click('#t-free');await p.evaluate(()=>{const el=document.querySelector('#f-mass');el.value=700;el.dispatchEvent(new Event('input',{bubbles:true}));el.dispatchEvent(new Event('change',{bubbles:true}));});
  await p.waitForTimeout(300);await shot(p,'free_'+sz.tag+'.jpg',true);
  // Scene
  await p.click('#t-scene');await p.click('[data-sc="alarm"]');await p.waitForTimeout(2600);await shot(p,'scene_'+sz.tag+'.jpg',true);await p.click('#stop');
  // Theme: set own notes
  await p.click('#t-theme');for(let c=0;c<8;c++)await p.click('#own button[data-c="'+c+'"][data-r="'+[0,3,5,7,10,7,5,12][c]+'"]');await p.click('[data-ms="1"][data-bi="1"]');await shot(p,'theme_'+sz.tag+'.jpg',true);
  // Picks: styles, redo, motif, tests
  await p.click('#t-picks');
  await p.evaluate(()=>{const r=document.querySelector('input[name="ps-Hatchling"]');r.checked=true;r.dispatchEvent(new Event('change',{bubbles:true}));});
  await p.check('input[data-redo="pain"]');await p.fill('#redoNote','too shrill');await p.check('input[name="pm"][value="2"]');
  await p.click('#szNew');for(let i=0;i<10;i++)await p.click('[data-szo]:not([disabled])');
  await p.click('#mnNew');for(let i=0;i<12;i++){await p.click('#mnPlay');await p.click('[data-ans="alarm"]');}
  await shot(p,'picks_'+sz.tag+'.jpg',true);
  const J=await p.inputValue('#pickJson');
  // overflow, audio
  const over=await p.evaluate(()=>({sw:document.documentElement.scrollWidth,iw:innerWidth}));ok('no horizontal page scroll at '+sz.tag,over.sw<=over.iw,over);
  if(sz.tag==='1280'){
   R.pickJson=J;let pj;try{pj=JSON.parse(J);}catch(e){}ok('picks line is valid JSON with all six parts',pj&&pj.styles&&pj.redo&&'motif' in pj&&pj.sizeTest&&pj.meaningTest&&'roughMax' in pj&&'sentinelRate' in pj,pj);
   // audio really ran (muted at the browser): level seen at the analyser after the limiter
   await p.click('#t-voices');let mx=0;await p.click('.play[data-bi="0"][data-c="hunt"]');for(let i=0;i<10;i++){await p.waitForTimeout(60);mx=Math.max(mx,await p.evaluate(()=>window.__level||0));}
   const au=await p.evaluate(()=>({state:__voice.ctx().state,started:__voice.started(),master:__voice.S.vol}));ok('WebAudio ran muted: sources started and level seen after the limiter',au.started>0&&mx>0.02,Object.assign({maxLevel:+mx.toFixed(3)},au));
   ok('master volume starts at 30 %',au.master===30,au.master);
   // keyboard reaches every tab
   await p.reload();await p.waitForFunction(()=>window.__ready);await p.focus('#t-voices');const seen=[];
   for(let i=0;i<5;i++){seen.push(await p.evaluate(()=>[...document.querySelectorAll('[role=tab]')].find(t=>t.getAttribute('aria-selected')==='true').dataset.tab));await p.keyboard.press('ArrowRight');}
   ok('arrow keys walk through all five tabs',JSON.stringify(seen)===JSON.stringify(TABS),seen);
   const reach={};for(const t of TABS){await p.click('#t-'+t);await p.focus('#t-'+t);await p.keyboard.press('Tab');await p.keyboard.press('Tab');reach[t]=await p.evaluate(t=>{const a=document.activeElement,pan=document.getElementById('p-'+t);return !!(a&&pan.contains(a))||a&&a.closest('#bar')!=null;},t);}
   ok('Tab moves on from every tab',Object.values(reach).every(Boolean),reach);
   await p.click('#t-voices');await p.focus('body');await p.keyboard.press(']');const afterKey=await p.evaluate(()=>__voice.S.tab);ok('bracket key changes tab',afterKey==='free',afterKey);
   // keys 1-6 and q..p and space
   await p.click('#t-voices');await p.focus('body');await p.keyboard.press('3');await p.keyboard.press('t');await p.waitForTimeout(100);const k1=await p.evaluate(()=>({cur:__voice.S.cur,last:__voice.S.last}));await p.keyboard.press('Space');await p.waitForTimeout(100);
   ok('key 3 selects body, t plays hunt, space replays',k1.cur===2&&k1.last&&k1.last.callId==='hunt'&&await p.evaluate(()=>__voice.started())>=2,k1);
   // reduced-startle slider and roughness change the render (cache key) and do not throw
   await p.evaluate(()=>{const s=document.querySelector('#startle');s.value=100;s.dispatchEvent(new Event('input',{bubbles:true}));const r=document.querySelector('#rough');r.value=0;r.dispatchEvent(new Event('input',{bubbles:true}));});
   await p.click('.play[data-bi="2"][data-c="alarm"]');
   // stars + picks survive reload
   await p.locator('.star[data-star^="Hatchling|"]').first().click();
   await p.click('#t-picks');await p.evaluate(()=>{const r=document.querySelector('input[name="ps-Garfio"]');r.checked=true;r.dispatchEvent(new Event('change',{bubbles:true}));});
   const before=await p.inputValue('#pickJson');await p.reload();await p.waitForFunction(()=>window.__ready);await p.click('#t-picks');const after=await p.inputValue('#pickJson');
   ok('stars and picks survive a reload',before===after&&JSON.parse(after).stars.length>=1&&JSON.parse(after).styles.Garfio,{before:JSON.parse(before).stars,after:JSON.parse(after).stars,garfio:JSON.parse(after).styles.Garfio,rough:JSON.parse(after).roughMax});
  }
  await ctx.close();}
 // blocked storage
 {const ctx=await browser.newContext({viewport:{width:1280,height:900}});await ctx.addInitScript(()=>{Object.defineProperty(window,'localStorage',{get(){throw new DOMException('blocked','SecurityError');}});});
  const e0=errors.length,p=await open(ctx);await p.click('.play[data-bi="0"][data-c="greet"]');await p.locator('.star[data-star^="Hatchling|"]').first().click();await p.click('#t-picks');
  await p.evaluate(()=>{const r=document.querySelector('input[name="ps-Zanco"]');r.checked=true;r.dispatchEvent(new Event('change',{bubbles:true}));});
  const J=JSON.parse(await p.inputValue('#pickJson'));const st=await p.evaluate(()=>({blocked:!__voice.storageOk()}));
  ok('blocked storage does not break the page (page works, picks live in memory)',errors.length===e0&&st.blocked&&J.stars.length===1&&J.styles.Zanco,{newErrors:errors.length-e0,blocked:st.blocked,stars:J.stars,zanco:J.styles.Zanco});await ctx.close();}
 ok('no console or page error in any run',errors.length===0,errors.slice(0,5));
 const bad=requests.filter(u=>!u.startsWith('file://'+pack)&&!u.startsWith('data:'));ok('only files of the packed folder were requested (self-contained, no external host)',bad.length===0,{requests:Array.from(new Set(requests.map(u=>path.basename(u)))),outside:bad});
}catch(e){console.error('CAPTURE ERROR',e);R.error=String(e);}finally{if(browser)await browser.close();}
 R.pass=!R.error&&Object.values(R.checks).every(c=>c.pass);fs.writeFileSync(path.join(out,'page_check.json'),JSON.stringify(R,null,1));console.log(R.pass?'PAGE CHECK PASS':'PAGE CHECK FAIL');process.exit(R.pass?0:1);})();
