"""Estúdio: app local para criar vídeos "Dia 1 ao Dia 100".
  python3 studio/app.py      -> abra http://localhost:8247
Fluxo: premissa -> roteiro (IA ou manual) -> revisar/editar -> prévia -> renderizar -> outbox/."""
import json, os, sys, threading, subprocess, uuid, time, datetime, shutil, traceback
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, unquote

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PROJECTS = os.path.join(ROOT, 'projects')
OUTBOX = os.path.join(ROOT, 'outbox')
sys.path.insert(0, HERE)
import worlds, roteirista, sonoteca, tts
SONS = os.path.join(HERE, 'sons')

JOBS = {}

def job(fn, *a):
    jid = uuid.uuid4().hex[:8]
    JOBS[jid] = {'status': 'rodando', 'step': 'começando', 'progress': 0.0, 'log': '', 'result': None}
    def run():
        try:
            JOBS[jid]['result'] = fn(JOBS[jid], *a)
            JOBS[jid]['status'] = 'pronto'; JOBS[jid]['progress'] = 1.0
        except Exception as e:
            JOBS[jid]['status'] = 'erro'; JOBS[jid]['log'] += f'\n{e}\n' + traceback.format_exc()[-1500:]
    threading.Thread(target=run, daemon=True).start()
    return jid

def proj_dir(slug):
    p = os.path.realpath(os.path.join(PROJECTS, slug))
    if not p.startswith(os.path.realpath(PROJECTS) + os.sep):
        raise ValueError('projeto inválido')
    return p

def sh(j, cmd, step, base, span):
    """roda um comando do estúdio e atualiza o progresso a partir das linhas 'NN%'."""
    j['step'] = step
    p = subprocess.Popen([sys.executable] + cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    for ln in p.stdout:
        ln = ln.strip()
        if ln.endswith('%') and ln[:-1].isdigit():
            j['progress'] = base + span * int(ln[:-1]) / 100
        else:
            j['log'] += ln + '\n'
    if p.wait() != 0:
        raise RuntimeError(f'falhou em: {step}')

def do_write(j, slug, world, premise, minutes, voz=None):
    j['step'] = 'IA escrevendo o roteiro (1 a 3 minutos)'
    d = roteirista.write(proj_dir(slug), world, premise, minutes)
    if voz in tts.VOZES:
        d['voz'] = voz
        json.dump(d, open(os.path.join(proj_dir(slug), 'roteiro.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    return {'slug': slug, 'falas': len(d['script'])}

def do_render(j, slug):
    pd = proj_dir(slug)
    rel = os.path.relpath(pd, ROOT)
    sh(j, ['studio/tts.py', rel], 'gerando a narração', 0.0, 0.1)
    j['progress'] = 0.1
    sh(j, ['studio/mix.py', rel], 'mixando trilha e ambiência', 0.1, 0.05)
    j['progress'] = 0.15
    sh(j, ['studio/render.py', rel, 'video'], 'desenhando e renderizando os quadros', 0.15, 0.8)
    j['step'] = 'juntando vídeo e áudio'
    os.makedirs(OUTBOX, exist_ok=True)
    n = 1
    today = datetime.date.today().isoformat()
    while os.path.exists(os.path.join(OUTBOX, f'{slug}-{today}-v{n}.mp4')):
        n += 1
    out = os.path.join(OUTBOX, f'{slug}-{today}-v{n}.mp4')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', os.path.join(pd, 'build', 'video.mp4'), '-i', os.path.join(pd, 'build', 'audio.wav'),
                    '-c:v', 'copy', '-c:a', 'aac', '-b:a', '160k', '-shortest', out], check=True)
    return {'video': '/outbox/' + os.path.basename(out)}

def do_preview(j, slug):
    j['step'] = 'desenhando prévias'
    import render
    files, total = render.preview(proj_dir(slug))
    return {'images': [f'/projects/{slug}/build/preview/{os.path.basename(f)}?t={int(time.time())}' for f in files],
            'duracao': round(total)}

def do_amostra(j, voz):
    """gera (uma vez) uma amostra curta de cada voz em studio/voices/amostras/."""
    j['step'] = 'gerando amostra da voz'
    pasta = os.path.join(HERE, 'voices', 'amostras'); os.makedirs(pasta, exist_ok=True)
    wav = os.path.join(pasta, voz + '.wav'); mp3 = wav[:-4] + '.mp3'
    if not os.path.exists(mp3):
        tts.engine(voz).say('No dia doze, a lanterna apagou. Eu ouvi alguém batendo na porta dos fundos, e não era a minha mãe.', wav)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-b:a', '96k', mp3], check=True)
    return {'audio': '/amostra/' + voz + '.mp3'}

def list_projects():
    out = []
    if os.path.isdir(PROJECTS):
        for s in sorted(os.listdir(PROJECTS)):
            p = os.path.join(PROJECTS, s, 'roteiro.json')
            if os.path.exists(p):
                d = json.load(open(p, encoding='utf-8'))
                vids = sorted(f for f in os.listdir(OUTBOX) if f.startswith(s + '-') and f.endswith('.mp4')) if os.path.isdir(OUTBOX) else []
                out.append({'slug': s, 'title': d.get('title', s), 'world': d.get('world'), 'falas': len(d.get('script', [])),
                            'videos': ['/outbox/' + v for v in vids]})
    return out

class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, body, ctype='application/json'):
        if not isinstance(body, (bytes, bytearray)):
            body = json.dumps(body, ensure_ascii=False).encode()
        self.send_response(code); self.send_header('Content-Type', ctype); self.send_header('Content-Length', str(len(body)))
        self.end_headers(); self.wfile.write(body)

    def body(self):
        n = int(self.headers.get('Content-Length') or 0)
        return json.loads(self.rfile.read(n) or b'{}')

    def file(self, path):
        if not os.path.isfile(path):
            return self.send(404, {'erro': 'não encontrado'})
        ext = os.path.splitext(path)[1]
        ctype = {'.wav': 'audio/wav', '.mp3': 'audio/mpeg', '.png': 'image/png', '.mp4': 'video/mp4', '.html': 'text/html; charset=utf-8', '.json': 'application/json'}.get(ext, 'application/octet-stream')
        size = os.path.getsize(path)
        rng = self.headers.get('Range')
        if rng and ext == '.mp4':
            a, _, b = rng.replace('bytes=', '').partition('-')
            a = int(a); b = int(b) if b else size - 1
            self.send_response(206); self.send_header('Content-Type', ctype); self.send_header('Accept-Ranges', 'bytes')
            self.send_header('Content-Range', f'bytes {a}-{b}/{size}'); self.send_header('Content-Length', str(b - a + 1)); self.end_headers()
            with open(path, 'rb') as f:
                f.seek(a); left = b - a + 1
                while left > 0:
                    chunk = f.read(min(1 << 20, left))
                    if not chunk:
                        break
                    self.wfile.write(chunk); left -= len(chunk)
            return
        self.send_response(200); self.send_header('Content-Type', ctype); self.send_header('Content-Length', str(size))
        self.send_header('Accept-Ranges', 'bytes'); self.end_headers()
        with open(path, 'rb') as f:
            shutil.copyfileobj(f, self.wfile)

    def do_GET(self):
        u = urlparse(self.path); p = unquote(u.path)
        try:
            if p == '/':
                return self.file(os.path.join(HERE, 'web', 'index.html'))
            if p == '/api/projects':
                return self.send(200, list_projects())
            if p == '/api/worlds':
                return self.send(200, [{'id': k, 'guide': worlds.get(k).GUIDE} for k in worlds.WORLDS])
            if p.startswith('/api/project/'):
                slug = p.split('/')[3]
                return self.send(200, json.load(open(os.path.join(proj_dir(slug), 'roteiro.json'), encoding='utf-8')))
            if p == '/api/vozes':
                return self.send(200, {'padrao': tts.PADRAO, 'vozes': [{'id': k, 'nome': v[2]} for k, v in tts.VOZES.items()]})
            if p == '/api/sons':
                return self.send(200, sonoteca.catalogo())
            if p.startswith('/sons/'):
                return self.file(os.path.join(SONS, os.path.basename(p)))
            if p.startswith('/amostra/'):
                return self.file(os.path.join(HERE, 'voices', 'amostras', os.path.basename(p)))
            if p.startswith('/api/job/'):
                return self.send(200, JOBS.get(p.split('/')[3], {'status': 'desconhecido'}))
            if p.startswith('/outbox/'):
                f = os.path.realpath(os.path.join(OUTBOX, os.path.basename(p)))
                return self.file(f)
            if p.startswith('/projects/'):
                parts = p.split('/')
                f = os.path.realpath(os.path.join(proj_dir(parts[2]), *parts[3:]))
                if not f.startswith(proj_dir(parts[2])):
                    return self.send(403, {'erro': 'proibido'})
                return self.file(f)
            self.send(404, {'erro': 'não encontrado'})
        except Exception as e:
            self.send(500, {'erro': str(e)})

    def do_POST(self):
        p = urlparse(self.path).path
        try:
            b = self.body()
            if p == '/api/new':
                slug = roteirista.slugify(b.get('nome') or b.get('premissa', 'video'))
                if os.path.exists(os.path.join(PROJECTS, slug, 'roteiro.json')):
                    slug += '-' + uuid.uuid4().hex[:4]
                world = b.get('mundo', 'apocalipse')
                if world not in worlds.WORLDS:
                    return self.send(400, {'erro': 'mundo inválido'})
                return self.send(200, {'job': job(do_write, slug, world, b['premissa'], float(b.get('minutos', 10)), b.get('voz')), 'slug': slug})
            if p.startswith('/api/amostra/'):
                voz = p.split('/')[3]
                if voz not in tts.VOZES:
                    return self.send(400, {'erro': 'voz inválida'})
                return self.send(200, {'job': job(do_amostra, voz)})
            if p.startswith('/api/project/'):
                parts = p.split('/'); slug = parts[3]; action = parts[4] if len(parts) > 4 else ''
                if action == 'save':
                    d = b['roteiro']
                    assert isinstance(d.get('script'), list) and d['script'], 'roteiro sem falas'
                    json.dump(d, open(os.path.join(proj_dir(slug), 'roteiro.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
                    return self.send(200, {'ok': True})
                if action == 'preview':
                    return self.send(200, {'job': job(do_preview, slug)})
                if action == 'render':
                    return self.send(200, {'job': job(do_render, slug)})
            self.send(404, {'erro': 'não encontrado'})
        except Exception as e:
            self.send(400, {'erro': str(e)})

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 8247))
    print(f'Estúdio aberto em http://localhost:{port}')
    ThreadingHTTPServer(('127.0.0.1', port), H).serve_forever()
