// Monta e atualiza a cena 3D a partir do estado do Game.
import * as THREE from 'three';
import { TILE, WALL_H } from '../config.js';
import { wallTextures, floorTextures, ceilingTextures, waterNormal, grateTexture, hazardTexture, paperTexture } from './textures.js';
import { CreatureView } from './creatureMesh.js';
import { CreatureModelView } from './creatureModel.js';
import { placeModel } from './models.js';

export class WorldView {
  constructor(game, renderer, opts = {}) {
    this.game = game;
    this.models = opts.models || {};
    this.quality = opts.quality || 'high';
    this.renderer = renderer;
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x010304);
    this.scene.fog = new THREE.FogExp2(0x020608, 0.085);
    this.camera = new THREE.PerspectiveCamera(72, 1, 0.05, 80);
    this.scene.add(this.camera);
    this.time = 0;
    this.lights = [];
    this.doorMeshes = new Map();
    this.pickupMeshes = new Map();
    this.waterMeshes = {};
    this.thrownMeshes = [];

    this.buildStatic();
    this.buildDoors();
    this.buildProps();
    this.buildWater();
    this.buildLights();
    this.buildFlashlight();

    this.creature = this.models.creature ? new CreatureModelView(this.models.creature) : new CreatureView();
    this.scene.add(this.creature.root);

    this.scene.add(new THREE.HemisphereLight(0x1d3036, 0x080808, 0.7));

    game.bus.on('power', () => this.onPower());
    game.bus.on('thrown', (t) => this.addThrown(t));
  }

  resize(w, h) {
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
  }

  // ---------- construção ----------

  buildStatic() {
    const { map } = this.game;
    const wallT = wallTextures();
    const floorT = floorTextures();
    const ceilT = ceilingTextures();
    const wallMat = new THREE.MeshStandardMaterial({ map: wallT.map, bumpMap: wallT.bump, bumpScale: 2.5, roughness: 0.55, metalness: 0.45 });
    const floorMat = new THREE.MeshStandardMaterial({ map: floorT.map, bumpMap: floorT.bump, bumpScale: 2, roughness: 0.32, metalness: 0.6 });
    const ceilMat = new THREE.MeshStandardMaterial({ map: ceilT.map, roughness: 0.9, metalness: 0.2 });

    const floors = [];
    const walls = [];
    const isFloor = (c, r) => c >= 0 && r >= 0 && c < map.w && r < map.h && map.tiles[r * map.w + c] === '.';
    for (let r = 0; r < map.h; r++) {
      for (let c = 0; c < map.w; c++) {
        if (isFloor(c, r)) floors.push([c, r]);
        else {
          let near = false;
          for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) if (isFloor(c + dc, r + dr)) near = true;
          if (near) walls.push([c, r]);
        }
      }
    }
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const one = new THREE.Vector3(1, 1, 1);

    const floorGeo = new THREE.PlaneGeometry(TILE, TILE).rotateX(-Math.PI / 2);
    const floorMesh = new THREE.InstancedMesh(floorGeo, floorMat, floors.length);
    const ceilGeo = new THREE.PlaneGeometry(TILE, TILE).rotateX(Math.PI / 2);
    const ceilMesh = new THREE.InstancedMesh(ceilGeo, ceilMat, floors.length);
    floors.forEach(([c, r], i) => {
      floorMesh.setMatrixAt(i, m.compose(new THREE.Vector3((c + 0.5) * TILE, 0, (r + 0.5) * TILE), q, one));
      ceilMesh.setMatrixAt(i, m.compose(new THREE.Vector3((c + 0.5) * TILE, WALL_H, (r + 0.5) * TILE), q, one));
    });
    floorMesh.receiveShadow = true;
    ceilMesh.receiveShadow = true;
    this.scene.add(floorMesh, ceilMesh);

    const wallGeo = new THREE.BoxGeometry(TILE, WALL_H, TILE);
    const wallMesh = new THREE.InstancedMesh(wallGeo, wallMat, walls.length);
    walls.forEach(([c, r], i) => {
      wallMesh.setMatrixAt(i, m.compose(new THREE.Vector3((c + 0.5) * TILE, WALL_H / 2, (r + 0.5) * TILE), q, one));
    });
    wallMesh.castShadow = true;
    wallMesh.receiveShadow = true;
    this.scene.add(wallMesh);

    // tubulações no teto do corredor e nas salas técnicas
    const pipeMat = new THREE.MeshStandardMaterial({ color: 0x4f5a55, roughness: 0.45, metalness: 0.75 });
    const rustMat = new THREE.MeshStandardMaterial({ color: 0x5a3a22, roughness: 0.8, metalness: 0.4 });
    const pipe = (x0, z0, x1, z1, y, rad, mat = pipeMat) => {
      const len = Math.hypot(x1 - x0, z1 - z0);
      const g = new THREE.CylinderGeometry(rad, rad, len, 10);
      const mesh = new THREE.Mesh(g, mat);
      mesh.position.set((x0 + x1) / 2, y, (z0 + z1) / 2);
      mesh.rotation.z = Math.PI / 2;
      mesh.rotation.y = -Math.atan2(z1 - z0, x1 - x0);
      mesh.castShadow = true;
      this.scene.add(mesh);
      // flanges
      for (let d = 2; d < len; d += 4) {
        const f = new THREE.Mesh(new THREE.CylinderGeometry(rad * 1.35, rad * 1.35, 0.08, 10), rustMat);
        const t = d / len;
        f.position.set(x0 + (x1 - x0) * t, y, z0 + (z1 - z0) * t);
        f.rotation.copy(mesh.rotation);
        this.scene.add(f);
      }
    };
    pipe(2, 12.35, 53.5, 12.35, 2.7, 0.14);
    pipe(2, 12.7, 53.5, 12.7, 2.45, 0.09, rustMat);
    pipe(2, 15.6, 53.5, 15.6, 2.75, 0.07);
    pipe(2.3, 18.5, 2.3, 27.5, 2.6, 0.16);
    pipe(44.3, 18.5, 44.3, 27.5, 2.7, 0.1);
    pipe(18.4, 18.4, 39.6, 18.4, 2.75, 0.18, rustMat);

    // cabos pendurados
    const cableMat = new THREE.MeshStandardMaterial({ color: 0x111111, roughness: 0.6 });
    for (const [x, z] of [[9, 13], [24, 14], [41, 13], [16, 4], [47, 22]]) {
      const curve = new THREE.CatmullRomCurve3([
        new THREE.Vector3(x, WALL_H - 0.02, z),
        new THREE.Vector3(x + 0.6, WALL_H - 0.9, z + 0.2),
        new THREE.Vector3(x + 1.4, WALL_H - 0.02, z + 0.3),
      ]);
      this.scene.add(new THREE.Mesh(new THREE.TubeGeometry(curve, 12, 0.02, 5), cableMat));
    }
  }

  buildDoors() {
    const hazard = hazardTexture();
    const base = new THREE.MeshStandardMaterial({ map: hazard, roughness: 0.5, metalness: 0.6 });
    const heavy = new THREE.MeshStandardMaterial({ color: 0x40484a, roughness: 0.4, metalness: 0.8 });
    const glass = new THREE.MeshStandardMaterial({ color: 0x0a2a30, roughness: 0.05, metalness: 0.2, transparent: true, opacity: 0.55, emissive: 0x021014 });
    for (const d of this.game.doors.doors) {
      const g = new THREE.Group();
      const c = this.game.grid.center(d.c, d.r);
      g.position.set(c.x, 0, c.z);
      if (d.axis === 'z') g.rotation.y = Math.PI / 2;
      const leaf = new THREE.Group();
      const mat = d.type === 'normal' ? base : heavy;
      if (d.type !== 'normal' && this.models.pressuredoor) {
        // Folha estanque do Tripo, esticada para fechar o vão inteiro da parede.
        const m = placeModel(this.models.pressuredoor, { h: WALL_H });
        const sz = m.userData.size;
        m.scale.set(TILE / sz.x, 1, 0.35 / Math.max(0.05, sz.z));
        leaf.add(m);
        g.add(leaf);
        const led = new THREE.Mesh(new THREE.SphereGeometry(0.045, 8, 6), new THREE.MeshBasicMaterial({ color: 0xff2010 }));
        led.position.set(0.75, 2.35, 0.26);
        g.add(led);
        const led2 = led.clone();
        led2.position.z = -0.26;
        g.add(led2);
        this.scene.add(g);
        this.doorMeshes.set(d.id, { group: g, leaf, leds: [led, led2] });
        continue;
      }
      const panel = new THREE.Mesh(new THREE.BoxGeometry(TILE, WALL_H, d.type === 'normal' ? 0.18 : 0.35), mat);
      panel.position.y = WALL_H / 2;
      panel.castShadow = true;
      leaf.add(panel);
      if (d.type !== 'normal') {
        const win = new THREE.Mesh(new THREE.CircleGeometry(0.28, 20), glass);
        win.position.set(0, 1.65, 0.18);
        leaf.add(win);
        const win2 = win.clone();
        win2.rotation.y = Math.PI;
        win2.position.z = -0.18;
        leaf.add(win2);
        // rodas de vedação
        const wheel = new THREE.Mesh(new THREE.TorusGeometry(0.22, 0.03, 6, 16), new THREE.MeshStandardMaterial({ color: 0x8a2a1a, metalness: 0.6, roughness: 0.5 }));
        wheel.position.set(0, 1.05, 0.2);
        leaf.add(wheel);
      }
      g.add(leaf);
      // luz de status da porta (vermelho travada / verde liberada)
      const led = new THREE.Mesh(new THREE.SphereGeometry(0.045, 8, 6), new THREE.MeshBasicMaterial({ color: 0xff2010 }));
      led.position.set(0.75, 2.35, 0.26);
      g.add(led);
      const led2 = led.clone();
      led2.position.z = -0.26;
      g.add(led2);
      this.scene.add(g);
      this.doorMeshes.set(d.id, { group: g, leaf, leds: [led, led2] });
    }
  }

  buildProps() {
    const g = this.game;
    const metal = new THREE.MeshStandardMaterial({ color: 0x4a5450, roughness: 0.5, metalness: 0.7 });
    const dark = new THREE.MeshStandardMaterial({ color: 0x202424, roughness: 0.6, metalness: 0.5 });
    const offsetToWall = (o) => {
      if (!o.front) return { x: 0, z: 0 };
      return { x: (o.c - o.front.c) * 0.55, z: (o.r - o.front.r) * 0.55 };
    };
    const faceFront = (mesh, o) => {
      if (o.front) mesh.rotation.y = Math.atan2(o.front.c - o.c, o.front.r - o.r);
    };

    for (const l of g.map.lockers) {
      const c = g.grid.center(l.c, l.r);
      const off = offsetToWall(l);
      if (this.models.locker) {
        const m = placeModel(this.models.locker, { h: 2.15 });
        const sz = m.userData.size;
        m.scale.multiply(new THREE.Vector3(Math.min(1, 1.1 / sz.x), 1, Math.min(1, 0.8 / sz.z)));
        m.position.set(c.x + off.x, 0, c.z + off.z);
        faceFront(m, l);
        this.scene.add(m);
        continue;
      }
      const grp = new THREE.Group();
      const box = new THREE.Mesh(new THREE.BoxGeometry(1.1, 2.15, 0.75), metal);
      box.position.y = 1.075;
      box.castShadow = true;
      grp.add(box);
      for (let i = 0; i < 6; i++) {
        const slat = new THREE.Mesh(new THREE.BoxGeometry(0.7, 0.03, 0.02), dark);
        slat.position.set(0, 1.6 + i * 0.06, 0.38);
        grp.add(slat);
      }
      grp.position.set(c.x + off.x, 0, c.z + off.z);
      faceFront(grp, l);
      this.scene.add(grp);
    }

    for (const k of g.map.consoles) {
      const c = g.grid.center(k.c, k.r);
      const off = offsetToWall(k);
      if (this.models.console) {
        const m = placeModel(this.models.console, { h: 1.3 });
        const sz = m.userData.size;
        if (sz.x > 1.6) m.scale.multiplyScalar(1.6 / sz.x);
        m.position.set(c.x + off.x * 0.6, 0, c.z + off.z * 0.6);
        faceFront(m, k);
        // luz de estado por cima do console (verde = bomba, vermelho = sem energia)
        const screenMat = new THREE.MeshBasicMaterial({ color: k.id === 'pump' ? 0x1f6a4a : 0x6a1f14 });
        const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.07, 10, 8), screenMat);
        lamp.position.set(0.5, 1.4, 0);
        m.add(lamp);
        this.scene.add(m);
        if (k.id !== 'pump') (this.poweredScreens ||= []).push(screenMat);
        else this.pumpScreen = screenMat;
        continue;
      }
      const grp = new THREE.Group();
      const body = new THREE.Mesh(new THREE.BoxGeometry(1.4, 1.0, 0.7), metal);
      body.position.y = 0.5;
      body.castShadow = true;
      grp.add(body);
      const desk = new THREE.Mesh(new THREE.BoxGeometry(1.4, 0.08, 0.55), dark);
      desk.position.set(0, 1.08, 0.05);
      desk.rotation.x = 0.35;
      grp.add(desk);
      const screenMat = new THREE.MeshBasicMaterial({ color: k.id === 'pump' ? 0x1f6a4a : 0x6a1f14 });
      const screen = new THREE.Mesh(new THREE.BoxGeometry(0.8, 0.02, 0.32), screenMat);
      screen.position.set(0, 1.13, 0.06);
      screen.rotation.x = 0.35;
      grp.add(screen);
      for (let i = 0; i < 4; i++) {
        const knob = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.04, 10), new THREE.MeshStandardMaterial({ color: i === 0 ? 0x992211 : 0x777766, roughness: 0.5 }));
        knob.rotation.x = Math.PI / 2;
        knob.position.set(-0.45 + i * 0.3, 0.8, 0.37);
        grp.add(knob);
      }
      grp.position.set(c.x + off.x * 0.6, 0, c.z + off.z * 0.6);
      faceFront(grp, k);
      grp.userData.screen = screenMat;
      this.scene.add(grp);
      if (k.id !== 'pump') (this.poweredScreens ||= []).push(screenMat);
      else this.pumpScreen = screenMat;
    }

    for (const t of g.map.tables) {
      const c = g.grid.center(t.c, t.r);
      if (this.models.table) {
        const m = placeModel(this.models.table, { max: 1.9 });
        m.position.set(c.x, 0, c.z);
        this.scene.add(m);
        continue;
      }
      const top = new THREE.Mesh(new THREE.BoxGeometry(1.8, 0.06, 1.0), metal);
      top.position.set(c.x, 0.78, c.z);
      top.castShadow = true;
      top.receiveShadow = true;
      this.scene.add(top);
      for (const [dx, dz] of [[-0.8, -0.4], [0.8, -0.4], [-0.8, 0.4], [0.8, 0.4]]) {
        const leg = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.78, 0.05), dark);
        leg.position.set(c.x + dx, 0.39, c.z + dz);
        this.scene.add(leg);
      }
    }

    const grateTex = grateTexture();
    for (const gr of g.map.grates) {
      const c = g.grid.center(gr.c, gr.r);
      const m = new THREE.Mesh(new THREE.PlaneGeometry(1.2, 1.2), new THREE.MeshStandardMaterial({ map: grateTex, roughness: 0.4, metalness: 0.7 }));
      m.rotation.x = -Math.PI / 2;
      m.position.set(c.x, 0.012, c.z);
      this.scene.add(m);
    }

    const glow = (color) => new THREE.MeshStandardMaterial({ color, emissive: color, emissiveIntensity: 0.25, roughness: 0.4, metalness: 0.5 });
    const itemSize = { flashlight: { max: 0.34 }, radio: { h: 0.3 }, battery: { max: 0.2 }, noisemaker: { max: 0.2 }, component: { max: 0.34 }, medkit: { max: 0.36 } };
    const crateOf = () => {
      if (this.models.crate) {
        const m = placeModel(this.models.crate, { w: 0.62 });
        const sz = m.userData.size;
        if (sz.y > 0.6) m.scale.y *= 0.5 / sz.y;
        return m;
      }
      const crate = new THREE.Mesh(new THREE.BoxGeometry(0.6, 0.5, 0.5), dark);
      crate.position.y = 0.25;
      crate.castShadow = true;
      return crate;
    };
    const crateTop = () => (this.models.crate ? Math.min(0.5, placeModel(this.models.crate, { w: 0.62 }).userData.size.y) : 0.5);
    const CRATE_TOP = crateTop();
    this.crateTop = CRATE_TOP;
    const makeItem = (p) => {
      const grp = new THREE.Group();
      const model = this.models[p.item];
      if (model) {
        const m = placeModel(model, itemSize[p.item] || { max: 0.3 });
        // um leve brilho para o item não sumir no escuro
        m.traverse((o) => { if (o.isMesh && o.material) { o.material = o.material.clone(); o.material.emissive = new THREE.Color(0x2a2418); } });
        grp.add(m);
        const crate = crateOf();
        crate.position.y -= CRATE_TOP;
        grp.add(crate);
        return grp;
      }
      switch (p.item) {
        case 'flashlight': {
          const m = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.07, 0.32, 10), glow(0x887744));
          m.rotation.z = Math.PI / 2;
          grp.add(m);
          break;
        }
        case 'radio': {
          grp.add(new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.26, 0.08), glow(0x444f44)));
          const ant = new THREE.Mesh(new THREE.CylinderGeometry(0.008, 0.008, 0.25), dark);
          ant.position.set(0.05, 0.25, 0);
          grp.add(ant);
          break;
        }
        case 'noisemaker': grp.add(new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.1, 0.14), glow(0x993322))); break;
        case 'battery': grp.add(new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.16, 10), glow(0x336688))); break;
        case 'component': {
          const m = new THREE.Mesh(new THREE.TorusGeometry(0.14, 0.06, 10, 18), glow(0xb86a2a));
          m.rotation.x = Math.PI / 2;
          grp.add(m);
          break;
        }
        case 'medkit': grp.add(new THREE.Mesh(new THREE.BoxGeometry(0.3, 0.14, 0.2), glow(0xaa2222))); break;
        default: break;
      }
      // caixote para não ficar flutuando no chão molhado
      const crate = crateOf();
      crate.position.y -= CRATE_TOP + 0.03;
      grp.add(crate);
      return grp;
    };
    for (const p of g.map.pickups) {
      const c = g.grid.center(p.c, p.r);
      const mesh = makeItem(p);
      mesh.position.set(c.x, CRATE_TOP + 0.03, c.z);
      this.scene.add(mesh);
      this.pickupMeshes.set(p.id, mesh);
    }
    for (const d of g.map.docs) {
      const c = g.grid.center(d.c, d.r);
      const crate = crateOf();
      crate.position.x += c.x;
      crate.position.z += c.z;
      this.scene.add(crate);
      const paper = new THREE.Mesh(new THREE.PlaneGeometry(0.22, 0.28), new THREE.MeshStandardMaterial({ map: paperTexture(d.title), roughness: 0.9, emissive: 0x222018 }));
      paper.rotation.x = -Math.PI / 2;
      paper.rotation.z = 0.3;
      paper.position.set(c.x, CRATE_TOP + 0.005, c.z);
      this.scene.add(paper);
    }
  }

  buildWater() {
    const normal = waterNormal();
    this.waterNormal = normal;
    for (const z of this.game.map.zones) {
      const [x0, y0, x1, y1] = z.rect;
      const w = (x1 - x0 + 1) * TILE;
      const h = (y1 - y0 + 1) * TILE;
      const mat = new THREE.MeshStandardMaterial({
        color: 0x0b2628, roughness: 0.06, metalness: 0.55, transparent: true, opacity: 0.86, normalMap: normal, normalScale: new THREE.Vector2(0.6, 0.6),
      });
      const mesh = new THREE.Mesh(new THREE.PlaneGeometry(w, h), mat);
      mesh.rotation.x = -Math.PI / 2;
      mesh.position.set(x0 * TILE + w / 2, 0, y0 * TILE + h / 2);
      mesh.renderOrder = 2;
      this.scene.add(mesh);
      this.waterMeshes[z.id] = mesh;
    }
  }

  buildLights() {
    const housing = new THREE.MeshStandardMaterial({ color: 0x222222, roughness: 0.6 });
    for (const l of this.game.map.lights) {
      const c = this.game.grid.center(l.c, l.r);
      const light = new THREE.PointLight(l.color, 0, l.kind === 'emergency' ? 7 : 9, 1.5);
      light.position.set(c.x, WALL_H - 0.35, c.z);
      this.scene.add(light);
      const bulbMat = new THREE.MeshBasicMaterial({ color: l.kind === 'powered' ? 0x111111 : l.color });
      const bulb = new THREE.Mesh(new THREE.BoxGeometry(l.kind === 'emergency' ? 0.25 : 0.9, 0.06, 0.2), bulbMat);
      bulb.position.set(c.x, WALL_H - 0.05, c.z);
      this.scene.add(bulb);
      const cage = new THREE.Mesh(new THREE.BoxGeometry(l.kind === 'emergency' ? 0.3 : 1.0, 0.04, 0.28), housing);
      cage.position.set(c.x, WALL_H - 0.01, c.z);
      this.scene.add(cage);
      this.lights.push({ def: l, light, bulbMat, base: l.intensity * 4, seed: Math.random() * 100, on: l.kind !== 'powered' });
    }
  }

  buildFlashlight() {
    const spot = new THREE.SpotLight(0xfff1dc, 0, 26, 0.5, 0.8, 1.15);
    spot.castShadow = true;
    spot.shadow.mapSize.setScalar(this.quality === 'high' ? 1024 : 512);
    spot.shadow.camera.near = 0.2;
    spot.shadow.camera.far = 24;
    spot.shadow.bias = -0.0015;
    spot.position.set(0.18, -0.2, 0.1);
    const target = new THREE.Object3D();
    target.position.set(0.05, -0.25, -3);
    this.camera.add(spot);
    this.camera.add(target);
    spot.target = target;
    this.flash = spot;
    // brilho fraco próprio para ver as mãos/arredores bem de perto
    this.fill = new THREE.PointLight(0xc8d8e0, 0, 3.2, 2);
    this.camera.add(this.fill);
  }

  addThrown(t) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.1, 0.14), new THREE.MeshStandardMaterial({ color: 0x993322, emissive: 0xff2200, emissiveIntensity: 0 }));
    m.position.set(t.x, 0.05, t.z);
    const light = new THREE.PointLight(0xff2010, 0, 5, 2);
    light.position.set(t.x, 0.4, t.z);
    this.scene.add(m, light);
    this.thrownMeshes.push({ m, light, t: 0 });
  }

  onPower() {
    for (const l of this.lights) if (l.def.kind === 'powered') l.on = true;
    for (const s of this.poweredScreens || []) s.color.set(0x2a8a5a);
  }

  // ---------- atualização ----------

  update(dt) {
    const g = this.game;
    const p = g.player;
    this.time += dt;
    const t = this.time;

    // câmera
    if (p.hidden) {
      const lk = g.map.lockers.find((l) => l.id === p.hidden);
      const c = g.grid.center(lk.c, lk.r);
      const f = g.grid.center(lk.front.c, lk.front.r);
      const dx = f.x - c.x;
      const dz = f.z - c.z;
      const len = Math.hypot(dx, dz);
      this.camera.position.set(c.x + (dx / len) * 0.75, 1.65, c.z + (dz / len) * 0.75);
      this.camera.rotation.set(0, Math.atan2(-dx, -dz) + p.lookOffset, 0, 'YXZ');
    } else {
      const waterH = g.water.tileHeight(...Object.values(g.grid.tileOf(p.x, p.z)));
      const eye = p.eyeHeight();
      this.eye = this.eye === undefined ? eye : this.eye + (eye - this.eye) * Math.min(1, dt * 8);
      const bobAmp = p.moving ? (p.sprinting ? 0.06 : 0.035) : 0.008;
      const bob = Math.sin(p.bob) * bobAmp + (p.moving ? 0 : Math.sin(t * 1.4) * 0.01);
      this.camera.position.set(p.x, this.eye + bob + waterH * 0.05, p.z);
      this.camera.rotation.set(p.pitch, p.yaw, Math.sin(p.bob * 0.5) * (p.moving ? 0.006 : 0), 'YXZ');
    }

    // lanterna
    const fl = g.flashlight;
    const batteryFactor = fl.battery < 20 ? 0.45 + (fl.battery / 20) * 0.55 : 1;
    const flickerJitter = fl.on && !fl.lit ? 0.04 : 1;
    this.flash.intensity = fl.on ? 16 * batteryFactor * flickerJitter : 0;
    this.fill.intensity = fl.on ? 0.25 * batteryFactor * flickerJitter : 0.04;

    // portas
    for (const d of g.doors.doors) {
      const v = this.doorMeshes.get(d.id);
      v.leaf.position.y = d.progress * (WALL_H - 0.15);
      const ok = d.type === 'normal' || (d.type === 'bulkhead' ? !d.locked : g.water.zoneLevel('reservoir') < 2);
      for (const led of v.leds) led.material.color.set(ok ? 0x20ff60 : 0xff2010);
    }

    // água
    this.waterNormal.offset.set(t * 0.015, t * 0.01);
    for (const [id, mesh] of Object.entries(this.waterMeshes)) {
      const h = g.water.zones[id].height;
      mesh.visible = h > 0.01;
      mesh.position.y = h + Math.sin(t * 0.8 + mesh.position.x) * 0.01;
    }

    // luzes
    const alarm = g.climax ? 0.5 + 0.5 * Math.sin(t * 6) : 0;
    for (const l of this.lights) {
      let k = 1;
      if (l.def.kind === 'flicker') {
        const n = Math.sin(t * 13 + l.seed) * Math.sin(t * 7.3 + l.seed * 2);
        k = n > 0.82 ? 0.08 : n < -0.9 ? 0.4 : 1;
      } else if (l.def.kind === 'emergency') {
        k = g.climax ? 0.3 + alarm * 1.6 : 0.65 + 0.35 * Math.sin(t * 1.2 + l.seed);
      } else if (l.def.kind === 'powered') {
        k = l.on ? 1 : 0;
      }
      // perto da criatura, a energia falha
      const c = g.creature;
      if (!c.submerged) {
        const d = Math.hypot(c.x - l.light.position.x, c.z - l.light.position.z);
        if (d < 7 && Math.random() < (1 - d / 7) * 0.35) k *= 0.1;
      }
      l.light.intensity = l.base * k;
      l.bulbMat.color.setHex(k > 0.2 ? l.def.color : 0x111111);
    }
    if (this.pumpScreen) this.pumpScreen.color.setHex(g.pump.running ? (Math.sin(t * 8) > 0 ? 0x40ff90 : 0x1f6a4a) : 0x1f6a4a);

    // itens
    for (const [id, mesh] of this.pickupMeshes) {
      if (g.taken.has(id)) mesh.visible = false;
      else {
        const def = g.map.pickups.find((p2) => p2.id === id);
        mesh.position.y = this.crateTop + 0.03 + Math.max(0, g.water.tileHeight(def.c, def.r) - this.crateTop);
      }
    }
    for (const th of this.thrownMeshes) {
      th.t += dt;
      const beep = th.t > 1.5 && th.t < 5 && ((th.t - 1.5) % 1) < 0.2;
      th.light.intensity = beep ? 4 : 0;
      th.m.material.emissiveIntensity = beep ? 2 : 0;
    }

    // criatura
    this.creature.update(dt, g.creature, t);
  }

  render() {
    this.renderer.render(this.scene, this.camera);
  }

  // Libera a GPU ao trocar de partida (texturas dos modelos são compartilhadas e ficam).
  dispose() {
    this.scene.traverse((o) => {
      if (o.isSkinnedMesh) return;
      if (o.geometry && !o.userData.shared) o.geometry.dispose?.();
    });
  }
}
