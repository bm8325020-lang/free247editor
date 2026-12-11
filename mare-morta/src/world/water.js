// WaterLevelManager: nível de água por zona (setor), sem simulação de fluido.
// Cada zona tem uma altura contínua (para o visual) e um nível lógico discreto
// (0 seco, 1 raso, 2 fundo) que a navegação, o jogador e a IA consultam.

import { WATER_HEIGHTS } from '../config.js';

export function levelFromHeight(h) {
  if (h >= 2.0) return 2;
  if (h >= 0.2) return 1;
  return 0;
}

export class WaterLevelManager {
  constructor(map) {
    this.map = map;
    this.zones = {};
    for (const z of map.zones) {
      const height = WATER_HEIGHTS[z.level];
      this.zones[z.id] = { id: z.id, rect: z.rect, height, from: height, target: height, t: 1, duration: 0, level: z.level };
    }
  }

  zoneAt(c, r) {
    if (c < 0 || r < 0 || c >= this.map.w || r >= this.map.h) return null;
    return this.map.zoneOf[r * this.map.w + c];
  }

  tileLevel(c, r) {
    const z = this.zoneAt(c, r);
    return z ? this.zones[z].level : 0;
  }

  tileHeight(c, r) {
    const z = this.zoneAt(c, r);
    return z ? this.zones[z].height : 0;
  }

  zoneLevel(id) {
    return this.zones[id].level;
  }

  // Muda o nível alvo de uma zona. duration 0 = instantâneo.
  setLevel(id, level, duration = 0) {
    const z = this.zones[id];
    z.from = z.height;
    z.target = WATER_HEIGHTS[level];
    z.duration = duration;
    z.t = duration > 0 ? 0 : 1;
    if (duration <= 0) {
      z.height = z.target;
      z.level = levelFromHeight(z.height);
    }
  }

  isChanging(id) {
    return this.zones[id].t < 1;
  }

  // Retorna as mudanças de nível lógico ocorridas neste passo.
  update(dt) {
    const changes = [];
    for (const z of Object.values(this.zones)) {
      if (z.t >= 1) continue;
      z.t = Math.min(1, z.t + dt / z.duration);
      const e = z.t * z.t * (3 - 2 * z.t);
      z.height = z.from + (z.target - z.from) * e;
      const lvl = levelFromHeight(z.height);
      if (lvl !== z.level) {
        changes.push({ id: z.id, from: z.level, to: lvl });
        z.level = lvl;
      }
    }
    return changes;
  }

  serialize() {
    const out = {};
    for (const z of Object.values(this.zones)) out[z.id] = z.target === z.height ? z.level : levelFromHeight(z.target);
    return out;
  }

  restore(levels) {
    for (const [id, lvl] of Object.entries(levels)) if (this.zones[id]) this.setLevel(id, lvl, 0);
  }
}
