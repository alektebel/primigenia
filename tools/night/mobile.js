// 400 px wide touch check of the night lab with software GL. Usage: node tools/night/mobile.js <outdir> [html path]
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path');
(async () => {
  const out = process.argv[2] || '/tmp/nl-mobile', html = process.argv[3] || path.resolve(__dirname, '../../web/gaitlab/night_lab.html'); fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({ executablePath: '/home/diego/.cache/ms-playwright/chromium-1243/chrome-linux64/chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const ctx = await b.newContext({ viewport: { width: 400, height: 800 }, hasTouch: true, isMobile: true, deviceScaleFactor: 1 }); const pg = await ctx.newPage(); const errs = [];
  pg.on('pageerror', e => errs.push(String(e))); pg.on('console', m => { if (m.type() === 'error') errs.push(m.text().slice(0, 300)); });
  await pg.goto('file://' + html); await pg.waitForFunction('window.__ready', null, { timeout: 60000 }); await pg.waitForTimeout(300);
  const shot = async n => pg.screenshot({ path: path.join(out, 'phone_' + n + '.jpg'), type: 'jpeg', quality: 70, fullPage: true });
  const ow = async n => console.log(n, JSON.stringify(await pg.evaluate(() => ({ sw: document.documentElement.scrollWidth, iw: innerWidth, over: [...document.querySelectorAll('body *')].filter(e => { const r = e.getBoundingClientRect(); return r.right > innerWidth + 1 && r.width > 0; }).map(e => e.id || e.tagName).slice(0, 5) }))));
  await shot('1_start_compare'); await ow('compare');
  await pg.tap('#cells .cell[data-v=D]', { position: { x: 100, y: 100 } }); await pg.waitForTimeout(400); await shot('2_single_D'); await ow('single');
  await pg.tap('#g-scene button:nth-child(5)'); await pg.waitForTimeout(400); await shot('3_summit'); await ow('summit');
  await pg.tap('#g-view button:nth-child(4)'); await pg.waitForTimeout(400); await shot('4_tiers'); await ow('tiers');
  console.log('touch targets under 36px', JSON.stringify(await pg.evaluate(() => [...document.querySelectorAll('button')].filter(b => b.getBoundingClientRect().height < 36).map(b => b.textContent.slice(0, 12)))));
  console.log('errors', errs.length ? errs.join('\n') : 'none'); await b.close();
})();
