// ISL-C round 2 evidence: the same cameras on greybox (turned -90 degrees so its pass faces east) | round 1 | round 2, 1280 x 720 per panel, hstack with labels.
// CPU ray-march of the sim-grid dumps (orbit_render.mjs); the cameras are those of godot/devtools/tools/isl_c_stills.gd presets (caldera frame: x east, z south, pass east).
//   node tools/island/make_triptychs.mjs outdir [--palette natural|gate] [--only nest-E,valley-floor] [--r2 dump] [--r1 dump] [--grey dump]
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
import { loadDump } from './terrain_dump.mjs';
const a = process.argv.slice(2), o = (k, d) => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : d; };
const out = a[0], pal = o('--palette', 'natural'), only = o('--only', '') ? o('--only').split(',') : null;
const D = { grey: o('--grey', 'build/isl-c2/grey-s1.dump'), r1: o('--r1', 'build/isl-c2/r1-s1.dump'), r2: o('--r2', 'build/isl-c2/r2.dump') };
fs.mkdirSync(out, { recursive: true });
const G = { grey: loadDump(D.grey), r1: loadDump(D.r1), r2: loadDump(D.r2) };
const gh = (k, x, z) => k === 'grey' ? G.grey.ground(z, -x) : G[k].ground(x, z);          // greybox read turned: caldera (x, z) <- greybox (z, -x)
const prm = JSON.parse(fs.readFileSync('tools/island/caldera_params.json', 'utf8')).caldera, c = prm.centre;
const crest = az => { let best = null; for (const p of prm.crown.pts) if (!best || Math.abs(((p[0] - az + 540) % 360) - 180) < Math.abs(((best[0] - az + 540) % 360) - 180)) best = p; return [c[0] + best[1] * Math.cos(best[0] * Math.PI / 180), c[1] + best[1] * Math.sin(best[0] * Math.PI / 180)]; };
const toward = (cp, d) => { const dx = c[0] - cp[0], dz = c[1] - cp[1], l = Math.hypot(dx, dz); return [cp[0] + dx / l * d, cp[1] + dz / l * d]; };
// name: [camera xz, eye above ground, look xz, look above ground, both versions?]
const nest = [0, 0];
const views = {
  'nest-N': [nest, 2, [0, -200], 12], 'nest-E': [nest, 2, [200, 0], 12], 'nest-S': [nest, 2, [0, 200], 12], 'nest-W': [nest, 2, [-200, 0], 12],
  'valley-floor': [[60, -40], 1.8, [160, -20], 25], 'pass-guard-out': [[174, 5], 1.8, [400, 0], 20], 'coloso-in': [[255, 0], 1.8, [0, 0], 20],
  'plug-from-gap': [[290, 0], 1.8, [770, 5], 60], 'caldera-floor-back': [[420, 120], 1.8, [0, 0], 60],
};
const r2only = { 'floor-to-north-sector': -92, 'floor-to-east-sector': -8, 'floor-to-south-sector': 96, 'floor-to-hold-NE': -50, 'floor-to-hold-west': 150 };
for (const [name, az] of Object.entries(r2only)) { const cp = crest(az); views[name] = [toward(cp, 520), 1.8, cp, 40, true]; }
const render = (key, dump, rot, cam, file) => {
  const [cxz, eye, lxz, lh] = cam;
  const look = [lxz[0], gh(key, lxz[0], lxz[1]) + lh, lxz[1]];
  const args = ['tools/island/orbit_render.mjs', '--still', '--dump', dump, '--pos', `${cxz[0]},@${eye},${cxz[1]}`, '--look', look.join(','), '--fov', '77.6', '--size', '1280x720', '--palette', pal, '--out', file];
  if (pal === 'gate') args.push('--band', '54,57', '--hold', '72');
  if (rot) args.push('--rotate', String(rot));
  const r = spawnSync('node', args, { stdio: ['ignore', 'ignore', 'inherit'] }); if (r.status) throw new Error('render failed ' + file);
};
for (const [name, cam] of Object.entries(views)) {
  if (only && !only.includes(name)) continue;
  const f = k => `${out}/${pal === 'gate' ? 'gate-' : ''}${name}-${k}.jpg`;
  if (cam[4]) { render('r2', D.r2, 0, cam, f('r2')); fs.copyFileSync(f('r2'), `${out}/${pal === 'gate' ? 'gate-' : ''}${name}.jpg`); fs.unlinkSync(f('r2')); console.log(name, 'round 2 only'); continue; }
  render('grey', D.grey, -90, cam, f('grey')); render('r1', D.r1, 0, cam, f('r1')); render('r2', D.r2, 0, cam, f('r2'));
  const lab = (i, t) => `drawtext=text='${t}':x=14:y=12:fontsize=26:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=6`;
  const fc = `[0:v]${lab(0, 'greybox (turned)')}[a];[1:v]${lab(1, 'round 1')}[b];[2:v]${lab(2, 'round 2')}[c];[a][b][c]hstack=inputs=3`;
  const r = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-i', f('grey'), '-i', f('r1'), '-i', f('r2'), '-filter_complex', fc, '-q:v', '4', `${out}/${pal === 'gate' ? 'gate-' : ''}${name}.jpg`]);
  if (r.status) throw new Error('hstack failed ' + name);
  for (const k of ['grey', 'r1', 'r2']) fs.unlinkSync(f(k));
  console.log(name, 'ok');
}
