// Worker de desenho: só desenha quadros (em paralelo com outros iguais) e devolve cada um como ImageBitmap.
import { abrirPython } from './base.js';

let py, M, cv;
const pronto = abrirPython(['numpy']).then(r => { py = r.py; M = r.M; });

self.onmessage = async ({ data }) => {
  try {
    await pronto;
    if (data.tipo === 'begin') {
      await new Promise((res, rej) => py.FS.syncfs(true, e => e ? rej(e) : res()));  // pega a narração recém-gravada
      M.begin(data.slug, data.escala); cv = M.canvas();
      self.postMessage({ tipo: 'ok' });
    } else if (data.tipo === 'q') {
      for (const f of data.fs) {
        M.frame(f);
        const bmp = cv.transferToImageBitmap();
        self.postMessage({ tipo: 'q', f, bmp }, [bmp]);
      }
    }
  } catch (e) { self.postMessage({ tipo: 'erro', erro: String(e && e.message || e) }); }
};
