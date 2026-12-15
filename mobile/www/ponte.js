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

  // WAV PCM 16 bits: mudo se for curto demais ou quase sem energia
  function silencioso(buf) {
    try {
      const dv = new DataView(buf instanceof ArrayBuffer ? buf : buf.buffer);
      let o = 12, ini = 44, tam = dv.byteLength - 44;
      while (o + 8 <= dv.byteLength) {
        const idc = String.fromCharCode(dv.getUint8(o), dv.getUint8(o + 1), dv.getUint8(o + 2), dv.getUint8(o + 3)), n = dv.getUint32(o + 4, true);
        if (idc === 'data') { ini = o + 8; tam = Math.min(n, dv.byteLength - ini); break; }
        o += 8 + n + (n % 2);
      }
      const amostras = tam >> 1; if (amostras < 4000) return true;
      let e = 0; for (let k = 0; k < amostras; k += 4) { const v = dv.getInt16(ini + 2 * k, true) / 32768; e += v * v; }
      return Math.sqrt(e / (amostras / 4)) < 0.004;
    } catch (e) { return false; }
  }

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

  // ---------- roteiro com IA: Gemini e Groq (planos grátis) ou Claude (pago). A chave fica só neste aparelho ----------
  const PROV = {
    gemini: { nome: 'Gemini (Google) — grátis', dica: 'Pegue de graça em aistudio.google.com/apikey (login Google, sem cartão).' },
    groq: { nome: 'Groq — grátis (limite apertado)', dica: 'Pegue em console.groq.com/keys. Plano grátis: vídeos longos são escritos em partes, com pausas para respeitar o limite; 10 minutos levam uns 5 a 8 minutos. Deixe o app aberto.' },
    claude: { nome: 'Claude (Anthropic) — pago', dica: 'Chave da API do Claude (centavos por roteiro, melhor qualidade).' },
  };
  const provedor = () => localStorage.getItem('provedor_ia') || (localStorage.getItem('chave_groq') && !localStorage.getItem('chave_gemini') ? 'groq' : 'gemini');
  const chaveDe = p => localStorage.getItem('chave_' + p);

  async function lerSSE(r, aoDado) {
    const rd = r.body.getReader(), dec = new TextDecoder();
    let buf = '';
    while (true) {
      const { done, value } = await rd.read(); if (done) break;
      buf += dec.decode(value, { stream: true });
      let k;
      while ((k = buf.search(/\r?\n\r?\n/)) >= 0) {
        const ev = buf.slice(0, k); buf = buf.slice(k + (buf[k] === '\r' ? 4 : 2));
        const ln = ev.split(/\r?\n/).find(l => l.startsWith('data:')); if (!ln) continue;
        const t = ln.slice(5).trim(); if (t === '[DONE]') continue;
        aoDado(JSON.parse(t));
      }
    }
  }
  const erroHTTP = async (nome, r) => {
    const t = (await r.text()).slice(0, 300);
    if (r.status === 401 || r.status === 403 || (r.status === 400 && /api key|API_KEY/i.test(t))) return new Error(`Chave do ${nome} inválida. Confira em Configurações.`);
    if (r.status === 429) return new Error(`${nome}: limite do plano grátis atingido (por minuto ou por dia). Espere um pouco e tente de novo.`);
    if (r.status === 413) return new Error(`${nome}: o pedido passou do limite do plano. Use o Gemini ou peça um vídeo mais curto.`);
    return new Error(`${nome}: ${r.status} ${t}`);
  };

  async function viaGemini(chave, req, j) {
    const h = { 'content-type': 'application/json', 'x-goog-api-key': chave };
    const rm = await fetch('https://generativelanguage.googleapis.com/v1beta/models?pageSize=200', { headers: h });
    if (!rm.ok) throw await erroHTTP('Gemini', rm);
    const ver = n => parseFloat((n.match(/gemini-(\d+(?:\.\d+)?)/) || [0, 0])[1]);
    const cand = ((await rm.json()).models || [])
      .filter(m => (m.supportedGenerationMethods || []).includes('generateContent') && /flash/.test(m.name) && !/lite|image|tts|live|audio|embed|exp|robotics|computer/.test(m.name))
      .sort((x, y) => ver(y.name) - ver(x.name) || (/preview/.test(x.name) - /preview/.test(y.name)));
    if (!cand.length) throw new Error('Não achei um modelo Flash do Gemini liberado para essa chave.');
    const modelo = cand[0].name.replace('models/', '');
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${modelo}:streamGenerateContent?alt=sse`, {
      method: 'POST', headers: h,
      body: JSON.stringify({ systemInstruction: { parts: [{ text: req.system }] },
        contents: [{ role: 'user', parts: [{ text: req.user_json }] }],
        generationConfig: { responseMimeType: 'application/json', maxOutputTokens: 65536, temperature: 0.9 } }) });
    if (!r.ok) throw await erroHTTP('Gemini', r);
    let texto = '', parada = null;
    await lerSSE(r, d => {
      if (d.error) throw new Error('Gemini: ' + d.error.message);
      const c = (d.candidates || [])[0]; if (!c) return;
      for (const p of (c.content && c.content.parts) || []) if (p.text && !p.thought) texto += p.text;
      if (c.finishReason) parada = c.finishReason;
      j.step = `IA escrevendo o roteiro (${texto.length} caracteres)`;
    });
    return { texto, cortado: parada === 'MAX_TOKENS', recusou: parada === 'SAFETY' || parada === 'PROHIBITED_CONTENT' };
  }

  // Groq grátis: 8 mil tokens por minuto. Vídeo longo = plano + partes de ~2 min, esperando o limite liberar entre elas.
  const soJSON = t => { const i = t.indexOf('{'), f = t.lastIndexOf('}'); if (i < 0 || f < i) throw new Error('resposta sem JSON'); return JSON.parse(t.slice(i, f + 1)); };
  const dormir = ms => new Promise(z => setTimeout(z, ms));
  async function groqPedir(h, modelo, msgs, j, rotulo, maxTok) {
    for (let t = 0; t < 10; t++) {
      j.step = rotulo;
      const corpo = { model: modelo, temperature: 0.8, max_tokens: maxTok, response_format: { type: 'json_object' }, messages: msgs };
      if (modelo.startsWith('openai/gpt-oss')) corpo.reasoning_effort = 'low';
      let r;
      try { r = await fetch('https://api.groq.com/openai/v1/chat/completions', { method: 'POST', headers: h, body: JSON.stringify(corpo) }); }
      catch (e) { j.step = rotulo + ' — sem internet, tentando de novo'; await dormir(5000); continue; }
      if (r.status === 429 || r.status === 503) {
        const txt = await r.text();
        if (/per day|\(TPD\)|\(RPD\)/i.test(txt)) throw new Error('Groq: o limite DIÁRIO do plano grátis acabou. Tente amanhã ou use o Gemini.');
        const m = txt.match(/try again in (?:(\d+)m)?([\d.]+)s/);
        let s = m ? (+(m[1] || 0)) * 60 + +m[2] : (+(r.headers.get('retry-after') || 0) || 20);
        for (let k = Math.ceil(s) + 2; k > 0; k--) { j.step = `${rotulo} — esperando o limite grátis do Groq (${k} s)`; await dormir(1000); }
        continue;
      }
      if (!r.ok) throw await erroHTTP('Groq', r);
      const c = (await r.json()).choices[0];
      if (c.finish_reason === 'length') { j.step = rotulo + ' — resposta cortada, tentando de novo'; continue; }
      try { return soJSON(c.message.content || ''); } catch (e) { j.step = rotulo + ' — resposta ilegível, tentando de novo'; }
    }
    throw new Error('Groq: não consegui uma resposta válida depois de várias tentativas. Tente de novo em 1 minuto.');
  }

  const normTxt = t => String(t).toLowerCase().normalize('NFD').replace(/[^a-z0-9 ]/g, '').replace(/\s+/g, ' ').trim();
  // fala igual ou com >= 75% das palavras iguais a uma das últimas 40 falas = repetida
  function quaseRepetida(t, script) {
    const a = new Set(normTxt(t).split(' ').filter(w => w.length > 2));
    for (const s of script.slice(-40)) {
      if (normTxt(s.t) === normTxt(t)) return true;
      const b = new Set(normTxt(s.t).split(' ').filter(w => w.length > 2));
      if (a.size < 4 || b.size < 4) continue;
      let c = 0; for (const w of a) if (b.has(w)) c++;
      if (c / Math.min(a.size, b.size) >= 0.75) return true;
    }
    return false;
  }

  async function viaGroq(chave, req, j, b) {
    const h = { 'content-type': 'application/json', authorization: 'Bearer ' + chave };
    const rm = await fetch('https://api.groq.com/openai/v1/models', { headers: h });
    if (!rm.ok) throw await erroHTTP('Groq', rm);
    const ids = ((await rm.json()).data || []).map(m => m.id);
    const modelo = ['openai/gpt-oss-120b', 'llama-3.3-70b-versatile', 'openai/gpt-oss-20b'].find(m => ids.includes(m));
    if (!modelo) throw new Error('Nenhum modelo bom do Groq liberado para essa chave.');
    const min = Math.max(1, +b.minutos || 10), N = Math.max(1, Math.round(min / 2)), palavras = Math.round(min * 140 / N);
    const sys = { role: 'system', content: req.system };
    if (N === 1) {
      const d = await groqPedir(h, modelo, [sys, { role: 'user', content: req.user_json }], j, 'IA escrevendo o roteiro', 16000);
      return { texto: JSON.stringify(d) };
    }
    const plano = await groqPedir(h, modelo, [sys, { role: 'user', content: req.user +
      `\n\nANTES das falas, faça o PLANO do vídeo inteiro dividido em ${N} partes de duração igual (uns ${Math.round(min / N * 10) / 10} min cada). ` +
      'Responda SOMENTE JSON: {"title":"...","title_card":["linha 1","linha 2"],"hud":[["icone","unidade"],["icone","unidade"],["icone","unidade"]],' +
      '"hud_inicial":[1,0,0,0],"end_card":{"question":"...","a":"...","b":"..."},"partes":[{"resumo":"o que acontece nesta parte, com dias, números e a virada","clima":"..."}]}. ' +
      'A parte 1 tem o gancho (um dia perto do clímax, com o dilema) e a volta pro dia um. A última parte tem o clímax que resolve o dilema do gancho, com um custo real. ' +
      'Cada parte do meio: um problema concreto, uma solução engenhosa e uma consequência. Um elemento que volta e paga no final.' }], j, `IA planejando o roteiro (1 de ${N + 1})`, 8000);
    const partes = (plano.partes || []).slice(0, N);
    while (partes.length < N) partes.push({ resumo: 'continue a história rumo ao clímax' });
    const itemSchema = JSON.stringify(req.schema.properties.script.items);
    let script = [];
    for (let k = 0; k < N; k++) {
      j.progress = (k + 1) / (N + 1);
      const ult = script.slice(-4).map(s => s.t).join(' / ');
      const hu = [...script].reverse().find(s => Array.isArray(s.h) && s.h.length === 4);
      const u = req.user + `\n\n(IGNORE a duração total acima: você está escrevendo uma parte só.)\nPLANO DO VÍDEO (siga à risca): ${JSON.stringify(plano)}\n\n` +
        `Escreva SOMENTE a parte ${k + 1} de ${N}: ${partes[k].resumo}. Cerca de ${palavras} palavras de narração (${Math.round(palavras / 20)} a ${Math.round(palavras / 13)} falas). ` +
        (k === 0 ? 'Comece pelo gancho, depois um plano k="title" com a frase de voltar pro dia um, e comece o dia um. ' :
                   `Continue exatamente de onde parou. Últimas falas já escritas: "${ult}". HUD atual: ${JSON.stringify(hu ? hu.h : plano.hud_inicial || [1, 0, 0, 0])}. Não repita o gancho nem o título. `) +
        (k === N - 1 ? 'Feche com o clímax que resolve o dilema do gancho e termine com UMA fala em plano k="end_card" com a pergunta ao público. ' : 'NÃO termine a história e NÃO use end_card. ') +
        'REGRAS: os dias só andam pra frente (nunca volte a um dia já narrado depois do gancho); os números do HUD mudam de forma coerente com o que acontece; ' +
        'não invente personagem, objeto ou lugar sem apresentá-lo; tudo que aparece precisa ter sido conseguido antes; nada de magia ou solução impossível; ' +
        'narre em segunda pessoa no presente ("você abre", "você percebe"); nunca diga "HUD", "painel" ou "tela"; cada fala traz uma informação nova, sem repetir ideia de falas anteriores. ' +
        'Cada novo dia começa com uma fala que abre com "Dia <número por extenso>." e com h = [dia, recurso1, recurso2, recurso3] atualizado; nos planos cena/dentro preencha sempre lugar, tod e abrigo/tipo nos params. ' +
        `\n\nResponda SOMENTE JSON {"script":[...]} em que cada item segue este esquema: ${itemSchema}`;
      const d = await groqPedir(h, modelo, [sys, { role: 'user', content: u }], j, `IA escrevendo a parte ${k + 1} de ${N} (${k + 2} de ${N + 1})`, 12000);
      for (const s of d.script || []) {   // o modelo grátis às vezes repete (ou quase repete) falas anteriores
        if (!s || !s.t || String(s.t).trim().length < 3 || (k < N - 1 && s.k === 'end_card')) continue;
        if (k > 0 && s.k === 'title') continue;   // título só uma vez, no começo
        if (quaseRepetida(s.t, script)) continue;
        script.push(s);
      }
    }
    return { texto: JSON.stringify({ title: plano.title, title_card: plano.title_card, hud: plano.hud, end_card: plano.end_card, script }) };
  }

  async function viaClaude(chave, req, j) {
    const r = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-api-key': chave, 'anthropic-version': '2023-06-01',
                 'anthropic-beta': 'server-side-fallback-2026-07-01', 'anthropic-dangerous-direct-browser-access': 'true' },
      body: JSON.stringify({ model: req.model, max_tokens: 64000, stream: true, fallbacks: 'default',
        output_config: { effort: 'high', format: { type: 'json_schema', schema: req.schema } },
        system: req.system, messages: [{ role: 'user', content: req.user }] }),
    });
    if (!r.ok) throw await erroHTTP('Claude', r);
    let texto = '', parada = null;
    await lerSSE(r, d => {
      if (d.type === 'content_block_delta' && d.delta.type === 'text_delta') { texto += d.delta.text; j.step = `IA escrevendo o roteiro (${texto.length} caracteres)`; }
      if (d.type === 'message_delta' && d.delta.stop_reason) parada = d.delta.stop_reason;
      if (d.type === 'error') throw new Error('Claude: ' + d.error.message);
    });
    return { texto, cortado: parada === 'max_tokens', recusou: parada === 'refusal' };
  }

  async function roteiroIA(j, b, slug) {
    const p = provedor(), chave = chaveDe(p);
    if (!chave) throw new Error(`Falta a chave do ${PROV[p].nome.split(' ')[0]}. Coloque em "Configurações" (no fim da página). ${PROV[p].dica}`);
    const req = await M('pedidoIA', { mundo: b.mundo, premissa: b.premissa, minutos: b.minutos || 10 });
    j.step = 'IA escrevendo o roteiro (1 a 3 minutos)';
    const FN = { gemini: viaGemini, groq: viaGroq, claude: viaClaude };
    let r;
    try { r = await FN[p](chave, req, j, b); }
    catch (e) {   // limite/erro de um provedor grátis: tenta o outro, se a chave dele existir
      const outro = ['gemini', 'groq'].find(q => q !== p && chaveDe(q));
      if (!outro || p === 'claude') throw e;
      j.step = `${PROV[p].nome.split(' ')[0]} falhou (${String(e.message || e).slice(0, 80)}) — tentando com o ${PROV[outro].nome.split(' ')[0]}`;
      await dormir(2500);
      try { r = await FN[outro](chaveDe(outro), req, j, b); }
      catch (e2) { throw new Error(`${e.message || e} | E o ${PROV[outro].nome.split(' ')[0]} também falhou: ${e2.message || e2}`); }
    }
    if (r.recusou) throw new Error('A IA recusou essa premissa. Tente reformular.');
    if (r.cortado) throw new Error('O roteiro ficou longo demais e foi cortado. Peça uma duração menor.');
    let n;
    try { n = await M('salvarIA', { slug, mundo: b.mundo, texto: r.texto, voz: b.voz }); }
    catch (e) { throw new Error('A IA devolveu um roteiro que não consegui ler (' + String(e.message || e).split('\n').pop().slice(0, 160) + '). Tente de novo.'); }
    return { slug, falas: n };
  }

  async function renderizar(j, slug) {
    const d = await M('projeto', { slug });
    const falas = d.script.map(s => s.t), vz = d.voz && d.voz.startsWith('piper') ? d.voz : VOZES.padrao;
    for (let i = 0; i < falas.length; i++) {
      j.step = `gerando a narração (${i + 1} de ${falas.length})`; j.progress = 0.1 * i / falas.length;
      const vv = (window.AndroidApp ? 'nativa-' : 'web-') + vz + '-v2';
      if (await M('vozOk', { slug, i, texto: falas[i], voz: vv })) continue;   // fala igual: reaproveita
      let wav = await V(falas[i], vz);
      if (silencioso(wav) && window.AndroidApp) {   // voz nativa voltou muda: tenta a voz do navegador
        j.step = `a voz do aparelho saiu muda na fala ${i + 1}, tentando a outra voz`;
        wav = await new Promise((res, rej) => { const id = ++seq; pend[id] = { res, rej }; voz.postMessage({ id, voz: vz, texto: falas[i] }); });
      }
      if (silencioso(wav)) throw new Error(`A narração da fala ${i + 1} saiu sem som. O vídeo não foi feito para não sair mudo. Feche e abra o app e tente de novo.`);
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
      if (p === '/api/new') {   // o slug sai antes do job: a tela abre o projeto por ele quando a IA terminar
        const p0 = provedor();
        if (!chaveDe(p0)) throw new Error(`Falta a chave do ${PROV[p0].nome.split(' ')[0]}. Coloque em "Configurações" (no fim da página). ${PROV[p0].dica}`);
        const slug = await M('novoSlug', { nome: b.nome || b.premissa || 'video' });
        return resp({ ...job(j => roteiroIA(j, b, slug)), slug });
      }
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
      <label>IA que escreve os roteiros</label>
      <select id="provIA">${Object.entries(PROV).map(([k, v]) => `<option value="${k}">${v.nome}</option>`).join('')}</select>
      <label style="margin-top:10px">Chave da API (fica guardada só neste celular)</label>
      <div class="row"><div><input id="chaveIA" type="password" placeholder="cole a chave aqui"></div><div style="flex:0"><button class="sec" id="btnChave">Salvar chave</button></div></div>
      <p class="muted" id="dicaIA"></p>
      <p class="muted">Sem chave você ainda pode abrir os projetos, editar as falas, ver prévias e renderizar. Os vídeos ficam no app; use “Salvar na galeria” embaixo de cada vídeo.</p></div>`;
    home.appendChild(cfg);
    const selP = document.getElementById('provIA'), inK = document.getElementById('chaveIA');
    const mostra = () => { inK.value = chaveDe(selP.value) ? '••••••••' : ''; document.getElementById('dicaIA').textContent = PROV[selP.value].dica; };
    selP.value = provedor(); mostra();
    selP.onchange = () => { localStorage.setItem('provedor_ia', selP.value); mostra(); };
    document.getElementById('btnChave').onclick = () => {
      const v = inK.value.trim();
      if (v && !v.startsWith('••')) { localStorage.setItem('chave_' + selP.value, v); localStorage.setItem('provedor_ia', selP.value); alert('Chave salva neste aparelho.'); }
      mostra();
    };
    document.querySelectorAll('#home p.muted').forEach(p => { if (p.textContent.includes('ant auth login')) p.textContent = 'A IA usa o Gemini (grátis) por padrão. Coloque a chave em Configurações, no fim da página.'; });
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


// barra de copiar/colar: o menu de segurar do WebView não aparecia direito no app
(function () {
  const bar = document.createElement('div');
  bar.style.cssText = 'position:fixed;left:0;right:0;bottom:0;z-index:20;display:none;gap:8px;padding:8px 10px;background:#241f33;border-top:1px solid #3a3350;justify-content:center';
  bar.innerHTML = '<button data-a="colar">Colar</button><button data-a="copiar">Copiar</button><button data-a="limpar">Limpar</button>';
  bar.querySelectorAll('button').forEach(b => b.style.cssText = 'flex:1;max-width:140px;padding:10px;font:600 15px Inter,sans-serif;border-radius:10px;border:0;background:#fcc93c;color:#14111c');
  document.addEventListener('DOMContentLoaded', () => document.body.appendChild(bar));
  let alvo = null;
  const campo = e => e && (e.tagName === 'TEXTAREA' || (e.tagName === 'INPUT' && /text|password|search|url|number|^$/.test(e.type)));
  document.addEventListener('focusin', e => { if (campo(e.target)) { alvo = e.target; bar.style.display = 'flex'; } });
  document.addEventListener('focusout', () => setTimeout(() => { if (!campo(document.activeElement)) bar.style.display = 'none'; }, 150));
  bar.addEventListener('pointerdown', e => e.preventDefault());   // não tira o foco do campo
  bar.addEventListener('click', async e => {
    const a = e.target.dataset && e.target.dataset.a; if (!a || !alvo) return;
    const fire = () => alvo.dispatchEvent(new Event('input', { bubbles: true }));
    if (a === 'colar') {
      let t = '';
      try { t = window.AndroidApp && AndroidApp.colar ? AndroidApp.colar() : await navigator.clipboard.readText(); } catch (_) { }
      if (!t) return;
      const i = alvo.selectionStart == null ? alvo.value.length : alvo.selectionStart, f = alvo.selectionEnd == null ? i : alvo.selectionEnd;
      alvo.setRangeText(t, i, f, 'end'); fire();
    } else if (a === 'copiar') {
      const sel = alvo.selectionStart !== alvo.selectionEnd ? alvo.value.slice(alvo.selectionStart, alvo.selectionEnd) : alvo.value;
      try { window.AndroidApp && AndroidApp.copiar ? AndroidApp.copiar(sel) : await navigator.clipboard.writeText(sel); } catch (_) { }
    } else if (a === 'limpar') { alvo.value = ''; fire(); }
  });
})();
