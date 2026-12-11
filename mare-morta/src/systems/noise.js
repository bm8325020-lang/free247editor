// SoundDetectionSystem: eventos de ruído que a criatura pode ouvir.
// O som "chega" com loud - distância; paredes no caminho tiram NOISE.wallPenalty.
// Fontes de ruído ambiente (bomba, alarme) mascaram sons menores por perto.

import { NOISE } from '../config.js';

export class NoiseSystem {
  constructor(grid) {
    this.grid = grid;
    this.pending = [];
    this.ambient = new Map();
    this.time = 0;
  }

  emit(x, z, loud, kind, meta = {}) {
    const e = { x, z, loud, kind, t: this.time, source: 'player', ...meta };
    this.pending.push(e);
    return e;
  }

  setAmbient(id, src) {
    if (src) this.ambient.set(id, src);
    else this.ambient.delete(id);
  }

  ambientAt(x, z) {
    let sum = 0;
    for (const s of this.ambient.values()) {
      const d = Math.hypot(s.x - x, s.z - z);
      sum += s.level * Math.max(0, 1 - d / s.radius);
    }
    return sum;
  }

  // Intensidade percebida num ponto. <= 0 = inaudível.
  perceived(ev, lx, lz) {
    const d = Math.hypot(ev.x - lx, ev.z - lz);
    let p = ev.loud - d;
    // Portas soam dos dois lados da abertura: sem penalidade de parede.
    if (!ev.portal && !this.grid.los(ev.x, ev.z, lx, lz)) p -= NOISE.wallPenalty;
    return p;
  }

  flush(dt = 0) {
    this.time += dt;
    const out = this.pending;
    this.pending = [];
    return out;
  }
}
