import { test } from 'node:test';
import assert from 'node:assert/strict';
import { S } from '../src/ai/creature.js';
import { newGame, placePlayer, step } from './helpers.mjs';

function wakeAt(g, c, r, state = S.PATROL) {
  const p = g.grid.center(c, r);
  const k = g.creature;
  k.x = p.x;
  k.z = p.z;
  k.submerged = false;
  k.setState(state);
  k.patrolLeft = 99;
}

test('começa oculta e sai para patrulhar depois do tempo', () => {
  const g = newGame({ creatureDelay: 3 });
  assert.equal(g.creature.state, S.HIDDEN);
  placePlayer(g, 2, 2);
  step(g, 5);
  assert.notEqual(g.creature.state, S.HIDDEN);
});

test('não sabe onde o jogador está: parado no escuro e longe, não é detectado', () => {
  const g = newGame();
  wakeAt(g, 20, 7, S.SEARCH);
  g.creature.searchPoints = [];
  placePlayer(g, 3, 11); // Controle de Pressão, longe
  step(g, 5);
  assert.notEqual(g.creature.state, S.CHASE);
  assert.ok(g.creature.seeMeter < 1);
});

test('ouve porta e vai investigar o local', () => {
  const g = newGame();
  wakeAt(g, 7, 7, S.PATROL);
  g.creature.waitT = 5; // parada, esperando
  g.flashlight.owned = false;
  placePlayer(g, 10, 4, 10, 5);
  g.interact(); // abre porta do refeitório pro corredor
  step(g, 0.1);
  assert.ok([S.INVESTIGATE, S.HUNT].includes(g.creature.state), `estado ${g.creature.state}`);
  assert.ok(g.creature.lastHeard && g.creature.lastHeard.kind === 'door');
});

test('ruído ambiente (bomba) mascara passos agachados próximos', () => {
  const g = newGame();
  wakeAt(g, 3, 12, S.PATROL);
  g.creature.waitT = 10;
  const k = g.creature;
  g.noise.setAmbient('pump', { x: k.x, z: k.z, level: 10, radius: 14 });
  const ev = { x: k.x + 3, z: k.z, loud: 4.5, kind: 'splash' };
  g.noise.pending.push({ ...ev, t: 0, source: 'player' });
  step(g, 0.05);
  assert.equal(k.lastHeard, null);
});

test('vê o jogador com lanterna, persegue e alcança se ele ficar parado', () => {
  const g = newGame();
  wakeAt(g, 8, 7, S.PATROL);
  g.creature.waitT = 0.5;
  g.creature.yaw = Math.PI / 2; // olhando para +x
  g.flashlight.owned = true;
  g.flashlight.on = true;
  placePlayer(g, 13, 7);
  let died = false;
  g.bus.on('death', () => { died = true; });
  step(g, 6);
  assert.equal(died, true);
});

test('perde o jogador escondido sem ter visto ele entrar, busca e volta para a água', () => {
  const g = newGame();
  const k = g.creature;
  wakeAt(g, 3, 7, S.SEARCH);
  k.searchPoints = [];
  placePlayer(g, 15, 2);
  g.flashlight.owned = true;
  g.flashlight.on = false;
  // jogador entra no armário do refeitório sem ser visto
  const lk = g.map.lockers.find((l) => l.id === 'locker_mess');
  g.hide(lk);
  assert.equal(g.player.hidden, 'locker_mess');
  let died = false;
  g.bus.on('death', () => { died = true; });
  step(g, 60);
  assert.equal(died, false);
  assert.ok([S.RETURN, S.HIDDEN, S.PATROL].includes(k.state), `estado ${k.state}`);
});

test('se viu o jogador entrar no armário, tira ele de lá', () => {
  const g = newGame();
  const k = g.creature;
  wakeAt(g, 11, 4, S.CHASE);
  placePlayer(g, 15, 2);
  k.visibleNow = true;
  k.seeMeter = 1.2;
  k.lastKnown = { x: g.player.x, z: g.player.z };
  const lk = g.map.lockers.find((l) => l.id === 'locker_mess');
  g.hide(lk);
  assert.equal(k.sawHide, 'locker_mess');
  let how = null;
  g.bus.on('death', (d) => { how = d.how; });
  step(g, 10);
  assert.equal(how, 'locker');
});

test('lanterna ligada dentro do armário denuncia o jogador', () => {
  const g = newGame();
  const k = g.creature;
  wakeAt(g, 13, 3, S.PATROL);
  k.waitT = 99;
  placePlayer(g, 15, 2);
  g.flashlight.owned = true;
  g.flashlight.on = true;
  const lk = g.map.lockers.find((l) => l.id === 'locker_mess');
  g.hide(lk);
  k.sawHide = null;
  step(g, 0.2);
  assert.equal(k.sawHide, 'locker_mess');
  assert.equal(k.state, S.CHASE);
});

test('é mais rápida na água do que o jogador', () => {
  const g = newGame();
  g.water.setLevel('corridor', 1, 0);
  wakeAt(g, 2, 7, S.HUNT);
  const k = g.creature;
  k.goTo(g.grid.center(20, 7).x, g.grid.center(20, 7).z, 0);
  placePlayer(g, 2, 2);
  const x0 = k.x;
  step(g, 1);
  assert.ok(k.x - x0 > 3.5, `andou ${(k.x - x0).toFixed(2)}`);
});

test('imita vozes que ouviu pelo rádio', () => {
  const g = newGame();
  const k = g.creature;
  wakeAt(g, 8, 7, S.SEARCH);
  k.searchPoints = [];
  placePlayer(g, 5, 7);
  g.radio.owned = true;
  g.radio.receive('pump');
  step(g, 0.1);
  assert.ok(k.learned.length >= 1, 'deveria ter aprendido a fala');
  const lines = [];
  g.bus.on('subtitle', (s) => s.kind === 'world' && lines.push(s.text));
  k.mimicT = 0.01;
  for (let i = 0; i < 20 && lines.length === 0; i++) { k.mimicT = 0.01; step(g, 0.1); }
  assert.ok(lines.length >= 1);
});

test('pega o caminho por duto e sai pela grade (some e reaparece)', () => {
  const g = newGame();
  const k = g.creature;
  const events = [];
  g.bus.on('creature', (e) => events.push(e.type));
  k.setState(S.HUNT);
  const target = g.grid.center(11, 3);
  k.goTo(target.x, target.z, 0);
  placePlayer(g, 2, 2);
  step(g, 12);
  assert.ok(events.includes('knock'), 'deveria bater nos canos dentro do duto');
  assert.ok(events.includes('emerge'));
});

test('contato fere mas não mata com vida cheia; kit médico cura; segundo ataque mata', async () => {
  const { newGame } = await import('./helpers.mjs');
  const g = newGame();
  const hurt = [];
  g.bus.on('hurt', (h) => hurt.push(h));
  g.handleCreatureEvent({ type: 'catch', how: 'contact' });
  assert.equal(g.state, 'playing');
  assert.equal(g.health, 40);
  assert.ok(g.creature.stunT > 0, 'criatura recua depois de ferir');
  assert.equal(hurt.length, 1);
  g.inventory.medkits = 1;
  assert.equal(g.useMedkit(), true);
  assert.equal(g.health, 90);
  assert.equal(g.inventory.medkits, 0);
  g.health = 50;
  g.handleCreatureEvent({ type: 'catch', how: 'contact' });
  assert.equal(g.state, 'dead');
});

test('dentro do armário, ser pego é morte direta', async () => {
  const { newGame } = await import('./helpers.mjs');
  const g = newGame();
  g.handleCreatureEvent({ type: 'catch', how: 'locker' });
  assert.equal(g.state, 'dead');
});

test('vida volta ao checkpoint', async () => {
  const { newGame } = await import('./helpers.mjs');
  const g = newGame();
  g.health = 55;
  g.inventory.medkits = 2;
  const s = g.snapshot();
  const g2 = newGame();
  g2.restore(s);
  assert.equal(g2.health, 55);
  assert.equal(g2.inventory.medkits, 2);
});
