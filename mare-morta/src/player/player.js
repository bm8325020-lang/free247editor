// PlayerController (lógica): movimento, colisão com a grade, fôlego, passos e ruído.
// A orientação (yaw/pitch) é escrita pelo input; a câmera é posicionada pelo renderizador.

import { PLAYER, NOISE, TILE } from '../config.js';

export class Player {
  constructor(spawn, grid) {
    const p = grid.center(spawn.c, spawn.r);
    this.x = p.x;
    this.z = p.z;
    this.yaw = spawn.yaw ?? 0;
    this.pitch = 0;
    this.crouch = false;
    this.sprinting = false;
    this.stamina = PLAYER.staminaMax;
    this.hidden = null; // armário onde está escondido
    this.alive = true;
    this.strideAcc = 0;
    this.moving = false;
    this.waterLevel = 0;
    this.bob = 0;
  }

  forward() {
    return { x: -Math.sin(this.yaw), z: -Math.cos(this.yaw) };
  }

  eyeHeight() {
    return this.crouch ? PLAYER.eyeCrouch : PLAYER.eye;
  }

  collides(x, z, grid) {
    const rad = PLAYER.radius;
    const c0 = Math.floor((x - rad) / TILE);
    const c1 = Math.floor((x + rad) / TILE);
    const r0 = Math.floor((z - rad) / TILE);
    const r1 = Math.floor((z + rad) / TILE);
    for (let r = r0; r <= r1; r++) {
      for (let c = c0; c <= c1; c++) {
        if (!grid.blocksPlayer(c, r)) continue;
        const nx = Math.max(c * TILE, Math.min(x, (c + 1) * TILE));
        const nz = Math.max(r * TILE, Math.min(z, (r + 1) * TILE));
        if ((x - nx) ** 2 + (z - nz) ** 2 < rad * rad) return true;
      }
    }
    return false;
  }

  // input: { forward: -1..1, right: -1..1, sprint: bool, crouch: bool }
  // Retorna { steps: [{x, z, loud, kind}] }.
  update(dt, input, grid, water) {
    const steps = [];
    if (this.hidden || !this.alive) {
      this.moving = false;
      this.stamina = Math.min(PLAYER.staminaMax, this.stamina + PLAYER.staminaRegen * dt);
      return { steps };
    }
    this.crouch = !!input.crouch;
    let mx = input.right || 0;
    let mz = input.forward || 0;
    const len = Math.hypot(mx, mz);
    if (len > 1) { mx /= len; mz /= len; }
    this.moving = len > 0.01;

    const wantsSprint = !!input.sprint && !this.crouch && mz > 0.1;
    this.sprinting = wantsSprint && this.stamina > 0 && this.moving;
    if (this.sprinting) this.stamina = Math.max(0, this.stamina - PLAYER.staminaDrain * dt);
    else this.stamina = Math.min(PLAYER.staminaMax, this.stamina + PLAYER.staminaRegen * dt * (this.moving ? 0.5 : 1));

    const t = grid.tileOf(this.x, this.z);
    this.waterLevel = water.tileLevel(t.c, t.r);
    let speed = this.crouch ? PLAYER.crouch : this.sprinting ? PLAYER.sprint : PLAYER.walk;
    if (this.waterLevel >= 1) speed *= PLAYER.waterSlow;

    const f = this.forward();
    const rx = Math.cos(this.yaw);
    const rz = -Math.sin(this.yaw);
    const vx = (f.x * mz + rx * mx) * speed * dt;
    const vz = (f.z * mz + rz * mx) * speed * dt;

    const ox = this.x;
    const oz = this.z;
    if (!this.collides(this.x + vx, this.z, grid)) this.x += vx;
    if (!this.collides(this.x, this.z + vz, grid)) this.z += vz;
    const moved = Math.hypot(this.x - ox, this.z - oz);
    this.bob += moved * 3.2;

    if (moved > 0) {
      this.strideAcc += moved;
      const stride = this.crouch ? PLAYER.stride.crouch : this.sprinting ? PLAYER.stride.sprint : PLAYER.stride.walk;
      if (this.strideAcc >= stride) {
        this.strideAcc = 0;
        let loud = this.crouch ? NOISE.crouch : this.sprinting ? NOISE.sprint : NOISE.walk;
        const kind = this.waterLevel >= 1 ? 'splash' : 'step';
        if (this.waterLevel >= 1) loud *= NOISE.waterMul;
        steps.push({ x: this.x, z: this.z, loud, kind, sprint: this.sprinting, crouch: this.crouch });
      }
    }
    return { steps };
  }
}
