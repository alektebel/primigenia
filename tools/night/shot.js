// Quick capture for the night lab with software GL. Usage: node tools/night/shot.js <out.jpg> [json opts] [width] [height]
const { chromium } = require('playwright'); const path = require('path');
(async () => {
  const out = process.argv[2], opts = JSON.parse(process.argv[3] || '{}'), W = +(process.argv[4] || 1280), H = +(process.argv[5] || 900);
  const b = await chromium.launch({ executablePath: '/home/diego/.cache/ms-playwright/chromium-1243/chrome-linux64/chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const pg = await b.newPage({ viewport: { width: W, height: H } }); const errs = [];
  pg.on('pageerror', e => errs.push('PAGE ' + String(e).slice(0, 400))); pg.on('console', m => { if (m.type() === 'error' || m.type() === 'warning') errs.push(m.type() + ' ' + m.text().slice(0, 600)); });
  await pg.goto('file://' + path.resolve(__dirname, '../../web/gaitlab/night_lab.html'));
  await pg.waitForFunction('window.__ready', null, { timeout: 60000 });
  await pg.evaluate(o => NLab.set(o), opts); await pg.waitForTimeout(200);
  await (await pg.$('#stage')).screenshot({ path: out, type: 'jpeg', quality: 80 });
  console.log('errors', errs.length ? errs.join('\n') : 'none'); await b.close();
})();
