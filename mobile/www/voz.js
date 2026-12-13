// Worker de voz: Piper (pt-BR) rodando offline — espeak-ng (fonemas) + onnxruntime-web (rede neural).
import * as ort from './vendor/ort/ort.wasm.bundle.min.mjs';
import { createPiperPhonemize } from './vendor/piper/piper_phonemize.mjs';

ort.env.wasm.numThreads = 1;
ort.env.wasm.wasmPaths = new URL('./vendor/ort/', import.meta.url).href;

const VOZES = { 'piper-faber': 'pt_BR-faber-medium' };
const LENGTH_SCALE = 1.06;   // mesmo ritmo do app do PC
let atual = null, sessao = null, cfg = null, wasmBin = null, dataBin = null;

async function carregar(voz) {
  const nome = VOZES[voz] || VOZES['piper-faber'];
  if (atual === nome) return;
  cfg = await (await fetch(`voices/${nome}.onnx.json`)).json();
  const modelo = await (await fetch(`voices/${nome}.onnx`)).arrayBuffer();
  sessao = await ort.InferenceSession.create(modelo, { executionProviders: ['wasm'] });
  wasmBin = wasmBin || await (await fetch('vendor/piper/piper_phonemize.wasm')).arrayBuffer();
  dataBin = dataBin || await (await fetch('vendor/piper/piper_phonemize.data')).arrayBuffer();
  atual = nome;
}

function fonemas(texto) {
  return new Promise(async (resolve, reject) => {
    const mod = await createPiperPhonemize({
      print: d => resolve(JSON.parse(d).phoneme_ids),
      printErr: m => reject(new Error(m)),
      wasmBinary: wasmBin,
      getPreloadedPackage: () => dataBin.slice(0),
      locateFile: u => new URL(u.endsWith('.data') ? 'vendor/piper/piper_phonemize.data' : 'vendor/piper/piper_phonemize.wasm',
                                new URL('./', import.meta.url)).href,
    });
    mod.callMain(['-l', cfg.espeak.voice, '--input', JSON.stringify([{ text: texto.trim() }]), '--espeak_data', '/espeak-ng-data']);
  });
}

// números por extenso já vêm do roteiro; só corta frases muito longas
function pedacos(t) {
  const s = t.match(/[^.!?…]+[.!?…]*\s*/g) || [t];
  const out = []; let cur = '';
  for (const x of s) { if ((cur + x).length > 380 && cur) { out.push(cur); cur = x; } else cur += x; }
  if (cur.trim()) out.push(cur);
  return out;
}

function wav(pcm, sr) {
  const v = new DataView(new ArrayBuffer(44 + pcm.length * 2));
  const w = (o, s) => [...s].forEach((c, i) => v.setUint8(o + i, c.charCodeAt(0)));
  w(0, 'RIFF'); v.setUint32(4, 36 + pcm.length * 2, true); w(8, 'WAVEfmt '); v.setUint32(16, 16, true);
  v.setUint16(20, 1, true); v.setUint16(22, 1, true); v.setUint32(24, sr, true); v.setUint32(28, sr * 2, true);
  v.setUint16(32, 2, true); v.setUint16(34, 16, true); w(36, 'data'); v.setUint32(40, pcm.length * 2, true);
  for (let i = 0; i < pcm.length; i++) v.setInt16(44 + i * 2, Math.max(-1, Math.min(1, pcm[i])) * 32767, true);
  return v.buffer;
}

async function falar(texto) {
  const partes = [];
  for (const p of pedacos(texto)) {
    const ids = await fonemas(p);
    const inf = cfg.inference;
    const feeds = {
      input: new ort.Tensor('int64', BigInt64Array.from(ids.map(BigInt)), [1, ids.length]),
      input_lengths: new ort.Tensor('int64', BigInt64Array.from([BigInt(ids.length)]), [1]),
      scales: new ort.Tensor('float32', Float32Array.from([inf.noise_scale, LENGTH_SCALE, inf.noise_w]), [3]),
    };
    if (cfg.num_speakers > 1) feeds.sid = new ort.Tensor('int64', BigInt64Array.from([0n]), [1]);
    const { output } = await sessao.run(feeds);
    partes.push(output.data);
  }
  const n = partes.reduce((a, p) => a + p.length, 0), pcm = new Float32Array(n);
  let o = 0; for (const p of partes) { pcm.set(p, o); o += p.length; }
  return wav(pcm, cfg.audio.sample_rate);
}

self.onmessage = async ({ data: { id, voz, texto } }) => {
  try {
    await carregar(voz);
    const b = await falar(texto);
    self.postMessage({ id, ok: true, data: b }, [b]);
  } catch (e) { self.postMessage({ id, ok: false, data: String(e && e.message || e) }); }
};
