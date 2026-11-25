// Capture sheets of the night lab: one frame sheet per moment, plus eye tiers, modes, grounds, phone. Usage: node tools/night/sheet.js <outdir> [names comma list]
const { chromium } = require('playwright'); const path = require('path'), fs = require('fs');
const out = process.argv[2], only = (process.argv[3] || '').split(',').filter(Boolean);
const SHEETS = {
  new: { scene: 'new', view: 'compare', mode: 'gaze', moons: 2 }, full: { scene: 'full', view: 'compare', mode: 'gaze', moons: 2 },
  dusk: { scene: 'dusk', view: 'compare', mode: 'gaze', moons: 2 }, summit: { scene: 'summit', view: 'compare', mode: 'gaze', moons: 2 }, lake: { scene: 'lake', view: 'compare', mode: 'gaze', moons: 2 },
  eye_new: { scene: 'new', view: 'compare', mode: 'eye', moons: 2 }, eye_full: { scene: 'full', view: 'compare', mode: 'eye', moons: 2 },
  moonclose: { scene: 'full', view: 'compare', mode: 'gaze', zoom: 'close' },
  tiers_planet: { scene: 'dusk', view: 'tiers', body: 0 }, tiers_moon: { scene: 'dusk', view: 'tiers', body: 1 }, tiers_moonlet: { scene: 'dusk', view: 'tiers', body: 2 },
  lake_moon: { scene: 'lake', view: 'compare', mode: 'gaze', elong: 120, t: 0 },
  ground_none: { scene: 'dusk', view: 'single', variant: 'A', fg: 0 },
  moon_phases: null
};
(async () => {
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({ executablePath: '/home/diego/.cache/ms-playwright/chromium-1243/chrome-linux64/chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const pg = await b.newPage({ viewport: { width: 1280, height: 900 } }); const errs = [];
  pg.on('pageerror', e => errs.push('PAGE ' + String(e).slice(0, 300))); pg.on('console', m => { if (m.type() === 'error') errs.push(m.text().slice(0, 300)); });
  await pg.goto('file://' + path.resolve(__dirname, '../../web/gaitlab/night_lab.html'));
  await pg.waitForFunction('window.__ready', null, { timeout: 60000 });
  for (const [k, o] of Object.entries(SHEETS)) {
    if (!o || (only.length && !only.includes(k))) continue;
    await pg.evaluate(o2 => { NLab.S.fg = null; NLab.S.zoom = 'wide'; NLab.S.elong = null; NLab.S.body = 0; NLab.set(Object.assign({ view: 'compare', mode: 'gaze', moons: 2, t: 0 }, o2)); }, o);
    await pg.waitForTimeout(150);
    await (await pg.$('#stage')).screenshot({ path: path.join(out, k + '.jpg'), type: 'jpeg', quality: 72 });
    console.log('shot', k);
  }
  console.log('errors', errs.length ? errs.join('\n') : 'none'); await b.close();
})();
