// Opens the page with the network off and no sound device, plays every clip muted and reports the ones that do not play.
//   unshare -rn env -u PULSE_SERVER XDG_RUNTIME_DIR=/nonexistent node check_page.mjs <index.html> <profile dir> <shot.png>
import { spawn } from "node:child_process"; import fs from "node:fs";
const [page, profile, shot] = process.argv.slice(2);
spawn("ip", ["link", "set", "lo", "up"]); await new Promise(r => setTimeout(r, 500));
const c = spawn("google-chrome-stable", ["--headless=new", "--mute-audio", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--disable-gpu", "--no-sandbox", "--no-first-run",
  "--user-data-dir=" + profile, "--remote-debugging-port=9333", "--window-size=1500,2600", "about:blank"], { stdio: "ignore" });
let ok = false;
try {
  let t; for (let i = 0; i < 120 && !t; i++) { await new Promise(r => setTimeout(r, 500)); try { t = (await (await fetch("http://127.0.0.1:9333/json")).json()).find(x => x.type === "page"); } catch {} }
  const ws = new WebSocket(t.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
  let id = 0; const wait = {}, asked = [];
  ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id) wait[d.id](d.result); else if (d.method === "Network.requestWillBeSent") asked.push(d.params.request.url); };
  const send = (method, params = {}) => new Promise(r => { wait[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
  await send("Network.enable"); await send("Page.enable"); await send("Page.navigate", { url: "file://" + page }); await new Promise(r => setTimeout(r, 4000));
  const r = await send("Runtime.evaluate", { awaitPromise: true, returnByValue: true, expression: `(async()=>{const out=[];for(const v of document.querySelectorAll('video')){v.muted=true;
    let e='';try{await v.play();const t=Date.now();while(v.currentTime<0.4&&Date.now()-t<20000)await new Promise(r=>setTimeout(r,50));}catch(x){e=String(x)}
    out.push([v.getAttribute('src'),+v.duration.toFixed(2),v.currentTime>=0.4,v.webkitAudioDecodedByteCount>0,v.videoWidth,e]);v.pause();v.currentTime=0;v.load()}
    return {out,text:document.body.innerText,wide:document.documentElement.scrollWidth>innerWidth}})()` });
  const v = r.result.value; for (const o of v.out) console.log(o.join(" "));
  const bad = v.out.filter(o => !o[2] || !o[3] || o[1] < 2.95 || o[1] > 8.05), outside = asked.filter(u => !u.startsWith("file:") && !u.startsWith("data:"));
  console.log("clips", v.out.length, "bad", bad.length, "outside requests", outside.length, "sideways scroll", v.wide); console.log(v.text);
  fs.writeFileSync(shot, Buffer.from((await send("Page.captureScreenshot")).data, "base64")); ok = !bad.length && !outside.length;
} finally { c.kill(); }
process.exit(ok ? 0 : 1);
