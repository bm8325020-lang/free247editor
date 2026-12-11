// Ponto de entrada no navegador/APK: input (teclado, mouse e toque), loop, telas, configurações e checkpoint.
import * as THREE from 'three';
import { Game } from './game.js';
import { WorldView } from './render/scene.js';
import { AudioManager } from './audio/audio.js';
import { Hud } from './ui/hud.js';
import { paintIcons } from './ui/icons.js';
import { loadModels } from './render/models.js';

const SAVE_KEY = 'mare-morta:checkpoint:v1';
const SETTINGS_KEY = 'mare-morta:settings:v1';
const $ = (id) => document.getElementById(id);
const canvas = $('view');
paintIcons();

// ---------- armazenamento (pode não existir: navegação privada, iframe) ----------
function readJSON(key) { try { return JSON.parse(localStorage.getItem(key)); } catch { return null; } }
function writeJSON(key, v) {
  try { if (v) localStorage.setItem(key, JSON.stringify(v)); else localStorage.removeItem(key); } catch { /* só nesta sessão */ }
}
let memoryCheckpoint = null;
const loadCheckpoint = () => readJSON(SAVE_KEY) || memoryCheckpoint;

// ---------- configurações ----------
const coarse = window.matchMedia?.('(pointer: coarse)').matches || 'ontouchstart' in window;
const settings = {
  sens: 50, invert: false, vibrate: true, subs: true, touch: 'auto',
  quality: coarse ? 'mid' : 'high', grain: true, volume: 90,
  ...(readJSON(SETTINGS_KEY) || {}),
};
const touchMode = () => settings.touch === 'on' || (settings.touch === 'auto' && coarse);

let renderer;
try {
  renderer = new THREE.WebGLRenderer({ canvas, antialias: settings.quality === 'high', powerPreference: 'high-performance' });
} catch (err) {
  // Sem WebGL o jogo não roda: explica em vez de deixar o botão sem resposta.
  const p = document.createElement('p');
  p.textContent = 'Este aparelho não conseguiu abrir o WebGL (gráficos 3D). No computador, use Chrome, Edge ou Firefox com aceleração de hardware ligada; no celular, atualize o Android System WebView.';
  p.style.color = '#e88';
  document.querySelector('#menu .panel').appendChild(p);
  $('btn-start').disabled = true;
  throw err;
}
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.15;
renderer.shadowMap.type = THREE.PCFShadowMap;

const audio = new AudioManager();

function applySettings() {
  const dpr = window.devicePixelRatio || 1;
  renderer.setPixelRatio(settings.quality === 'low' ? Math.min(dpr, 1) * 0.7 : settings.quality === 'mid' ? Math.min(dpr, 1.25) : Math.min(dpr, 1.5));
  renderer.shadowMap.enabled = settings.quality !== 'low';
  document.body.classList.toggle('touch', touchMode());
  document.body.classList.toggle('nograin', !settings.grain);
  document.body.classList.toggle('nosubs', !settings.subs);
  audio.setVolume(settings.volume / 100);
  resize();
}

function bindSettingsForm() {
  const bind = (id, key, kind = 'value', after) => {
    const el = $(id);
    el[kind] = settings[key];
    el.addEventListener(kind === 'checked' ? 'change' : 'input', () => {
      settings[key] = kind === 'checked' ? el.checked : el.type === 'range' ? Number(el.value) : el.value;
      after?.();
      writeJSON(SETTINGS_KEY, settings);
      applySettings();
    });
    after?.();
  };
  bind('set-sens', 'sens', 'value', () => { $('set-sens-v').textContent = `${settings.sens}%`; });
  bind('set-volume', 'volume', 'value', () => { $('set-volume-v').textContent = `${settings.volume}%`; });
  bind('set-invert', 'invert', 'checked');
  bind('set-vibrate', 'vibrate', 'checked');
  bind('set-subs', 'subs', 'checked');
  bind('set-grain', 'grain', 'checked');
  bind('set-touch', 'touch');
  bind('set-quality', 'quality');
  for (const b of document.querySelectorAll('.tabs button')) {
    b.onclick = () => {
      for (const x of document.querySelectorAll('.tabs button')) x.classList.toggle('on', x === b);
      for (const p of document.querySelectorAll('.pane')) p.classList.toggle('on', p.dataset.pane === b.dataset.tab);
    };
  }
}

const vibrate = (pattern) => { if (settings.vibrate) navigator.vibrate?.(pattern); };

let models = null; // modelos 3D do Tripo (carregados uma vez; se faltar algum, usa o procedural)
let game = null;
let view = null;
let hud = null;
let running = false;
let overlay = null; // id da tela por cima do jogo (pausa, inventário, mapa, configurações)
const keys = new Set();
const touchInput = { forward: 0, right: 0, sprint: false, crouch: false };

const paused = () => !!overlay || !!hud?.docOpen;

function newSession(fromCheckpoint, opts = {}) {
  audio.stopAll();
  game = new Game(opts);
  game.player.lookOffset = 0;
  const snap = fromCheckpoint ? loadCheckpoint() : null;
  if (snap) game.restore(snap);
  else { writeJSON(SAVE_KEY, null); memoryCheckpoint = null; }
  game.bus.on('checkpoint', (s) => { memoryCheckpoint = s; writeJSON(SAVE_KEY, s); });
  game.bus.on('sound', (ev) => audio.play(ev));
  game.bus.on('creature', (ev) => audio.creature(ev));
  game.bus.on('death', () => audio.creature({ type: 'spotted' }));
  if (view) view.dispose?.();
  view = new WorldView(game, renderer, { models: models || {}, quality: settings.quality });
  hud = new Hud(game, { closeOverlay: () => closeOverlay(), vibrate });
  touchInput.sprint = false;
  touchInput.crouch = false;
  $('t-run').classList.remove('on');
  $('t-crouch').classList.remove('on');
  resize();
  for (const id of ['death', 'win', 'menu', 'pause', 'doc', 'inventory', 'mapscreen', 'settings']) $(id).classList.remove('show');
  overlay = null;
  $('hud').classList.remove('hidden');
  $('touch').classList.add('on');
  window.__mm = { game, view, hud, audio, step: (s, input) => { for (let t = 0; t < s; t += 1 / 30) tick(1 / 30, input); } };
}

async function ensureModels() {
  if (models) return;
  const btn = $('btn-start');
  const label = btn.textContent;
  btn.textContent = 'Carregando…';
  btn.disabled = true;
  try { models = await loadModels(); } catch { models = {}; }
  btn.textContent = label;
  btn.disabled = false;
}

async function start(fromCheckpoint = false) {
  await audio.start().catch(() => {});
  audio.setVolume(settings.volume / 100);
  await ensureModels();
  newSession(fromCheckpoint);
  running = true;
  lockPointer();
}

function toMenu() {
  running = false;
  overlay = null;
  for (const id of ['death', 'win', 'pause', 'doc', 'inventory', 'mapscreen', 'settings']) $(id).classList.remove('show');
  if (hud) hud.docOpen = false;
  $('hud').classList.add('hidden');
  $('touch').classList.remove('on');
  audio.stopAll();
  $('btn-continue').style.display = loadCheckpoint() ? '' : 'none';
  $('menu').classList.add('show');
  document.exitPointerLock?.();
}

function lockPointer() {
  if (touchMode()) return;
  if (document.pointerLockElement !== canvas) canvas.requestPointerLock?.()?.catch?.(() => {});
}

function resize() {
  const w = window.innerWidth;
  const h = window.innerHeight;
  renderer.setSize(w, h, false);
  view?.resize(w, h);
}
window.addEventListener('resize', resize);

// ---------- telas por cima do jogo ----------

function openOverlay(id) {
  if (!running && id !== 'settings') return;
  if (overlay) $(overlay).classList.remove('show');
  overlay = id;
  if (id === 'inventory') hud.openInventory();
  else if (id === 'mapscreen') hud.openMap();
  else $(id).classList.add('show');
  keys.clear();
  touchInput.forward = 0;
  touchInput.right = 0;
  document.exitPointerLock?.();
}

function closeOverlay() {
  audio.ctx?.resume?.();
  if (!overlay) return;
  $(overlay).classList.remove('show');
  const was = overlay;
  overlay = null;
  // Configurações abertas pelo menu principal voltam ao menu.
  if (was === 'settings' && !running) return;
  lockPointer();
}

for (const b of document.querySelectorAll('[data-close]')) b.addEventListener('click', closeOverlay);

// ---------- teclado e mouse ----------

window.addEventListener('keydown', (e) => {
  if (!game || !running) return;
  if (hud?.docOpen) {
    if (e.code === 'KeyE' || e.code === 'Escape') { hud.closeDoc(); lockPointer(); }
    return;
  }
  if (overlay) {
    if (e.repeat) return;
    if (e.code === 'Escape' || (e.code === 'KeyI' && overlay === 'inventory') || (e.code === 'KeyM' && overlay === 'mapscreen')) closeOverlay();
    return;
  }
  keys.add(e.code);
  if (e.repeat) return;
  switch (e.code) {
    case 'KeyE': game.interact(); break;
    case 'KeyF': game.toggleFlashlight(); break;
    case 'KeyR': game.toggleRadio(); break;
    case 'KeyG': game.throwNoisemaker(); break;
    case 'KeyH': game.useMedkit(); break;
    case 'KeyI': openOverlay('inventory'); break;
    case 'KeyM': openOverlay('mapscreen'); break;
    case 'F3': e.preventDefault(); hud.toggleDebug(); break;
    case 'Escape': openOverlay('pause'); break;
    default: break;
  }
});
window.addEventListener('keyup', (e) => keys.delete(e.code));
window.addEventListener('blur', () => keys.clear());

function look(dx, dy, scale) {
  const p = game.player;
  const sens = scale * (settings.sens / 50);
  if (p.hidden) {
    p.lookOffset = Math.max(-0.5, Math.min(0.5, p.lookOffset - dx * sens));
    return;
  }
  p.yaw -= dx * sens;
  p.pitch = Math.max(-1.35, Math.min(1.35, p.pitch - dy * sens * (settings.invert ? -1 : 1)));
}

document.addEventListener('mousemove', (e) => {
  if (!game || paused() || document.pointerLockElement !== canvas) return;
  look(e.movementX, e.movementY, 0.0022);
});

document.addEventListener('pointerlockchange', () => {
  if (touchMode()) return;
  if (document.pointerLockElement !== canvas && running && game?.state === 'playing' && !paused()) openOverlay('pause');
});
canvas.addEventListener('click', () => { if (running && !paused()) lockPointer(); });

// ---------- toque ----------

const stick = $('stick');
const knob = $('stick-knob');
let stickId = null;
let stickC = null;
function moveStick(e) {
  if (e.pointerId !== stickId) return;
  let dx = e.clientX - stickC.x;
  let dy = e.clientY - stickC.y;
  const len = Math.hypot(dx, dy);
  if (len > stickC.R) { dx *= stickC.R / len; dy *= stickC.R / len; }
  knob.style.transform = `translate(${dx}px, ${dy}px)`;
  const dead = 0.12;
  const nx = dx / stickC.R;
  const ny = dy / stickC.R;
  const mag = Math.hypot(nx, ny);
  const k = mag < dead ? 0 : (mag - dead) / (1 - dead) / mag;
  touchInput.right = nx * k;
  touchInput.forward = -ny * k;
}
stick.addEventListener('pointerdown', (e) => {
  e.preventDefault();
  stickId = e.pointerId;
  stick.setPointerCapture(e.pointerId);
  const r = stick.getBoundingClientRect();
  stickC = { x: r.left + r.width / 2, y: r.top + r.height / 2, R: r.width / 2 - 10 };
  moveStick(e);
});
stick.addEventListener('pointermove', moveStick);
const endStick = (e) => {
  if (e.pointerId !== stickId) return;
  stickId = null;
  knob.style.transform = '';
  touchInput.forward = 0;
  touchInput.right = 0;
};
stick.addEventListener('pointerup', endStick);
stick.addEventListener('pointercancel', endStick);

const lookpad = $('lookpad');
const lookTouches = new Map();
lookpad.addEventListener('pointerdown', (e) => {
  e.preventDefault();
  lookpad.setPointerCapture(e.pointerId);
  lookTouches.set(e.pointerId, { x: e.clientX, y: e.clientY });
});
lookpad.addEventListener('pointermove', (e) => {
  const prev = lookTouches.get(e.pointerId);
  if (!prev || !game || paused()) return;
  look(e.clientX - prev.x, e.clientY - prev.y, 0.0055);
  lookTouches.set(e.pointerId, { x: e.clientX, y: e.clientY });
});
const endLook = (e) => lookTouches.delete(e.pointerId);
lookpad.addEventListener('pointerup', endLook);
lookpad.addEventListener('pointercancel', endLook);

function tap(id, fn) {
  $(id).addEventListener('pointerdown', (e) => {
    e.preventDefault();
    e.stopPropagation();
    if (!game || !running || paused()) return;
    fn();
    vibrate(12);
  });
}
const syncMoveButtons = () => {
  $('t-run').classList.toggle('on', touchInput.sprint);
  $('t-crouch').classList.toggle('on', touchInput.crouch);
};
tap('t-use', () => game.interact());
tap('t-flash', () => game.toggleFlashlight());
tap('t-radio', () => game.toggleRadio());
tap('t-throw', () => game.throwNoisemaker());
tap('t-run', () => { touchInput.sprint = !touchInput.sprint; if (touchInput.sprint) touchInput.crouch = false; syncMoveButtons(); });
tap('t-crouch', () => { touchInput.crouch = !touchInput.crouch; if (touchInput.crouch) touchInput.sprint = false; syncMoveButtons(); });

function readInput() {
  const k = (c) => keys.has(c);
  const kf = (k('KeyW') || k('ArrowUp') ? 1 : 0) - (k('KeyS') || k('ArrowDown') ? 1 : 0);
  const kr = (k('KeyD') || k('ArrowRight') ? 1 : 0) - (k('KeyA') || k('ArrowLeft') ? 1 : 0);
  return {
    forward: kf || touchInput.forward,
    right: kr || touchInput.right,
    sprint: k('ShiftLeft') || k('ShiftRight') || touchInput.sprint,
    crouch: k('KeyC') || k('ControlLeft') || touchInput.crouch,
  };
}

// ---------- botões das telas ----------

$('btn-start').onclick = () => start(false);
$('btn-continue').onclick = () => start(true);
$('btn-settings-menu').onclick = () => openOverlay('settings');
$('btn-resume').onclick = () => closeOverlay();
$('btn-pause-inv').onclick = () => openOverlay('inventory');
$('btn-pause-map').onclick = () => openOverlay('mapscreen');
$('btn-pause-settings').onclick = () => openOverlay('settings');
$('btn-quit').onclick = () => toMenu();
$('btn-settings-hud').onclick = () => openOverlay('pause');
$('btn-inv-hud').onclick = () => openOverlay('inventory');
$('btn-map-hud').onclick = () => openOverlay('mapscreen');
$('btn-doc').onclick = () => { hud.closeDoc(); lockPointer(); };
$('btn-restart').onclick = () => start(false);
$('btn-checkpoint').onclick = () => start(true);
$('btn-death-menu').onclick = () => toMenu();
$('btn-again').onclick = () => start(false);
$('inv-use').onclick = () => hud.useSelected();
$('inv-drop').onclick = () => hud.dropSelected();
$('map-zoom-in').onclick = () => { hud.mapZoom = Math.min(3, hud.mapZoom + 0.5); hud.drawMap(); };
$('map-zoom-out').onclick = () => { hud.mapZoom = Math.max(1, hud.mapZoom - 0.5); hud.drawMap(); };
// Botão "voltar": no APK chega por window.__mmBack; no navegador do celular, pelo histórico.
function handleBack() {
  if (!running) {
    if (overlay) closeOverlay();
    else window.MareMortaAndroid?.exitApp();
    return;
  }
  if (hud?.docOpen) { hud.closeDoc(); return; }
  if (overlay) closeOverlay();
  else if (game?.state === 'playing') openOverlay('pause');
  else toMenu();
}
window.__mmBack = handleBack;
// App foi para segundo plano: pausa e silencia.
window.__mmPause = () => {
  if (running && game?.state === 'playing' && !paused()) openOverlay('pause');
  audio.ctx?.suspend?.();
};
if (!window.MareMortaAndroid) {
  history.pushState({ mm: 1 }, '');
  window.addEventListener('popstate', () => {
    if (running) history.pushState({ mm: 1 }, '');
    handleBack();
  });
}
document.addEventListener('visibilitychange', () => {
  if (document.hidden && running && game?.state === 'playing' && !paused()) openOverlay('pause');
});

bindSettingsForm();
applySettings();
$('hud').classList.add('hidden');
if (loadCheckpoint()) $('btn-continue').style.display = '';

// ---------- loop ----------

function tick(dt, input) {
  if (!game) return;
  if (!paused()) game.update(dt, input ?? readInput());
  view.update(dt);
  hud.update(dt);
  audio.update(dt, view, game);
}

let last = performance.now();
function frame(now) {
  const dt = Math.min(0.05, (now - last) / 1000);
  last = now;
  if (running) {
    tick(dt);
    view.render();
  }
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);

// Para testes automatizados: inicia sem precisar de clique/áudio.
window.__mmStart = async (fromCheckpoint = false, opts = {}) => {
  await ensureModels();
  newSession(fromCheckpoint, opts);
  running = true;
};
window.__mmUI = { openOverlay, closeOverlay, toMenu, settings, touchInput };
