// CreatureAI — O ECO.
// Máquina de estados guiada por estímulos. Ele não sabe onde o jogador está:
// só sabe o que ouviu (memória curta) e o que viu (luz e movimento de perto).
// Vantagem na água, dutos inundados que o jogador não usa, e imita vozes que ouviu.

import { CREATURE } from '../config.js';

export const S = {
  HIDDEN: 'oculta',
  PATROL: 'patrulha',
  LISTEN: 'escuta',
  INVESTIGATE: 'investigacao',
  APPROACH: 'aproximacao',
  HUNT: 'caca',
  CHASE: 'perseguicao',
  SEARCH: 'busca',
  RETURN: 'retorno',
};

export const STATE_LABEL = {
  oculta: 'Oculta',
  patrulha: 'Patrulha',
  escuta: 'Escuta',
  investigacao: 'Investigação',
  aproximacao: 'Aproximação',
  caca: 'Caça',
  perseguicao: 'Perseguição',
  busca: 'Busca',
  retorno: 'Retorno à água',
};

// Falas que ele já tinha ouvido dos funcionários antes do jogador chegar.
export const BASE_MIMIC = [
  'Tem alguém aí? Eu tô preso... por favor.',
  'Rafael? É você? Responde.',
  'Me ajuda... perto do reservatório...',
  'Tá tudo bem. Pode sair agora.',
  'Davi, para de bater no cano.',
  'Canal 4... alguém no canal 4?',
];

const MIMIC_STATES = new Set([S.PATROL, S.INVESTIGATE, S.APPROACH, S.SEARCH]);

export class Creature {
  constructor(world, opts = {}) {
    this.world = world; // { grid, water, doors, map, noise }
    this.rand = opts.rand || Math.random;
    const lair = world.map.grates.find((g) => g.id === 'g_lair');
    this.lair = world.grid.center(lair.c, lair.r);
    this.x = this.lair.x;
    this.z = this.lair.z;
    this.yaw = 0;
    this.state = S.HIDDEN;
    this.prevState = S.HIDDEN;
    this.stateT = 0;
    this.timer = opts.initialHidden ?? 55;
    this.submerged = true;
    this.duct = null;
    this.path = null;
    this.pathI = 0;
    this.lookT = null;
    this.waitT = 0;
    this.target = null;
    this.memory = [];
    this.lastHeard = null;
    this.suspicion = 0;
    this.aggression = 0;
    this.seeMeter = 0;
    this.visibleNow = false;
    this.lastKnown = null;
    this.lostT = 0;
    this.repathT = 0;
    this.sawHide = null;
    this.patrolLeft = 0;
    this.lastPatrol = null;
    this.searchT = 0;
    this.searchPoints = [];
    this.inspecting = null;
    this.mimicT = 10;
    this.breathT = 1;
    this.sloshT = 4;
    this.speedNow = 0;
    this.learned = [];
    this.events = [];
    this.stunT = 0;
  }

  // Depois de ferir o jogador, ele recua um instante (o jogador ganha uma chance de fugir).
  stun(t) {
    this.stunT = t;
    this.path = null;
  }

  get tile() {
    return this.world.grid.tileOf(this.x, this.z);
  }

  inWater() {
    const t = this.tile;
    return this.world.water.tileLevel(t.c, t.r) >= 1;
  }

  setState(s) {
    if (s === this.state) return;
    this.events.push({ type: 'state', from: this.state, to: s });
    this.prevState = this.state;
    this.state = s;
    this.stateT = 0;
    this.lookT = null;
    this.waitT = 0;
    this.path = null;
    this.inspecting = null;
    if (s !== S.CHASE) this.repathT = 0;
  }

  remember(stim) {
    this.memory.push(stim);
    if (this.memory.length > 4) this.memory.shift();
  }

  goTo(x, z, jitter = 0) {
    const g = this.world.grid;
    const tx = x + (this.rand() - 0.5) * 2 * jitter;
    const tz = z + (this.rand() - 0.5) * 2 * jitter;
    let goal = g.tileOf(tx, tz);
    goal = { c: Math.max(0, Math.min(g.w - 1, goal.c)), r: Math.max(0, Math.min(g.h - 1, goal.r)) };
    let path = g.findPath(this.tile, goal, 'creature');
    if (!path && jitter > 0) path = g.findPath(this.tile, g.tileOf(x, z), 'creature');
    this.path = path;
    this.pathI = path ? Math.min(1, path.length) : 0;
    this.lookT = null;
    return !!path;
  }

  arrived() {
    return !this.path || this.pathI >= this.path.length;
  }

  // Espera parada no destino; true quando terminou de olhar em volta.
  waitAtArrival(dt, dur) {
    if (!this.arrived() || this.duct) return false;
    if (this.lookT === null) this.lookT = dur;
    this.lookT -= dt;
    return this.lookT <= 0;
  }

  // Chamado pelo jogo quando o jogador entra num armário.
  notePlayerHid(lockerId) {
    if (this.visibleNow || this.seeMeter > 0.5) this.sawHide = lockerId;
  }

  // Força caçada (ex.: alarme da evacuação).
  forceHunt(x, z) {
    this.setState(S.HUNT);
    this.target = { x, z };
    this.suspicion = 100;
    this.goTo(x, z, 2);
    this.events.push({ type: 'alert' });
  }

  update(dt, ctx) {
    this.events = [];
    const p = ctx.player;
    this.stateT += dt;
    if (this.state !== S.CHASE) this.suspicion = Math.max(0, this.suspicion - 3 * dt);

    for (const n of ctx.noises) {
      if (n.source === 'creature') continue;
      this.hear(n, p);
    }

    this.visibleNow = this.canSee(p);
    if (this.visibleNow) this.seeMeter = Math.min(1.5, this.seeMeter + dt * this.seeRate(p));
    else this.seeMeter = Math.max(0, this.seeMeter - dt * 0.8);
    if (this.seeMeter >= 1 && this.state !== S.CHASE) this.startChase(p);
    if (this.state === S.CHASE && this.visibleNow) {
      this.lastKnown = { x: p.x, z: p.z };
      this.lostT = 0;
    }

    // Luz vazando pelas frestas do armário denuncia o jogador.
    if (p.hidden && p.lit && !this.submerged && !this.duct) {
      const lk = this.world.map.lockers.find((l) => l.id === p.hidden);
      const f = this.world.grid.center(lk.front.c, lk.front.r);
      if (Math.hypot(f.x - this.x, f.z - this.z) < 6 && this.world.grid.los(this.x, this.z, f.x, f.z)) {
        this.sawHide = p.hidden;
        if (this.state !== S.CHASE) this.startChase(p);
      }
    }

    if (this.stunT > 0) {
      this.stunT -= dt;
      this.speedNow = 0;
      if (this.stunT <= 0 && this.state === S.CHASE) this.lostT = 0;
      return this.events;
    }
    this.think(dt, p);
    this.move(dt);
    this.ambient(dt);
    this.checkCatch(p);
    return this.events;
  }

  hear(n, p) {
    if (this.state === S.CHASE) return;
    const noise = this.world.noise;
    let perceived = noise.perceived(n, this.x, this.z) * (1 + 0.3 * this.aggression);
    if (n.kind === 'splash' && this.inWater()) perceived += 4;
    const masking = n.masked === false ? 0 : noise.ambientAt(this.x, this.z) * 0.5;
    const hiddenPenalty = this.state === S.HIDDEN && n.kind !== 'splash' ? 3 : 0;
    if (perceived <= masking + hiddenPenalty) return;

    // Ruído vindo de dentro de um armário, com ele perto: achou.
    if (p.hidden && Math.hypot(n.x - p.x, n.z - p.z) < 1 && Math.hypot(n.x - this.x, n.z - this.z) < 5 && !this.submerged) {
      this.sawHide = p.hidden;
    }

    this.lastHeard = { x: n.x, z: n.z, strength: perceived, kind: n.kind };
    this.remember({ ...this.lastHeard, t: noise.time });
    this.suspicion = Math.min(100, this.suspicion + perceived * 2.5);
    this.events.push({ type: 'heard', kind: n.kind, strength: perceived });
    this.react(perceived, n);
  }

  react(pw, n) {
    switch (this.state) {
      case S.HIDDEN:
        if (pw > 5 || this.suspicion > 40) this.investigate(n, pw);
        break;
      case S.PATROL:
      case S.LISTEN:
      case S.RETURN:
        if (pw >= 10) this.hunt(n);
        else if (pw >= 3 || this.suspicion >= 35) this.investigate(n, pw);
        else this.listen(n);
        break;
      case S.INVESTIGATE:
      case S.SEARCH:
        if (pw >= 10 || this.suspicion >= 80) this.hunt(n);
        else if (this.suspicion >= 55) this.approach(n);
        else this.investigate(n, pw);
        break;
      case S.APPROACH:
        if (pw >= 10 || this.suspicion >= 85) this.hunt(n);
        else this.approach(n);
        break;
      case S.HUNT:
        this.hunt(n);
        break;
      default:
        break;
    }
  }

  retarget(n, jitter) {
    if (this.target && Math.hypot(this.target.x - n.x, this.target.z - n.z) < 1.5 && this.path) return;
    this.target = { x: n.x, z: n.z };
    this.goTo(n.x, n.z, jitter);
  }

  investigate(n, pw) {
    this.setState(S.INVESTIGATE);
    this.retarget(n, Math.max(0.3, Math.min(2.5, ((10 - pw) / 10) * 2.5)));
  }

  approach(n) {
    this.setState(S.APPROACH);
    this.retarget(n, 1);
  }

  hunt(n) {
    if (this.state !== S.HUNT) this.events.push({ type: 'alert' });
    this.setState(S.HUNT);
    this.retarget(n, 0.5);
  }

  listen(n) {
    this.setState(S.LISTEN);
    this.waitT = 2.5;
    this.yaw = Math.atan2(n.x - this.x, n.z - this.z);
  }

  startChase(p) {
    this.events.push({ type: 'spotted' });
    this.setState(S.CHASE);
    this.lastKnown = { x: p.x, z: p.z };
    this.lostT = 0;
    this.repathT = 0;
    this.suspicion = 100;
  }

  beginSearch(at) {
    this.setState(S.SEARCH);
    this.searchT = 0;
    this.searchPoints = [];
    const g = this.world.grid;
    if (at) this.searchPoints.push({ x: at.x, z: at.z, wait: 1.5 });
    // Armário mais próximo: ele para na frente e escuta.
    const near = this.world.map.lockers
      .map((l) => ({ l, f: g.center(l.front.c, l.front.r) }))
      .filter(({ f }) => at && Math.hypot(f.x - at.x, f.z - at.z) < 8)
      .sort((a, b) => Math.hypot(a.f.x - at.x, a.f.z - at.z) - Math.hypot(b.f.x - at.x, b.f.z - at.z))[0];
    if (near) this.searchPoints.push({ x: near.f.x, z: near.f.z, wait: 3, locker: near.l.id });
    for (let i = 0; i < 3; i++) this.searchPoints.push(this.randomPointNear(at || this, 6));
    this.nextSearchPoint();
  }

  randomPointNear(c, radius) {
    const g = this.world.grid;
    for (let i = 0; i < 12; i++) {
      const x = c.x + (this.rand() - 0.5) * 2 * radius;
      const z = c.z + (this.rand() - 0.5) * 2 * radius;
      const t = g.tileOf(x, z);
      if (g.inBounds(t.c, t.r) && !g.blocksCreature(t.c, t.r)) return { x, z, wait: 1.5 };
    }
    return { x: c.x, z: c.z, wait: 1.5 };
  }

  nextSearchPoint() {
    const pt = this.searchPoints.shift() || this.randomPointNear(this.lastKnown || this, 6);
    this.currentSearch = pt;
    this.inspecting = null;
    this.goTo(pt.x, pt.z, 0);
  }

  pickPatrolPoint() {
    const g = this.world.grid;
    for (let i = 0; i < 4; i++) {
      const pts = this.world.map.patrol.filter((p) => p !== this.lastPatrol);
      const pt = pts[Math.floor(this.rand() * pts.length)];
      const c = g.center(pt.c, pt.r);
      if (Math.hypot(c.x - this.x, c.z - this.z) < 4) continue;
      this.lastPatrol = pt;
      if (this.goTo(c.x, c.z, 0)) return true;
    }
    this.setState(S.RETURN);
    return false;
  }

  think(dt, p) {
    const lerp = (a, b, t) => a + (b - a) * t;
    switch (this.state) {
      case S.HIDDEN:
        this.timer -= dt * (1 + this.aggression);
        if (this.timer <= 0) {
          this.setState(S.PATROL);
          this.patrolLeft = 3 + Math.floor(this.rand() * 3);
        }
        break;

      case S.PATROL:
        if (this.waitT > 0) { this.waitT -= dt; break; }
        if (!this.path) { this.pickPatrolPoint(); break; }
        if (this.arrived() && !this.duct) {
          this.path = null;
          this.patrolLeft--;
          if (this.patrolLeft <= 0) this.setState(S.RETURN);
          else this.waitT = 1.5 + this.rand() * 2.5;
        }
        break;

      case S.LISTEN:
        this.waitT -= dt;
        if (this.waitT <= 0) {
          if (this.suspicion >= 30 && this.lastHeard) this.investigate(this.lastHeard, this.lastHeard.strength);
          else {
            const back = this.prevState === S.RETURN || this.prevState === S.HIDDEN ? S.RETURN : S.PATROL;
            this.setState(back);
            this.patrolLeft = Math.max(1, this.patrolLeft);
          }
        }
        break;

      case S.INVESTIGATE:
        if (this.waitAtArrival(dt, 3)) {
          if (this.suspicion >= 40) this.beginSearch(this.target);
          else { this.setState(S.PATROL); this.patrolLeft = 2; }
        }
        break;

      case S.APPROACH:
        if (this.waitAtArrival(dt, 2)) this.beginSearch(this.target);
        break;

      case S.HUNT:
        if (this.waitAtArrival(dt, 1.5)) this.beginSearch(this.target);
        break;

      case S.CHASE: {
        if (!this.visibleNow) this.lostT += dt;
        if (p.hidden && this.sawHide === p.hidden) {
          const lk = this.world.map.lockers.find((l) => l.id === p.hidden);
          const f = this.world.grid.center(lk.front.c, lk.front.r);
          this.lastKnown = f;
          this.lostT = 0;
        }
        this.repathT -= dt;
        if (this.repathT <= 0 && this.lastKnown) {
          this.goTo(this.lastKnown.x, this.lastKnown.z, 0);
          this.repathT = 0.35;
        }
        if (this.lostT >= CREATURE.loseSightAfter) this.beginSearch(this.lastKnown);
        break;
      }

      case S.SEARCH: {
        this.searchT += dt;
        if (this.searchT > CREATURE.searchDuration * (1 + 0.5 * this.aggression)) {
          this.setState(S.RETURN);
          break;
        }
        const pt = this.currentSearch;
        if (pt && pt.locker && this.arrived() && !this.inspecting) {
          this.inspecting = pt.locker;
          this.events.push({ type: 'inspect', locker: pt.locker });
        }
        if (this.waitAtArrival(dt, pt ? pt.wait : 1.5)) this.nextSearchPoint();
        break;
      }

      case S.RETURN:
        if (!this.path) {
          if (!this.goTo(this.lair.x, this.lair.z, 0)) { this.x = this.lair.x; this.z = this.lair.z; }
        }
        if (this.arrived() && !this.duct) {
          this.setState(S.HIDDEN);
          this.timer = lerp(40, 12, this.aggression) * (0.7 + 0.6 * this.rand());
          this.sawHide = null;
        }
        break;

      default:
        break;
    }
  }

  updateSubmerged() {
    const t = this.tile;
    const sub = !!this.duct || this.world.water.tileLevel(t.c, t.r) >= 2;
    if (sub !== this.submerged) this.events.push({ type: sub ? 'submerge' : 'emerge', x: this.x, z: this.z });
    this.submerged = sub;
  }

  move(dt) {
    this.speedNow = 0;
    if (this.state === S.HIDDEN || this.state === S.LISTEN || this.arrived() || (this.state === S.PATROL && this.waitT > 0)) {
      this.updateSubmerged();
      return;
    }
    const g = this.world.grid;
    const node = this.path[this.pathI];

    if (node.duct) {
      if (!this.duct) {
        const to = g.center(node.c, node.r);
        this.duct = { fx: this.x, fz: this.z, tx: to.x, tz: to.z, len: Math.max(0.01, Math.hypot(to.x - this.x, to.z - this.z)), d: 0, knock: 0 };
        this.updateSubmerged();
      }
      const du = this.duct;
      du.d += CREATURE.ductSpeed * dt;
      du.knock -= dt;
      const t = Math.min(1, du.d / du.len);
      this.x = du.fx + (du.tx - du.fx) * t;
      this.z = du.fz + (du.tz - du.fz) * t;
      this.speedNow = CREATURE.ductSpeed;
      if (du.knock <= 0) {
        du.knock = 0.5 + this.rand() * 0.45;
        this.events.push({ type: 'knock', x: this.x, z: this.z });
      }
      if (t >= 1) {
        this.duct = null;
        this.pathI++;
        this.updateSubmerged();
      }
      return;
    }

    const door = this.world.doors.at(node.c, node.r);
    if (door && door.blocking()) {
      if (!door.open) {
        const r = this.world.doors.open(door, 'creature');
        if (r.changed) this.events.push({ type: 'door', id: door.id, x: this.x, z: this.z });
      }
      if (door.blocking()) {
        if (!door.open) this.path = null; // não pode abrir: replaneja
        return;
      }
    }
    if (g.blocksCreature(node.c, node.r)) { this.path = null; return; }

    const to = g.center(node.c, node.r);
    const terrain = this.inWater() ? CREATURE.waterMul : CREATURE.dryMul;
    const sp = (CREATURE.speed[this.state] || 1.5) * terrain * (1 + 0.15 * this.aggression);
    const dx = to.x - this.x;
    const dz = to.z - this.z;
    const d = Math.hypot(dx, dz);
    const step = sp * dt;
    if (d > 1e-4) this.yaw = Math.atan2(dx, dz);
    if (d <= step) {
      this.x = to.x;
      this.z = to.z;
      this.pathI++;
    } else {
      this.x += (dx / d) * step;
      this.z += (dz / d) * step;
    }
    this.speedNow = sp;
    this.updateSubmerged();
  }

  canSee(p) {
    if (this.submerged || this.duct || !p.alive || p.hidden) return false;
    const dx = p.x - this.x;
    const dz = p.z - this.z;
    const d = Math.hypot(dx, dz);
    // Ele mal enxerga: vê luz de longe, e movimento só de perto.
    let range = p.lit ? CREATURE.sightLit : p.moving ? CREATURE.sightDark : CREATURE.sightDark * 0.55;
    if (p.crouch) range *= 0.7;
    if (this.state === S.CHASE) range *= 1.3;
    if (d > range) return false;
    if (d > 2.2 && this.state !== S.CHASE) {
      const cos = (dx * Math.sin(this.yaw) + dz * Math.cos(this.yaw)) / d;
      if (cos < Math.cos(((CREATURE.fovDeg / 2) * Math.PI) / 180)) return false;
    }
    return this.world.grid.los(this.x, this.z, p.x, p.z);
  }

  seeRate(p) {
    const d = Math.hypot(p.x - this.x, p.z - this.z);
    if (d < 3) return 4;
    return p.lit ? 2.2 : 1.4;
  }

  ambient(dt) {
    if (!this.submerged) {
      this.breathT -= dt;
      if (this.breathT <= 0) {
        this.breathT = this.state === S.CHASE ? 1.1 : 2.4 + this.rand();
        this.events.push({ type: 'breath', x: this.x, z: this.z, quiet: this.state === S.APPROACH });
      }
    } else if (this.state === S.HIDDEN) {
      this.sloshT -= dt;
      if (this.sloshT <= 0) {
        this.sloshT = 6 + this.rand() * 6;
        this.events.push({ type: 'slosh', x: this.x, z: this.z });
      }
    }
    if (MIMIC_STATES.has(this.state) && !this.submerged) {
      this.mimicT -= dt;
      if (this.mimicT <= 0) {
        this.mimicT = this.state === S.APPROACH ? 8 + this.rand() * 8 : 14 + this.rand() * 12;
        const roll = this.rand();
        if (roll < 0.25) this.events.push({ type: 'fake', kind: this.rand() < 0.5 ? 'step' : 'door', x: this.x, z: this.z });
        else {
          const pool = this.learned.length && this.rand() < 0.6 ? this.learned : BASE_MIMIC;
          const text = pool[Math.floor(this.rand() * pool.length)];
          this.events.push({ type: 'mimic', text, x: this.x, z: this.z, learned: pool === this.learned });
        }
      }
    }
  }

  learn(text) {
    if (!this.learned.includes(text)) this.learned.push(text);
  }

  checkCatch(p) {
    if (!p.alive || this.submerged || this.duct) return;
    if (p.hidden) {
      if (this.sawHide && this.sawHide === p.hidden) {
        const lk = this.world.map.lockers.find((l) => l.id === p.hidden);
        const f = this.world.grid.center(lk.front.c, lk.front.r);
        if (Math.hypot(f.x - this.x, f.z - this.z) < 1.6) this.events.push({ type: 'catch', how: 'locker' });
      }
      return;
    }
    if (Math.hypot(p.x - this.x, p.z - this.z) < CREATURE.catchRange) this.events.push({ type: 'catch', how: 'contact' });
  }
}
