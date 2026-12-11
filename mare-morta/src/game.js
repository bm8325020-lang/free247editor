// Game: integra todos os sistemas. Não depende de three.js nem do navegador,
// então o jogo inteiro pode ser simulado e testado no Node.
// Comunicação com áudio/HUD/render: eventos em this.bus.

import { NOISE, PUMP, ELEVATOR_TIME, CLIMAX_HUNT_DELAY, CREATURE, HEALTH } from './config.js';
import { buildMap } from './world/map.js';
import { WaterLevelManager } from './world/water.js';
import { DoorSystem } from './world/doors.js';
import { Grid } from './world/grid.js';
import { NoiseSystem } from './systems/noise.js';
import { Flashlight } from './systems/flashlight.js';
import { Radio } from './systems/radio.js';
import { ObjectiveManager } from './systems/objectives.js';
import { Player } from './player/player.js';
import { Creature, S } from './ai/creature.js';

export class Emitter {
  constructor() { this.h = new Map(); }
  on(type, fn) {
    if (!this.h.has(type)) this.h.set(type, []);
    this.h.get(type).push(fn);
    return () => this.h.set(type, this.h.get(type).filter((f) => f !== fn));
  }
  emit(type, data) {
    for (const fn of this.h.get(type) || []) fn(data);
    for (const fn of this.h.get('*') || []) fn(type, data);
  }
}

export class Game {
  constructor(opts = {}) {
    this.rand = opts.rand || Math.random;
    this.bus = new Emitter();
    this.map = buildMap();
    this.water = new WaterLevelManager(this.map);
    this.power = false;
    this.doors = new DoorSystem(this.map.doors, { canOpen: (d) => this.doorRule(d) });
    this.grid = new Grid(this.map, this.water, this.doors);
    this.noise = new NoiseSystem(this.grid);
    this.flashlight = new Flashlight(this.rand);
    this.radio = new Radio();
    this.objectives = new ObjectiveManager();
    this.player = new Player(this.map.spawn, this.grid);
    this.creature = new Creature(
      { grid: this.grid, water: this.water, doors: this.doors, map: this.map, noise: this.noise },
      { rand: this.rand, initialHidden: opts.creatureDelay ?? 55 },
    );
    this.inventory = { noisemakers: 0, component: false, medkits: 0 };
    this.health = HEALTH.max;
    this.hurtT = 999;
    this.taken = new Set();
    this.docsRead = new Set();
    this.time = 0;
    this.state = 'playing'; // playing | dead | won
    this.pump = { running: false, t: 0, beat: 0, done: false };
    this.climax = null;
    this.elevator = { active: false, t: 0 };
    this.thrown = [];
    this.pendingRadio = [];
    this.lastInteractable = null;
  }

  // ---------- regras ----------

  doorRule(d) {
    if (d.type === 'bulkhead') {
      return this.power ? { ok: true } : { ok: false, reason: 'Comporta travada. Sem energia no relé de reserva.' };
    }
    if (d.type === 'pressure') {
      return this.water.zoneLevel('reservoir') >= 2
        ? { ok: false, reason: 'Diferencial de pressão alto. A porta não cede.' }
        : { ok: true };
    }
    return { ok: true };
  }

  pressureReading() {
    // Leitura do medidor de pressão diante da porta estanque (bar de diferença).
    const h = this.water.zones.reservoir.height;
    return Math.max(0, h * 0.098 * 10) / 10 + 0.02;
  }

  // ---------- interação ----------

  interactables() {
    const g = this.grid;
    const out = [];
    for (const p of this.map.pickups) if (!this.taken.has(p.id)) out.push({ kind: 'pickup', ref: p, ...g.center(p.c, p.r), label: `Pegar: ${p.label}` });
    for (const d of this.map.docs) out.push({ kind: 'doc', ref: d, ...g.center(d.c, d.r), label: `Ler: ${d.title}` });
    for (const d of this.doors.doors) out.push({ kind: 'door', ref: d, ...g.center(d.c, d.r), label: d.open ? 'Fechar porta' : d.type === 'pressure' ? 'Abrir porta estanque' : d.type === 'bulkhead' ? 'Abrir comporta' : 'Abrir porta' });
    for (const l of this.map.lockers) out.push({ kind: 'locker', ref: l, ...g.center(l.c, l.r), label: 'Esconder no armário' });
    for (const k of this.map.consoles) out.push({ kind: 'console', ref: k, ...g.center(k.c, k.r), label: k.label });
    return out;
  }

  findInteractable() {
    const p = this.player;
    if (p.hidden) return { kind: 'unhide', label: 'Sair do armário' };
    const f = p.forward();
    let best = null;
    let bestScore = Infinity;
    for (const it of this.interactables()) {
      const dx = it.x - p.x;
      const dz = it.z - p.z;
      const d = Math.hypot(dx, dz);
      const floorItem = it.kind === 'pickup' || it.kind === 'doc';
      const maxD = floorItem ? 2.15 : 2.3;
      if (d > maxD) continue;
      const cos = d < 0.6 ? 1 : (dx * f.x + dz * f.z) / d;
      if (cos < Math.cos((45 * Math.PI) / 180)) continue;
      const score = d + (1 - cos) * 4;
      if (score < bestScore) { bestScore = score; best = it; }
    }
    this.lastInteractable = best;
    return best;
  }

  interact() {
    if (this.state !== 'playing') return null;
    const it = this.findInteractable();
    if (!it) return null;
    switch (it.kind) {
      case 'unhide': this.unhide(); break;
      case 'pickup': this.pickup(it.ref); break;
      case 'doc':
        this.docsRead.add(it.ref.id);
        this.bus.emit('doc', it.ref);
        this.bus.emit('sound', { kind: 'paper' });
        break;
      case 'door': this.useDoor(it.ref); break;
      case 'locker': this.hide(it.ref); break;
      case 'console': this.useConsole(it.ref); break;
      default: break;
    }
    return it;
  }

  pickup(p) {
    this.taken.add(p.id);
    this.bus.emit('sound', { kind: 'pickup' });
    this.bus.emit('pickup', p);
    switch (p.item) {
      case 'flashlight':
        this.flashlight.owned = true;
        this.flashlight.on = true;
        this.objectives.complete('flashlight');
        this.message('Lanterna. [F] liga e desliga. A bateria acaba.');
        break;
      case 'radio':
        this.radio.owned = true;
        this.objectives.complete('radio');
        this.message('Rádio. [R] liga e desliga. Ligado, ele chia — e chiado faz barulho.');
        this.later(2, () => this.radio.receive('intro'));
        break;
      case 'noisemaker':
        this.inventory.noisemakers++;
        this.message('Sinalizador acústico. [G] arremessa. Ele apita alto onde cair.');
        break;
      case 'medkit':
        this.inventory.medkits++;
        this.message('Kit médico. [H] ou o inventário para usar.');
        break;
      case 'battery':
        this.flashlight.addBattery();
        this.message('Bateria trocada.');
        break;
      case 'component': {
        this.inventory.component = true;
        this.objectives.complete('component');
        this.message('Bobina de relé. Pesada. A água em volta se mexeu.');
        const c = this.grid.center(p.c, p.r);
        this.noise.emit(c.x, c.z, NOISE.pickupComponent, 'clank');
        this.bus.emit('sound', { kind: 'clank', x: c.x, z: c.z });
        this.later(3, () => this.radio.receive('component'));
        this.saveCheckpoint();
        break;
      }
      default: break;
    }
    this.syncAggression();
  }

  useDoor(d) {
    const occupied = this.tileOccupied(d.c, d.r);
    const c = this.grid.center(d.c, d.r);
    if (d.open) {
      const r = this.doors.close(d, occupied);
      if (!r.ok) return this.message(r.reason);
      this.noise.emit(c.x, c.z, NOISE.doorClose, 'door', { portal: true });
      this.bus.emit('sound', { kind: 'doorClose', x: c.x, z: c.z, type: d.type });
      return;
    }
    const r = this.doors.open(d, 'player');
    if (!r.ok) {
      this.bus.emit('sound', { kind: 'locked', x: c.x, z: c.z });
      if (d.type === 'pressure') return this.message(`${r.reason} Medidor: ${this.pressureReading().toFixed(2)} bar.`);
      return this.message(r.reason);
    }
    this.noise.emit(c.x, c.z, d.type === 'normal' ? NOISE.doorOpen : NOISE.doorOpen + 6, 'door', { portal: true });
    this.bus.emit('sound', { kind: 'doorOpen', x: c.x, z: c.z, type: d.type });
    if (d.type === 'bulkhead') {
      d.jammedOpen = true;
      this.message('A comporta subiu e travou. Não fecha mais.');
    }
  }

  tileOccupied(c, r) {
    const p = this.grid.tileOf(this.player.x, this.player.z);
    const k = this.creature.tile;
    return (p.c === c && p.r === r) || (!this.creature.submerged && k.c === c && k.r === r);
  }

  hide(locker) {
    this.player.hidden = locker.id;
    this.player.hideFrom = { x: this.player.x, z: this.player.z };
    this.player.moving = false;
    this.creature.notePlayerHid(locker.id);
    this.bus.emit('sound', { kind: 'locker' });
    this.bus.emit('hide', locker);
    const c = this.grid.center(locker.c, locker.r);
    this.noise.emit(c.x, c.z, 3, 'locker');
  }

  unhide() {
    const lk = this.map.lockers.find((l) => l.id === this.player.hidden);
    const f = this.grid.center(lk.front.c, lk.front.r);
    this.player.hidden = null;
    this.player.x = f.x;
    this.player.z = f.z;
    this.player.yaw = Math.atan2(-(f.x - this.grid.center(lk.c, lk.r).x), -(f.z - this.grid.center(lk.c, lk.r).z));
    this.bus.emit('sound', { kind: 'locker' });
    this.bus.emit('unhide', lk);
    this.noise.emit(f.x, f.z, 4, 'locker');
  }

  useConsole(k) {
    const c = this.grid.center(k.c, k.r);
    if (k.id === 'pump') {
      if (this.pump.done) return this.message('O reservatório já está no nível de serviço.');
      if (this.pump.running) return this.message('A bomba está trabalhando.');
      this.pump.running = true;
      this.pump.t = 0;
      this.water.setLevel('reservoir', 1, PUMP.duration);
      this.noise.setAmbient('pump', { x: c.x, z: c.z, level: 10, radius: 14 });
      this.objectives.complete('pump');
      this.message('A bomba arranca. O setor inteiro vibra.');
      this.bus.emit('pump', { on: true, x: c.x, z: c.z });
      this.later(3, () => this.radio.receive('pump'));
      this.syncAggression();
      return;
    }
    if (k.id === 'power') {
      if (this.power) return this.message('O relé já está energizado.');
      if (!this.inventory.component) return this.message('O encaixe da bobina está vazio.');
      this.inventory.component = false;
      this.power = true;
      this.objectives.complete('power');
      this.startClimax(false);
      this.saveCheckpoint();
      return;
    }
    if (k.id === 'elevator') {
      if (!this.power) return this.message('Sem energia.');
      if (this.elevator.active) return;
      this.elevator.active = true;
      this.elevator.t = ELEVATOR_TIME;
      this.message('Elevador chamado. As portas estão fechando...');
      this.noise.emit(c.x, c.z, 16, 'elevator', { masked: false });
      this.bus.emit('sound', { kind: 'elevator', x: c.x, z: c.z });
    }
  }

  startClimax(restored) {
    this.climax = { t: 0, alarmBeat: 0, hunted: false };
    const bh = this.doors.get('d_bulkhead');
    bh.locked = false;
    this.water.setLevel('corridor', 1, restored ? 0 : 8);
    const alarm = this.grid.center(27, 6);
    this.noise.setAmbient('alarm', { x: alarm.x, z: alarm.z, level: 8, radius: 16 });
    this.bus.emit('power', { restored });
    if (!restored) {
      this.message('Relé energizado. A sirene dispara. Água entrando no corredor!');
      this.later(1.5, () => this.radio.receive('power'));
    }
    this.syncAggression();
  }

  throwNoisemaker() {
    if (this.state !== 'playing' || this.player.hidden) return false;
    if (this.inventory.noisemakers <= 0) { this.message('Sem sinalizadores.'); return false; }
    this.inventory.noisemakers--;
    const p = this.player;
    const f = p.forward();
    let x = p.x;
    let z = p.z;
    for (let d = 0; d < 9; d += 0.25) {
      const nx = p.x + f.x * d;
      const nz = p.z + f.z * d;
      const t = this.grid.tileOf(nx, nz);
      if (this.grid.blocksPlayer(t.c, t.r) && this.water.tileLevel(t.c, t.r) < 2) break;
      x = nx;
      z = nz;
    }
    this.thrown.push({ x, z, t: 0, beeps: 0 });
    this.bus.emit('sound', { kind: 'throw' });
    this.bus.emit('thrown', { x, z });
    return true;
  }

  toggleFlashlight() {
    const r = this.flashlight.toggle();
    if (r === 'empty') this.message('Sem bateria.');
    if (r === 'on' || r === 'off') this.bus.emit('sound', { kind: 'click' });
    return r;
  }

  toggleRadio() {
    const r = this.radio.toggle();
    if (r === 'none') return r;
    this.bus.emit('sound', { kind: 'click' });
    this.message(r === 'on' ? 'Rádio ligado.' : 'Rádio desligado. Transmissões ficam na fila.');
    return r;
  }

  message(text) {
    this.bus.emit('message', text);
  }

  later(sec, fn) {
    this.pendingRadio.push({ t: sec, fn });
  }

  syncAggression() {
    let a = this.objectives.progress;
    if (this.pump.running || this.pump.done) a += 0.1;
    if (this.power) a = 1;
    this.creature.aggression = Math.min(1, a);
  }

  // ---------- loop ----------

  // input: { forward, right, sprint, crouch }
  useMedkit() {
    if (this.state !== 'playing') return false;
    if (this.inventory.medkits <= 0) { this.message('Nenhum kit médico.'); return false; }
    if (this.health >= HEALTH.max) { this.message('Você não está ferido.'); return false; }
    this.inventory.medkits--;
    this.health = Math.min(HEALTH.max, this.health + HEALTH.medkit);
    this.bus.emit('sound', { kind: 'pickup' });
    this.bus.emit('heal', { health: this.health });
    this.message('Curativo aplicado.');
    return true;
  }

  update(dt, input = {}) {
    if (this.state !== 'playing') return;
    this.time += dt;
    const p = this.player;
    // Ferimentos leves fecham devagar se ele ficar longe por um tempo.
    this.hurtT += dt;
    if (this.hurtT > HEALTH.regenDelay && this.health < HEALTH.regenCap) this.health = Math.min(HEALTH.regenCap, this.health + HEALTH.regenRate * dt);

    for (const l of this.pendingRadio) l.t -= dt;
    const due = this.pendingRadio.filter((l) => l.t <= 0);
    this.pendingRadio = this.pendingRadio.filter((l) => l.t > 0);
    for (const l of due) l.fn();

    const move = p.update(dt, input, this.grid, this.water);
    for (const s of move.steps) {
      this.noise.emit(s.x, s.z, s.loud, s.kind);
      this.bus.emit('sound', { kind: s.kind, x: s.x, z: s.z, self: true, sprint: s.sprint, crouch: s.crouch });
    }

    for (const ch of this.water.update(dt)) {
      this.bus.emit('water', ch);
      if (ch.id === 'reservoir' && ch.to < 2) this.message('Ouve-se a pressão aliviando na porta estanque.');
    }
    this.doors.update(dt);

    // Bomba
    if (this.pump.running) {
      this.pump.t += dt;
      this.pump.beat -= dt;
      const c = this.grid.center(1, 11);
      if (this.pump.beat <= 0) {
        this.pump.beat = PUMP.beat;
        this.noise.emit(c.x, c.z, NOISE.pump, 'pump', { masked: false, source: 'machine' });
      }
      if (this.pump.t >= PUMP.duration) {
        this.pump.running = false;
        this.pump.done = true;
        this.noise.setAmbient('pump', null);
        this.bus.emit('pump', { on: false });
        this.message('A bomba desliga. Silêncio de novo.');
      }
    }

    // Clímax: sirene chama a criatura; caçada começa depois de alguns segundos.
    if (this.climax) {
      this.climax.t += dt;
      this.climax.alarmBeat -= dt;
      const a = this.grid.center(27, 6);
      if (this.climax.alarmBeat <= 0) {
        this.climax.alarmBeat = 4;
        this.noise.emit(a.x, a.z, NOISE.alarm, 'alarm', { masked: false, source: 'machine' });
      }
      if (!this.climax.hunted && this.climax.t >= CLIMAX_HUNT_DELAY) {
        // Ele vai até onde o relé foi ligado (não até o jogador: ele não sabe onde você está).
        this.climax.hunted = true;
        const panel = this.grid.center(25, 11);
        this.creature.forceHunt(panel.x, panel.z);
      }
    }

    // Sinalizadores arremessados
    for (const s of this.thrown) {
      const before = s.t;
      s.t += dt;
      if (before < 1 && s.t >= 1) {
        this.noise.emit(s.x, s.z, NOISE.noisemakerLand, 'clatter', { source: 'device' });
        this.bus.emit('sound', { kind: 'clatter', x: s.x, z: s.z });
      }
      for (const beat of [1.5, 2.5, 3.5, 4.5]) {
        if (before < beat && s.t >= beat) {
          this.noise.emit(s.x, s.z, NOISE.noisemaker, 'beep', { source: 'device', masked: false });
          this.bus.emit('sound', { kind: 'beep', x: s.x, z: s.z });
        }
      }
    }
    this.thrown = this.thrown.filter((s) => s.t < 5);

    // Rádio
    for (const ev of this.radio.update(dt)) {
      if (ev.type !== 'line') continue;
      this.bus.emit('subtitle', { speaker: ev.line.speaker, text: ev.line.text, kind: 'radio', dur: ev.line.dur });
      this.bus.emit('sound', { kind: 'radio', dur: ev.line.dur, lineId: `${ev.id}_${this.radio.lineIdx}` });
      const n = this.noise.emit(p.x, p.z, NOISE.radio, 'radio');
      // Ele aprende o que ouve.
      if (!this.creature.submerged && this.noise.perceived(n, this.creature.x, this.creature.z) > 0) this.creature.learn(ev.line.text);
      else if (this.creature.submerged && this.noise.perceived(n, this.creature.x, this.creature.z) > -4) this.creature.learn(ev.line.text);
    }

    // Lanterna
    const cDist = this.creature.submerged ? Infinity : Math.hypot(this.creature.x - p.x, this.creature.z - p.z);
    this.flashlight.update(dt, cDist);

    // Criatura
    const noises = this.noise.flush(dt);
    const events = this.creature.update(dt, {
      player: { x: p.x, z: p.z, hidden: p.hidden, crouch: p.crouch, lit: this.flashlight.lit, alive: p.alive, moving: p.moving },
      noises,
    });
    for (const e of events) this.handleCreatureEvent(e);

    // Elevador
    if (this.elevator.active && this.state === 'playing') {
      this.elevator.t -= dt;
      const room = this.map.roomOf[this.grid.idx(...Object.values(this.grid.tileOf(p.x, p.z)))];
      if (this.elevator.t <= 0) {
        if (room === 'elevator' && !p.hidden) {
          this.state = 'won';
          this.clearCheckpoint();
          this.bus.emit('win', { time: this.time });
        } else {
          this.elevator.active = false;
          this.message('As portas fecharam sem você dentro. Chame de novo.');
        }
      }
    }
  }

  handleCreatureEvent(e) {
    const c = this.creature;
    switch (e.type) {
      case 'catch':
        if (this.state !== 'playing') return;
        if (e.how === 'contact' && this.health > HEALTH.hit) {
          this.health -= HEALTH.hit;
          this.hurtT = 0;
          c.stun(HEALTH.stun);
          this.bus.emit('hurt', { health: this.health, x: c.x, z: c.z });
          this.bus.emit('creature', { type: 'spotted', x: c.x, z: c.z });
          return;
        }
        this.health = 0;
        this.state = 'dead';
        this.player.alive = false;
        this.bus.emit('death', { how: e.how, x: c.x, z: c.z });
        break;
      case 'mimic':
        this.bus.emit('subtitle', { speaker: '', text: e.text, kind: 'world', dur: 4, x: e.x, z: e.z });
        this.bus.emit('sound', { kind: 'mimic', x: e.x, z: e.z, text: e.text });
        break;
      case 'fake':
        this.bus.emit('sound', { kind: e.kind === 'door' ? 'doorOpen' : 'step', x: e.x, z: e.z, fake: true });
        break;
      case 'door':
        this.noise.emit(e.x, e.z, NOISE.doorOpen, 'door', { source: 'creature', portal: true });
        this.bus.emit('sound', { kind: 'doorOpen', x: e.x, z: e.z, type: 'normal' });
        break;
      default:
        this.bus.emit('creature', e);
    }
  }

  // ---------- checkpoint ----------

  snapshot() {
    return {
      v: 1,
      objectives: this.objectives.serialize(),
      inventory: { ...this.inventory },
      flashlight: { owned: this.flashlight.owned, battery: this.flashlight.battery },
      radio: { owned: this.radio.owned, on: this.radio.on },
      taken: [...this.taken],
      docsRead: [...this.docsRead],
      water: this.water.serialize(),
      doors: this.doors.serialize(),
      power: this.power,
      pump: { done: this.pump.done || this.pump.running },
      player: { x: this.player.x, z: this.player.z, yaw: this.player.yaw },
      learned: [...this.creature.learned],
      health: this.health,
    };
  }

  saveCheckpoint() {
    this.checkpoint = this.snapshot();
    this.bus.emit('checkpoint', this.checkpoint);
  }

  clearCheckpoint() {
    this.checkpoint = null;
    this.bus.emit('checkpoint', null);
  }

  restore(s) {
    this.objectives.restore(s.objectives);
    this.inventory = { medkits: 0, ...s.inventory };
    this.health = Math.max(HEALTH.regenCap, s.health ?? HEALTH.max);
    this.flashlight.owned = s.flashlight.owned;
    this.flashlight.battery = s.flashlight.battery;
    this.flashlight.on = s.flashlight.owned && s.flashlight.battery > 0;
    this.radio.owned = s.radio.owned;
    this.radio.on = s.radio.on;
    this.taken = new Set(s.taken);
    this.docsRead = new Set(s.docsRead);
    this.pump.done = s.pump.done;
    this.water.restore(s.water);
    if (this.pump.done) this.water.setLevel('reservoir', 1, 0);
    this.doors.restore(s.doors);
    this.power = s.power;
    this.player.x = s.player.x;
    this.player.z = s.player.z;
    this.player.yaw = s.player.yaw;
    for (const t of s.learned || []) this.creature.learn(t);
    this.creature.timer = 20;
    if (this.power) {
      this.startClimax(true);
      this.climax.t = 1.5; // um pouco de vantagem ao recomeçar
    }
    this.checkpoint = s;
    this.syncAggression();
  }

  debugInfo() {
    const c = this.creature;
    return {
      state: c.state,
      suspicion: Math.round(c.suspicion),
      seeMeter: Number(c.seeMeter.toFixed(2)),
      submerged: c.submerged,
      x: Number(c.x.toFixed(1)),
      z: Number(c.z.toFixed(1)),
      aggression: Number(c.aggression.toFixed(2)),
      sawHide: c.sawHide,
      memory: c.memory.length,
      reservoir: this.water.zones.reservoir.height.toFixed(2),
      corridor: this.water.zones.corridor.height.toFixed(2),
      catchable: c.state === S.CHASE,
      catchRange: CREATURE.catchRange,
    };
  }
}
