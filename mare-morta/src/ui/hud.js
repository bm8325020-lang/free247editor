// HUD em DOM no estilo do mockup: status, bússola, objetivo, prompts com ícone,
// aviso de inimigo, inventário e mapa. Só lê o estado do jogo e chama ações públicas dele.
import { STATE_LABEL, S } from '../ai/creature.js';
import { TILE } from '../config.js';
import { icon, paintIcons } from './icons.js';

const $ = (id) => document.getElementById(id);
const PROMPT_ICON = { pickup: 'hand', doc: 'doc', door: 'door', locker: 'locker', console: 'console', unhide: 'locker' };
const ITEM_ICON = { flashlight: 'flashlight', radio: 'radio', noisemaker: 'flare', battery: 'battery', component: 'coil', medkit: 'medkit' };
const ITEM_NAME = { flashlight: 'Lanterna', radio: 'Rádio', noisemaker: 'Sinalizador', battery: 'Bateria', component: 'Bobina de relé', medkit: 'Kit médico' };
const OBJ_TARGET = {
  flashlight: { pickup: 'flashlight' }, radio: { pickup: 'radio' }, pump: { console: 'pump' },
  component: { pickup: 'component' }, power: { console: 'power' }, escape: { console: 'elevator' },
};
const FEMININE = new Set(['flashlight', 'battery', 'component']);
const ROOM_SHORT = { start: 'Emergência', mess: 'Refeitório', security: 'Segurança', corridor: 'Corredor', pressure: 'Pressão', reservoir: 'Reservatório 2', electrical: 'Elétrica', elevator: 'Elevador' };
const CARDINALS = ['N', 'NE', 'L', 'SE', 'S', 'SO', 'O', 'NO'];

export class Hud {
  constructor(game, actions = {}) {
    this.game = game;
    this.actions = actions; // { closeOverlay, vibrate }
    this.msgT = 0;
    this.toastT = 0;
    this.subs = [];
    this.debug = false;
    this.visited = new Set();
    this.lastHeard = null; // último lugar em que o jogador ouviu a criatura
    this.mapZoom = 1;
    this.invSel = null;
    paintIcons();
    this.buildCompass();
    game.bus.on('message', (t) => this.message(t));
    game.bus.on('subtitle', (s) => this.subtitle(s));
    game.bus.on('doc', (d) => this.openDoc(d));
    game.bus.on('death', (d) => this.death(d));
    game.bus.on('win', (w) => this.win(w));
    game.bus.on('pickup', (p) => this.toast(p.item, `${ITEM_NAME[p.item] || p.label} encontrad${FEMININE.has(p.item) ? 'a' : 'o'}!`));
    game.bus.on('hurt', () => this.hurt());
    game.bus.on('creature', (e) => { if (e.x !== undefined && e.type !== 'state') this.lastHeard = { x: e.x, z: e.z, t: game.time }; });
    game.bus.on('subtitle', (s) => { if (s.kind === 'world') this.lastHeard = { x: s.x, z: s.z, t: game.time }; });
    this.lastObjective = null;
    $('subtitles').innerHTML = '';
    $('message').classList.remove('show');
  }

  // ---------- avisos ----------

  message(text) {
    const el = $('message');
    el.textContent = text;
    el.classList.add('show');
    this.msgT = 4.5;
  }

  toast(item, text) {
    const el = $('toast');
    el.querySelector('i').innerHTML = icon(ITEM_ICON[item] || 'hand');
    el.querySelector('span').textContent = text;
    el.classList.add('show');
    this.toastT = 2.6;
  }

  hurt() {
    const el = $('hurt');
    el.classList.remove('flash');
    void el.offsetWidth;
    el.classList.add('flash');
    this.actions.vibrate?.([80, 40, 160]);
  }

  subtitle(s) {
    const box = $('subtitles');
    const div = document.createElement('div');
    div.className = `sub ${s.kind}`;
    const esc = (t) => String(t).replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));
    if (s.kind === 'radio') div.innerHTML = `<span class="who">${esc(s.speaker)}</span> <span class="static">[chiado]</span> ${esc(s.text)}`;
    else {
      // voz no ambiente, sem chiado: mostra só a direção aproximada
      const p = this.game.player;
      const ang = Math.atan2(s.x - p.x, s.z - p.z);
      const rel = Math.atan2(Math.sin(ang - (p.yaw + Math.PI)), Math.cos(ang - (p.yaw + Math.PI)));
      const dir = Math.abs(rel) < 0.6 ? 'à frente' : Math.abs(rel) > 2.5 ? 'atrás' : rel < 0 ? 'à direita' : 'à esquerda';
      div.innerHTML = `<span class="who">voz ${dir}, sem chiado</span> ${esc(s.text)}`;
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
      : 'Ele encontrou você. Duas vezes é demais.';
    $('death').classList.add('show');
    $('btn-checkpoint').style.display = this.game.checkpoint ? '' : 'none';
    this.actions.vibrate?.([200, 60, 400]);
    document.exitPointerLock?.();
  }

  win(w) {
    const m = Math.floor(w.time / 60);
    const s = Math.floor(w.time % 60).toString().padStart(2, '0');
    $('win-text').textContent = `As portas fecham. O elevador sobe. Lá embaixo, alguém chama seu nome com a sua voz. Tempo: ${m}:${s}.`;
    $('win').classList.add('show');
    document.exitPointerLock?.();
  }

  // ---------- bússola ----------

  buildCompass() {
    const strip = $('compass-strip');
    strip.innerHTML = '';
    // três voltas de marcações para rolar sem emenda
    for (let k = -1; k <= 1; k++) {
      for (let i = 0; i < 8; i++) {
        const sp = document.createElement('span');
        sp.textContent = CARDINALS[i];
        if (i % 2 === 0) sp.className = 'card';
        sp.style.left = `${(k * 8 + i) * 45 * this.pxPerDeg()}px`;
        strip.appendChild(sp);
      }
    }
  }

  pxPerDeg() { return 1.5; }

  // ---------- quadro a quadro ----------

  update(dt) {
    const g = this.game;
    const p = g.player;
    if (this.msgT > 0) {
      this.msgT -= dt;
      if (this.msgT <= 0) $('message').classList.remove('show');
    }
    if (this.toastT > 0) {
      this.toastT -= dt;
      if (this.toastT <= 0) $('toast').classList.remove('show');
    }
    for (const s of this.subs) {
      s.t -= dt;
      if (s.t <= 0) s.div.remove();
    }
    this.subs = this.subs.filter((s) => s.t > 0);

    const t = g.grid.tileOf(p.x, p.z);
    const room = g.map.roomOf[t.r * g.map.w + t.c];
    if (room) this.visited.add(room);

    // status
    this.stat('st-health', g.health, 30);
    this.stat('st-stamina', p.stamina, 20);
    const fl = g.flashlight;
    $('st-battery').style.display = fl.owned ? '' : 'none';
    this.stat('st-battery', fl.battery, 20);

    // objetivo
    const obj = g.objectives.current;
    const objText = obj ? obj.text : 'Saia daqui.';
    if (objText !== this.lastObjective) {
      this.lastObjective = objText;
      const el = $('objective');
      el.textContent = objText;
      el.classList.remove('flash');
      void el.offsetWidth;
      el.classList.add('flash');
    }
    const pct = Math.round(g.objectives.progress * 100);
    $('obj-fill').style.width = `${pct}%`;
    $('obj-pct').textContent = `${pct}%`;

    // bússola: rumo = -yaw (0 = norte, cresce no sentido horário)
    const bearing = ((-p.yaw * 180) / Math.PI % 360 + 360) % 360;
    $('compass-strip').style.transform = `translateX(${140 - bearing * this.pxPerDeg()}px)`;

    // prompt de interação
    const it = g.state === 'playing' ? g.findInteractable() : null;
    const pr = $('prompt');
    if (it) {
      const ic = it.kind === 'pickup' ? ITEM_ICON[it.ref.item] : PROMPT_ICON[it.kind];
      if (pr.dataset.k !== `${it.kind}:${it.label}`) {
        pr.dataset.k = `${it.kind}:${it.label}`;
        pr.querySelector('i').innerHTML = icon(ic || 'hand');
        pr.querySelector('span').textContent = it.label;
        pr.querySelector('em').textContent = document.body.classList.contains('touch') ? '(USAR)' : '(E)';
      }
      pr.classList.add('show');
    } else { pr.classList.remove('show'); pr.dataset.k = ''; }
    $('crosshair').classList.toggle('active', !!it);
    $('t-use')?.classList.toggle('ready', !!it);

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

    $('locker').classList.toggle('show', !!p.hidden);
    const c = g.creature;
    const dist = c.submerged ? 99 : Math.hypot(c.x - p.x, c.z - p.z);
    $('danger').style.opacity = Math.max(0, Math.min(0.85, (8 - dist) / 8));
    // Aviso só quando ele está caçando de verdade e perto: o jogo continua sendo sobre ouvir.
    const hunting = c.state === S.CHASE || c.state === S.HUNT || c.state === S.APPROACH;
    $('alert').classList.toggle('show', g.state === 'playing' && hunting && dist < 12);

    // contagem do inventário e botões de toque
    $('inv-count').textContent = String(this.items().length);
    $('t-throw')?.classList.toggle('empty', !g.inventory.noisemakers);
    $('t-radio')?.classList.toggle('empty', !g.radio.owned);
    $('t-radio')?.classList.toggle('on', g.radio.on);
    $('t-flash')?.classList.toggle('empty', !fl.owned);
    $('t-flash')?.classList.toggle('on', fl.on);

    if ($('mapscreen').classList.contains('show')) this.drawMap();

    if (this.debug) {
      const info = g.debugInfo();
      $('debug').textContent = `ECO: ${STATE_LABEL[info.state]} | suspeita ${info.suspicion} | visão ${info.seeMeter} | submerso ${info.submerged}\nágua: reservatório ${info.reservoir} m, corredor ${info.corridor} m | agressividade ${info.aggression}`;
    }
  }

  stat(id, value, low) {
    const el = $(id);
    const v = Math.max(0, Math.round(value));
    el.querySelector('b').textContent = `${v}%`;
    el.querySelector('.bar > div').style.width = `${v}%`;
    el.classList.toggle('low', v <= low);
  }

  toggleDebug() {
    this.debug = !this.debug;
    $('debug').style.display = this.debug ? '' : 'none';
  }

  // ---------- inventário ----------

  items() {
    const g = this.game;
    const out = [];
    if (g.flashlight.owned) out.push({ id: 'flashlight', n: 1, desc: `Lanterna portátil. Bateria em ${Math.round(g.flashlight.battery)}%. Luz acesa deixa você enxergar — e ser visto de longe.`, use: g.flashlight.on ? 'Desligar' : 'Ligar' });
    if (g.radio.owned) out.push({ id: 'radio', n: 1, desc: 'Rádio da estação, canal 4. Ligado, ele chia: quem fala pelo rádio tem chiado. A voz que não tem chiado não é de ninguém.', use: g.radio.on ? 'Desligar' : 'Ligar' });
    if (g.inventory.medkits) out.push({ id: 'medkit', n: g.inventory.medkits, desc: 'Curativo e analgésico. Recupera metade da vida.', use: 'Usar', drop: true });
    if (g.inventory.noisemakers) out.push({ id: 'noisemaker', n: g.inventory.noisemakers, desc: 'Sinalizador acústico. Arremessado, apita alto onde cair e atrai o que escuta.', use: 'Arremessar', drop: true });
    if (g.inventory.component) out.push({ id: 'component', n: 1, desc: 'Bobina de relé de reserva. Item essencial para restaurar a energia da comporta. Instale no painel da Sala Elétrica.', use: null });
    for (const doc of g.map.docs) if (g.docsRead.has(doc.id)) out.push({ id: `doc:${doc.id}`, n: 1, name: doc.title, desc: 'Documento lido. Abra para reler.', use: 'Ler', doc });
    return out;
  }

  openInventory() {
    this.renderInventory();
    $('inventory').classList.add('show');
  }

  renderInventory() {
    const items = this.items();
    if (!items.find((i) => i.id === this.invSel)) this.invSel = items[0]?.id ?? null;
    const grid = $('inv-grid');
    grid.innerHTML = '';
    const slots = Math.max(8, Math.ceil(items.length / 4) * 4);
    for (let k = 0; k < slots; k++) {
      const it = items[k];
      const b = document.createElement('button');
      b.className = 'slot';
      if (!it) { b.classList.add('emptyslot'); b.disabled = true; grid.appendChild(b); continue; }
      const ic = it.doc ? 'doc' : ITEM_ICON[it.id];
      b.innerHTML = `<i>${icon(ic)}</i><span></span>${it.n > 1 ? `<span class="n">${it.n}</span>` : ''}`;
      b.querySelector('span').textContent = it.name || ITEM_NAME[it.id];
      if (it.id === this.invSel) b.classList.add('sel');
      b.onclick = () => { this.invSel = it.id; this.renderInventory(); };
      grid.appendChild(b);
    }
    const sel = items.find((i) => i.id === this.invSel);
    $('inv-name').textContent = sel ? sel.name || ITEM_NAME[sel.id] : 'Vazio';
    $('inv-desc').textContent = sel ? sel.desc : 'Você ainda não carrega nada.';
    $('inv-use').textContent = sel?.use || 'Usar';
    $('inv-use').disabled = !sel || !sel.use;
    $('inv-drop').disabled = !sel || !sel.drop;
  }

  useSelected() {
    const g = this.game;
    const id = this.invSel;
    if (!id) return;
    if (id.startsWith('doc:')) {
      const doc = g.map.docs.find((d) => `doc:${d.id}` === id);
      $('inventory').classList.remove('show');
      this.openDoc(doc);
      return;
    }
    switch (id) {
      case 'flashlight': g.toggleFlashlight(); break;
      case 'radio': g.toggleRadio(); break;
      case 'medkit': g.useMedkit(); break;
      case 'noisemaker':
        this.actions.closeOverlay?.();
        g.throwNoisemaker();
        return;
      default: break;
    }
    this.renderInventory();
  }

  dropSelected() {
    const g = this.game;
    if (this.invSel === 'medkit' && g.inventory.medkits > 0) g.inventory.medkits--;
    if (this.invSel === 'noisemaker' && g.inventory.noisemakers > 0) g.inventory.noisemakers--;
    this.renderInventory();
  }

  // ---------- mapa ----------

  openMap() {
    $('mapscreen').classList.add('show');
    this.drawMap();
  }

  drawMap() {
    const g = this.game;
    const m = g.map;
    const cv = $('mapcanvas');
    const ctx = cv.getContext('2d');
    const W = cv.width;
    const H = cv.height;
    ctx.fillStyle = '#050d0f';
    ctx.fillRect(0, 0, W, H);
    const base = Math.min(W / m.w, H / m.h);
    const s = base * this.mapZoom;
    const p = g.player;
    const pc = p.x / TILE;
    const pr = p.z / TILE;
    // centraliza no jogador quando há zoom; no zoom 1 mostra o setor inteiro
    const ox = this.mapZoom > 1 ? W / 2 - pc * s : (W - m.w * s) / 2;
    const oy = this.mapZoom > 1 ? H / 2 - pr * s : (H - m.h * s) / 2;
    const X = (c) => ox + c * s;
    const Y = (r) => oy + r * s;
    const seen = (c, r) => {
      const room = m.roomOf[r * m.w + c];
      return room && this.visited.has(room);
    };
    // chão das salas visitadas
    for (let r = 0; r < m.h; r++) {
      for (let c = 0; c < m.w; c++) {
        const i = r * m.w + c;
        if (m.tiles[i] !== '.' || !m.roomOf[i]) continue;
        const vis = seen(c, r);
        const lvl = g.water.tileLevel(c, r);
        ctx.fillStyle = !vis ? 'rgba(40,70,74,0.18)' : lvl >= 2 ? '#123a52' : lvl === 1 ? '#1a3b45' : '#1b3236';
        ctx.fillRect(X(c), Y(r), s + 0.5, s + 0.5);
      }
    }
    // contorno das salas visitadas
    ctx.strokeStyle = '#6fb6bb';
    ctx.lineWidth = Math.max(1, s * 0.12);
    for (const room of m.rooms) {
      if (!this.visited.has(room.id)) continue;
      const [c0, r0, c1, r1] = room.rect;
      ctx.strokeRect(X(c0), Y(r0), (c1 - c0 + 1) * s, (r1 - r0 + 1) * s);
    }
    ctx.fillStyle = '#8fb3b5';
    ctx.textAlign = 'center';
    for (const room of m.rooms) {
      if (!this.visited.has(room.id)) continue;
      const [c0, r0, c1, r1] = room.rect;
      const label = ROOM_SHORT[room.id] || room.name;
      const maxW = (c1 - c0 + 1) * s - 6;
      let fs = Math.max(9, s * 0.55);
      ctx.font = `${fs}px sans-serif`;
      while (fs > 8 && ctx.measureText(label).width > maxW) { fs -= 1; ctx.font = `${fs}px sans-serif`; }
      ctx.fillText(label, X((c0 + c1 + 1) / 2), Y((r0 + r1 + 1) / 2) + s * 0.2);
    }
    // portas
    for (const d of g.doors.doors) {
      const near = [[0, -1], [0, 1], [-1, 0], [1, 0]].some(([dc, dr]) => seen(d.c + dc, d.r + dr));
      if (!near) continue;
      ctx.fillStyle = d.open ? '#4b6b6e' : d.type === 'bulkhead' ? '#d0242e' : d.type === 'pressure' ? '#e8b450' : '#9bb';
      ctx.fillRect(X(d.c) + s * 0.2, Y(d.r) + s * 0.2, s * 0.6, s * 0.6);
    }
    // itens vistos
    ctx.fillStyle = '#3bc6f0';
    for (const it of m.pickups) {
      if (g.taken.has(it.id) || !seen(it.c, it.r)) continue;
      ctx.beginPath(); ctx.arc(X(it.c + 0.5), Y(it.r + 0.5), s * 0.22, 0, Math.PI * 2); ctx.fill();
    }
    // objetivo atual (só se a sala já foi vista)
    const obj = g.objectives.current;
    const tg = obj && OBJ_TARGET[obj.id];
    let gt = null;
    if (tg?.pickup) gt = m.pickups.find((x) => x.id === tg.pickup);
    if (tg?.console) gt = m.consoles.find((x) => x.id === tg.console);
    if (gt && seen(gt.c, gt.r)) {
      ctx.fillStyle = '#f5c518';
      ctx.fillRect(X(gt.c + 0.5) - s * 0.3, Y(gt.r + 0.5) - s * 0.3, s * 0.6, s * 0.6);
      ctx.fillStyle = '#000';
      ctx.font = `bold ${s * 0.5}px sans-serif`;
      ctx.fillText('!', X(gt.c + 0.5), Y(gt.r + 0.5) + s * 0.18);
    }
    // inimigo: só o último lugar em que você o ouviu (some depois de 20 s)
    if (this.lastHeard && g.time - this.lastHeard.t < 20) {
      const a = 1 - (g.time - this.lastHeard.t) / 20;
      this.tri(ctx, X(this.lastHeard.x / TILE), Y(this.lastHeard.z / TILE), s * 0.45, 0, `rgba(230,50,50,${a})`);
    }
    // jogador, apontando para onde olha
    this.tri(ctx, X(pc), Y(pr), s * 0.5, -p.yaw, '#4f4');
    // norte
    ctx.fillStyle = '#d0242e';
    ctx.font = '14px sans-serif';
    ctx.fillText('N ▲', W - 24, 20);
  }

  tri(ctx, x, y, size, rot, color) {
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(rot);
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.moveTo(0, -size);
    ctx.lineTo(size * 0.7, size * 0.7);
    ctx.lineTo(-size * 0.7, size * 0.7);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
}
