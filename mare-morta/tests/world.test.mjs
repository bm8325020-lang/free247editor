import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildMap, mapToAscii } from '../src/world/map.js';
import { newGame, step, useAt } from './helpers.mjs';

test('o mapa é construído e todas as salas se conectam para o jogador (com água drenada)', () => {
  const g = newGame();
  g.water.setLevel('reservoir', 1, 0);
  for (const d of g.doors.doors) { d.locked = false; d.open = true; d.progress = 1; }
  const start = g.map.spawn;
  for (const room of g.map.rooms) {
    const [x0, y0] = room.rect;
    const path = g.grid.findPath(start, { c: x0, r: y0 }, 'player');
    assert.ok(path, `sem caminho até ${room.id}`);
  }
});

test('ASCII do mapa tem o tamanho certo', () => {
  const ascii = mapToAscii(buildMap());
  const rows = ascii.split('\n');
  assert.equal(rows.length, 20);
  assert.ok(rows.every((r) => r.length === 32));
});

test('jogador não entra em água funda; entra depois da drenagem', () => {
  const g = newGame();
  const res = g.map.rooms.find((r) => r.id === 'reservoir');
  assert.equal(g.water.tileLevel(10, 10), 2);
  assert.equal(g.grid.blocksPlayer(10, 10), true);
  g.water.setLevel('reservoir', 1, 0);
  assert.equal(g.grid.blocksPlayer(10, 10), false);
  assert.ok(res);
});

test('a toca continua funda mesmo depois da drenagem', () => {
  const g = newGame();
  g.water.setLevel('reservoir', 1, 0);
  assert.equal(g.water.tileLevel(18, 15), 2);
  assert.equal(g.grid.blocksPlayer(18, 15), true);
});

test('criatura usa dutos inundados: caminho da toca ao refeitório passa por duto', () => {
  const g = newGame();
  const path = g.grid.findPath({ c: 18, r: 15 }, { c: 11, r: 3 }, 'creature');
  assert.ok(path);
  assert.ok(path.some((n) => n.duct), 'esperava trecho por duto');
});

test('porta estanque: trava com reservatório fundo, abre depois da bomba', () => {
  const g = newGame();
  const door = g.doors.get('d_corr_res');
  assert.equal(g.doors.open(door).ok, false);
  useAt(g, 2, 11, 1, 11); // console da bomba
  assert.equal(g.pump.running, true);
  step(g, 21);
  assert.equal(g.pump.done, true);
  assert.equal(g.water.zoneLevel('reservoir'), 1);
  assert.equal(g.doors.open(door).ok, true);
});

test('comporta da evacuação só abre com energia e depois trava aberta', () => {
  const g = newGame();
  const bh = g.doors.get('d_bulkhead');
  useAt(g, 26, 6, 27, 6);
  assert.equal(bh.open, false);
  g.power = true;
  bh.locked = false;
  useAt(g, 26, 6, 27, 6);
  assert.equal(bh.open, true);
  assert.equal(bh.jammedOpen, true);
  step(g, 1);
  useAt(g, 26, 6, 27, 6);
  assert.equal(bh.open, true, 'não deveria fechar');
});

test('água muda a velocidade do jogador', () => {
  const g = newGame();
  const run = () => {
    const x0 = g.player.x;
    step(g, 1, { right: 1 });
    return Math.abs(g.player.x - x0);
  };
  useAt(g, 8, 7, 9, 7);
  g.player.yaw = 0;
  const dry = run();
  g.water.setLevel('corridor', 1, 0);
  useAt(g, 8, 7, 9, 7);
  g.player.yaw = 0;
  const wet = run();
  assert.ok(wet < dry * 0.7, `seco ${dry.toFixed(2)} vs molhado ${wet.toFixed(2)}`);
});

test('passos na água fazem mais barulho que no seco', () => {
  const g = newGame();
  const sounds = [];
  g.bus.on('sound', (s) => s.self && sounds.push(s));
  useAt(g, 8, 7, 9, 7);
  g.player.yaw = 0;
  step(g, 2, { right: 1 });
  g.water.setLevel('corridor', 1, 0);
  step(g, 4, { right: -1 });
  assert.ok(sounds.some((s) => s.kind === 'step'));
  assert.ok(sounds.some((s) => s.kind === 'splash'));
});
