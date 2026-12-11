// HUD em DOM: mínimo na tela, informação só quando importa.
import { STATE_LABEL } from '../ai/creature.js';

const $ = (id) => document.getElementById(id);

export class Hud {
  constructor(game) {
    this.game = game;
    this.msgT = 0;
    this.subs = [];
    this.debug = false;
    game.bus.on('message', (t) => this.message(t));
    game.bus.on('subtitle', (s) => this.subtitle(s));
    game.bus.on('doc', (d) => this.openDoc(d));
    game.bus.on('death', (d) => this.death(d));
    game.bus.on('win', (w) => this.win(w));
    this.lastObjective = null;
  }

  message(text) {
    const el = $('message');
    el.textContent = text;
    el.classList.add('show');
    this.msgT = 4.5;
  }

  subtitle(s) {
    const box = $('subtitles');
    const div = document.createElement('div');
    div.className = `sub ${s.kind}`;
    if (s.kind === 'radio') div.innerHTML = `<span class="who">${s.speaker}</span> <span class="static">[chiado]</span> ${s.text}`;
    else {
      // voz no ambiente, sem chiado: mostra só a direção aproximada
      const p = this.game.player;
      const ang = Math.atan2(s.x - p.x, s.z - p.z);
      const rel = Math.atan2(Math.sin(ang - (p.yaw + Math.PI)), Math.cos(ang - (p.yaw + Math.PI)));
      const dir = Math.abs(rel) < 0.6 ? 'à frente' : Math.abs(rel) > 2.5 ? 'atrás' : rel < 0 ? 'à direita' : 'à esquerda';
      div.innerHTML = `<span class="who">voz ${dir}, sem chiado</span> ${s.text}`;
    }
    box.appendChild(div);
    this.subs.push({ div, t: (s.dur || 4) + 0.6 });
    while (box.children.length > 3) box.removeChild(box.firstChild);
  }

  openDoc(d) {
    $('doc-title').textContent = d.title;
    $('doc-body').textContent = d.body;
    $('doc').classList.add('show');
    this.docOpen = true;
    document.exitPointerLock?.();
  }

  closeDoc() {
    $('doc').classList.remove('show');
    this.docOpen = false;
  }

  death(d) {
    $('death-text').textContent = d.how === 'locker'
      ? 'Ele viu você entrar. Ele sempre lembra onde você se escondeu.'
      : 'Ele encontrou você.';
    $('death').classList.add('show');
    $('btn-checkpoint').style.display = this.game.checkpoint ? '' : 'none';
    document.exitPointerLock?.();
  }

  win(w) {
    const m = Math.floor(w.time / 60);
    const s = Math.floor(w.time % 60).toString().padStart(2, '0');
    $('win-text').textContent = `As portas fecham. O elevador sobe. Lá embaixo, alguém chama seu nome com a sua voz. Tempo: ${m}:${s}.`;
    $('win').classList.add('show');
    document.exitPointerLock?.();
  }

  update(dt) {
    const g = this.game;
    if (this.msgT > 0) {
      this.msgT -= dt;
      if (this.msgT <= 0) $('message').classList.remove('show');
    }
    for (const s of this.subs) {
      s.t -= dt;
      if (s.t <= 0) s.div.remove();
    }
    this.subs = this.subs.filter((s) => s.t > 0);

    const obj = g.objectives.current;
    const objText = obj ? obj.text : '';
    if (objText !== this.lastObjective) {
      this.lastObjective = objText;
      const el = $('objective');
      el.textContent = objText;
      el.classList.remove('flash');
      void el.offsetWidth;
      el.classList.add('flash');
    }

    const it = g.state === 'playing' ? g.findInteractable() : null;
    $('prompt').textContent = it ? `[E] ${it.label}` : '';
    $('crosshair').classList.toggle('active', !!it);

    const fl = g.flashlight;
    $('battery').style.display = fl.owned ? '' : 'none';
    $('battery-fill').style.width = `${fl.battery}%`;
    $('battery-fill').classList.toggle('low', fl.battery < 20);
    $('stamina-fill').style.width = `${g.player.stamina}%`;
    $('stamina').style.opacity = g.player.stamina < 99 ? 1 : 0;
    $('items').textContent = [
      g.radio.owned ? `Rádio: ${g.radio.on ? 'ligado' : 'desligado'}` : '',
      g.inventory.noisemakers ? `Sinalizadores: ${g.inventory.noisemakers}` : '',
      g.inventory.component ? 'Bobina de relé' : '',
    ].filter(Boolean).join('  ·  ');

    // medidor de pressão diante da porta estanque
    const d = g.lastInteractable;
    if (d && d.kind === 'door' && d.ref.type === 'pressure') {
      $('gauge').style.display = '';
      $('gauge').textContent = `Diferencial: ${g.pressureReading().toFixed(2)} bar`;
    } else $('gauge').style.display = 'none';

    if (g.elevator.active) {
      $('message').textContent = `Elevador: ${Math.max(0, g.elevator.t).toFixed(1)} s`;
      $('message').classList.add('show');
      this.msgT = 0.3;
    }

    $('locker').classList.toggle('show', !!g.player.hidden);
    // vinheta reage ao perigo
    const c = g.creature;
    const dist = c.submerged ? 99 : Math.hypot(c.x - g.player.x, c.z - g.player.z);
    $('danger').style.opacity = Math.max(0, Math.min(0.85, (8 - dist) / 8));

    if (this.debug) {
      const info = g.debugInfo();
      $('debug').textContent = `ECO: ${STATE_LABEL[info.state]} | suspeita ${info.suspicion} | visão ${info.seeMeter} | submerso ${info.submerged}\nágua: reservatório ${info.reservoir} m, corredor ${info.corridor} m | agressividade ${info.aggression}`;
    }
  }

  toggleDebug() {
    this.debug = !this.debug;
    $('debug').style.display = this.debug ? '' : 'none';
  }
}
