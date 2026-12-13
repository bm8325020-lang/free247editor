// Ponte do celular: a mesma tela do estúdio do PC (index.html), mas sem servidor.
// Intercepta as chamadas /api/... e responde aqui, usando o worker do motor (Python) e o worker de voz (Piper).
(() => {
  const motor = new Worker('motor.js', { type: 'module' });
  let _voz = null; const voz = { postMessage: m => (_voz = _voz || (() => { const w = new Worker('voz.js', { type: 'module' }); ligar(w); return w; })()).postMessage(m) };
  let seq = 0; const pend = {};
  const ligar = (w) => w.onmessage = ({ data }) => {
    const p = pend[data.id]; if (!p) return;
    if (data.prog) { p.onprog && p.onprog(data.prog); return; }
    delete pend[data.id]; data.ok ? p.res(data.data) : p.rej(new Error(data.data));
  };
  ligar(motor);
  const M = (acao, args, onprog) => new Promise((res, rej) => { const id = ++seq; pend[id] = { res, rej, onprog }; motor.postMessage({ id, acao, args }); });
  // voz: no app Android usa a Faber nativa (sherpa-onnx, pronúncia igual à do PC); no navegador, a versão web
  const V = (texto, v) => new Promise((res, rej) => {
    const id = ++seq; pend[id] = { res, rej };
    if (window.AndroidApp && AndroidApp.falar) AndroidApp.falar(String(id), texto);
    else voz.postMessage({ id, voz: v, texto });
  });
  window.__vozNativa = (id, b64, erro) => {
    const p = pend[id]; if (!p) return; delete pend[id];
    if (erro) return p.rej(new Error('voz: ' + erro));
    const bin = atob(b64), u8 = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) u8[i] = bin.charCodeAt(i);
    p.res(u8.buffer);
  };

  const VOZES = { padrao: 'piper-faber', vozes: [{ id: 'piper-faber', nome: 'Faber (masculina, Piper)' }] };
  const JOBS = {};
  function job(fn) {
    const id = Math.random().toString(36).slice(2, 10);
    const j = JOBS[id] = { status: 'rodando', step: 'começando', progress: 0, log: '', result: null };
    fn(j).then(r => { j.result = r; j.status = 'pronto'; j.progress = 1; })
         .catch(e => { j.status = 'erro'; j.log = String(e && e.message || e); });
    return { job: id };
  }

  // ---------- vídeos guardados (OPFS) ----------
  async function pastaVideos() { return (await navigator.storage.getDirectory()).getDirectoryHandle('videos', { create: true }); }
  const urls = {};
  async function videoURL(nome) {
    if (!urls[nome]) urls[nome] = URL.createObjectURL(await (await (await pastaVideos()).getFileHandle(nome)).getFile());
    return urls[nome];
  }
  async function videos(slug) {
    const out = [];
    for await (const [nome] of (await pastaVideos()).entries())
      if (nome.startsWith(slug + '-') && nome.endsWith('.mp4')) out.push(nome);
    return out.sort();
  }

  // ---------- roteiro com IA (API do Claude, chave guardada só neste aparelho) ----------
  async function roteiroIA(j, b) {
    const chave = localStorage.getItem('chave_claude');
    if (!chave) throw new Error('Coloque sua chave da API do Claude em "Configurações" (no fim da página) para a IA escrever roteiros.');
    const slug = await M('novoSlug', { nome: b.nome || b.premissa || 'video' });
    const req = await M('pedidoIA', { mundo: b.mundo, premissa: b.premissa, minutos: b.minutos || 10 });
    j.step = 'IA escrevendo o roteiro (1 a 3 minutos)';
    const r = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-api-key': chave, 'anthropic-version': '2023-06-01',
                 'anthropic-beta': 'server-side-fallback-2026-07-01', 'anthropic-dangerous-direct-browser-access': 'true' },
      body: JSON.stringify({ model: req.model, max_tokens: 64000, stream: true, fallbacks: 'default',
        output_config: { effort: 'high', format: { type: 'json_schema', schema: req.schema } },
        system: req.system, messages: [{ role: 'user', content: req.user }] }),
    });
    if (r.status === 401) throw new Error('Chave da API do Claude inválida. Confira em Configurações.');
    if (!r.ok) throw new Error('API do Claude: ' + r.status + ' ' + (await r.text()).slice(0, 300));
    const rd = r.body.getReader(), dec = new TextDecoder();
    let buf = '', texto = '', parada = null;
    while (true) {
      const { done, value } = await rd.read(); if (done) break;
      buf += dec.decode(value, { stream: true });
      let k;
      while ((k = buf.indexOf('\n\n')) >= 0) {
        const ev = buf.slice(0, k); buf = buf.slice(k + 2);
        const ln = ev.split('\n').find(l => l.startsWith('data:')); if (!ln) continue;
        const d = JSON.parse(ln.slice(5));
        if (d.type === 'content_block_delta' && d.delta.type === 'text_delta') { texto += d.delta.text; j.step = `IA escrevendo o roteiro (${texto.length} caracteres)`; }
        if (d.type === 'message_delta' && d.delta.stop_reason) parada = d.delta.stop_reason;
        if (d.type === 'error') throw new Error('API do Claude: ' + d.error.message);
      }
    }
    if (parada === 'refusal') throw new Error('A IA recusou essa premissa. Tente reformular.');
    if (parada === 'max_tokens') throw new Error('O roteiro ficou longo demais e foi cortado. Peça uma duração menor.');
    const n = await M('salvarIA', { slug, mundo: b.mundo, texto, voz: b.voz });
    return { slug, falas: n };
  }

  async function renderizar(j, slug) {
    const d = await M('projeto', { slug });
    const falas = d.script.map(s => s.t), vz = d.voz && d.voz.startsWith('piper') ? d.voz : VOZES.padrao;
    for (let i = 0; i < falas.length; i++) {
      j.step = `gerando a narração (${i + 1} de ${falas.length})`; j.progress = 0.1 * i / falas.length;
      const vv = (window.AndroidApp ? 'nativa-' : 'web-') + vz;
      if (await M('vozOk', { slug, i, texto: falas[i], voz: vv })) continue;   // fala igual: reaproveita
      const wav = await V(falas[i], vz);
      await M('gravarVoz', { slug, i, wav });
      await M('vozMarca', { slug, i, texto: falas[i], voz: vv });
    }
    await M('vozPronta', { slug });
    const hoje = new Date().toISOString().slice(0, 10), ja = await videos(slug);
    let n = 1; while (ja.includes(`${slug}-${hoje}-v${n}.mp4`)) n++;
    const nome = `${slug}-${hoje}-v${n}.mp4`;
    navigator.wakeLock && navigator.wakeLock.request('screen').catch(() => { });
    const escala = d.qualidade === '1080p' ? 1 : 2 / 3;
    const r = await M('video', { slug, nome, escala }, p => { j.step = p.step; j.progress = p.progress; });
    j.step = `pronto em ${Math.max(1, Math.round(r.segundos / 60))} min · ${r.resolucao} · ${r.nucleos} núcleos`;
    return { video: await videoURL(nome), nome };
  }

  const resp = (obj, code = 200) => new Response(JSON.stringify(obj), { status: code, headers: { 'Content-Type': 'application/json' } });
  const fetch0 = window.fetch.bind(window);
  window.fetch = async (u, opt) => {
    const url = new URL(typeof u === 'string' ? u : u.url, location.href);
    if (url.origin !== location.origin || !url.pathname.startsWith('/api/')) return fetch0(u, opt);
    const p = url.pathname, b = opt && opt.body ? JSON.parse(opt.body) : {};
    try {
      if (p === '/api/projects') {
        const ps = await M('projetos');
        for (const x of ps) x.videos = await Promise.all((await videos(x.slug)).map(videoURL));
        return resp(ps);
      }
      if (p === '/api/worlds') return resp(await M('mundos'));
      if (p === '/api/vozes') return resp(VOZES);
      if (p === '/api/sons') return resp(await M('sons'));
      if (p.startsWith('/api/job/')) return resp(JOBS[p.split('/')[3]] || { status: 'desconhecido' });
      if (p === '/api/new') return resp(job(async j => { const r = await roteiroIA(j, b); setTimeout(() => window.__abrir && window.__abrir(r.slug), 0); return r; }));
      if (p.startsWith('/api/amostra/')) return resp(job(async j => {
        j.step = 'gerando amostra da voz (a primeira vez demora)';
        const w = await V('No dia doze, a lanterna apagou. Eu ouvi alguém batendo na porta dos fundos, e não era a minha mãe.', p.split('/')[3]);
        return { audio: URL.createObjectURL(new Blob([w], { type: 'audio/wav' })) };
      }));
      if (p.startsWith('/api/project/')) {
        const [, , , slug, acao] = p.split('/');
        if (!acao) return resp(await M('projeto', { slug }));
        if (acao === 'save') { await M('salvar', { slug, roteiro: b.roteiro }); return resp({ ok: true }); }
        if (acao === 'preview') return resp(job(async j => {
          const r = await M('previas', { slug }, pr => { j.step = pr.step; j.progress = pr.progress; });
          return { images: r.images.map(bl => URL.createObjectURL(bl)), duracao: r.duracao };
        }));
        if (acao === 'render') return resp(job(j => renderizar(j, slug)));
      }
      return resp({ erro: 'não encontrado' }, 404);
    } catch (e) { return resp({ erro: String(e.message || e) }, 400); }
  };

  // ---------- ajustes na tela para o celular ----------
  window.addEventListener('DOMContentLoaded', () => {
    const st = document.createElement('style');
    st.textContent = `main{padding:14px 12px 80px} header{padding:12px 14px} .ln{grid-template-columns:28px 1fr} .ln select{grid-column:2}
      .vz{grid-template-columns:1fr auto} .vz span{grid-column:1/-1} #carregando{position:fixed;inset:0;background:#14111cee;display:flex;align-items:center;justify-content:center;flex-direction:column;gap:12px;z-index:9;color:#efe8da;font:600 16px Inter,sans-serif}`;
    document.head.appendChild(st);
    const ld = document.createElement('div'); ld.id = 'carregando';
    ld.innerHTML = '<div>Abrindo o motor do estúdio…</div><div class="muted">Na primeira vez leva uns 20 segundos.</div>';
    document.body.appendChild(ld);
    const home = document.getElementById('home');
    const cfg = document.createElement('div');
    cfg.innerHTML = `<h2>Configurações</h2><div class="card">
      <label>Chave da API do Claude (só para a IA escrever roteiros; fica guardada apenas neste celular)</label>
      <div class="row"><div><input id="chaveIA" type="password" placeholder="sk-ant-..."></div><div style="flex:0"><button class="sec" id="btnChave">Salvar chave</button></div></div>
      <p class="muted">Sem chave você ainda pode abrir os projetos, editar as falas, ver prévias e renderizar. Os vídeos ficam no app; use “Salvar na galeria” embaixo de cada vídeo.</p></div>`;
    home.appendChild(cfg);
    document.getElementById('chaveIA').value = localStorage.getItem('chave_claude') ? '••••••••' : '';
    document.getElementById('btnChave').onclick = () => {
      const v = document.getElementById('chaveIA').value.trim();
      if (v && !v.startsWith('••')) { localStorage.setItem('chave_claude', v); alert('Chave salva neste aparelho.'); }
      document.getElementById('chaveIA').value = '••••••••';
    };
    document.querySelectorAll('#home p.muted').forEach(p => { if (p.textContent.includes('ant auth login')) p.textContent = 'A IA usa a API do Claude (paga, centavos por roteiro). Coloque sua chave em Configurações, no fim da página.'; });
    // qualidade do vídeo (só no celular): 720p é ~2x mais rápido
    const fv = document.getElementById('fVoz');
    if (fv) {
      const box = document.createElement('div');
      box.innerHTML = `<label>Qualidade do vídeo</label><select id="fQual"><option value="720p">Rápido (720p)</option><option value="1080p">Máxima (1080p, mais lento)</option></select>`;
      fv.parentElement.after(box);
      const sel = box.querySelector('select');
      sel.onchange = () => { data.qualidade = sel.value; };
      const o = window.openP;
      window.openP = async (slug) => { await o(slug); sel.value = data.qualidade || '720p'; data.qualidade = sel.value; };
    }
    // botão "Salvar na galeria" embaixo de cada vídeo (só no app Android)
    new MutationObserver(() => {
      document.querySelectorAll('video').forEach(v => {
        if (v.dataset.g || !window.AndroidApp) return; v.dataset.g = 1;
        const bt = document.createElement('button'); bt.className = 'sec'; bt.textContent = 'Salvar na galeria e compartilhar';
        bt.style.margin = '6px 0 16px'; bt.onclick = () => salvarGaleria(v.src, bt);
        v.after(bt);
      });
    }).observe(document.body, { childList: true, subtree: true });
  });

  async function salvarGaleria(src, bt) {
    const nome = Object.keys(urls).find(k => urls[k] === src) || 'video.mp4';
    const f = await (await (await pastaVideos()).getFileHandle(nome)).getFile();
    bt.disabled = true;
    const tok = AndroidApp.inicio(nome), PED = 512 * 1024;
    for (let o = 0; o < f.size; o += PED) {
      const u8 = new Uint8Array(await f.slice(o, o + PED).arrayBuffer());
      let s = ''; for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000));
      AndroidApp.pedaco(tok, btoa(s));
      bt.textContent = `Salvando… ${Math.round(100 * o / f.size)}%`;
    }
    AndroidApp.fim(tok);
    bt.textContent = 'Salvo em Filmes/Estudio'; bt.disabled = false;
  }

  window.__motorPronto = M('iniciar').then(() => { const e = document.getElementById('carregando'); e && e.remove(); })
    .catch(e => { const el = document.getElementById('carregando'); if (el) el.innerHTML = '<div>Erro ao abrir o motor:</div><pre style="white-space:pre-wrap;max-width:90vw">' + e.message + '</pre>'; });
})();
