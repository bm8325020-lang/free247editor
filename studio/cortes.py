"""Monta Shorts verticais a partir das falas de um vídeo longo.
Cada corte = gancho (texto no topo) + falas escolhidas do roteiro longo + chamada final pro vídeo completo.
  python3 studio/cortes.py            -> cria projects/<longo>-corte-N/roteiro.json para todos os cortes abaixo
"""
import json, os, copy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CTA = "A história inteira, do dia um ao dia cem, tá no vídeo completo. Link aqui embaixo."

# (índice da fala no roteiro longo) ou (índice, texto novo)
CORTES = {
    'apocalipse-mercado': [
        dict(titulo="Comida pra 1 ano. Água pra 67 dias.",
             hook="COMIDA PRA 1 ANO. ÁGUA PRA 67 DIAS.",
             falas=[(18, "Dia nove preso num supermercado no apocalipse zumbi. Foi aí que eu fiz a conta que me tirou o sono."),
                    19, 20, 21, 22, 23, 24,
                    (20, "Mas a água ia ser o menor dos problemas.")]),
        dict(titulo="30 zumbis na porta e uma criança chorando do outro lado da rua",
             hook="30 ZUMBIS NA PORTA. UMA CRIANÇA DO OUTRO LADO.",
             falas=[0, 1, 2, 47, 48, 49, 50, 51, 52,
                    (53, "Na volta, um deles virou. Depois outro. Depois a rua inteira.")]),
        dict(titulo="O helicóptero passou… e foi embora",
             hook="O HELICÓPTERO PASSOU. E FOI EMBORA.",
             falas=[(67, "Dia noventa e dois preso num supermercado. A gente ouviu primeiro. Um barulho de hélice, longe."),
                    68, 69, 70,
                    (73, "Regra dois: luz chama. Era a regra que mantinha a gente vivo. E a gente decidiu quebrar.")]),
    ],
    'farol-100-dias': [
        dict(titulo="O barco que ia me buscar não veio",
             hook="ME DEIXARAM NUM FAROL POR 14 DIAS.",
             falas=[(4, "Me deixaram sozinho num farol no meio do mar. Era pra ser só duas semanas."),
                    24, 25, 26, 28, 29, 30, 31]),
        dict(titulo="Diesel pra uma noite. Um barco indo pro recife.",
             hook="DIESEL PRA 1 NOITE. O FAROL OU EU?",
             falas=[0, 1, 76, 77, 78, 79,
                    (2, "Se eu ligar o farol de verdade, eles vivem. Se eu guardar o diesel, quem vive sou eu.")]),
        dict(titulo="Como manter um farol aceso com 7 litros de diesel",
             hook="7 LITROS DE DIESEL. COMO MANTER O FAROL ACESO?",
             falas=[63, 64, 65, 66, 67, 68, 69, 70,
                    (65, "Só que o maior problema ainda nem tinha chegado.")]),
    ],
}

def resolve(script):
    """k e HUD efetivos de cada fala (herdados das anteriores)."""
    out, k, h = [], 'face', None
    for s in script:
        k = s.get('k', k)
        h = s.get('h', h)
        out.append((k, h))
    return out

def build():
    made = []
    for src, cortes in CORTES.items():
        R = json.load(open(os.path.join(ROOT, 'projects', src, 'roteiro.json'), encoding='utf-8'))
        eff = resolve(R['script'])
        for n, cfg in enumerate(cortes, 1):
            script, prev_day = [], None
            for item in cfg['falas']:
                i, txt = (item, None) if isinstance(item, int) else item
                s = copy.deepcopy(R['script'][i])
                k, h = eff[i]
                s['k'] = k
                if k in ('title', 'end_card'):
                    s['k'] = 'face'
                if txt:
                    s['t'] = txt
                if k == 'backdoor':
                    s['vx'] = 800   # puxa o recorte vertical pro personagem
                s['h'] = list(h)
                s.pop('scene', None)
                if prev_day is None or h[0] != prev_day:
                    s['scene'] = True
                prev_day = h[0]
                script.append(s)
            # chamada final, no mesmo cenário da última fala
            cta = {'t': CTA, 'k': 'face', 'h': script[-1]['h'], 'expr': 'determined'}
            script.append(cta)
            slug = f"{src}-corte-{n}"
            d = os.path.join(ROOT, 'projects', slug); os.makedirs(d, exist_ok=True)
            out = dict(title=cfg['titulo'], world=R['world'], formato='vertical', hook=cfg['hook'],
                       parent=src, hud=R['hud'], title_card=R.get('title_card'), end_card=R.get('end_card'),
                       script=script)
            json.dump(out, open(os.path.join(d, 'roteiro.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
            open(os.path.join(d, '.gitignore'), 'w').write('build/\n__pycache__/\n')
            made.append(d)
    return made

if __name__ == '__main__':
    for d in build():
        print(d)
