#!/usr/bin/env node
// node tools/gaitlab/voice_pack.cjs [outDir]
// Makes the voice lab a self-contained folder: index.html + voice_core.js, relative paths only, no external host.
// Open index.html straight from the folder (file://), or serve the folder as is. Prints what it did, exit 1 if an external reference is found.
const fs=require('fs'),path=require('path'),os=require('os'),cp=require('child_process');
const root=path.resolve(__dirname,'../..'),src=path.join(root,'web/gaitlab');
const out=path.resolve(process.argv[2]||path.join(root,'build/voice-lab'));
fs.mkdirSync(out,{recursive:true});
let html=fs.readFileSync(path.join(src,'voice.html'),'utf8');
fs.writeFileSync(path.join(out,'index.html'),html);
fs.copyFileSync(path.join(src,'voice_core.js'),path.join(out,'voice_core.js'));
fs.writeFileSync(path.join(out,'READ-ME.txt'),'Primigenia creature voice lab. Open index.html in a browser (double click). Nothing is downloaded and nothing leaves the page.\nNo sound plays before your first click; the volume starts at 30 %. Picks are kept in this browser; the Picks tab has the one line to send back.\n');
// no external hosts: every src/href/url()/import must be relative; no fetch/XHR to http(s)
const bad=[];
for(const f of ['index.html','voice_core.js']){const t=fs.readFileSync(path.join(out,f),'utf8');
 for(const m of t.matchAll(/(?:src|href)\s*=\s*["']([^"']+)["']|url\(\s*["']?([^)"']+)|import\s*\(?\s*["']([^"']+)|fetch\(\s*["']([^"']+)|open\(\s*["'][A-Z]+["']\s*,\s*["']([^"']+)/g)){
  const u=m[1]||m[2]||m[3]||m[4]||m[5];if(/^(?:[a-z]+:)?\/\//i.test(u)||/^\//.test(u))bad.push(f+': '+u);}
 const urls=t.match(/https?:\/\/[^\s"'<>)]+/g)||[];for(const u of urls)bad.push(f+': mentions '+u);}
const files=fs.readdirSync(out).map(f=>f+' '+fs.statSync(path.join(out,f)).size+' B');
console.log('packed into '+out+'\n  '+files.join('\n  '));
let zip='';try{const z=path.join(path.dirname(out),path.basename(out)+'.zip');fs.rmSync(z,{force:true});try{cp.execFileSync('zip',['-qr',z,path.basename(out)],{cwd:path.dirname(out),stdio:'ignore'});}catch(e){cp.execFileSync('python3',['-m','zipfile','-c',z,path.basename(out)],{cwd:path.dirname(out)});}zip=z;}catch(e){}
console.log(zip?'zip: '+zip:'zip not available: send the folder as is');
console.log(bad.length?'EXTERNAL REFERENCES:\n  '+bad.join('\n  '):'no external host, no absolute path');
process.exit(bad.length?1:0);
