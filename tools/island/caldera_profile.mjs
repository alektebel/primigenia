// node tools/island/caldera_profile.mjs dump [azimuths...]: radial profile from the crater centre (0,0): r, height, slope deg
import { loadDump, deg } from './terrain_dump.mjs';
const [, , path, ...az] = process.argv, T = loadDump(path);
const azs = az.length ? az.map(Number) : [0, 45, 90, 135, 180, 225, 270, 315];
for (const a of azs) {
  const c = Math.cos(a * Math.PI / 180), s = Math.sin(a * Math.PI / 180); let line = `az ${String(a).padStart(3)}:`;
  for (let r = 170; r <= 330; r += 5) { const x = r * c, z = r * s; line += ` ${r}:${T.ground(x, z).toFixed(0)}/${deg(T.grade(x, z)).toFixed(0)}`; }
  console.log(line);
}
