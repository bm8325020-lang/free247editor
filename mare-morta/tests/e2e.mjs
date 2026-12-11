// Teste no navegador real (Chromium headless): carrega, joga por API e tira screenshots.
// Uso: node tools/serve.mjs 8080 & node tests/e2e.mjs [pasta-de-saida]
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const out = process.argv[2] || 'shots';
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--autoplay-policy=no-user-gesture-required'] });
const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
const errors = [];
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
page.on('pageerror', (e) => errors.push(String(e)));
await page.goto('http://localhost:8080/');
await page.screenshot({ path: `${out}/00-menu.png` });
await page.evaluate(() => window.__mmStart(false, { creatureDelay: 1e9 }));
await page.waitForTimeout(500);

const shot = async (name, fn, settle = 0.5) => {
  await page.evaluate(fn);
  await page.evaluate((s) => window.__mm.step(s, {}), settle);
  await page.waitForTimeout(200);
  await page.screenshot({ path: `${out}/${name}.png` });
};
const place = (c, r, lc, lr, pitch = 0) => `(() => { const g = window.__mm.game; const p = g.grid.center(${c}, ${r}); const t = g.grid.center(${lc}, ${lr}); g.player.x = p.x; g.player.z = p.z; g.player.yaw = Math.atan2(-(t.x - p.x), -(t.z - p.z)); g.player.pitch = ${pitch}; })()`;
const act = (code) => `(() => { const g = window.__mm.game; ${code} })()`;

await shot('01-despertar-escuro', place(2, 2, 2, 4));
await shot('02-lanterna', place(3, 1, 4, 1) + ';' + act('g.interact();'));
await shot('03-radio', place(1, 3, 1, 4) + ';' + act('g.interact();'), 3);
await shot('04-porta-corredor', place(2, 4, 2, 5) + ';' + act('g.interact();'), 1.2);
await shot('05-corredor', place(2, 6, 12, 7), 0.5);
await shot('06-porta-estanque-travada', place(14, 7, 14, 8) + ';' + act('g.interact();'), 0.3);
await shot('07-bomba', place(3, 8, 3, 9) + ';' + act('g.interact();') + ';' + place(2, 11, 1, 11) + ';' + act('g.interact();'), 1);
await shot('08-reservatorio-drenado', act('window.__mm.step(21, {});') + ';' + place(14, 7, 14, 8) + ';' + act('g.interact();'), 1.5);
await shot('09-dentro-reservatorio', place(14, 9, 10, 15, -0.2), 0.3);
await shot('10-criatura-de-perto', act(`const k = g.creature; const c = g.grid.center(13, 7); k.x = c.x; k.z = c.z; k.submerged = false; k.state = 'escuta'; k.yaw = Math.PI/2; window.__mm.view.creature.emerge = 1;`) + ';' + place(9, 7, 13, 7, 0.08), 0.6);
await shot('11-bobina', place(10, 15, 10, 16, -0.4) + ';' + act('g.interact();'), 0.3);
await shot('12-armario', act(`const k=g.creature; k.x=0; k.z=0; k.submerged=true; k.state='oculta';`) + ';' + place(15, 2, 15, 1) + ';' + act('g.interact();'), 0.5);
await shot('13-energia', act('g.unhide();') + ';' + place(25, 11, 26, 11) + ';' + act('g.inventory.component = true; g.interact();'), 2);
await shot('14-corredor-alagando', place(24, 7, 27, 6), 6);
await shot('15-elevador', place(26, 6, 27, 6) + ';' + act('g.interact();') + ';' + place(29, 6, 30, 6) + ';' + act('g.creature.setState("oculta"); g.creature.timer=999; g.climax.hunted = true; g.interact();'), 1);
await page.evaluate(() => window.__mm.step(9, {}));
await page.waitForTimeout(200);
await page.screenshot({ path: `${out}/16-vitoria.png` });
const state = await page.evaluate(() => window.__mm.game.state);
console.log('estado final:', state);
console.log('erros no console:', errors.length ? errors : 'nenhum');
await browser.close();
process.exit(state === 'won' && errors.length === 0 ? 0 : 1);
