// Grid: consultas espaciais (bloqueio, linha de visão) e A* com dutos.

import { TILE } from '../config.js';

const DIRS = [
  [1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1],
  [1, 1, Math.SQRT2], [1, -1, Math.SQRT2], [-1, 1, Math.SQRT2], [-1, -1, Math.SQRT2],
];

class MinHeap {
  constructor() { this.a = []; }
  get size() { return this.a.length; }
  push(item) {
    const a = this.a;
    a.push(item);
    let i = a.length - 1;
    while (i > 0) {
      const p = (i - 1) >> 1;
      if (a[p].f <= a[i].f) break;
      [a[p], a[i]] = [a[i], a[p]];
      i = p;
    }
  }
  pop() {
    const a = this.a;
    const top = a[0];
    const last = a.pop();
    if (a.length > 0) {
      a[0] = last;
      let i = 0;
      for (;;) {
        const l = 2 * i + 1;
        const r = l + 1;
        let m = i;
        if (l < a.length && a[l].f < a[m].f) m = l;
        if (r < a.length && a[r].f < a[m].f) m = r;
        if (m === i) break;
        [a[m], a[i]] = [a[i], a[m]];
        i = m;
      }
    }
    return top;
  }
}

export class Grid {
  constructor(map, water, doors, ductSpeedRatio = 0.4) {
    this.map = map;
    this.water = water;
    this.doors = doors;
    this.w = map.w;
    this.h = map.h;
    // Dutos: arestas extras entre grades. Custo menor que andar (a criatura é rápida dentro deles).
    this.links = new Map();
    for (const { a, b } of map.ductLinks) {
      const cost = Math.hypot(a.c - b.c, a.r - b.r) * ductSpeedRatio;
      this.addLink(a, b, cost);
      this.addLink(b, a, cost);
    }
  }

  addLink(a, b, cost) {
    const k = this.idx(a.c, a.r);
    if (!this.links.has(k)) this.links.set(k, []);
    this.links.get(k).push({ c: b.c, r: b.r, cost });
  }

  idx(c, r) { return r * this.w + c; }
  inBounds(c, r) { return c >= 0 && r >= 0 && c < this.w && r < this.h; }
  isWall(c, r) { return !this.inBounds(c, r) || this.map.tiles[this.idx(c, r)] === '#'; }
  solid(c, r) { return this.map.solids.get(this.idx(c, r)) || null; }

  blocksPlayer(c, r) {
    if (this.isWall(c, r) || this.solid(c, r)) return true;
    const d = this.doors.at(c, r);
    if (d && d.blocking()) return true;
    return this.water.tileLevel(c, r) >= 2;
  }

  blocksCreature(c, r) {
    if (this.isWall(c, r) || this.solid(c, r)) return true;
    const d = this.doors.at(c, r);
    return !!(d && !d.creaturePassable());
  }

  blocksSight(c, r) {
    if (this.isWall(c, r)) return true;
    const s = this.solid(c, r);
    if (s && s.tall) return true;
    const d = this.doors.at(c, r);
    return !!(d && d.blocking());
  }

  tileOf(x, z) { return { c: Math.floor(x / TILE), r: Math.floor(z / TILE) }; }
  center(c, r) { return { x: (c + 0.5) * TILE, z: (r + 0.5) * TILE }; }

  los(ax, az, bx, bz) {
    const a = this.tileOf(ax, az);
    const b = this.tileOf(bx, bz);
    const d = Math.hypot(bx - ax, bz - az);
    const n = Math.max(1, Math.ceil(d / 0.2));
    for (let i = 1; i < n; i++) {
      const t = i / n;
      const p = this.tileOf(ax + (bx - ax) * t, az + (bz - az) * t);
      if ((p.c === a.c && p.r === a.r) || (p.c === b.c && p.r === b.r)) continue;
      if (this.blocksSight(p.c, p.r)) return false;
    }
    return true;
  }

  // Vizinho livre mais próximo de um tile bloqueado (ex.: armário).
  nearestOpen(c, r, blocked) {
    if (!blocked(c, r)) return { c, r };
    for (const [dc, dr] of DIRS) if (!blocked(c + dc, r + dr)) return { c: c + dc, r: r + dr };
    return null;
  }

  // A* em 8 direções, sem cortar quinas. agent: 'creature' | 'player'.
  // Retorna [{c, r, duct}] do início ao fim, ou null.
  findPath(from, to, agent = 'creature', maxNodes = 4000) {
    const blocked = agent === 'creature' ? (c, r) => this.blocksCreature(c, r) : (c, r) => this.blocksPlayer(c, r);
    const goal = this.nearestOpen(to.c, to.r, blocked);
    if (!goal) return null;
    const start = { c: from.c, r: from.r };
    const startKey = this.idx(start.c, start.r);
    const goalKey = this.idx(goal.c, goal.r);
    if (startKey === goalKey) return [{ c: start.c, r: start.r, duct: false }];

    const g = new Map([[startKey, 0]]);
    const came = new Map();
    const open = new MinHeap();
    const hScale = agent === 'creature' ? 0.4 : 1;
    const h = (c, r) => {
      const dx = Math.abs(c - goal.c);
      const dy = Math.abs(r - goal.r);
      return (Math.max(dx, dy) + (Math.SQRT2 - 1) * Math.min(dx, dy)) * hScale;
    };
    open.push({ k: startKey, c: start.c, r: start.r, f: h(start.c, start.r) });
    const closed = new Set();
    let visited = 0;

    while (open.size) {
      const cur = open.pop();
      if (closed.has(cur.k)) continue;
      if (cur.k === goalKey) break;
      closed.add(cur.k);
      if (++visited > maxNodes) return null;
      const gc = g.get(cur.k);

      for (const [dc, dr, base] of DIRS) {
        const nc = cur.c + dc;
        const nr = cur.r + dr;
        if (blocked(nc, nr)) continue;
        if (dc !== 0 && dr !== 0 && (blocked(cur.c + dc, cur.r) || blocked(cur.c, cur.r + dr))) continue;
        let cost = base;
        if (agent === 'creature' && this.water.tileLevel(nc, nr) >= 1) cost *= 0.75;
        this.relax(cur, nc, nr, gc + cost, false, g, came, open, h, closed);
      }
      if (agent === 'creature') {
        for (const l of this.links.get(cur.k) || []) {
          this.relax(cur, l.c, l.r, gc + l.cost, true, g, came, open, h, closed);
        }
      }
    }

    if (!came.has(goalKey)) return null;
    const path = [];
    let k = goalKey;
    while (k !== startKey) {
      const step = came.get(k);
      path.push({ c: k % this.w, r: Math.floor(k / this.w), duct: step.duct });
      k = step.from;
    }
    path.push({ c: start.c, r: start.r, duct: false });
    return path.reverse();
  }

  relax(cur, nc, nr, ng, duct, g, came, open, h, closed) {
    const nk = this.idx(nc, nr);
    if (closed.has(nk)) return;
    if (ng < (g.get(nk) ?? Infinity)) {
      g.set(nk, ng);
      came.set(nk, { from: cur.k, duct });
      open.push({ k: nk, c: nc, r: nr, f: ng + h(nc, nr) });
    }
  }
}
