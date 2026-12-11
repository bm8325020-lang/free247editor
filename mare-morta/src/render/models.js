// Carrega os modelos 3D gerados no Tripo (assets/models/*.glb).
// Se um arquivo faltar ou falhar, o jogo usa a versão procedural daquele objeto.
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import { clone as cloneSkinned } from 'three/addons/utils/SkeletonUtils.js';

export const MODEL_FILES = [
  'creature', 'locker', 'console', 'table', 'pressuredoor', 'crate',
  'flashlight', 'radio', 'battery', 'noisemaker', 'component', 'medkit',
];

export async function loadModels(base = 'assets/models/') {
  const loader = new GLTFLoader();
  loader.setMeshoptDecoder(MeshoptDecoder);
  const out = {};
  await Promise.all(MODEL_FILES.map(async (name) => {
    try {
      const gltf = await loader.loadAsync(`${base}${name}.glb`);
      gltf.scene.traverse((o) => {
        if (o.isMesh) {
          o.castShadow = true;
          o.receiveShadow = true;
          // Texturas do Tripo vêm com iluminação clara; num lugar escuro elas pedem um pouco de brilho metálico.
          if (o.material) o.material.envMapIntensity = 0.6;
        }
      });
      out[name] = gltf;
    } catch {
      // sem o arquivo: fica o procedural
    }
  }));
  return out;
}

// Copia um modelo e ajusta a escala para caber nas medidas pedidas (em metros).
// fit: { h } altura, { w } largura (x), { d } profundidade (z), { max } maior dimensão.
// O pivô fica no centro da base, apoiado em y = 0.
export function placeModel(gltf, fit, { skinned = false } = {}) {
  const obj = skinned ? cloneSkinned(gltf.scene) : gltf.scene.clone(true);
  // Os .glb exportados do Tripo olham para +X; o jogo usa +Z como frente.
  const turn = new THREE.Group();
  turn.rotation.y = -Math.PI / 2;
  turn.add(obj);
  turn.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(turn);
  const size = box.getSize(new THREE.Vector3());
  let k = 1;
  if (fit.h) k = fit.h / size.y;
  else if (fit.w) k = fit.w / size.x;
  else if (fit.d) k = fit.d / size.z;
  else if (fit.max) k = fit.max / Math.max(size.x, size.y, size.z);
  turn.scale.setScalar(k);
  const center = box.getCenter(new THREE.Vector3());
  turn.position.set(-center.x * k, -box.min.y * k, -center.z * k);
  const wrap = new THREE.Group();
  wrap.add(turn);
  wrap.userData.size = size.multiplyScalar(k);
  wrap.userData.inner = obj;
  return wrap;
}
