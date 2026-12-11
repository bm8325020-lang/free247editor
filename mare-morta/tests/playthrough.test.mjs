import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Game } from '../src/game.js';
import { newGame, step, useAt, seeded } from './helpers.mjs';

// Percorre o protótipo inteiro pela API do jogo (criatura dormindo),
// para provar que a cadeia de objetivos fecha até a vitória.
function playToWin(g) {
  useAt(g, 3, 1, 4, 1); // lanterna
  assert.equal(g.flashlight.owned, true);
  useAt(g, 1, 3, 1, 4); // rádio
  assert.equal(g.radio.owned, true);
  useAt(g, 2, 4, 2, 5); // porta para o corredor
  step(g, 1);
  useAt(g, 3, 7, 3, 8); // porta do controle de pressão
  step(g, 1);
  useAt(g, 2, 11, 1, 11); // bomba
  assert.equal(g.pump.running, true);
  step(g, 21);
  useAt(g, 14, 7, 14, 8); // porta estanque
  step(g, 1);
  assert.equal(g.doors.get('d_corr_res').open, true);
  useAt(g, 10, 15, 10, 16); // bobina
  assert.equal(g.inventory.component, true);
  useAt(g, 24, 7, 24, 8); // porta da sala elétrica
  step(g, 1);
  useAt(g, 25, 11, 26, 11); // painel
  assert.equal(g.power, true);
  step(g, 1);
  useAt(g, 26, 6, 27, 6); // comporta
  step(g, 1);
  useAt(g, 29, 6, 30, 6); // elevador
  assert.equal(g.elevator.active, true);
  step(g, 9);
}

test('protótipo completo: começa, cumpre objetivos e vence', () => {
  const g = newGame();
  const objectives = [];
  g.bus.on('message', () => {});
  playToWin(g);
  assert.equal(g.state, 'won');
  objectives.push(...g.objectives.serialize());
  assert.deepEqual(new Set(objectives), new Set(['flashlight', 'radio', 'pump', 'component', 'power']));
});

test('checkpoint ao pegar a bobina restaura o progresso', () => {
  const g = newGame();
  let snap = null;
  g.bus.on('checkpoint', (s) => { snap = s; });
  useAt(g, 3, 1, 4, 1);
  useAt(g, 1, 3, 1, 4);
  useAt(g, 2, 11, 1, 11);
  step(g, 21);
  useAt(g, 14, 7, 14, 8);
  step(g, 1);
  useAt(g, 10, 15, 10, 16);
  assert.ok(snap);
  const g2 = new Game({ rand: seeded(3), creatureDelay: 1e9 });
  g2.restore(JSON.parse(JSON.stringify(snap)));
  assert.equal(g2.inventory.component, true);
  assert.equal(g2.water.zoneLevel('reservoir'), 1);
  assert.equal(g2.doors.get('d_corr_res').open, true);
  assert.equal(g2.objectives.current.id, 'power');
});

test('elevador sem o jogador dentro não conta como vitória', () => {
  const g = newGame();
  g.power = true;
  g.startClimax(true);
  useAt(g, 29, 6, 30, 6);
  assert.equal(g.elevator.active, true);
  useAt(g, 20, 7, 21, 7);
  step(g, 9);
  assert.notEqual(g.state, 'won');
});

// Simulação com a criatura ativa e um jogador que fica parado no escuro, num canto:
// serve para pegar exceções e travamentos da IA em execuções longas.
test('IA roda 10 minutos simulados sem exceção, com várias seeds', () => {
  for (let seed = 1; seed <= 6; seed++) {
    const g = new Game({ rand: seeded(seed), creatureDelay: 5 });
    g.water.setLevel('reservoir', 1, 0);
    const states = new Set();
    for (let t = 0; t < 600; t += 1 / 20) {
      g.update(1 / 20, {});
      states.add(g.creature.state);
      if (g.state !== 'playing') break;
    }
    assert.ok(states.size >= 3, `seed ${seed}: poucos estados ${[...states]}`);
  }
});
