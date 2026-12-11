// O ECO — modelo procedural (placeholder de produção até existir um modelo esculpido).
// Silhueta: alto, magríssimo, pernas dobradas para trás, braços longos demais.
// Cabeça: crânio liso sem olhos, uma fenda vertical que desce pelo "rosto",
// e um leque de membranas translúcidas atrás — órgãos de escuta.
import * as THREE from 'three';

const skin = () => new THREE.MeshStandardMaterial({ color: 0xb4ad9c, roughness: 0.26, metalness: 0.02, emissive: 0x0b0806 });
const fin = () => new THREE.MeshStandardMaterial({
  color: 0xd9c6bd, roughness: 0.3, transparent: true, opacity: 0.6, side: THREE.DoubleSide, emissive: 0x2a1410, emissiveIntensity: 0.6,
});

function limb(len, r0, r1, mat) {
  const g = new THREE.CylinderGeometry(r1, r0, len, 7);
  g.translate(0, -len / 2, 0);
  const m = new THREE.Mesh(g, mat);
  m.castShadow = true;
  return m;
}

export class CreatureView {
  constructor() {
    const sk = skin();
    const fm = fin();
    this.root = new THREE.Group();
    this.body = new THREE.Group();
    this.root.add(this.body);

    this.hips = new THREE.Group();
    this.hips.position.y = 1.3;
    this.body.add(this.hips);

    // tronco: costelas aparentes
    this.spine = new THREE.Group();
    this.hips.add(this.spine);
    const torso = new THREE.Mesh(new THREE.CylinderGeometry(0.16, 0.1, 0.95, 8), sk);
    torso.position.y = 0.48;
    torso.scale.z = 0.7;
    torso.castShadow = true;
    this.spine.add(torso);
    for (let i = 0; i < 6; i++) {
      const rib = new THREE.Mesh(new THREE.TorusGeometry(0.155 - i * 0.006, 0.012, 4, 12, Math.PI * 1.3), sk);
      rib.rotation.x = Math.PI / 2;
      rib.rotation.z = -Math.PI * 0.15;
      rib.position.y = 0.5 + i * 0.07;
      rib.scale.y = 0.75;
      this.spine.add(rib);
    }
    this.chest = new THREE.Group();
    this.chest.position.y = 0.95;
    this.spine.add(this.chest);

    // pescoço e cabeça
    this.neck = new THREE.Group();
    this.chest.add(this.neck);
    const neckMesh = limb(0.34, 0.05, 0.04, sk);
    neckMesh.rotation.x = Math.PI;
    this.neck.add(neckMesh);
    this.head = new THREE.Group();
    this.head.position.y = 0.34;
    this.neck.add(this.head);
    const skull = new THREE.Mesh(new THREE.SphereGeometry(0.17, 14, 12), sk);
    skull.scale.set(0.8, 1.55, 1.05);
    skull.position.y = 0.16;
    skull.castShadow = true;
    this.head.add(skull);
    const slit = new THREE.Mesh(new THREE.BoxGeometry(0.025, 0.42, 0.06), new THREE.MeshBasicMaterial({ color: 0x050202 }));
    slit.position.set(0, 0.1, 0.16);
    this.head.add(slit);
    this.fins = new THREE.Group();
    this.fins.position.set(0, 0.2, -0.05);
    this.head.add(this.fins);
    const finShape = new THREE.Shape();
    finShape.moveTo(0, 0);
    finShape.quadraticCurveTo(0.12, 0.25, 0.04, 0.55);
    finShape.quadraticCurveTo(-0.02, 0.3, 0, 0);
    const finGeo = new THREE.ShapeGeometry(finShape, 8);
    this.finMeshes = [];
    for (let i = 0; i < 7; i++) {
      const f = new THREE.Mesh(finGeo, fm);
      const a = -Math.PI * 0.55 + (i / 6) * Math.PI * 1.1;
      f.rotation.set(-0.5, 0, a);
      f.rotation.order = 'ZXY';
      this.fins.add(f);
      this.finMeshes.push(f);
    }

    // braços
    this.arms = [-1, 1].map((side) => {
      const shoulder = new THREE.Group();
      shoulder.position.set(0.2 * side, 0, 0);
      this.chest.add(shoulder);
      const upper = limb(0.62, 0.05, 0.035, sk);
      shoulder.add(upper);
      const elbow = new THREE.Group();
      elbow.position.y = -0.62;
      shoulder.add(elbow);
      const fore = limb(0.7, 0.035, 0.025, sk);
      elbow.add(fore);
      const hand = new THREE.Group();
      hand.position.y = -0.7;
      elbow.add(hand);
      for (let k = 0; k < 3; k++) {
        const finger = limb(0.32, 0.016, 0.004, sk);
        finger.rotation.z = (k - 1) * 0.18;
        finger.rotation.x = 0.15;
        hand.add(finger);
      }
      return { shoulder, elbow, side };
    });

    // pernas digitígradas
    this.legs = [-1, 1].map((side) => {
      const thigh = new THREE.Group();
      thigh.position.set(0.11 * side, 0, 0);
      this.hips.add(thigh);
      thigh.add(limb(0.68, 0.06, 0.045, sk));
      const knee = new THREE.Group();
      knee.position.y = -0.68;
      thigh.add(knee);
      knee.add(limb(0.72, 0.045, 0.03, sk));
      const ankle = new THREE.Group();
      ankle.position.y = -0.72;
      knee.add(ankle);
      const foot = limb(0.28, 0.03, 0.012, sk);
      foot.rotation.x = -1.3;
      ankle.add(foot);
      return { thigh, knee, ankle, side };
    });

    this.phase = 0;
    this.twitchT = 0;
    this.headTarget = new THREE.Euler();
    this.emerge = 0; // 0 submerso, 1 em pé
    this.visible = false;
  }

  update(dt, c, time) {
    // emerge/submerge suave
    const want = c.submerged ? 0 : 1;
    this.emerge += Math.sign(want - this.emerge) * Math.min(Math.abs(want - this.emerge), dt * 1.1);
    this.root.visible = this.emerge > 0.02;
    this.root.position.set(c.x, -2.7 * (1 - this.emerge), c.z);
    // giro com atraso, como se o corpo seguisse a cabeça
    let dy = c.yaw - this.root.rotation.y;
    dy = Math.atan2(Math.sin(dy), Math.cos(dy));
    this.root.rotation.y += dy * Math.min(1, dt * 6);

    const chase = c.state === 'perseguicao' || c.state === 'caca';
    const listening = c.state === 'escuta' || (c.speedNow < 0.05 && c.state !== 'oculta');
    // passo irregular
    const irregular = 0.65 + 0.7 * Math.abs(Math.sin(time * 1.7 + Math.sin(time * 4.3)));
    this.phase += dt * c.speedNow * 2.4 * irregular;
    const s = Math.sin(this.phase);
    const moving = c.speedNow > 0.05 ? 1 : 0;

    for (const leg of this.legs) {
      const ph = s * leg.side;
      leg.thigh.rotation.x = (-0.35 + ph * 0.55) * moving - 0.25;
      leg.knee.rotation.x = 0.9 + Math.max(0, -ph) * 0.7 * moving;
      leg.ankle.rotation.x = -0.6;
    }
    this.hips.position.y = 1.18 + Math.abs(Math.cos(this.phase)) * 0.06 * moving;

    const lean = chase ? 0.75 : listening ? 0.2 : 0.4;
    this.spine.rotation.x += (lean - this.spine.rotation.x) * Math.min(1, dt * 3);
    this.neck.rotation.x = -lean * 0.8;

    for (const arm of this.arms) {
      const swing = -s * arm.side * 0.35 * moving;
      arm.shoulder.rotation.x = chase ? -1.1 + swing * 0.5 : 0.15 + swing;
      arm.shoulder.rotation.z = arm.side * (chase ? 0.25 : 0.08);
      arm.elbow.rotation.x = chase ? -0.4 : -0.25 + Math.sin(time * 1.3 + arm.side) * 0.05;
    }

    // cabeça: trancos curtos e imprevisíveis
    this.twitchT -= dt;
    if (this.twitchT <= 0) {
      this.twitchT = listening ? 0.6 + Math.random() * 1.6 : 0.25 + Math.random() * 1.2;
      const amp = listening ? 0.9 : chase ? 0.25 : 0.5;
      this.headTarget.set((Math.random() - 0.5) * amp * 0.6, (Math.random() - 0.5) * amp, (Math.random() - 0.5) * amp);
    }
    const k = Math.min(1, dt * (listening ? 4 : 14));
    this.head.rotation.x += (this.headTarget.x - this.head.rotation.x) * k;
    this.head.rotation.y += (this.headTarget.y - this.head.rotation.y) * k;
    this.head.rotation.z += (this.headTarget.z - this.head.rotation.z) * k;

    // membranas abrem quando ele escuta e tremem
    const spread = listening ? 1.35 : chase ? 0.7 : 1;
    this.fins.scale.x += (spread - this.fins.scale.x) * Math.min(1, dt * 3);
    this.finMeshes.forEach((f, i) => {
      f.rotation.x = -0.5 + Math.sin(time * (9 + i) + i) * (listening ? 0.12 : 0.04);
    });
  }
}
