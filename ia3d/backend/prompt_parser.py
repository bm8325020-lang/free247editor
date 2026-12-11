"""Interpretador: descricao em portugues -> especificacao da geracao.

Roda local (regras + dicionario), sem API de terceiros. Se a palavra nao estiver no
dicionario ela passa como esta (o modelo de imagem entende um pouco de portugues,
mas bem menos que ingles). Quem quiser mais precisao escreve o pedido em ingles."""
import re
import unicodedata
from dataclasses import dataclass, field, asdict

# categoria -> (palavras-chave em pt, altura padrao em metros, enquadramento)
CATEGORIAS = {
    "criatura": (["monstro", "criatura", "demonio", "fantasma", "zumbi", "esqueleto", "coisa", "bicho"], 2.0, "full body, standing, front view"),
    "personagem": (["homem", "mulher", "menino", "menina", "garoto", "pessoa", "policial", "padre", "velha", "velho", "crianca"], 1.7, "full body, standing, front view, arms down"),
    "animal": (["cachorro", "gato", "cavalo", "rato", "passaro", "corvo", "aranha", "cobra"], 0.6, "full body, side three-quarter view"),
    "movel": (["cadeira", "mesa", "sofa", "cama", "armario", "guarda-roupa", "estante", "banco", "poltrona", "comoda", "beliche"], 1.0, "whole object, three-quarter view"),
    "veiculo": (["carro", "fusca", "moto", "bicicleta", "caminhao", "onibus", "kombi"], 1.5, "whole vehicle, three-quarter view"),
    "objeto": ([], 0.4, "whole object, three-quarter view"),
}

DICIONARIO = {
    "cadeira": "chair", "mesa": "table", "sofa": "sofa", "cama": "bed", "armario": "cabinet",
    "guarda-roupa": "wardrobe", "estante": "bookshelf", "banco": "bench", "poltrona": "armchair",
    "comoda": "dresser", "beliche": "bunk bed", "monstro": "monster", "criatura": "creature",
    "demonio": "demon", "fantasma": "ghost", "zumbi": "zombie", "esqueleto": "skeleton",
    "homem": "man", "mulher": "woman", "menino": "boy", "menina": "girl", "garoto": "boy",
    "pessoa": "person", "policial": "police officer", "padre": "priest", "velha": "old woman",
    "velho": "old man", "crianca": "child", "cachorro": "dog", "gato": "cat", "cavalo": "horse",
    "rato": "rat", "passaro": "bird", "corvo": "crow", "aranha": "spider", "cobra": "snake",
    "carro": "car", "fusca": "old beetle car", "moto": "motorcycle", "bicicleta": "bicycle",
    "caminhao": "truck", "onibus": "bus", "kombi": "old van", "lampada": "light bulb",
    "abajur": "table lamp", "telefone": "telephone", "televisao": "television", "tv": "television",
    "radio": "radio", "gravador": "tape recorder", "fita": "cassette tape", "boneca": "doll",
    "boneco": "toy figure", "caixa": "box", "bau": "chest", "porta": "door", "janela": "window",
    "vaso": "vase", "planta": "potted plant", "relogio": "clock", "lanterna": "flashlight",
    "faca": "knife", "machado": "axe", "cruz": "cross", "vela": "candle", "livro": "book",
    "garrafa": "bottle", "balde": "bucket", "geladeira": "refrigerator", "fogao": "stove",
    "pia": "sink", "privada": "toilet", "espelho": "mirror", "quadro": "picture frame",
    "de": "", "do": "", "da": "", "com": "with", "e": "and", "um": "", "uma": "", "o": "", "a": "",
    "madeira": "wooden", "velho(a)": "old", "velha(o)": "old", "antigo": "old", "antiga": "old",
    "quebrado": "broken", "quebrada": "broken", "enferrujado": "rusty", "enferrujada": "rusty",
    "sujo": "dirty", "suja": "dirty", "metal": "metal", "vermelho": "red", "vermelha": "red",
    "preto": "black", "preta": "black", "branco": "white", "branca": "white", "azul": "blue",
    "verde": "green", "amarelo": "yellow", "amarela": "yellow", "marrom": "brown", "cinza": "gray",
    "alto": "tall", "alta": "tall", "magro": "thin", "magra": "thin", "gordo": "fat", "gorda": "fat",
    "assustador": "creepy", "assustadora": "creepy", "macabro": "macabre", "macabra": "macabre",
    "pequeno": "small", "pequena": "small", "grande": "big", "olhos": "eyes", "brancos": "white",
    "longos": "long", "longas": "long", "bracos": "arms", "pernas": "legs", "dentes": "teeth",
}

ESTILOS = {
    "ps1": "low poly PS1 style, simple shapes",
    "realista": "realistic, detailed",
    "cartoon": "stylized cartoon",
}


def _sem_acento(t: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn")


@dataclass
class Especificacao:
    texto: str
    categoria: str
    altura_m: float
    estilo: str
    prompt_imagem: str
    palavras_sem_traducao: list = field(default_factory=list)

    def dict(self):
        return asdict(self)


def interpretar(texto: str, estilo: str = "realista", altura_m: float | None = None) -> Especificacao:
    limpo = _sem_acento(texto.lower())
    palavras = re.findall(r"[a-z0-9\-]+", limpo)
    categoria = "objeto"
    for cat, (chaves, _, _) in CATEGORIAS.items():
        if any(p in chaves for p in palavras):
            categoria = cat
            break
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*(m|metros?|cm)\b", limpo)
    if altura_m is None and m:
        v = float(m.group(1).replace(",", "."))
        altura_m = v / 100 if m.group(2) == "cm" else v
    if altura_m is None:
        altura_m = CATEGORIAS[categoria][1]
    traduzidas, faltando = [], []
    ingles = all(p not in DICIONARIO for p in palavras)   # pedido ja em ingles: passa direto
    for p in palavras:
        if ingles:
            traduzidas.append(p)
        elif p in DICIONARIO:
            if DICIONARIO[p]:
                traduzidas.append(DICIONARIO[p])
        elif not p.isdigit() and p not in ("m", "cm", "metro", "metros"):
            traduzidas.append(p)
            faltando.append(p)
    descricao = " ".join(traduzidas)
    prompt = (f"a single {descricao}, {CATEGORIAS[categoria][2]}, {ESTILOS.get(estilo, estilo)}, "
              "centered, isolated on plain white background, soft studio lighting, 3d render")
    return Especificacao(texto, categoria, round(altura_m, 3), estilo, prompt, faltando)
