"""Roteirista com IA: transforma uma premissa num roteiro.json que o motor sabe animar.
Usa a API do Claude (paga, centavos por roteiro). Credencial: `ant auth login` ou ANTHROPIC_API_KEY no .env.
  python3 studio/roteirista.py <pasta_do_projeto> <mundo> "<premissa>" [minutos]"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import worlds, sonoteca

MODEL = 'claude-opus-5-5'
NO_KEY = ('Sem credencial da API do Claude. Rode `ant auth login` no terminal, '
          'ou coloque ANTHROPIC_API_KEY=... no arquivo .env, e tente de novo.')
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def load_env():
    p = os.path.join(ROOT, '.env')
    if os.path.exists(p):
        for ln in open(p, encoding='utf-8'):
            ln = ln.strip()
            if ln and not ln.startswith('#') and '=' in ln:
                k, v = ln.split('=', 1)
                if v.strip() and k.strip() not in os.environ:
                    os.environ[k.strip()] = v.strip()

SYSTEM = """Você é roteirista de vídeos animados de sobrevivência "do Dia 1 ao Dia 100" para YouTube, em português do Brasil.
Você escreve histórias ORIGINAIS: nunca copie personagens, títulos ou enredos de vídeos ou obras existentes.

Estrutura que funciona nesse gênero:
- GANCHO (3 a 4 falas): começa num dia tenso perto do clímax, com um dilema claro entre duas escolhas. Depois um plano "title" e a frase "Mas pra entender como você veio parar aqui, a gente precisa voltar pro dia um."
- Narração em SEGUNDA PESSOA no PRESENTE ("Você sobe no doze, você vira a chave, o motor tosse e morre."): o espectador é o herói. Imersiva, sensorial e descritiva (cheiro, barulho, peso, medo), quase sem pausa, ritmo de uns 170 a 180 palavras por minuto. 12 a 24 palavras por fala: cada fala vira UMA imagem nova, então troque de plano em quase toda fala.
- Trilha: defina params.musica no primeiro plano e a cada mudança de clima da história (leve → misterio → tenso → terror → acao → conquista; sacrificio para despedidas e atos de coragem; triste para perdas), no máximo uma troca a cada 6 a 10 falas. Quando o herói arrisca a vida por alguém, use clima 'sacrificio'; ao vencer um grande obstáculo, 'conquista'; quando algo horrível está perto, 'terror'. Efeitos de meme (estouro, violino, trombone, disco, grilos, bateria...) só 1 ou 2 por minuto, no 'soco' da frase, nunca em cima de uma palavra importante.
- Use os efeitos do guia (tag, filtro sepia em lembranças, sfx com onomatopeias, impacto nos momentos de choque, plano itens quando a fala lista objetos). O vídeo precisa de uma referência visual nova a cada frase.
- Avance por dias marcados ("Dia catorze."), cada bloco com um problema concreto e uma solução engenhosa e plausível.
- Recursos contados num painel (HUD) com 3 números que mudam de forma COERENTE com a história (contas certas). A narração NUNCA fala "HUD", "painel" ou "tela": diga os números como parte da história. Use planos card_math para as contas importantes (valor, operação, resultado).
- Um elemento que volta várias vezes (regras escritas num caderno/papel, um objeto, uma frase) e paga no final.
- Pelo menos um personagem secundário com quem o herói cria laço. Um ponto mais baixo antes do fim.
- O clímax retoma o gancho e resolve o dilema. Final emocionante e curto.
- Última fala: plano end_card com uma pergunta ao público sobre o dilema ("E você? No dia X, você... ou...? Me conta nos comentários.").
- IMPORTANTE para a voz sintética: escreva TODOS os números por extenso na fala ("sessenta e três", "mil e duzentos litros"). Nos campos visuais (h, card_math, card_list) use algarismos.
- Varie o plano (k) quase toda fala; use 'face' para reações. Marque scene=true na primeira fala de cada novo dia/bloco.
- h = [dia, recurso1, recurso2, recurso3] sempre que um valor mudar; senão envie lista vazia.
- params = string com um objeto JSON com os parâmetros do plano (veja o guia do mundo). Use só parâmetros listados.
"""

def schema(shot_names):
    item = {
        "type": "object",
        "properties": {
            "t": {"type": "string", "description": "a fala narrada"},
            "k": {"type": "string", "enum": shot_names},
            "scene": {"type": "boolean"},
            "h": {"type": "array", "items": {"type": "integer"}},
            "params": {"type": "string", "description": "objeto JSON com os parâmetros do plano"},
        },
        "required": ["t", "k", "scene", "h", "params"],
        "additionalProperties": False,
    }
    return {
        "type": "object",
        "properties": {
            "title": {"type": "string"},
            "title_card": {"type": "array", "items": {"type": "string"}},
            "hud": {"type": "array", "items": {"type": "array", "items": {"type": "string"}}},
            "end_card": {"type": "object", "properties": {"question": {"type": "string"}, "a": {"type": "string"}, "b": {"type": "string"}},
                         "required": ["question", "a", "b"], "additionalProperties": False},
            "script": {"type": "array", "items": item},
        },
        "required": ["title", "title_card", "hud", "end_card", "script"],
        "additionalProperties": False,
    }

def extrair_json(texto):
    """Modelos gratuitos às vezes embrulham o JSON em ```json ... ```; pega só o objeto."""
    t = texto.strip()
    t = re.sub(r'^```(?:json)?\s*|\s*```$', '', t)
    i, j = t.find('{'), t.rfind('}')
    if i < 0 or j < i:
        raise ValueError('A IA não devolveu um roteiro em JSON. Tente de novo.')
    return json.loads(t[i:j + 1])

def instrucao_json(schema_):
    return ('\n\nResponda SOMENTE com um objeto JSON válido (sem markdown, sem comentários, sem texto antes ou depois) '
            'neste esquema JSON:\n' + json.dumps(schema_, ensure_ascii=False))

LUGAR_PISTAS = [('deserto', r'desert|areia|duna|cacto'), ('neve', r'neve|gelo|congel|nevasca'), ('praia', r'praia|\bmar\b|ondas|litoral'),
                ('floresta', r'florest|árvore|arvore|mata\b|pinheir|bosque'), ('montanha', r'montanha|serra|pico|penhasco'),
                ('lago', r'\blago|\brio\b|represa'), ('cidade', r'cidade|prédio|predio|rua\b|avenida|shopping'),
                ('campo', r'fazenda|campo|pasto|celeiro'), ('estrada', r'estrada|rodovia|asfalto|posto de gasolina')]
TOD_PISTAS = [('storm', r'tempestade|trovão|trovao|relâmpago|relampago'), ('snow', r'nevasca|nevando'), ('rainy', r'chuva|chove|garoa'),
              ('night', r'noite|madrugada|escuro|lua\b|estrelas'), ('dawn', r'amanhec|alvorada|nascer do sol|aurora'),
              ('dusk', r'entardec|pôr do sol|por do sol|crepúsculo|anoitec'), ('day', r'\bsol\b|meio-dia|manhã|manha|tarde\b')]

def _pista(txt, tab):
    t = txt.lower()
    for v, rx in tab:
        if re.search(rx, t):
            return v
    return None

NUM = {'um': 1, 'uma': 1, 'dois': 2, 'duas': 2, 'três': 3, 'tres': 3, 'quatro': 4, 'cinco': 5, 'seis': 6, 'sete': 7, 'oito': 8, 'nove': 9,
       'dez': 10, 'onze': 11, 'doze': 12, 'treze': 13, 'catorze': 14, 'quatorze': 14, 'quinze': 15, 'dezesseis': 16, 'dezessete': 17,
       'dezoito': 18, 'dezenove': 19, 'vinte': 20, 'trinta': 30, 'quarenta': 40, 'cinquenta': 50, 'sessenta': 60, 'setenta': 70,
       'oitenta': 80, 'noventa': 90, 'cem': 100}

def dia_do_texto(t):
    """'Dia quarenta e sete.' -> 47 (só no começo da fala)"""
    m = re.search(r'(?:^|\bno\s+|[.!?]\s+)dia\s+([0-9]+|[a-zçêé]+(?:\s+e\s+[a-zçêé]+)?)\b', t.lower().strip())
    if not m:
        return None
    w = m.group(1)
    if w.isdigit():
        return int(w)
    tot = 0
    for p in w.split(' e '):
        if p.strip() not in NUM:
            return None
        tot += NUM[p.strip()]
    return tot if 1 <= tot <= 1000 else None

def continuidade(script):
    """Mundo livre: modelos gratuitos esquecem lugar/abrigo/hora. Herda da cena anterior e deduz pelo texto."""
    cur = {'lugar': 'estrada', 'abrigo': 'motorhome', 'tod': 'day', 'tipo': 'motorhome'}
    primeiro = next((s for s in script if s.get('k') == 'cena' and s.get('lugar')), None)
    if primeiro:
        cur['lugar'] = primeiro['lugar']
    primeiro_ab = next((s.get('abrigo') for s in script if s.get('k') == 'cena' and s.get('abrigo')), None)
    if primeiro_ab:
        cur['abrigo'] = cur['tipo'] = primeiro_ab if primeiro_ab in ('motorhome', 'cabana', 'bunker', 'casa', 'barco', 'onibus') else 'motorhome'
    seq, ultimo_cen = 0, None
    for s in script:
        txt = s.get('t', '') + ' ' + str(s.get('tag', ''))
        tod = s.get('tod') or _pista(txt, TOD_PISTAS)
        if tod:
            cur['tod'] = tod
        if s.get('k') == 'cena':
            lg = s.get('lugar') or _pista(txt, LUGAR_PISTAS)
            if lg:
                cur['lugar'] = lg
            if s.get('abrigo'):
                cur['abrigo'] = s['abrigo']
            s.setdefault('lugar', cur['lugar']); s.setdefault('abrigo', cur['abrigo']); s.setdefault('tod', cur['tod'])
            # varia o enquadramento: planos seguidos no mesmo lugar alternam aberto/fechado (perigo e veículo andando ficam abertos)
            chave = (s['lugar'], s['abrigo'])
            seq = seq + 1 if chave == ultimo_cen else 0
            ultimo_cen = chave
            if 'cam' not in s:
                s['cam'] = 'aberto' if (seq % 2 == 0 or s.get('perigo') not in (None, 'nenhum') or s.get('anda')) else 'perto'
        elif s.get('k') == 'dentro':
            if s.get('tipo'):
                cur['tipo'] = s['tipo']
            s.setdefault('tipo', cur['abrigo'] if cur['abrigo'] in ('motorhome', 'cabana', 'bunker', 'casa', 'barco', 'onibus') else cur['tipo'])
            s.setdefault('tod', cur['tod'])
            if s['tipo'] == 'carro':
                s.setdefault('lugar', cur['lugar'])
        elif s.get('k') == 'face':
            s.setdefault('mood', {'snow': 'day'}.get(cur['tod'], cur['tod']))

def _palavras(t):
    import unicodedata
    t = unicodedata.normalize('NFD', str(t).lower())
    t = re.sub(r'[^a-z0-9 ]', '', t)
    return [w for w in t.split() if len(w) > 2]


def sem_repetidas(itens):
    """modelos grátis repetem falas (iguais ou quase): tira as com >= 75% das palavras de uma das 40 anteriores"""
    out = []
    for x in itens:
        a = set(_palavras(x['t']))
        rep = False
        for o in out[-40:]:
            b = set(_palavras(o['t']))
            if ' '.join(_palavras(x['t'])) == ' '.join(_palavras(o['t'])) and a:
                rep = True; break
            if len(a) >= 4 and len(b) >= 4 and len(a & b) / min(len(a), len(b)) >= 0.75:
                rep = True; break
        if not rep:
            out.append(x)
    return out


def normalize(raw, world_name):
    W = worlds.get(world_name)
    raw = dict(raw)
    raw.setdefault('title', 'Roteiro sem título')
    raw.setdefault('end_card', {'question': 'E VOCÊ?', 'a': 'ABRIA', 'b': 'FICAVA'})
    raw['script'] = [x for x in raw.get('script', []) if isinstance(x, dict) and str(x.get('t', '')).strip()]
    if len(raw['script']) < 5:
        raise ValueError('O roteiro veio curto demais (' + str(len(raw['script'])) + ' falas). Tente de novo.')
    for x in raw['script']:
        x.setdefault('k', 'face')
    raw['script'] = sem_repetidas(raw['script'])
    script = []
    for s in raw['script']:
        d = {'t': s['t'].strip(), 'k': s['k'] if s['k'] in W.SHOTS else 'face'}
        try:
            p = json.loads(s.get('params') or '{}')
            if isinstance(p, dict):
                for k, v in p.items():
                    if k not in ('t', 'k', 'i', 'start', 'meta'):
                        d[k] = v
        except json.JSONDecodeError:
            pass
        if s.get('scene'):
            d['scene'] = len(script)
        if s.get('h') and len(s['h']) == 4:
            d['h'] = s['h']
        script.append(d)
    prev = None
    for d in script:   # modelos gratuitos esquecem de mudar o dia no HUD: lê "Dia X." da fala
        dia = dia_do_texto(d['t']) or dia_do_texto(str(d.get('tag', '')))
        base = d.get('h') or prev
        if dia and (not base or base[0] != dia):
            d['h'] = [dia] + list((base or [1, 0, 0, 0])[1:])
            d['scene'] = d.get('scene', script.index(d))
        if d.get('h'):
            prev = d['h']
    if script and 'h' not in script[0]:
        first = next((x['h'] for x in script if 'h' in x), [1, 0, 0, 0])
        script[0]['h'] = first
    hud = [x[:2] for x in raw.get('hud', []) if len(x) >= 2][:3]
    while len(hud) < 3:
        hud.append(['food', 'dias'])
    if world_name == 'livre':
        continuidade(script)
    validos = {'day', 'dawn', 'dusk', 'night', 'storm', 'rainy'} | ({'snow'} if world_name == 'livre' else set())
    sin = {'manha': 'day', 'manhã': 'day', 'morning': 'day', 'afternoon': 'day', 'tarde': 'day', 'noite': 'night', 'madrugada': 'night',
           'evening': 'dusk', 'sunset': 'dusk', 'sunrise': 'dawn', 'chuva': 'rainy', 'rain': 'rainy', 'tempestade': 'storm', 'snow': 'storm', 'neve': 'storm'}
    for d in script:   # hora/clima fora da lista travava o desenho
        for key in ('tod', 'mood'):
            if key in d and d[key] not in validos:
                v = sin.get(str(d[key]).lower(), 'day')
                d[key] = v if v in validos else ('snow' if world_name == 'livre' and v == 'storm' and str(d[key]).lower() in ('snow', 'neve') else v)
    if not any(any(v for v in x['h'][1:]) for x in script if x.get('h')):
        hud = 'dia'   # sem números de recursos: o HUD mostra só dia e hora
    return {"estilo": "dopamina", "title": raw['title'], "world": world_name, "title_card": (raw.get('title_card') or [raw['title'], ''])[:2],
            "hud": hud, "end_card": raw['end_card'], "script": script}

def write(project, world_name, premise, minutes=10):
    load_env()
    import anthropic
    W = worlds.get(world_name)
    words = int(minutes * 140)
    client = anthropic.Anthropic()
    user = (f"Guia do mundo disponível (só estes cenários existem):\n{W.GUIDE}\n\n{sonoteca.guia()}\n\n"
            f"Ícones do HUD disponíveis: water, food, can, battery, heart. Unidades curtas (L, dias, %).\n\n"
            f"Premissa: {premise}\n\n"
            f"Duração alvo: {minutes} minutos, cerca de {words} palavras de narração no total "
            f"(uns {words // 15} a {words // 12} falas).")
    try:
      with client.beta.messages.stream(
        model=MODEL,
        max_tokens=64000,
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
        output_config={"effort": "high", "format": {"type": "json_schema", "schema": schema(sorted(W.SHOTS))}},
        system=SYSTEM,
        messages=[{"role": "user", "content": user}],
      ) as stream:
        msg = stream.get_final_message()
    except anthropic.AuthenticationError:
        raise RuntimeError(NO_KEY)
    except TypeError as e:
        if 'authentication' in str(e):
            raise RuntimeError(NO_KEY)
        raise
    if msg.stop_reason == 'refusal':
        raise RuntimeError('A IA recusou essa premissa. Tente reformular.')
    if msg.stop_reason == 'max_tokens':
        raise RuntimeError('O roteiro ficou longo demais e foi cortado. Peça uma duração menor.')
    text = next(b.text for b in msg.content if b.type == 'text')
    data = normalize(json.loads(text), world_name)
    os.makedirs(project, exist_ok=True)
    json.dump(data, open(os.path.join(project, 'roteiro.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    return data

def slugify(s):
    s = s.lower()
    for a, b in (('áàâã', 'a'), ('éê', 'e'), ('í', 'i'), ('óôõ', 'o'), ('ú', 'u'), ('ç', 'c')):
        for ch in a:
            s = s.replace(ch, b)
    return re.sub(r'[^a-z0-9]+', '-', s).strip('-')[:40] or 'video'

if __name__ == '__main__':
    proj, world, premise = sys.argv[1], sys.argv[2], sys.argv[3]
    mins = float(sys.argv[4]) if len(sys.argv) > 4 else 10
    d = write(proj, world, premise, mins)
    print(d['title'], len(d['script']), 'falas')
