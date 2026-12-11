// FlashlightSystem: bateria, falhas e interferência perto da criatura.
// A luz ajuda a explorar, mas faz o jogador ser visto de mais longe (ver Creature.canSee).

import { FLASH } from '../config.js';

export class Flashlight {
  constructor(rand = Math.random) {
    this.rand = rand;
    this.owned = false;
    this.on = false;
    this.battery = 100;
    this.flickerT = 0;
    this.lit = false;
  }

  toggle() {
    if (!this.owned) return 'none';
    if (!this.on && this.battery <= 0) return 'empty';
    this.on = !this.on;
    return this.on ? 'on' : 'off';
  }

  addBattery(n = FLASH.batteryGain) {
    this.battery = Math.min(100, this.battery + n);
  }

  // creatureDist: distância até a criatura (Infinity se submersa ou longe).
  update(dt, creatureDist = Infinity) {
    if (this.on) {
      this.battery -= FLASH.drain * dt;
      if (this.battery <= 0) {
        this.battery = 0;
        this.on = false;
      }
    }
    let chance = 0;
    if (creatureDist < FLASH.flickerDist) chance += (1 - creatureDist / FLASH.flickerDist) * 3;
    if (this.battery < 15) chance += 0.35;
    if (this.flickerT > 0) this.flickerT -= dt;
    else if (this.on && this.rand() < chance * dt) this.flickerT = 0.08 + this.rand() * 0.4;
    this.lit = this.on && this.flickerT <= 0;
    return this.lit;
  }
}
