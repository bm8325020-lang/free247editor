// Simula a fuga final com um bot (input real de movimento) em 40 seeds por estratégia.
// Uso: node tools/balance-climax.mjs   — serve para calibrar o clímax depois de mudar números.
import { Game } from '../src/game.js';
import { seeded } from '../tests/helpers.mjs';

// Bot: segue um caminho de tiles com input real (WASD), e usa E nos pontos certos.
function steer(g, tx, tz, mode) {
  const p = g.player;
  const dx = tx - p.x, dz = tz - p.z;
  p.yaw = Math.atan2(-dx, -dz);
  return { forward: 1, sprint: mode === 'sprint', crouch: mode === 'crouch' };
}
function walkTo(g, c, r, mode, maxT = 40) {
  const path = g.grid.findPath(g.grid.tileOf(g.player.x, g.player.z), { c, r }, 'player');
  if (!path) return 'nopath';
  for (const n of path.slice(1)) {
    const t = g.grid.center(n.c, n.r);
    let k = 0;
    while (Math.hypot(t.x - g.player.x, t.z - g.player.z) > 0.25) {
      g.update(1 / 30, steer(g, t.x, t.z, mode));
      if (g.state !== 'playing') return g.state;
      if (++k > maxT * 30) return 'stuck';
    }
  }
  return 'ok';
}
function face(g, c, r) { const t = g.grid.center(c, r); g.player.yaw = Math.atan2(-(t.x - g.player.x), -(t.z - g.player.z)); }

function run(seed, mode, opts = {}) {
  const g = new Game({ rand: seeded(seed), creatureDelay: 1e9 });
  // estado: tudo feito até ter a bobina, parado na frente do painel
  g.flashlight.owned = true; g.flashlight.on = !opts.dark; g.radio.owned = true;
  g.objectives.restore(['flashlight', 'radio', 'pump', 'component']);
  g.water.setLevel('reservoir', 1, 0); g.pump.done = true;
  g.doors.get('d_corr_elec').open = true; g.doors.get('d_corr_elec').progress = 1;
  g.inventory.component = true; g.inventory.noisemakers = opts.nm ? 1 : 0;
  const f = g.grid.center(25, 11); g.player.x = f.x; g.player.z = f.z; face(g, 26, 11);
  g.interact();
  if (!g.power) return 'no-power';
  if (opts.nm) { face(g, 22, 9); g.throwNoisemaker(); }
  let r = walkTo(g, 26, 6, mode); if (r !== 'ok') return r;
  face(g, 27, 6); g.interact();
  for (let i = 0; i < 30; i++) g.update(1/30, {});
  r = walkTo(g, 29, 6, mode); if (r !== 'ok') return r;
  face(g, 30, 6); g.interact();
  for (let i = 0; i < 30 * 10 && g.state === 'playing'; i++) g.update(1 / 30, {});
  return g.state;
}
for (const [mode, opts] of [['sprint', {}], ['walk', {}], ['crouch', {}], ['sprint', { nm: true }], ['crouch', { dark: true }]]) {
  const res = {};
  for (let s = 1; s <= 40; s++) { const o = run(s, mode, opts); res[o] = (res[o] || 0) + 1; }
  console.log(mode, JSON.stringify(opts), res);
}
