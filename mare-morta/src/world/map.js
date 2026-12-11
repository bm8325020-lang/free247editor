// Mapa do protótipo: Setor C (Manutenção) da estação BENTOS-4.
// O mapa é gerado escavando salas retangulares numa grade cheia de paredes.
// Tudo aqui é dado puro (sem three.js), para poder ser testado no Node.

export const W = 32;
export const H = 20;

export const ROOMS = [
  { id: 'start', name: 'Compartimento de Emergência', rect: [1, 1, 4, 4] },
  { id: 'mess', name: 'Refeitório', rect: [6, 1, 15, 4] },
  { id: 'security', name: 'Sala de Segurança', rect: [17, 1, 22, 4] },
  { id: 'corridor', name: 'Corredor de Manutenção', rect: [1, 6, 26, 7] },
  { id: 'pressure', name: 'Controle de Pressão', rect: [1, 9, 6, 13] },
  { id: 'reservoir', name: 'Reservatório 2', rect: [9, 9, 19, 16] },
  { id: 'electrical', name: 'Sala Elétrica', rect: [22, 9, 26, 13] },
  { id: 'elevator', name: 'Elevador de Evacuação', rect: [28, 3, 30, 9] },
];

// type: normal (abre e fecha), pressure (depende da água), bulkhead (precisa de energia)
export const DOORS = [
  { id: 'd_start_corr', c: 2, r: 5, type: 'normal' },
  { id: 'd_start_mess', c: 5, r: 2, type: 'normal' },
  { id: 'd_mess_corr', c: 10, r: 5, type: 'normal' },
  { id: 'd_mess_sec', c: 16, r: 2, type: 'normal' },
  { id: 'd_sec_corr', c: 20, r: 5, type: 'normal' },
  { id: 'd_corr_press', c: 3, r: 8, type: 'normal' },
  { id: 'd_corr_res', c: 14, r: 8, type: 'pressure' },
  { id: 'd_corr_elec', c: 24, r: 8, type: 'normal' },
  { id: 'd_bulkhead', c: 27, r: 6, type: 'bulkhead' },
];

// Zonas de água. A ordem importa: zonas posteriores sobrescrevem as anteriores.
export const WATER_ZONES = [
  { id: 'corridor', rect: [1, 6, 26, 7], level: 0 },
  { id: 'reservoir', rect: [9, 9, 19, 16], level: 2 },
  { id: 'lair', rect: [16, 13, 19, 16], level: 2 },
];

export const GRATES = [
  { id: 'g_lair', c: 18, r: 15 },
  { id: 'g_mess', c: 11, r: 3 },
  { id: 'g_elec', c: 23, r: 12 },
  { id: 'g_press', c: 5, r: 12 },
];

// Dutos inundados: só a criatura atravessa.
export const DUCTS = [
  ['g_lair', 'g_mess'],
  ['g_lair', 'g_elec'],
  ['g_lair', 'g_press'],
];

export const LOCKERS = [
  { id: 'locker_mess', c: 15, r: 1 },
  { id: 'locker_sec', c: 17, r: 4 },
  { id: 'locker_press', c: 6, r: 9 },
  { id: 'locker_elec', c: 22, r: 13 },
];

export const CONSOLES = [
  { id: 'pump', c: 1, r: 11, label: 'Console da bomba de drenagem' },
  { id: 'power', c: 26, r: 11, label: 'Painel do relé de reserva' },
  { id: 'elevator', c: 30, r: 6, label: 'Controle do elevador' },
];

export const TABLES = [
  { c: 8, r: 2 }, { c: 9, r: 2 }, { c: 12, r: 2 }, { c: 13, r: 2 },
];

export const PICKUPS = [
  { id: 'flashlight', item: 'flashlight', c: 4, r: 1, label: 'Lanterna portátil' },
  { id: 'radio', item: 'radio', c: 1, r: 4, label: 'Rádio de comunicação' },
  { id: 'nm_mess', item: 'noisemaker', c: 13, r: 3, label: 'Sinalizador acústico' },
  { id: 'nm_press', item: 'noisemaker', c: 2, r: 13, label: 'Sinalizador acústico' },
  { id: 'bat_sec', item: 'battery', c: 21, r: 1, label: 'Bateria' },
  { id: 'bat_res', item: 'battery', c: 9, r: 9, label: 'Bateria' },
  { id: 'bat_elec', item: 'battery', c: 26, r: 9, label: 'Bateria' },
  { id: 'component', item: 'component', c: 10, r: 16, label: 'Bobina de relé de reserva' },
  { id: 'med_sec', item: 'medkit', c: 18, r: 1, label: 'Kit médico' },
  { id: 'med_press', item: 'medkit', c: 4, r: 13, label: 'Kit médico' },
];

export const DOCS = [
  {
    id: 'doc_evac', c: 4, r: 4,
    title: 'Ordem de evacuação parcial — Setor C',
    body: 'Por determinação da coordenação, o Setor C opera em modo reduzido até a revisão do conjunto de hidrofones.\n\nO elevador de evacuação depende do relé de reserva. A bobina sobressalente foi levada ao Reservatório 2 para inspeção e NÃO foi devolvida.\n\nEm caso de alagamento, use a bomba no Controle de Pressão. Ela é barulhenta. Isso não deveria importar.\n\n— Coord. Técnica, BENTOS-4',
  },
  {
    id: 'doc_mess', c: 7, r: 4,
    title: 'Bilhete preso na geladeira',
    body: 'Quem ficou batendo no cano do refeitório às 3h, para.\n\nEu sei que foi brincadeira. A Márcia disse que ouviu MINHA voz chamando pela grade do ralo. Eu estava dormindo.\n\nNão tem graça.\n— Davi',
  },
  {
    id: 'doc_sec', c: 22, r: 3,
    title: 'Registro de segurança — canal 4',
    body: '02:14 — Chamada da Dra. Inês no canal 4 pedindo ajuda no reservatório.\n02:15 — Dra. Inês confirma pelo canal 2 que está na sala de navegação. Nunca usou o canal 4.\n02:21 — A voz no canal 4 repete a mesma frase. Mesma entonação. Mesmas pausas.\n\nOrientação: o rádio de vocês tem chiado. Uma voz no corredor não tem.\nSe ouvir alguém sem chiado, não responda. Não vá até lá.',
  },
  {
    id: 'doc_pump', c: 5, r: 13,
    title: 'Manual — Bomba de drenagem B2',
    body: 'A bomba B2 baixa o Reservatório 2 para nível de serviço (aprox. 45 cm) em cerca de 20 segundos.\n\nA porta estanque do reservatório só abre com o diferencial de pressão baixo, isto é, depois da drenagem.\n\nATENÇÃO: a vibração da B2 se propaga por toda a tubulação do setor.',
  },
  {
    id: 'doc_res', c: 12, r: 11,
    title: 'Diário de mergulho — Projeto Coral',
    body: 'Dia 41. Os hidrofones captaram de novo o "canto". Não é baleia. Não é ruído tectônico.\n\nDia 44. Tocamos as gravações do turno da noite no tanque, para teste. Algo respondeu. Respondeu com a voz do Rafael, que fez a gravação.\n\nDia 45. Ele mal enxerga. Ele ESCUTA. E vê luz. Desligue a lanterna perto dele. Ande devagar. E fique longe da água funda: lá ele é rápido.',
  },
  {
    id: 'doc_elec', c: 22, r: 9,
    title: 'Etiqueta no painel',
    body: 'RELÉ DE RESERVA — ELEVADOR DE EVACUAÇÃO\n\nAo energizar: alarme de evacuação dispara automaticamente e a linha de lastro do corredor é despressurizada.\n\nNa prática: o corredor alaga e a sirene toca. Seja rápido.',
  },
];

export const LIGHTS = [
  { c: 2, r: 2, color: 0x9fb8c8, intensity: 5, kind: 'flicker' },
  { c: 10, r: 2, color: 0xbfd4d6, intensity: 6, kind: 'flicker' },
  { c: 19, r: 2, color: 0x7fa0b8, intensity: 4, kind: 'steady' },
  { c: 5, r: 6, color: 0xff2a1a, intensity: 4, kind: 'emergency' },
  { c: 20, r: 7, color: 0xff2a1a, intensity: 4, kind: 'emergency' },
  { c: 3, r: 11, color: 0x8fd0a0, intensity: 5, kind: 'flicker' },
  { c: 12, r: 10, color: 0x3a7fa0, intensity: 5, kind: 'steady' },
  { c: 24, r: 10, color: 0xd8e6ff, intensity: 7, kind: 'powered' },
  { c: 29, r: 5, color: 0xd8e6ff, intensity: 7, kind: 'powered' },
];

export const PATROL_POINTS = [
  { c: 5, r: 7 }, { c: 13, r: 6 }, { c: 20, r: 7 }, { c: 25, r: 6 },
  { c: 10, r: 3 }, { c: 19, r: 3 }, { c: 3, r: 11 }, { c: 24, r: 11 }, { c: 12, r: 10 },
];

export const SPAWN = { c: 2, r: 2, yaw: Math.PI };
export const ELEVATOR_ROOM = 'elevator';

const NEIGHBORS4 = [[0, 1], [0, -1], [-1, 0], [1, 0]];

export function buildMap() {
  const tiles = new Array(W * H).fill('#');
  const idx = (c, r) => r * W + c;
  const roomOf = new Array(W * H).fill(null);
  const zoneOf = new Array(W * H).fill(null);

  for (const room of ROOMS) {
    const [x0, y0, x1, y1] = room.rect;
    for (let r = y0; r <= y1; r++) {
      for (let c = x0; c <= x1; c++) {
        tiles[idx(c, r)] = '.';
        roomOf[idx(c, r)] = room.id;
      }
    }
  }
  for (const d of DOORS) {
    if (tiles[idx(d.c, d.r)] !== '#') throw new Error(`porta ${d.id} não está numa parede`);
    tiles[idx(d.c, d.r)] = '.';
  }
  for (const z of WATER_ZONES) {
    const [x0, y0, x1, y1] = z.rect;
    for (let r = y0; r <= y1; r++) {
      for (let c = x0; c <= x1; c++) zoneOf[idx(c, r)] = z.id;
    }
  }

  const solids = new Map();
  const addSolid = (c, r, kind, tall, id) => {
    if (tiles[idx(c, r)] !== '.') throw new Error(`objeto ${kind} fora do chão em ${c},${r}`);
    solids.set(idx(c, r), { kind, tall, id });
  };
  for (const t of TABLES) addSolid(t.c, t.r, 'table', false);
  for (const l of LOCKERS) addSolid(l.c, l.r, 'locker', true, l.id);
  for (const k of CONSOLES) addSolid(k.c, k.r, 'console', false, k.id);

  const isFreeFloor = (c, r) =>
    c >= 0 && r >= 0 && c < W && r < H && tiles[idx(c, r)] === '.' && !solids.has(idx(c, r)) &&
    !DOORS.some((d) => d.c === c && d.r === r);

  // Frente de armários e consoles: o primeiro vizinho livre.
  const withFront = (o) => {
    for (const [dc, dr] of NEIGHBORS4) {
      if (isFreeFloor(o.c + dc, o.r + dr)) return { ...o, front: { c: o.c + dc, r: o.r + dr } };
    }
    throw new Error(`${o.id} sem frente livre`);
  };

  for (const p of [...PICKUPS, ...DOCS, ...GRATES]) {
    if (!isFreeFloor(p.c, p.r)) throw new Error(`${p.id} não está num chão livre (${p.c},${p.r})`);
  }

  // Orientação de cada porta: 'x' se a folha ocupa o eixo X (paredes à esquerda e direita).
  const doors = DOORS.map((d) => {
    const wallsLR = tiles[idx(d.c - 1, d.r)] === '#' && tiles[idx(d.c + 1, d.r)] === '#';
    return { ...d, axis: wallsLR ? 'x' : 'z' };
  });

  const ductLinks = DUCTS.map(([a, b]) => {
    const ga = GRATES.find((g) => g.id === a);
    const gb = GRATES.find((g) => g.id === b);
    return { a: ga, b: gb };
  });

  return {
    w: W,
    h: H,
    tiles,
    roomOf,
    zoneOf,
    solids,
    rooms: ROOMS,
    doors,
    zones: WATER_ZONES,
    grates: GRATES,
    ductLinks,
    lockers: LOCKERS.map(withFront),
    consoles: CONSOLES.map(withFront),
    tables: TABLES,
    pickups: PICKUPS,
    docs: DOCS,
    lights: LIGHTS,
    patrol: PATROL_POINTS,
    spawn: SPAWN,
  };
}

// Representação ASCII, usada na documentação e nos testes.
export function mapToAscii(map) {
  const rows = [];
  for (let r = 0; r < map.h; r++) {
    let line = '';
    for (let c = 0; c < map.w; c++) {
      const i = r * map.w + c;
      let ch = map.tiles[i];
      const door = map.doors.find((d) => d.c === c && d.r === r);
      const solid = map.solids.get(i);
      if (door) ch = door.type === 'normal' ? 'D' : door.type === 'pressure' ? 'P' : 'B';
      else if (solid) ch = solid.kind === 'locker' ? 'L' : solid.kind === 'console' ? 'K' : 't';
      else if (map.grates.some((g) => g.c === c && g.r === r)) ch = 'g';
      else if (map.pickups.some((p) => p.c === c && p.r === r)) ch = map.pickups.find((p) => p.c === c && p.r === r).item === 'component' ? 'C' : 'i';
      else if (map.docs.some((d) => d.c === c && d.r === r)) ch = 'd';
      else if (map.spawn.c === c && map.spawn.r === r) ch = 'S';
      else if (ch === '.' && map.zoneOf[i] === 'lair') ch = '≈';
      else if (ch === '.' && map.zoneOf[i] === 'reservoir') ch = '~';
      line += ch;
    }
    rows.push(line);
  }
  return rows.join('\n');
}
