// AudioManager: tudo sintetizado com Web Audio (sem arquivos de som obrigatórios).
// Sons do mundo são espaciais (HRTF): direção e distância são informação de jogo.
// Vozes: por enquanto, um murmúrio vocal sintetizado com formantes + legenda.
// É um placeholder: a próxima etapa é trocar por falas gravadas/geradas.

export class AudioManager {
  constructor() {
    this.ctx = null;
    this.volume = 0.9;
  }

  setVolume(v) {
    this.volume = v;
    if (this.master) this.master.gain.value = v;
  }

  async start() {
    if (this.ctx) return;
    const AC = window.AudioContext || window.webkitAudioContext;
    this.ctx = new AC();
    await this.ctx.resume();
    const ctx = this.ctx;
    this.master = ctx.createGain();
    this.master.gain.value = this.volume;
    this.muffle = ctx.createBiquadFilter();
    this.muffle.type = 'lowpass';
    this.muffle.frequency.value = 20000;
    this.comp = ctx.createDynamicsCompressor();
    this.master.connect(this.muffle).connect(this.comp).connect(ctx.destination);
    this.world = ctx.createGain();
    this.world.connect(this.master);
    this.noiseBuf = this.makeNoise(2);
    this.brownBuf = this.makeNoise(4, true);
    this.startAmbience();
  }

  makeNoise(seconds, brown = false) {
    const ctx = this.ctx;
    const buf = ctx.createBuffer(1, ctx.sampleRate * seconds, ctx.sampleRate);
    const d = buf.getChannelData(0);
    let last = 0;
    for (let i = 0; i < d.length; i++) {
      const w = Math.random() * 2 - 1;
      if (brown) { last = (last + 0.02 * w) / 1.02; d[i] = last * 3.5; } else d[i] = w;
    }
    return buf;
  }

  // ---------- utilitários ----------

  panner(x, z, y = 1.2) {
    const p = this.ctx.createPanner();
    p.panningModel = 'HRTF';
    p.distanceModel = 'inverse';
    p.refDistance = 1.5;
    p.maxDistance = 60;
    p.rolloffFactor = 1.3;
    p.positionX.value = x;
    p.positionY.value = y;
    p.positionZ.value = z;
    p.connect(this.world);
    return p;
  }

  noiseBurst(out, { dur = 0.2, freq = 800, q = 1, type = 'bandpass', gain = 0.5, attack = 0.005, buf = this.noiseBuf, rate = 1 } = {}) {
    const ctx = this.ctx;
    const t = ctx.currentTime;
    const src = ctx.createBufferSource();
    src.buffer = buf;
    src.playbackRate.value = rate;
    const f = ctx.createBiquadFilter();
    f.type = type;
    f.frequency.value = freq;
    f.Q.value = q;
    const g = ctx.createGain();
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(gain, t + attack);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    src.connect(f).connect(g).connect(out);
    src.start(t, Math.random() * (buf.duration - dur - 0.01));
    src.stop(t + dur + 0.05);
    return { f, g };
  }

  tone(out, { freq = 200, dur = 0.3, type = 'sine', gain = 0.3, slide = 0, attack = 0.01, delay = 0 } = {}) {
    const ctx = this.ctx;
    const t = ctx.currentTime + delay;
    const o = ctx.createOscillator();
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(20, freq + slide), t + dur);
    const g = ctx.createGain();
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(gain, t + attack);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(out);
    o.start(t);
    o.stop(t + dur + 0.05);
  }

  // ---------- ambiente ----------

  startAmbience() {
    const ctx = this.ctx;
    // zumbido estrutural grave
    const drone = ctx.createGain();
    drone.gain.value = 0.16;
    drone.connect(this.master);
    for (const f of [41, 43.5, 61]) {
      const o = ctx.createOscillator();
      o.type = 'sawtooth';
      o.frequency.value = f;
      const lp = ctx.createBiquadFilter();
      lp.type = 'lowpass';
      lp.frequency.value = 120;
      const g = ctx.createGain();
      g.gain.value = 0.25;
      o.connect(lp).connect(g).connect(drone);
      o.start();
    }
    // água e ventilação distantes
    const src = ctx.createBufferSource();
    src.buffer = this.brownBuf;
    src.loop = true;
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 380;
    const g = ctx.createGain();
    g.gain.value = 0.22;
    src.connect(lp).connect(g).connect(this.master);
    src.start();
    this.droneGain = drone;
    this.creakT = 3;
  }

  // ---------- eventos do jogo ----------

  play(ev, listener) {
    if (!this.ctx) return;
    const at = (y) => (ev.x !== undefined ? this.panner(ev.x, ev.z, y) : this.master);
    switch (ev.kind) {
      case 'step': {
        if (ev.fake) {
          const out = at(0.1);
          this.noiseBurst(out, { dur: 0.09, freq: 300, q: 0.7, gain: 0.9, type: 'lowpass' });
          this.noiseBurst(out, { dur: 0.05, freq: 2400, q: 3, gain: 0.25 });
          break;
        }
        const out = this.master;
        const gain = ev.crouch ? 0.05 : ev.sprint ? 0.22 : 0.12;
        this.noiseBurst(out, { dur: 0.08, freq: 260 + Math.random() * 60, q: 0.8, gain, type: 'lowpass' });
        this.noiseBurst(out, { dur: 0.04, freq: 2600 + Math.random() * 800, q: 4, gain: gain * 0.4 });
        break;
      }
      case 'splash': {
        const gain = ev.crouch ? 0.08 : ev.sprint ? 0.32 : 0.18;
        this.noiseBurst(this.master, { dur: 0.35, freq: 900 + Math.random() * 400, q: 0.6, gain, attack: 0.02 });
        this.noiseBurst(this.master, { dur: 0.2, freq: 3200, q: 1.5, gain: gain * 0.4, attack: 0.03 });
        break;
      }
      case 'doorOpen':
      case 'doorClose': {
        const out = at(1.5);
        const heavy = ev.type && ev.type !== 'normal';
        this.noiseBurst(out, { dur: heavy ? 1.6 : 0.7, freq: heavy ? 180 : 420, q: 2, gain: 0.6, attack: 0.05 });
        this.tone(out, { freq: heavy ? 70 : 140, dur: heavy ? 1.2 : 0.4, type: 'square', gain: 0.08, slide: ev.kind === 'doorOpen' ? 40 : -40 });
        this.noiseBurst(out, { dur: 0.25, freq: 1800, q: 6, gain: 0.25 });
        break;
      }
      case 'locked': this.tone(at(1.5), { freq: 110, dur: 0.25, type: 'square', gain: 0.12 }); this.noiseBurst(at(1.5), { dur: 0.15, freq: 900, q: 4, gain: 0.3 }); break;
      case 'pickup': this.noiseBurst(this.master, { dur: 0.12, freq: 1600, q: 2, gain: 0.15 }); break;
      case 'paper': this.noiseBurst(this.master, { dur: 0.3, freq: 4000, q: 0.5, gain: 0.12, attack: 0.05 }); break;
      case 'click': this.noiseBurst(this.master, { dur: 0.03, freq: 3000, q: 8, gain: 0.2 }); break;
      case 'locker': this.noiseBurst(this.master, { dur: 0.4, freq: 600, q: 5, gain: 0.25 }); this.tone(this.master, { freq: 300, dur: 0.2, type: 'triangle', gain: 0.05 }); break;
      case 'clank': {
        const out = at(0.3);
        for (const f of [520, 830, 1310]) this.tone(out, { freq: f, dur: 1.4, type: 'sine', gain: 0.12 });
        break;
      }
      case 'throw': this.noiseBurst(this.master, { dur: 0.2, freq: 1200, q: 0.5, gain: 0.1, attack: 0.05 }); break;
      case 'clatter': this.noiseBurst(at(0.1), { dur: 0.3, freq: 2200, q: 3, gain: 0.5 }); break;
      case 'beep': this.tone(at(0.2), { freq: 1850, dur: 0.35, type: 'square', gain: 0.18 }); break;
      case 'radio': this.radioBurst(ev.dur || 4); break;
      case 'elevator': {
        const out = at(1.5);
        this.tone(out, { freq: 55, dur: 7.5, type: 'sawtooth', gain: 0.12, slide: 20, attack: 1 });
        break;
      }
      case 'mimic': this.voice(ev, false); break;
      default: break;
    }
  }

  radioBurst(dur) {
    const g = this.ctx.createGain();
    g.gain.value = 0.9;
    g.connect(this.master);
    this.noiseBurst(g, { dur: 0.25, freq: 2500, q: 0.4, gain: 0.25 });
    this.noiseBurst(g, { dur: dur, freq: 1700, q: 0.3, gain: 0.06, attack: 0.2 });
    this.noiseBurst(g, { dur: 0.25, freq: 2500, q: 0.4, gain: 0.2, attack: 0.01 });
    this.voice({ text: '', radio: true, dur }, true, g);
  }

  // Murmúrio com formantes: soa como fala abafada sem palavras inteligíveis.
  voice(ev, radio, outNode) {
    const ctx = this.ctx;
    const out = outNode || (ev.x !== undefined ? this.panner(ev.x, ev.z, 1.9) : this.master);
    const dur = ev.dur || Math.min(4, 0.9 + (ev.text || '').length * 0.05);
    const t0 = ctx.currentTime + (radio ? 0.25 : 0);
    const src = ctx.createOscillator();
    src.type = 'sawtooth';
    const base = radio ? 190 : 175 + Math.random() * 40;
    src.frequency.setValueAtTime(base, t0);
    const syll = Math.max(3, Math.floor(dur * 4));
    for (let i = 1; i <= syll; i++) {
      src.frequency.linearRampToValueAtTime(base * (0.85 + Math.random() * 0.35), t0 + (dur * i) / syll);
    }
    const env = ctx.createGain();
    env.gain.setValueAtTime(0, t0);
    for (let i = 0; i < syll; i++) {
      const ts = t0 + (dur * i) / syll;
      env.gain.linearRampToValueAtTime(0.0, ts);
      env.gain.linearRampToValueAtTime(Math.random() < 0.15 ? 0.02 : 0.35, ts + 0.04);
      env.gain.linearRampToValueAtTime(0.12, ts + (dur / syll) * 0.8);
    }
    env.gain.linearRampToValueAtTime(0, t0 + dur + 0.05);
    const mix = ctx.createGain();
    mix.gain.value = radio ? 0.25 : 0.4;
    for (const [f, q, g] of [[700, 8, 1], [1200, 10, 0.7], [2600, 12, 0.35]]) {
      const bp = ctx.createBiquadFilter();
      bp.type = 'bandpass';
      bp.frequency.value = f * (0.9 + Math.random() * 0.2);
      bp.Q.value = q;
      const gg = ctx.createGain();
      gg.gain.value = g;
      env.connect(bp).connect(gg).connect(mix);
    }
    const tail = ctx.createBiquadFilter();
    tail.type = radio ? 'bandpass' : 'lowpass';
    tail.frequency.value = radio ? 1500 : 2400;
    tail.Q.value = radio ? 0.7 : 0.5;
    mix.connect(tail).connect(out);
    src.connect(env);
    src.start(t0);
    src.stop(t0 + dur + 0.1);
    if (!radio) {
      // eco metálico curto: a voz "não é daqui"
      const dl = ctx.createDelay(0.5);
      dl.delayTime.value = 0.13;
      const fb = ctx.createGain();
      fb.gain.value = 0.35;
      tail.connect(dl).connect(fb).connect(dl);
      fb.connect(out);
    }
  }

  creature(ev) {
    if (!this.ctx) return;
    switch (ev.type) {
      case 'knock': {
        const out = this.panner(ev.x, ev.z, 2.6);
        this.tone(out, { freq: 95 + Math.random() * 40, dur: 0.35, type: 'triangle', gain: 0.5 });
        this.noiseBurst(out, { dur: 0.25, freq: 600, q: 12, gain: 0.4 });
        break;
      }
      case 'breath': {
        const out = this.panner(ev.x, ev.z, 2.2);
        const gain = ev.quiet ? 0.12 : 0.32;
        this.noiseBurst(out, { dur: 0.9, freq: 500, q: 3, gain, attack: 0.35 });
        this.noiseBurst(out, { dur: 0.6, freq: 180, q: 6, gain: gain * 0.6, attack: 0.2 });
        // estalos de clique: ecolocalização
        for (let i = 0; i < 3; i++) setTimeout(() => this.ctx && this.noiseBurst(out, { dur: 0.02, freq: 3800, q: 10, gain: 0.25 }), 900 + i * 90);
        break;
      }
      case 'emerge':
      case 'submerge':
      case 'slosh': {
        const out = this.panner(ev.x, ev.z, 0.2);
        this.noiseBurst(out, { dur: ev.type === 'slosh' ? 1.2 : 1.8, freq: 700, q: 0.5, gain: ev.type === 'slosh' ? 0.25 : 0.6, attack: 0.15 });
        break;
      }
      case 'alert':
      case 'spotted': {
        // guincho: dois tons batendo, sobe de repente
        const out = ev.x !== undefined ? this.panner(ev.x, ev.z, 2.2) : this.master;
        this.tone(out, { freq: 900, dur: 0.9, type: 'sawtooth', gain: 0.12, slide: 700, attack: 0.02 });
        this.tone(out, { freq: 940, dur: 0.9, type: 'sawtooth', gain: 0.12, slide: 650, attack: 0.02 });
        this.noiseBurst(out, { dur: 0.8, freq: 2000, q: 2, gain: 0.3 });
        break;
      }
      default: break;
    }
  }

  // ---------- por frame ----------

  update(dt, view, game) {
    if (!this.ctx) return;
    const cam = view.camera;
    const L = this.ctx.listener;
    const fwd = { x: -Math.sin(cam.rotation.y), z: -Math.cos(cam.rotation.y) };
    if (L.positionX) {
      L.positionX.value = cam.position.x;
      L.positionY.value = cam.position.y;
      L.positionZ.value = cam.position.z;
      L.forwardX.value = fwd.x;
      L.forwardY.value = 0;
      L.forwardZ.value = fwd.z;
      L.upX.value = 0;
      L.upY.value = 1;
      L.upZ.value = 0;
    } else {
      L.setPosition(cam.position.x, cam.position.y, cam.position.z);
      L.setOrientation(fwd.x, 0, fwd.z, 0, 1, 0);
    }
    // dentro do armário: abafado
    const target = game.player.hidden ? 1400 : 20000;
    this.muffle.frequency.value += (target - this.muffle.frequency.value) * Math.min(1, dt * 5);

    // rangidos estruturais aleatórios ao redor
    this.creakT -= dt;
    if (this.creakT <= 0) {
      this.creakT = 4 + Math.random() * 9;
      const a = Math.random() * Math.PI * 2;
      const d = 6 + Math.random() * 10;
      const out = this.panner(cam.position.x + Math.cos(a) * d, cam.position.z + Math.sin(a) * d, 2.5);
      const f = 90 + Math.random() * 160;
      this.tone(out, { freq: f, dur: 1.5 + Math.random() * 1.5, type: 'sawtooth', gain: 0.03, slide: (Math.random() - 0.5) * 60, attack: 0.4 });
      this.noiseBurst(out, { dur: 1.2, freq: f * 4, q: 18, gain: 0.08, attack: 0.3 });
    }

    // bomba e sirene contínuas
    this.loop('pump', game.pump.running, () => {
      const out = this.panner(...[game.grid.center(1, 11)].map((c) => [c.x, c.z]).flat(), 0.8);
      const o = this.ctx.createOscillator();
      o.type = 'square';
      o.frequency.value = 48;
      const lp = this.ctx.createBiquadFilter();
      lp.type = 'lowpass';
      lp.frequency.value = 300;
      const g = this.ctx.createGain();
      g.gain.value = 0.35;
      o.connect(lp).connect(g).connect(out);
      o.start();
      return { stop: () => o.stop(), gain: g };
    });
    this.loop('alarm', !!game.climax && game.state === 'playing', () => {
      const c = game.grid.center(27, 6);
      const out = this.panner(c.x, c.z, 2.6);
      const o = this.ctx.createOscillator();
      o.type = 'sawtooth';
      const lfo = this.ctx.createOscillator();
      lfo.frequency.value = 0.6;
      const lg = this.ctx.createGain();
      lg.gain.value = 180;
      lfo.connect(lg).connect(o.frequency);
      o.frequency.value = 620;
      const g = this.ctx.createGain();
      g.gain.value = 0.07;
      o.connect(g).connect(out);
      o.start();
      lfo.start();
      return { stop: () => { o.stop(); lfo.stop(); }, gain: g };
    });

    // coração/respiração do jogador quando a criatura está perto
    const c = game.creature;
    const d = c.submerged ? 99 : Math.hypot(c.x - game.player.x, c.z - game.player.z);
    this.heartT = (this.heartT ?? 1) - dt;
    if (d < 9 && this.heartT <= 0) {
      this.heartT = 0.4 + (d / 9) * 0.6;
      const gn = 0.25 * (1 - d / 9) + 0.05;
      this.tone(this.master, { freq: 55, dur: 0.15, type: 'sine', gain: gn });
      this.tone(this.master, { freq: 50, dur: 0.15, type: 'sine', gain: gn * 0.7, delay: 0.18 });
    }
  }

  loop(id, on, make) {
    this.loops ||= {};
    const cur = this.loops[id];
    if (on && !cur) this.loops[id] = make();
    if (!on && cur) {
      cur.stop();
      delete this.loops[id];
    }
  }

  stopAll() {
    for (const id of Object.keys(this.loops || {})) this.loop(id, false);
  }
}
