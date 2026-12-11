import { Game } from '../src/game.js';

// Gerador determinístico para testes reprodutíveis.
export function seeded(seed = 1) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function newGame(opts = {}) {
  return new Game({ rand: seeded(opts.seed ?? 7), creatureDelay: opts.creatureDelay ?? 1e9 });
}

// Coloca o jogador num tile e o vira para outro tile.
export function placePlayer(game, c, r, lookC = c, lookR = r + 1) {
  const p = game.grid.center(c, r);
  const t = game.grid.center(lookC, lookR);
  game.player.x = p.x;
  game.player.z = p.z;
  game.player.yaw = Math.atan2(-(t.x - p.x), -(t.z - p.z));
}

export function step(game, seconds, input = {}, dt = 1 / 30) {
  for (let t = 0; t < seconds; t += dt) game.update(dt, input);
}

export function useAt(game, c, r, lookC, lookR) {
  placePlayer(game, c, r, lookC, lookR);
  return game.interact();
}
