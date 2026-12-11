// Telas da interface (desktop e celular com toque) no Chromium headless.
// Uso: node tools/serve.mjs 8080 & node tests/ui.mjs [pasta-de-saida]
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');

const out = process.argv[2] || 'shots';
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--autoplay-policy=no-user-gesture-required'] });
const errors = [];
const failures = [];

async function run(label, ctxOpts) {
  const ctx = await browser.newContext(ctxOpts);
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() === 'error') errors.push(`${label}: ${m.text()}`); });
  page.on('pageerror', (e) => errors.push(`${label}: ${e}`));
  await page.goto('http://localhost:8080/');
  await page.waitForTimeout(300);
  await page.screenshot({ path: `${out}/${label}-00-menu.png` });
  await page.evaluate(() => window.__mmStart(false, { creatureDelay: 1e9 }));
  const ev = (fn) => page.evaluate(fn);
  const snap = async (name, settle = 0.4) => {
    await page.evaluate((s) => window.__mm.step(s, {}), settle);
    await page.waitForTimeout(150);
    await page.screenshot({ path: `${out}/${label}-${name}.png` });
  };
  const place = (c, r, lc, lr) => ev(`(() => { const g = window.__mm.game; const p = g.grid.center(${c}, ${r}); const t = g.grid.center(${lc}, ${lr}); g.player.x = p.x; g.player.z = p.z; g.player.yaw = Math.atan2(-(t.x - p.x), -(t.z - p.z)); g.player.pitch = -0.15; })()`);

  // pega lanterna (toast) e fica de frente para o rádio (prompt)
  await place(3, 1, 4, 1);
  await ev(() => window.__mm.game.interact());
  await place(1, 3, 1, 4);
  await snap('01-hud-prompt');
  await ev(() => window.__mm.game.interact());
  // kit médico e sinalizador para o inventário
  await ev(() => { const g = window.__mm.game; g.inventory.medkits = 1; g.inventory.noisemakers = 2; });
  // ferido + criatura caçando por perto -> alerta
  await ev(() => {
    const g = window.__mm.game; const k = g.creature; const c = g.grid.center(2, 6);
    k.x = c.x; k.z = c.z; k.submerged = false; k.setState('perseguicao'); k.stun(99); window.__mm.view.creature.emerge = 1;
    g.handleCreatureEvent({ type: 'catch', how: 'contact' });
  });
  await place(2, 3, 2, 6);
  await snap('02-ferido-alerta', 0.3);
  const hp = await ev(() => window.__mm.game.health);
  if (hp !== 40) failures.push(`${label}: vida depois do ataque = ${hp}, esperado 40`);
  await ev(() => { const g = window.__mm.game; const k = g.creature; k.x = 0; k.z = 0; k.submerged = true; k.setState('oculta'); k.stunT = 0; });

  await ev(() => window.__mmUI.openOverlay('inventory'));
  await page.waitForTimeout(150);
  await page.screenshot({ path: `${out}/${label}-03-inventario.png` });
  // usa o kit pelo botão da tela
  await page.click('#inv-grid .slot:nth-child(3)');
  await page.click('#inv-use');
  const hp2 = await ev(() => window.__mm.game.health);
  if (hp2 !== 90) failures.push(`${label}: vida depois do kit = ${hp2}, esperado 90`);
  await ev(() => window.__mmUI.closeOverlay());

  await place(2, 6, 12, 7);
  await snap('04-corredor', 1);
  await ev(() => window.__mmUI.openOverlay('mapscreen'));
  await page.waitForTimeout(150);
  await page.screenshot({ path: `${out}/${label}-05-mapa.png` });
  await ev(() => window.__mmUI.openOverlay('pause'));
  await page.waitForTimeout(100);
  await page.screenshot({ path: `${out}/${label}-06-pausa.png` });
  await ev(() => window.__mmUI.openOverlay('settings'));
  await page.waitForTimeout(100);
  await page.screenshot({ path: `${out}/${label}-07-config.png` });
  await ev(() => window.__mmUI.closeOverlay());

  // objeto do Tripo visto de perto: armário e console
  await place(15, 3, 15, 1);
  await snap('08-armario', 0.3);
  await place(2, 10, 1, 11);
  await snap('09-console', 0.3);
  await place(8, 2, 9, 3);
  await snap('10-mesas', 0.3);

  // criatura do Tripo
  await ev(() => {
    const g = window.__mm.game; const k = g.creature; const c = g.grid.center(13, 7);
    k.x = c.x; k.z = c.z; k.submerged = false; k.setState('patrulha'); k.yaw = Math.PI / 2; k.speedNow = 1.5; window.__mm.view.creature.emerge = 1;
    g.flashlight.on = true;
  });
  await place(9, 7, 13, 7);
  await ev(() => { window.__mm.game.player.pitch = 0.05; });
  await snap('11-criatura', 0.5);

  // morte
  await ev(() => { const g = window.__mm.game; g.health = 35; g.handleCreatureEvent({ type: 'catch', how: 'contact' }); });
  await page.waitForTimeout(150);
  await page.screenshot({ path: `${out}/${label}-12-morte.png` });
  const st = await ev(() => window.__mm.game.state);
  if (st !== 'dead') failures.push(`${label}: ataque com vida baixa não matou (estado ${st})`);
  await ctx.close();
}

await run('desktop', { viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
await run('celular', { ...devices['Pixel 7'], viewport: { width: 915, height: 412 }, isMobile: true, hasTouch: true });
console.log('falhas:', failures.length ? failures : 'nenhuma');
console.log('erros no console:', errors.length ? errors : 'nenhum');
await browser.close();
process.exit(failures.length === 0 && errors.length === 0 ? 0 : 1);
