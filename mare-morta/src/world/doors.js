// DoorSystem: portas comuns, porta estanque (pressão) e comporta (energia).
// As regras de abertura vêm de fora (Game), para o sistema não depender de água ou energia.

const SPEED = 1.8; // fração da animação por segundo

export class Door {
  constructor(def) {
    this.id = def.id;
    this.c = def.c;
    this.r = def.r;
    this.type = def.type;
    this.axis = def.axis;
    this.open = false;
    this.locked = def.type === 'bulkhead';
    this.jammedOpen = false;
    this.progress = 0;
  }

  // Bloqueia passagem e visão enquanto não estiver quase toda aberta.
  blocking() {
    return this.progress < 0.85;
  }

  // A criatura abre portas comuns sozinha; as outras só se já estiverem abertas.
  creaturePassable() {
    if (this.type === 'normal') return true;
    return this.open;
  }
}

export class DoorSystem {
  constructor(defs, rules = {}) {
    this.doors = defs.map((d) => new Door(d));
    this.byTile = new Map(this.doors.map((d) => [`${d.c},${d.r}`, d]));
    this.rules = rules;
  }

  at(c, r) {
    return this.byTile.get(`${c},${r}`) || null;
  }

  get(id) {
    return this.doors.find((d) => d.id === id);
  }

  canOpen(door, who) {
    if (door.type === 'normal') return { ok: true };
    if (this.rules.canOpen) return this.rules.canOpen(door, who);
    return { ok: !door.locked };
  }

  open(door, who = 'player') {
    if (door.open) return { ok: true, changed: false };
    const res = this.canOpen(door, who);
    if (!res.ok) return { ...res, changed: false };
    door.open = true;
    return { ok: true, changed: true };
  }

  close(door, occupied = false) {
    if (!door.open) return { ok: true, changed: false };
    if (door.jammedOpen) return { ok: false, reason: 'A comporta travou aberta.', changed: false };
    if (occupied) return { ok: false, reason: 'Tem algo no caminho.', changed: false };
    door.open = false;
    return { ok: true, changed: true };
  }

  update(dt) {
    for (const d of this.doors) {
      const target = d.open ? 1 : 0;
      if (d.progress < target) d.progress = Math.min(target, d.progress + SPEED * dt);
      else if (d.progress > target) d.progress = Math.max(target, d.progress - SPEED * dt);
    }
  }

  serialize() {
    return Object.fromEntries(this.doors.map((d) => [d.id, { open: d.open, locked: d.locked, jammedOpen: d.jammedOpen }]));
  }

  restore(s) {
    for (const d of this.doors) {
      const v = s[d.id];
      if (!v) continue;
      d.open = v.open;
      d.locked = v.locked;
      d.jammedOpen = v.jammedOpen;
      d.progress = v.open ? 1 : 0;
    }
  }
}
