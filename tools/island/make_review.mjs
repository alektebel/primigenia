// ISL-C round 3: docs/evidence/island/isl-c3/review.html, a static page with relative links (triptychs, videos, W table, escape table, verdict).
//   node tools/island/make_review.mjs [dir=docs/evidence/island/isl-c3]
// Reads from dir: verdict.md (plain text paragraphs), walls.json ({greybox,r1,r2}: crater and caldera W results), gate-test.txt, step1-movement.txt,
// triptychs/*.jpg, gate-bands/*.jpg, profiles-*.svg, maps/*.jpg, videos.json ({name,file,note} list; files under ../../../../build/isl-c2/videos).
import fs from 'node:fs';
import path from 'node:path';
const dir = process.argv[2] || 'docs/evidence/island/isl-c3';
const rd = (f, d = '') => fs.existsSync(path.join(dir, f)) ? fs.readFileSync(path.join(dir, f), 'utf8') : d;
const esc = s => s.replace(/[&<>]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));
const ls = sub => fs.existsSync(path.join(dir, sub)) ? fs.readdirSync(path.join(dir, sub)).filter(f => /\.(jpg|svg)$/.test(f)).sort() : [];
const walls = fs.existsSync(path.join(dir, 'walls.json')) ? JSON.parse(rd('walls.json')) : null;
const f1 = v => (typeof v === 'number' && isFinite(v)) ? (Math.abs(v) < 2 ? v.toFixed(2) : v.toFixed(1)) : '-';
const rowsW = [
  ['W1 crest height range / sd (m); elevation range (deg)', 'W1', w => `${f1(w.crest_h_range_m)} / ${f1(w.crest_h_std_m)}; ${f1(w.crest_elev_range_deg)}`, 'crater >= 35 / 9; 7 &nbsp; caldera >= 70 / 18; 6'],
  ['W2 crest radius sd (m); lobes 2-5 share; above-8 share', 'W2', w => `${f1(w.crest_r_std_m)}; ${f1(w.r_harmonics.low_2_5_max)}; ${f1(w.r_harmonics.above_8_max)}`, '>= 12 / 40; <= .45; <= .10'],
  ['W3 inner rise steeper than 60: median / p90; mid height frac (p20); azimuths with mid >= target (%)', 'W3', w => `${f1(w.steep60_share_median)} / ${f1(w.steep60_share_p90)}; ${f1(w.steep_mid_frac_ge)}; ${f1(w.azimuths_mid_ge_target_pct)}`, 'crater <= .30 / .40; >= .75 at 80% &nbsp; caldera <= .25 / .35; >= .80'],
  ['W4 rim pixels steeper than 60 in the panorama: mean / max (%)', 'W4', w => `${f1(w.steep60_share_pct_mean)} / ${f1(w.steep60_share_pct_max)}`, 'crater <= 20 &nbsp; caldera <= 15'],
  ['W5 three zones in order (% of azimuths)', 'W5', w => f1(w.three_zones_pct), '>= 80'],
];
let wt = '';
if (walls) for (const mode of ['crater', 'caldera']) {
  const cols = mode === 'crater' ? ['greybox', 'r1', 'r2', 'r3'] : ['r1', 'r2', 'r3'];
  wt += `<h3>${mode}</h3><table><tr><th>number</th>${cols.map(c => `<th>${c === 'r1' ? 'round 1' : c === 'r2' ? 'round 2' : c === 'r3' ? 'round 3' : 'greybox'}</th>`).join('')}<th>target</th></tr>`;
  for (const [label, key, fmt, tgt] of rowsW) wt += `<tr><td>${label}</td>${cols.map(c => `<td>${walls[c]?.[mode] ? fmt(walls[c][mode][key]) : '-'}</td>`).join('')}<td>${tgt}</td></tr>`;
  wt += '</table>';
}
const imgs = (sub, cls = '') => ls(sub).filter(f => f.endsWith('.jpg')).map(f => `<figure class="${cls}"><a href="${sub}/${f}"><img src="${sub}/${f}" loading="lazy"></a><figcaption>${f.replace(/\.jpg$/, '')}</figcaption></figure>`).join('');
const vids = fs.existsSync(path.join(dir, 'videos.json')) ? JSON.parse(rd('videos.json')).map(v => `<figure><video src="${v.file}" controls loop muted preload="metadata" width="960"></video><figcaption>${esc(v.name)} ${esc(v.note || '')}</figcaption></figure>`).join('') : '';
const svgs = ls('.').filter(f => f.endsWith('.svg')).map(f => `<figure><img src="${f}" style="max-width:100%"><figcaption>${f}</figcaption></figure>`).join('');
const html = `<!doctype html><meta charset="utf-8"><title>ISL-C round 3: mountain or wall?</title>
<style>body{font:15px/1.5 system-ui,sans-serif;max-width:1500px;margin:1.5rem auto;padding:0 1rem;color:#222}h1,h2{margin-top:2rem}figure{margin:1rem 0}img,video{max-width:100%;border:1px solid #ccc}figcaption{font-size:12px;color:#666}
table{border-collapse:collapse;font-size:13px}td,th{border:1px solid #ccc;padding:3px 8px;text-align:left}pre{background:#f5f5f0;padding:.6rem;overflow:auto;font-size:12px}.verdict{background:#fffbe8;border-left:4px solid #c9a227;padding:.5rem 1rem}</style>
<h1>ISL-C round 3: does it still read as a wall?</h1>
<div class="verdict">${rd('verdict.md', 'verdict not written yet').split(/\n\n+/).map(p => `<p>${esc(p)}</p>`).join('')}</div>
<h2>1. Videos (round 3 first) (orbit; CPU height-field render of the sim grid)</h2>${vids}
<h2>2. Game stills (Godot, software GL), greybox | round 1 | round 2 | round 3</h2>${imgs('sheets')}<h2>2b. CPU height-field panels, same camera</h2>${imgs('triptychs')}
<h2>3. Slope bands as the sim reads them (green walkable for the starter, yellow to 54, orange 54-57 the climbable band, red to 72, dark red 72 and over)</h2>${imgs('gate-bands')}
<h2>4. Wall-likeness numbers</h2>${wt || '<p>walls.json missing</p>'}
<h2>5. Profiles at 8 azimuths</h2>${svgs}
<h2>6. Maps</h2>${imgs('maps')}
<h2>7. Who gets out (door table with real moves)</h2><pre>${esc(rd('gate-test.txt', 'gate test not run yet'))}</pre>
<h2>8. Movement limits per body (step 1)</h2><pre>${esc(rd('step1-movement.txt'))}</pre>`;
fs.writeFileSync(path.join(dir, 'review.html'), html); console.log('wrote', path.join(dir, 'review.html'));
