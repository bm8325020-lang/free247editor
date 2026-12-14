"""Biblioteca de sons (sonoteca) do estúdio.
Sons grátis com licença CC0 (domínio público, uso comercial liberado, sem crédito obrigatório) do OpenGameArt.org.
  python3 studio/sonoteca.py baixar   -> baixa os pacotes CC0 para studio/sons/_bruto/
  python3 studio/sonoteca.py montar   -> escolhe, corta, normaliza e grava studio/sons/<id>_<n>.wav + catalogo.json
  python3 studio/sonoteca.py lista    -> mostra o catálogo
Você também pode jogar seus próprios .wav/.mp3 em studio/sons/extra/<id>.wav: entram no catálogo no próximo 'montar'."""
import os, sys, re, json, glob, subprocess, zipfile, urllib.request
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SONS = os.path.join(HERE, 'sons')
BRUTO = os.path.join(SONS, '_bruto')
CAT = os.path.join(SONS, 'catalogo.json')
SR = 44100
UA = {'User-Agent': 'Mozilla/5.0'}

PACOTES = ['16-monster-growls', 'enemy-sounds', '100-cc0-metal-and-wood-sfx', '100-cc0-sfx', '100-cc0-sfx-2',
           '202-more-sound-effects', '30-cc0-sfx-loops', 'alarm-2', 'sirens-and-alarm-noise', 'helicopter-sfx',
           'helicopter-sounds', 'air-whoosh', '18-random-video-game-sound-effects', 'footsteps-0', '80-cc0-creature-sfx',
           'door-open-door-close-set', 'storm-siren', 'rain-long-thunder', '75-cc0-breaking-falling-hit-sfx',
           '25-cc0-bang-firework-sfx', 'crowd-shoutingspeaking-ambience', 'heartbeat-sounds',
           'frequency-static-sound-effects', 'rpg-sound-pack']

# músicas (CC0) por clima — a IA escolhe uma por trecho do vídeo
MUSICAS = ['creepy', 'dark-forest-theme', 'tragic-ambient-main-menu', 'zombies-march', 'mysterious-ambience-song21',
           'i-swear-i-saw-it-background-track', 'vampires-piano', 'next-to-you', 'happy-lullaby-song17',
           'the-field-of-dreams', 'snowfall', 'fast-fight-battle-music-looped', 'battle-theme-a', 'eye-of-the-storm',
           'insistent-background-loop', 'cave-theme', 'bossa-nova', 'chill-lofi-inspired', 'enchanted-tiki-86',
           'town-theme-rpg', 'menu-music', 'bleeding-out',
           'ambient-horror-track-01', 'dark-cavern-ambient', 'evil-approach', 'epic-endgame-cinematic', 'it-takes-a-hero',
           'entry-of-the-gladiators-march-of-triumph', 'dreaming-of-victory', 'forgotten-victory', 'the-heros-passing',
           'emotional-piano-loop', 'emotional-deluge', 'at-the-end-of-hope',
           'darkest-hour', 'bad-thing-happen', 'deliberate-concealment']

# id: (descrição para a IA, padrões de arquivo dentro de _bruto, máx. variações, duração máx. em s)
ESCOLHA = {
    'porta_batida':     ('socos/batidas fortes numa porta de madeira', ['*/wood_hit_0[1-6].ogg', '*/wood_slam_*.ogg'], 5, 3),
    'porta_abrindo':    ('porta abrindo', ['100-cc0-sfx/*door_open*.ogg', '*/door_open_01.ogg'], 3, 3),
    'porta_fechando':   ('porta batendo ao fechar', ['100-cc0-sfx/door_close_*.ogg', '*/wood_close_*.ogg'], 3, 3),
    'rangido':          ('madeira/porta rangendo (suspense)', ['*/wood_squeak_*.ogg'], 3, 4),
    'metal_batida':     ('pancada em metal / grade de aço', ['*/metal_slam_*.ogg', '*/metal_hit_*.ogg', '*/bfh1_metal_hit_*.ogg'], 4, 3),
    'vidro_quebrando':  ('vidro quebrando', ['*/bfh1_glass_breaking_*.ogg', '100-cc0-sfx/glass_0*.ogg'], 4, 3),
    'objeto_caindo':    ('objeto caindo no chão', ['*/bfh1_falling_*.ogg', '*/bfh1_metal_falling_*.ogg'], 4, 3),
    'madeira_quebrando': ('madeira quebrando / barricada cedendo', ['*/bfh1_wood_breaking_*.ogg'], 3, 3),
    'zumbi_rosnado':    ('rosnado de zumbi/monstro', ['16-monster-growls/*/monster.*.ogg', '16-monster-growls/monster.*.ogg'], 6, 3),
    'criatura':         ('gemido/rugido de criatura', ['80-cc0-creature-sfx/*/monster_*.ogg', '80-cc0-creature-sfx/*/roar_*.ogg'], 5, 3),
    'grito':            ('grito de susto', ['80-cc0-creature-sfx/*/scream_*.ogg'], 2, 3),
    'tosse':            ('tosse (doença)', ['80-cc0-creature-sfx/*/cough_*.ogg'], 3, 3),
    'passos':           ('passos', ['footsteps-0/*.ogg', '*/sfx100v2_footstep_*.ogg'], 5, 4),
    'whoosh':           ('whoosh de transição', ['air-whoosh/*.wav', '18-random-video-game-sound-effects/*/whoosh*.wav'], 3, 2),
    'impacto':          ('batida grave de impacto', ['18-random-video-game-sound-effects/*/thump.wav', '*/bfh1_hit_*.ogg'], 5, 2),
    'tiro':             ('tiro', ['25-cc0-bang-firework-sfx/*/shot_*.ogg', '100-cc0-sfx/shot_*.ogg'], 3, 2),
    'explosao':         ('explosão', ['25-cc0-bang-firework-sfx/*/cannon_*.ogg', '25-cc0-bang-firework-sfx/*/bang_*.ogg'], 4, 4),
    'fogos':            ('fogos de artifício', ['25-cc0-bang-firework-sfx/*/fw_0*.ogg'], 3, 4),
    'helicoptero':      ('helicóptero passando', ['helicopter-sfx/*.ogg', 'helicopter-sounds/*.mp3'], 2, 8),
    'sirene':           ('sirene de emergência', ['sirens-and-alarm-noise/*.mp3', 'storm-siren/*.ogg'], 2, 8),
    'alarme':           ('alarme / alarme de carro', ['alarm-2/*.wav', '30-cc0-sfx-loops/*/alarm_0*.ogg'], 4, 5),
    'chuva_trovao':     ('chuva forte com trovão', ['rain-long-thunder/*.ogg'], 1, 12),
    'chuva':            ('chuva', ['30-cc0-sfx-loops/*/rain.ogg'], 1, 12),
    'multidao':         ('multidão gritando / caos na rua', ['crowd-shoutingspeaking-ambience/*.ogg'], 1, 10),
    'coracao':          ('batimento cardíaco (tensão)', ['heartbeat-sounds/*.wav'], 4, 8),
    'estatica':         ('chiado de rádio/TV sem sinal', ['frequency-static-sound-effects/*/static*.wav', 'frequency-static-sound-effects/static*.wav'], 4, 4),
    'telefone':         ('telefone tocando', ['202-more-sound-effects/*/Phone*.wav', '202-more-sound-effects/Phone*.wav'], 3, 4),
    'chaves':           ('molho de chaves', ['*/keys_0*.ogg'], 3, 2),
    'sino':             ('sino / campainha', ['100-cc0-sfx/bell_*.ogg'], 3, 3),
    'agua':             ('água espirrando', ['100-cc0-sfx/splash_*.ogg'], 2, 3),
    'ambiente_sinistro': ('ambiente sinistro de fundo', ['30-cc0-sfx-loops/*/ambient_0*.ogg', '30-cc0-sfx-loops/*/weird_0*.ogg'], 4, 12),
    'interruptor':      ('interruptor / clique de lanterna', ['100-cc0-sfx/switch_*.ogg', '*/sfx100v2_switch_*.ogg'], 3, 1),
    'maquina':          ('gerador / máquina funcionando', ['30-cc0-sfx-loops/*/machine_0[1-4].ogg'], 3, 8),
}

# pacote -> clima. Climas: tenso, triste, esperanca, acao, leve, misterio
CLIMA = {
    'zombies-march': 'tenso', 'insistent-background-loop': 'tenso', 'creepy': 'tenso', 'dark-forest-theme': 'misterio',
    'mysterious-ambience-song21': 'misterio', 'cave-theme': 'misterio', 'i-swear-i-saw-it-background-track': 'misterio',
    'tragic-ambient-main-menu': 'triste', 'vampires-piano': 'triste', 'next-to-you': 'triste', 'bleeding-out': 'triste',
    'happy-lullaby-song17': 'esperanca', 'the-field-of-dreams': 'esperanca', 'snowfall': 'esperanca',
    'fast-fight-battle-music-looped': 'acao', 'battle-theme-a': 'acao', 'eye-of-the-storm': 'acao',
    'ambient-horror-track-01': 'terror', 'dark-cavern-ambient': 'terror', 'evil-approach': 'terror',
    'epic-endgame-cinematic': 'conquista', 'it-takes-a-hero': 'conquista', 'entry-of-the-gladiators-march-of-triumph': 'conquista',
    'dreaming-of-victory': 'conquista', 'forgotten-victory': 'conquista',
    'the-heros-passing': 'sacrificio', 'emotional-piano-loop': 'sacrificio', 'emotional-deluge': 'sacrificio', 'at-the-end-of-hope': 'sacrificio',
    'darkest-hour': 'tenso', 'bad-thing-happen': 'tenso', 'deliberate-concealment': 'tenso',
    'bossa-nova': 'leve', 'chill-lofi-inspired': 'leve', 'enchanted-tiki-86': 'leve', 'town-theme-rpg': 'leve', 'menu-music': 'leve',
}
CLIMA_DESC = {
    'tenso': 'perigo, ameaça, corrida contra o tempo', 'misterio': 'estranho, escuro, algo está errado',
    'triste': 'perda, solidão, derrota', 'esperanca': 'alívio, plano que dá certo, resgate',
    'terror': 'pavor, algo horrível por perto, jumpscare iminente',
    'conquista': 'vitória, conquista, virada épica, "consegui"',
    'sacrificio': 'alguém se sacrifica, despedida, momento solene e emocionante',
    'acao': 'fuga, luta, clímax rápido', 'leve': 'começo calmo, humor, rotina, bastidores',
}
MUS_SR = 32000

def montar_musica(max_por_clima=2, dur=48):
    """decodifica as músicas CC0, corta num trecho de `dur` s (início sem silêncio, fade no fim),
    normaliza e grava studio/sons/musica/<clima>_<n>.wav (mono 32 kHz). Retorna o catálogo."""
    pasta = os.path.join(SONS, 'musica'); os.makedirs(pasta, exist_ok=True)
    for f in glob.glob(os.path.join(pasta, '*.wav')):
        os.remove(f)
    cat = {}
    for pack, clima in CLIMA.items():
        if len(cat.get(clima, [])) >= max_por_clima:
            continue
        arqs = []
        for ext in ('ogg', 'mp3', 'wav', 'flac'):
            arqs += glob.glob(os.path.join(BRUTO, pack, f'**/*.{ext}'), recursive=True)
        arqs = [a for a in arqs if not re.search(r'preview|sample|demo', os.path.basename(a), re.I)]
        arqs.sort(key=lambda a: -os.path.getsize(a))
        for a in arqs[:1]:
            out = subprocess.run(['ffmpeg', '-v', 'error', '-i', a, '-f', 'f32le', '-ac', '1', '-ar', str(MUS_SR), '-'], capture_output=True).stdout
            x = np.frombuffer(out, np.float32).copy()
            if len(x) < 8 * MUS_SR:
                continue
            nz = np.where(np.abs(x) > 0.01)[0]
            if len(nz):
                x = x[nz[0]:]
            x = x[:int(dur * MUS_SR)]
            f = int(2.5 * MUS_SR); x[-f:] *= np.linspace(1, 0, f)
            x = x / (np.abs(x).max() + 1e-9) * 0.9
            n = len(cat.setdefault(clima, [])) + 1
            nome = f'{clima}_{n}.wav'
            import wave
            with wave.open(os.path.join(pasta, nome), 'wb') as w:
                w.setnchannels(1); w.setsampwidth(2); w.setframerate(MUS_SR)
                w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
            cat[clima].append({'arquivo': 'musica/' + nome, 'dur': round(len(x) / MUS_SR, 1),
                               'fonte': f'https://opengameart.org/content/{pack}', 'licenca': 'CC0'})
    json.dump(cat, open(os.path.join(SONS, 'musicas.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    return cat

def musicas():
    p = os.path.join(SONS, 'musicas.json')
    return json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}

def musica_audio(clima, k=0):
    v = musicas().get(clima)
    if not v:
        return None
    arq = v[k % len(v)]['arquivo']
    if arq not in _CACHE:
        _CACHE[arq] = decode(os.path.join(SONS, arq))
    return _CACHE[arq]

def baixar(lista=None):
    os.makedirs(BRUTO, exist_ok=True)
    for pg in (lista or PACOTES + MUSICAS):
        d = os.path.join(BRUTO, pg)
        if os.path.isdir(d) and os.listdir(d):
            continue
        h = urllib.request.urlopen(urllib.request.Request(f'https://opengameart.org/content/{pg}', headers=UA), timeout=60).read().decode('utf-8', 'ignore')
        lic = h[h.find('License(s):'):][:3000]
        if 'CC0' not in lic:
            print('pulei (não é CC0):', pg); continue
        os.makedirs(d, exist_ok=True)
        for f in sorted(set(re.findall(r'https://opengameart.org/sites/default/files/[^"\' ]+\.(?:zip|ogg|wav|mp3|flac)', h))):
            if '/styles/' in f or 'audio_preview' in f:
                continue
            dst = os.path.join(d, os.path.basename(f).replace('%20', '_').replace('%40', '@'))
            urllib.request.urlretrieve(f, dst)
            if dst.endswith('.zip'):
                with zipfile.ZipFile(dst) as z:
                    z.extractall(os.path.join(d, 'x'))
        print('ok', pg)

def decode(path):
    out = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True).stdout
    return np.frombuffer(out, np.float32).copy()

def limpar(x, maxdur):
    if not len(x):
        return x
    thr = np.abs(x).max() * 0.02
    nz = np.where(np.abs(x) > thr)[0]
    if not len(nz):
        return x[:0]
    x = x[max(0, nz[0] - int(0.005 * SR)): nz[-1] + int(0.05 * SR)]
    L = int(maxdur * SR)
    if len(x) > L:
        x = x[:L]; f = int(0.25 * SR); x[-f:] *= np.linspace(1, 0, f)
    return x / (np.abs(x).max() + 1e-9) * 0.9

def write_wav(path, x):
    import wave
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())

def montar():
    cat = {}
    for f in glob.glob(os.path.join(SONS, '*.wav')):
        os.remove(f)
    for sid, (desc, pats, n, maxdur) in ESCOLHA.items():
        files = []
        for p in pats:
            files += sorted(glob.glob(os.path.join(BRUTO, p)) + glob.glob(os.path.join(BRUTO, '*', p)) + glob.glob(os.path.join(BRUTO, p.replace('*/', '*/x/', 1))))
        seen, var = set(), []
        for f in files:
            if f in seen or 'prev' in os.path.basename(f).lower() or 'demo' in os.path.basename(f).lower():
                continue
            seen.add(f)
            x = limpar(decode(f), maxdur)
            if len(x) < 0.05 * SR:
                continue
            out = f'{sid}_{len(var) + 1}.wav'
            write_wav(os.path.join(SONS, out), x)
            pack = os.path.relpath(f, BRUTO).split(os.sep)[0]
            var.append({'arquivo': out, 'dur': round(len(x) / SR, 2), 'fonte': f'https://opengameart.org/content/{pack}', 'licenca': 'CC0'})
            if len(var) >= n:
                break
        if var:
            cat[sid] = {'descricao': desc, 'variacoes': var}
    # sons próprios do usuário
    for f in sorted(glob.glob(os.path.join(SONS, 'extra', '*'))):
        sid = re.sub(r'[^a-z0-9_]', '_', os.path.splitext(os.path.basename(f))[0].lower())
        x = limpar(decode(f), 20)
        if len(x):
            out = f'{sid}_x.wav'; write_wav(os.path.join(SONS, out), x)
            cat.setdefault(sid, {'descricao': sid.replace('_', ' ') + ' (som próprio)', 'variacoes': []})['variacoes'].append(
                {'arquivo': out, 'dur': round(len(x) / SR, 2), 'fonte': 'próprio', 'licenca': 'do usuário'})
    json.dump(cat, open(CAT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    return cat

def catalogo():
    return json.load(open(CAT, encoding='utf-8')) if os.path.exists(CAT) else {}

def guia():
    """texto para o prompt da IA"""
    c = catalogo()
    if not c:
        return ''
    linhas = [f'- {k}: {v["descricao"]}' for k, v in c.items()]
    try:
        import fx
        linhas += [f'- {k}: {d}' for k, d in fx.MEME.items()]
    except Exception:
        pass
    return ('Biblioteca de sons (use em params.sons = [{"som": id, "em": 0.0-1.0 (momento dentro da fala), "vol": 0.3-1.0}], '
            '1 a 3 sons por fala, sempre que combinar com a ação; os de meme servem para o "soco" da piada ou do susto):\n' + '\n'.join(linhas)
            + '\n\nMúsica de fundo (params.musica no plano onde o clima muda; vale até a próxima troca; "nenhuma" = silêncio):\n'
            + '\n'.join(f'- {k}: {v}' for k, v in CLIMA_DESC.items() if k in musicas() or not musicas()))

_CACHE = {}
def audio(sid, k=0):
    """amostras float32 44.1k de uma variação (k escolhe qual; gira entre elas)."""
    c = catalogo().get(sid)
    if not c:
        return None
    v = c['variacoes'][k % len(c['variacoes'])]['arquivo']
    if v not in _CACHE:
        _CACHE[v] = decode(os.path.join(SONS, v))
    return _CACHE[v]

if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'lista'
    if cmd == 'baixar':
        baixar()
    elif cmd == 'montar':
        c = montar(); print(len(c), 'sons,', sum(len(v['variacoes']) for v in c.values()), 'variações')
        m = montar_musica(); print({k: len(v) for k, v in m.items()}, 'músicas por clima')
    else:
        for k, v in catalogo().items():
            print(f'{k:18s} {len(v["variacoes"])}x  {v["descricao"]}')
