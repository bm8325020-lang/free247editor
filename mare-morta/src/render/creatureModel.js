// O ECO com o modelo do Tripo (rig bípede + animações andar, correr, olhar em volta).
// Mesma interface do CreatureView procedural: root e update(dt, creature, time).
// Por cima da animação: cabeça com trancos irregulares, passo manco, emergir da água.
import * as THREE from 'three';
import { placeModel } from './models.js';

const HEIGHT = 2.35;

export class CreatureModelView {
  constructor(gltf) {
    this.root = new THREE.Group();
    this.root.rotation.order = 'YXZ'; // inclinação no eixo do próprio corpo
    const body = placeModel(gltf, { h: HEIGHT }, { skinned: true });
    this.root.add(body);
    this.body = body;
    this.mixer = new THREE.AnimationMixer(body.userData.inner);
    // Ordem fixada na exportação: andar, correr, olhar em volta.
    const clips = gltf.animations || [];
    const find = (re, i) => clips.find((c) => re.test(c.name)) || clips[i];
    this.actions = {};
    for (const [key, re, i] of [['walk', /walk/i, 0], ['run', /run/i, 1], ['idle', /look|idle|wait/i, 2]]) {
      const clip = find(re, i);
      if (!clip) continue;
      const a = this.mixer.clipAction(clip);
      a.play();
      a.setEffectiveWeight(0);
      this.actions[key] = a;
    }
    this.weights = { walk: 0, run: 0, idle: 1 };
    body.traverse((o) => {
      if (o.isBone && !this.head && /head/i.test(o.name)) this.head = o;
      if (o.isBone && !this.neck && /neck/i.test(o.name)) this.neck = o;
      if (o.isMesh && o.material) {
        // pele molhada: mais brilho, um pouco translúcida no escuro
        o.material.roughness = Math.min(o.material.roughness ?? 1, 0.45);
        o.frustumCulled = false; // malha com skin pode sumir na borda da tela
      }
    });
    this.twitchT = 0;
    this.twitch = new THREE.Euler();
    this.twitchNow = new THREE.Euler();
    this.emerge = 0;
  }

  update(dt, c, time) {
    const want = c.submerged ? 0 : 1;
    this.emerge += Math.sign(want - this.emerge) * Math.min(Math.abs(want - this.emerge), dt * 1.1);
    this.root.visible = this.emerge > 0.02;
    this.root.position.set(c.x, -2.7 * (1 - this.emerge), c.z);
    let dy = c.yaw - this.root.rotation.y;
    dy = Math.atan2(Math.sin(dy), Math.cos(dy));
    this.root.rotation.y += dy * Math.min(1, dt * 6);
    if (!this.root.visible) return;

    const sp = c.speedNow;
    const chase = c.state === 'perseguicao' || c.state === 'caca';
    const listening = c.state === 'escuta' || (sp < 0.05 && c.state !== 'oculta');
    const target = sp < 0.05 ? { walk: 0, run: 0, idle: 1 } : sp > 2.7 ? { walk: 0, run: 1, idle: 0 } : { walk: 1, run: 0, idle: 0 };
    const k = Math.min(1, dt * 5);
    for (const key of Object.keys(this.weights)) {
      this.weights[key] += (target[key] - this.weights[key]) * k;
      this.actions[key]?.setEffectiveWeight(this.weights[key]);
    }
    // passo irregular: a velocidade da animação oscila, como alguém que não sabe andar
    const irregular = 0.75 + 0.5 * Math.abs(Math.sin(time * 1.7 + Math.sin(time * 4.3)));
    this.actions.walk?.setEffectiveTimeScale(Math.max(0.3, (sp / 1.6) * irregular));
    this.actions.run?.setEffectiveTimeScale(Math.max(0.5, sp / 4.2));
    this.actions.idle?.setEffectiveTimeScale(listening ? 0.6 : 1);
    const bone = this.head || this.neck;
    // desfaz o tranco do quadro anterior (se a animação não mexe nesse osso, ele não acumula)
    if (bone && this.boneBase) bone.quaternion.copy(this.boneBase);
    this.mixer.update(dt);

    // inclina para a frente quando caça
    const lean = chase ? 0.3 : 0;
    this.leanNow = (this.leanNow || 0) + (lean - (this.leanNow || 0)) * Math.min(1, dt * 3);
    this.root.rotation.x = this.leanNow;

    // cabeça: trancos curtos e imprevisíveis por cima da animação
    this.twitchT -= dt;
    if (this.twitchT <= 0) {
      this.twitchT = listening ? 0.5 + Math.random() * 1.4 : 0.25 + Math.random() * 1.1;
      const amp = listening ? 0.8 : chase ? 0.2 : 0.45;
      this.twitch.set((Math.random() - 0.5) * amp * 0.5, (Math.random() - 0.5) * amp, (Math.random() - 0.5) * amp);
    }
    const kk = Math.min(1, dt * (listening ? 5 : 16));
    this.twitchNow.x += (this.twitch.x - this.twitchNow.x) * kk;
    this.twitchNow.y += (this.twitch.y - this.twitchNow.y) * kk;
    this.twitchNow.z += (this.twitch.z - this.twitchNow.z) * kk;
    if (bone) {
      (this.boneBase ||= new THREE.Quaternion()).copy(bone.quaternion);
      this.q ||= new THREE.Quaternion();
      bone.quaternion.multiply(this.q.setFromEuler(this.twitchNow));
    }
  }
}
