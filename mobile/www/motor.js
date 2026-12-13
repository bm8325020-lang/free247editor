// Worker do motor: Python (Pyodide) + desenho em OffscreenCanvas + codificação H.264/AAC (WebCodecs) + MP4.
import { loadPyodide } from './vendor/pyodide/pyodide.mjs';
import * as Mp4Muxer from './vendor/mp4-muxer.mjs';

let py = null, M = null;
const post = (id, ok, data) => self.postMessage({ id, ok, data });
const prog = (id, step, progress) => self.postMessage({ id, prog: { step, progress } });

async function fontes() {
  const F = [['Inter Black', 'Inter-Black.otf', 'normal'], ['Inter Black', 'Inter-Black.otf', 'bold'],
             ['Inter', 'Inter-Regular.otf', 'normal'], ['Inter', 'Inter-Bold.otf', 'bold'],
             ['Oswald', 'Oswald.ttf', '200 700']];
  for (const [fam, f, w] of F) {
    const ff = new FontFace(fam, `url(fonts/${f})`, { weight: w });
    await ff.load(); self.fonts.add(ff);
  }
}

let _ini = null;
const iniciar = () => _ini || (_ini = _iniciar());
async function _iniciar() {
  await fontes();
  py = await loadPyodide({ indexURL: new URL('./vendor/pyodide/', import.meta.url).href });
  await py.loadPackage(['numpy', 'scipy']);
  const FS = py.FS;
  FS.mkdirTree('/data'); FS.mount(py.FS.filesystems.IDBFS, {}, '/data');
  await new Promise((res, rej) => FS.syncfs(true, e => e ? rej(e) : res()));
  const files = await (await fetch('py/arquivos.json')).json();
  for (const f of files) {
    const dst = '/app/' + f; FS.mkdirTree(dst.slice(0, dst.lastIndexOf('/')));
    FS.writeFile(dst, new Uint8Array(await (await fetch(f)).arrayBuffer()));
  }
  FS.mkdirTree('/app/py/studio/sons');
  FS.writeFile('/app/py/studio/sons/catalogo.json', new Uint8Array(await (await fetch('sons/catalogo.json')).arrayBuffer()));
  py.runPython("import sys; sys.path.insert(0, '/app/py')");
  M = py.pyimport('movel');
  // primeiro uso: copia os projetos de exemplo
  if (JSON.parse(M.projects()).length === 0) {
    try {
      const ex = await (await fetch('exemplos/lista.json')).json();
      for (const s of ex) M.save(s, py.toPy(JSON.parse(await (await fetch(`exemplos/${s}.json`)).text())));
      await salvarFS();
    } catch (e) { }
  }
}

const salvarFS = () => new Promise((res, rej) => py.FS.syncfs(false, e => e ? rej(e) : res()));
const pyjson = x => JSON.parse(x);

async function sonsNoFS() {
  const FS = py.FS, cat = JSON.parse(M.catalog());
  for (const v of Object.values(cat)) for (const x of v.variacoes) {
    const p = '/app/py/studio/sons/' + x.arquivo;
    if (!FS.analyzePath(p).exists) FS.writeFile(p, new Uint8Array(await (await fetch('sons/' + x.arquivo)).arrayBuffer()));
  }
}

async function previas(id, slug) {
  prog(id, 'desenhando prévias', 0);
  const info = M.begin(slug).toJs();
  const cv = M.canvas(), times = pyjson(M.preview_times());
  const out = [];
  for (let k = 0; k < times.length; k++) {
    M.draw_at(times[k][1]);
    out.push(await cv.convertToBlob({ type: 'image/jpeg', quality: 0.85 }));
    prog(id, 'desenhando prévias', (k + 1) / times.length);
  }
  return { images: out, duracao: Math.round(info[4]) };
}

// ---------- vídeo ----------
async function escolherAudio(sr) {
  for (const codec of ['mp4a.40.2', 'opus']) {
    const cfg = { codec, sampleRate: codec === 'opus' ? 48000 : sr, numberOfChannels: 1, bitrate: 160000 };
    try { if ((await AudioEncoder.isConfigSupported(cfg)).supported) return cfg; } catch (e) { }
  }
  throw new Error('Este aparelho não codifica áudio AAC nem Opus.');
}

async function escolherVideo(w, h, fps) {
  for (const codec of ['avc1.640028', 'avc1.4d0028', 'avc1.42e028']) {
    for (const hw of ['prefer-hardware', 'no-preference', 'prefer-software']) {
      const cfg = { codec, width: w, height: h, bitrate: 8_000_000, framerate: fps, hardwareAcceleration: hw, avc: { format: 'avc' } };
      try { if ((await VideoEncoder.isConfigSupported(cfg)).supported) return cfg; } catch (e) { }
    }
  }
  throw new Error('Este aparelho não codifica vídeo H.264 em ' + w + 'x' + h + '.');
}

function lerWav(bytes) {
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let p = 12, sr = 44100, ch = 1, data = null;
  while (p < dv.byteLength - 8) {
    const id = String.fromCharCode(bytes[p], bytes[p + 1], bytes[p + 2], bytes[p + 3]), n = dv.getUint32(p + 4, true);
    if (id === 'fmt ') { ch = dv.getUint16(p + 10, true); sr = dv.getUint32(p + 12, true); }
    if (id === 'data') { data = new Int16Array(bytes.buffer.slice(bytes.byteOffset + p + 8, bytes.byteOffset + p + 8 + n)); break; }
    p += 8 + n + (n & 1);
  }
  const x = new Float32Array(data.length / ch);
  for (let i = 0; i < x.length; i++) x[i] = data[i * ch] / 32768;
  return { sr, x };
}

function reamostrar(x, a, b) {
  if (a === b) return x;
  const n = Math.floor(x.length * b / a), y = new Float32Array(n), r = a / b;
  for (let i = 0; i < n; i++) { const t = i * r, k = Math.floor(t), f = t - k; y[i] = (x[k] || 0) * (1 - f) + (x[k + 1] || 0) * f; }
  return y;
}

async function video(id, slug, nome) {
  // 1) narração (feita pelo worker de voz e gravada no FS antes) + mixagem
  prog(id, 'carregando a biblioteca de sons', 0.1);
  await sonsNoFS();
  prog(id, 'mixando trilha, ambiência e efeitos', 0.12);
  const wavPath = M.mix(slug);
  const wav = lerWav(py.FS.readFile(wavPath));

  // 2) prepara codificadores e o arquivo de saída (OPFS)
  const [n, w, h, fps, total] = M.begin(slug).toJs();
  const cv = M.canvas();
  const acfg = await escolherAudio(wav.sr), vcfg = await escolherVideo(w, h, fps);
  const root = await navigator.storage.getDirectory();
  const dir = await root.getDirectoryHandle('videos', { create: true });
  const fh = await dir.getFileHandle(nome, { create: true });
  const sync = await fh.createSyncAccessHandle(); sync.truncate(0);
  const muxer = new Mp4Muxer.Muxer({
    target: new Mp4Muxer.StreamTarget({ onData: (data, pos) => sync.write(data, { at: pos }) }),
    video: { codec: 'avc', width: w, height: h, frameRate: fps },
    audio: { codec: acfg.codec === 'opus' ? 'opus' : 'aac', numberOfChannels: 1, sampleRate: acfg.sampleRate },
    fastStart: false, firstTimestampBehavior: 'offset'
  });
  let erro = null;
  const venc = new VideoEncoder({ output: (c, m) => muxer.addVideoChunk(c, m), error: e => erro = e });
  venc.configure(vcfg);
  const aenc = new AudioEncoder({ output: (c, m) => muxer.addAudioChunk(c, m), error: e => erro = e });
  aenc.configure(acfg);

  // 3) áudio inteiro (em blocos de 1 s)
  const pcm = reamostrar(wav.x, wav.sr, acfg.sampleRate), SRa = acfg.sampleRate;
  const nA = Math.min(pcm.length, Math.floor(n / fps * SRa));
  for (let i = 0; i < nA; i += SRa) {
    const part = pcm.subarray(i, Math.min(nA, i + SRa));
    const ad = new AudioData({ format: 'f32', sampleRate: SRa, numberOfFrames: part.length, numberOfChannels: 1,
                               timestamp: Math.round(i / SRa * 1e6), data: part });
    aenc.encode(ad); ad.close();
  }
  await aenc.flush();

  // 4) quadros
  const t0 = Date.now();
  for (let f = 0; f < n; f++) {
    if (erro) throw erro;
    M.frame(f);
    const vf = new VideoFrame(cv, { timestamp: Math.round(f * 1e6 / fps), duration: Math.round(1e6 / fps) });
    venc.encode(vf, { keyFrame: f % (fps * 2) === 0 }); vf.close();
    while (venc.encodeQueueSize > 4) await new Promise(r => setTimeout(r, 2));
    if (f % 12 === 0) {
      const el = (Date.now() - t0) / 1000, falta = f ? el / f * (n - f) : 0;
      prog(id, `desenhando quadro ${f} de ${n} · falta ~${Math.ceil(falta / 60)} min`, 0.15 + 0.85 * f / n);
    }
  }
  await venc.flush();
  if (erro) throw erro;
  muxer.finalize(); sync.flush(); sync.close();
  return { arquivo: nome, duracao: total, segundos: (Date.now() - t0) / 1000, codec: vcfg.codec + ' / ' + acfg.codec };
}

const ACOES = {
  iniciar: async () => { await iniciar(); return true; },
  projetos: () => pyjson(M.projects()),
  mundos: () => pyjson(M.worlds_list()),
  sons: () => pyjson(M.catalog()),
  projeto: ({ slug }) => py.runPython(`import json, movel; json.dumps(movel.load(${JSON.stringify(slug)}), ensure_ascii=False)`),
  salvar: async ({ slug, roteiro }) => { M.save(slug, py.toPy(roteiro)); await salvarFS(); return true; },
  novoSlug: ({ nome }) => M.new_slug(nome),
  pedidoIA: ({ mundo, premissa, minutos }) => pyjson(M.ai_request(mundo, premissa, minutos)),
  salvarIA: async ({ slug, mundo, texto, voz }) => { const n = M.ai_save(slug, mundo, texto, voz || ''); await salvarFS(); return n; },
  falas: ({ slug }) => pyjson(M.falas(slug)),
  gravarVoz: ({ slug, i, wav }) => {
    const d = `/data/projects/${slug}/build`; py.FS.mkdirTree(d);
    py.FS.writeFile(`${d}/vo_${String(i).padStart(3, '0')}.wav`, new Uint8Array(wav)); return true;
  },
  vozPronta: async ({ slug }) => { const t = M.vo_done(slug); await salvarFS(); return t; },
  previas: ({ slug }, id) => previas(id, slug),
  video: ({ slug, nome }, id) => video(id, slug, nome),
};

self.onmessage = async ({ data: { id, acao, args } }) => {
  try {
    if (acao !== 'iniciar') await iniciar();
    let r = await ACOES[acao](args || {}, id);
    if (r && r.toJs) r = r.toJs();
    if (typeof r === 'string' && acao === 'projeto') r = JSON.parse(r);
    post(id, true, r);
  } catch (e) { post(id, false, String(e && e.message || e)); }
};
