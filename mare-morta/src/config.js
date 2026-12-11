// Constantes de jogo. Unidades: metros e segundos.
// Um tile do mapa mede TILE x TILE metros.

export const TILE = 2;
export const WALL_H = 3;

// Altura da água por nível lógico: 0 seco, 1 raso (passável, lento, barulhento), 2 fundo (só a criatura).
export const WATER_HEIGHTS = [0, 0.45, 2.6];

export const PLAYER = {
  radius: 0.3,
  walk: 2.4,
  sprint: 4.4,
  crouch: 1.2,
  eye: 1.6,
  eyeCrouch: 0.95,
  staminaMax: 100,
  staminaDrain: 22,
  staminaRegen: 14,
  waterSlow: 0.6,
  stride: { walk: 0.8, sprint: 1.0, crouch: 0.65 },
};

// "loud" = alcance aproximado em metros de um som num ambiente silencioso.
export const NOISE = {
  walk: 7,
  sprint: 14,
  crouch: 2.5,
  waterMul: 1.8,
  doorOpen: 12,
  doorClose: 8,
  pump: 30,
  noisemaker: 24,
  noisemakerLand: 8,
  radio: 9,
  pickupComponent: 10,
  alarm: 18,
  wallPenalty: 5,
};

export const CREATURE = {
  speed: {
    oculta: 0,
    patrulha: 1.5,
    escuta: 0,
    investigacao: 2.1,
    aproximacao: 1.7,
    caca: 3.1,
    perseguicao: 4.0,
    busca: 2.0,
    retorno: 2.2,
  },
  waterMul: 1.35,
  dryMul: 0.9,
  ductSpeed: 5,
  sightDark: 4.5,
  sightLit: 15,
  fovDeg: 110,
  catchRange: 1.1,
  loseSightAfter: 2.2,
  searchDuration: 24,
};

export const FLASH = {
  drain: 1.1, // % por segundo
  batteryGain: 45,
  flickerDist: 11,
};

export const PUMP = { duration: 20, beat: 1.5 };
export const ELEVATOR_TIME = 8;
export const CLIMAX_HUNT_DELAY = 5;

// Vida: o contato com o Eco fere; o segundo ataque seguido mata. Dentro do armário é morte direta.
export const HEALTH = { max: 100, hit: 60, stun: 2.6, medkit: 50, regenDelay: 25, regenRate: 1.2, regenCap: 40 };
