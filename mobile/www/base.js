// Abre o Python (Pyodide) com o motor do estúdio. Usado pelo worker principal (motor.js) e pelos de desenho (desenho.js).
import { loadPyodide } from './vendor/pyodide/pyodide.mjs';

async function fontes() {
  const F = [['Inter Black', 'Inter-Black.otf', 'normal'], ['Inter Black', 'Inter-Black.otf', 'bold'],
             ['Inter', 'Inter-Regular.otf', 'normal'], ['Inter', 'Inter-Bold.otf', 'bold'],
             ['Oswald', 'Oswald.ttf', '200 700']];
  await Promise.all(F.map(async ([fam, f, w]) => { const ff = new FontFace(fam, `url(fonts/${f})`, { weight: w }); await ff.load(); self.fonts.add(ff); }));
}

export async function abrirPython(pacotes) {
  const [, py] = await Promise.all([fontes(), loadPyodide({ indexURL: new URL('./vendor/pyodide/', import.meta.url).href })]);
  const files = await (await fetch('py/arquivos.json')).json();
  const [, conteudos, cat, mus] = await Promise.all([
    py.loadPackage(pacotes),
    Promise.all(files.map(async f => new Uint8Array(await (await fetch(f)).arrayBuffer()))),
    fetch('sons/catalogo.json').then(r => r.arrayBuffer()),
    fetch('sons/musicas.json').then(r => r.arrayBuffer()),
  ]);
  const FS = py.FS;
  FS.mkdirTree('/data'); FS.mount(FS.filesystems.IDBFS, {}, '/data');
  await new Promise((res, rej) => FS.syncfs(true, e => e ? rej(e) : res()));
  files.forEach((f, i) => { const dst = '/app/' + f; FS.mkdirTree(dst.slice(0, dst.lastIndexOf('/'))); FS.writeFile(dst, conteudos[i]); });
  FS.mkdirTree('/app/py/studio/sons');
  FS.writeFile('/app/py/studio/sons/catalogo.json', new Uint8Array(cat));
  FS.writeFile('/app/py/studio/sons/musicas.json', new Uint8Array(mus));
  py.runPython("import sys; sys.path.insert(0, '/app/py')");
  return { py, M: py.pyimport('movel') };
}
