// Ponto de entrada no navegador: input, loop, telas e checkpoint em localStorage.
import * as THREE from 'three';
import { Game } from './game.js';
import { WorldView } from './render/scene.js';
import { AudioManager } from './audio/audio.js';
import { Hud } from './ui/hud.js';

const SAVE_KEY = 'mare-morta:checkpoint:v1';
const $ = (id) => document.getElementById(id);
const canvas = $('view');
let renderer;
try {
  renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
} catch (err) {
  // Sem WebGL o jogo não roda: explica em vez de deixar o botão sem resposta.
  const p = document.createElement('p');
  p.textContent = 'Este navegador não conseguiu abrir o WebGL (gráficos 3D). Tente o Chrome, Edge ou Firefox num computador, com aceleração de hardware ligada.';
  p.style.color = '#e88';
  document.querySelector('#menu .panel').appendChild(p);
  document.getElementById('btn-start').disabled = true;
  throw err;
}
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.5));
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.15;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;

const audio = new AudioManager();
let game = null;
let view = null;
let hud = null;
let running = false;
let paused = false;
const keys = new Set();

// localStorage pode não existir ou lançar erro (navegação privada, iframe): nunca deixa o jogo cair.
function loadCheckpoint() {
  try { return JSON.parse(localStorage.getItem(SAVE_KEY)); } catch { return null; }
}
function storeCheckpoint(s) {
  try {
    if (s) localStorage.setItem(SAVE_KEY, JSON.stringify(s));
    else localStorage.removeItem(SAVE_KEY);
  } catch { /* sem persistência: o checkpoint vale só nesta sessão */ }
}
let memoryCheckpoint = null;

function newSession(fromCheckpoint, opts = {}) {
  audio.stopAll();
  game = new Game(opts);
  game.player.lookOffset = 0;
  const snap = fromCheckpoint ? loadCheckpoint() || memoryCheckpoint : null;
  if (snap) game.restore(snap);
  else { storeCheckpoint(null); memoryCheckpoint = null; }
  game.bus.on('checkpoint', (s) => { memoryCheckpoint = s; storeCheckpoint(s); });
  game.bus.on('sound', (ev) => audio.play(ev));
  game.bus.on('creature', (ev) => audio.creature(ev));
  game.bus.on('death', () => audio.creature({ type: 'spotted' }));
  if (view) view.scene.traverse((o) => { o.geometry?.dispose?.(); });
  view = new WorldView(game, renderer);
  hud = new Hud(game);
  resize();
  for (const id of ['death', 'win', 'menu', 'pause', 'doc']) $(id).classList.remove('show');
  window.__mm = { game, view, hud, audio, step: (s, input) => { for (let t = 0; t < s; t += 1 / 30) tick(1 / 30, input); } };
}

async function start(fromCheckpoint = false) {
  await audio.start().catch(() => {});
  newSession(fromCheckpoint);
  running = true;
  paused = false;
  lockPointer();
}

function lockPointer() {
  if (document.pointerLockElement !== canvas) canvas.requestPointerLock?.()?.catch?.(() => {});
}

function resize() {
  const w = window.innerWidth;
  const h = window.innerHeight;
  renderer.setSize(w, h, false);
  view?.resize(w, h);
}
window.addEventListener('resize', resize);

// ---------- input ----------

window.addEventListener('keydown', (e) => {
  if (!game) return;
  if (hud?.docOpen) {
    if (e.code === 'KeyE' || e.code === 'Escape') { hud.closeDoc(); lockPointer(); }
    return;
  }
  keys.add(e.code);
  if (e.repeat) return;
  switch (e.code) {
    case 'KeyE': game.interact(); break;
    case 'KeyF': game.toggleFlashlight(); break;
    case 'KeyR': game.toggleRadio(); break;
    case 'KeyG': game.throwNoisemaker(); break;
    case 'F3': e.preventDefault(); hud.toggleDebug(); break;
    case 'Escape': setPaused(true); break;
    default: break;
  }
});
window.addEventListener('keyup', (e) => keys.delete(e.code));
window.addEventListener('blur', () => keys.clear());

document.addEventListener('mousemove', (e) => {
  if (!game || document.pointerLockElement !== canvas) return;
  const p = game.player;
  const sens = 0.0022;
  if (p.hidden) {
    p.lookOffset = Math.max(-0.5, Math.min(0.5, p.lookOffset - e.movementX * sens));
    return;
  }
  p.yaw -= e.movementX * sens;
  p.pitch = Math.max(-1.35, Math.min(1.35, p.pitch - e.movementY * sens));
});

document.addEventListener('pointerlockchange', () => {
  if (document.pointerLockElement !== canvas && running && game?.state === 'playing' && !hud?.docOpen) setPaused(true);
});
canvas.addEventListener('click', () => { if (running && !paused) lockPointer(); });

function setPaused(v) {
  paused = v;
  $('pause').classList.toggle('show', v);
  if (!v) lockPointer();
}

function readInput() {
  const k = (c) => keys.has(c);
  return {
    forward: (k('KeyW') || k('ArrowUp') ? 1 : 0) - (k('KeyS') || k('ArrowDown') ? 1 : 0),
    right: (k('KeyD') || k('ArrowRight') ? 1 : 0) - (k('KeyA') || k('ArrowLeft') ? 1 : 0),
    sprint: k('ShiftLeft') || k('ShiftRight'),
    crouch: k('KeyC') || k('ControlLeft'),
  };
}

// ---------- botões ----------

$('btn-start').onclick = () => start(false);
$('btn-continue').onclick = () => start(true);
$('btn-resume').onclick = () => setPaused(false);
$('btn-doc').onclick = () => { hud.closeDoc(); lockPointer(); };
$('btn-restart').onclick = () => start(false);
$('btn-checkpoint').onclick = () => start(true);
$('btn-again').onclick = () => start(false);
if (loadCheckpoint()) $('btn-continue').style.display = '';

// ---------- loop ----------

function tick(dt, input) {
  if (!game) return;
  if (!paused && !hud.docOpen) game.update(dt, input ?? readInput());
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
window.__mmStart = (fromCheckpoint = false, opts = {}) => { newSession(fromCheckpoint, opts); running = true; paused = false; };
