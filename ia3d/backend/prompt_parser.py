"""Interpretador: descricao em portugues -> especificacao da geracao.

Roda local (regras + dicionario), sem API de terceiros. Se a palavra nao estiver no
dicionario ela passa como esta (o modelo de imagem entende um pouco de portugues,
mas bem menos que ingles). Quem quiser mais precisao escreve o pedido em ingles."""
import re
import unicodedata
from dataclasses import dataclass, field, asdict

# categoria -> (palavras-chave em pt, altura padrao em metros, enquadramento)
CATEGORIAS = {
    # fantasia vem antes de criatura: "golem", "dragao" e "guerreiro" sao de jogo, nao de terror
    "fantasia": (["golem", "dragao", "orc", "goblin", "tita", "titan", "elemental", "cavaleiro", "guerreiro", "mago",
                  "feiticeiro", "guardiao", "espirito", "samurai", "ninja", "heroi", "vilao", "chefe", "fera", "lobisomem"],
                 2.0, "full body shot from head to feet, whole figure small in frame, standing, front view"),
    "criatura": (["monstro", "criatura", "demonio", "fantasma", "zumbi", "esqueleto", "coisa", "bicho", "monster", "creature", "ghoul", "demon"], 2.0, "full body shot from head to feet, whole figure small in frame, standing, front view"),
    "personagem": (["homem", "mulher", "menino", "menina", "garoto", "pessoa", "policial", "padre", "velha", "velho", "crianca", "woman", "man", "girl", "boy"], 1.7, "full body shot from head to feet, whole figure small in frame, standing, front view, arms down"),
    "animal": (["cachorro", "gato", "cavalo", "rato", "passaro", "corvo", "aranha", "cobra"], 0.6, "full body, side three-quarter view"),
    "movel": (["cadeira", "mesa", "sofa", "cama", "armario", "guarda-roupa", "estante", "banco", "poltrona", "comoda", "beliche", "pia", "fogao", "geladeira", "privada"], 1.0, "whole object, three-quarter view"),
    "veiculo": (["carro", "fusca", "moto", "bicicleta", "caminhao", "onibus", "kombi"], 1.5, "whole vehicle, three-quarter view"),
    "objeto": ([], 0.4, "whole object, three-quarter view"),
}

DICIONARIO = {
    "golem": "golem", "dragao": "dragon", "orc": "orc", "goblin": "goblin", "tita": "titan",
    "elemental": "elemental", "cavaleiro": "knight", "guerreiro": "warrior", "mago": "wizard",
    "feiticeiro": "sorcerer", "guardiao": "guardian", "espirito": "spirit", "heroi": "hero",
    "vilao": "villain", "chefe": "boss monster", "fera": "beast", "lobisomem": "werewolf",
    "musgo": "moss", "armadura": "armor", "espada": "sword", "escudo": "shield", "cristal": "crystal",
    "fogo": "fire", "gelo": "ice", "raio": "lightning", "sombra": "shadow", "chifre": "horn",
    "chifres": "horns", "asas": "wings", "olhos": "eyes", "brilhantes": "glowing", "capa": "cape",
    "runas": "runes", "rachado": "cracked", "antigo": "ancient", "gigante": "giant",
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
    "camisola": "nightgown", "vestido": "dress", "cabelo": "hair", "cabelos": "hair",
    "idosa": "elderly", "idoso": "elderly", "senhora": "elderly lady", "comprida": "long",
    "comprido": "long", "despenteado": "messy", "magra": "thin", "magro": "thin",
    "corcunda": "hunched", "descalca": "barefoot", "descalça": "barefoot", "enrugada": "wrinkled",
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

DICIONARIO.update({
    "cintas": "straps", "assento": "seat", "cinta": "strap", "porcelana": "porcelain", "sentada": "sitting", "sentado": "sitting",
    "valvulado": "vacuum tube", "pendulo": "pendulum", "escura": "dark", "escuro": "dark", "moldura": "frame",
    "vitrola": "record player cabinet", "tampa": "lid", "aberta": "open", "aberto": "open", "fechada": "closed",
    "fechado": "closed", "ventilador": "electric fan", "caixote": "crate", "feira": "market", "mala": "suitcase",
    "rodas": "wheels", "palha": "wicker", "aco": "steel", "cor": "", "creme": "cream", "lampiao": "lantern",
    "querosene": "kerosene", "cobrindo": "covering", "rosto": "face", "berco": "crib", "grades": "bars",
    "boneca": "doll", "manequim": "mannequin", "costura": "sewing", "bicicleta": "bicycle", "pintada": "painted",
    "pintado": "painted", "desbotada": "faded", "desbotado": "faded", "lata": "tin can", "jarra": "jug",
    "panela": "pan", "chaleira": "kettle", "prato": "plate", "copo": "glass cup", "xicara": "cup", "pote": "jar",
    "tapete": "rug", "cortina": "curtain", "lencol": "bedsheet", "travesseiro": "pillow", "colchao": "mattress",
    "escada": "ladder", "corda": "rope", "corrente": "chain", "cadeado": "padlock", "chave": "key",
    "foto": "photograph", "retrato": "portrait", "santo": "saint statue", "santa": "saint statue",
    "terco": "rosary", "biblia": "bible", "maleta": "briefcase", "bolsa": "handbag", "sapato": "shoe",
    "bota": "boot", "chapeu": "hat", "casaco": "coat", "ferramenta": "tool", "martelo": "hammer",
    "serrote": "handsaw", "pa": "shovel", "enxada": "hoe", "carrinho": "cart", "brinquedo": "toy",
    "urso": "teddy bear", "pelucia": "plush", "palhaco": "clown", "mascara": "mask", "caveira": "skull",
    "osso": "bone", "ossos": "bones", "sangue": "blood", "garras": "claws", "unhas": "nails",
    "magrelo": "gaunt", "torto": "twisted", "torta": "twisted", "rachado": "cracked", "rachada": "cracked",
    "empoeirado": "dusty", "empoeirada": "dusty", "mofado": "moldy", "mofada": "moldy", "simples": "simple",
    "alta": "tall", "baixo": "short", "baixa": "short", "redondo": "round", "redonda": "round",
    "quadrado": "square", "quadrada": "square", "cozinha": "kitchen", "banheiro": "bathroom", "sala": "living room", "quarto": "bedroom",
    "gabinete": "cabinet", "inox": "stainless steel", "torneira": "faucet", "portas": "doors",
    "gaveta": "drawer", "gavetas": "drawers", "cuba": "basin", "ferro": "iron", "vidro": "glass",
    "plastico": "plastic", "pedra": "stone", "tijolo": "brick", "couro": "leather", "tecido": "fabric",
    "rasgado": "torn", "rasgada": "torn", "podre": "rotten", "manchado": "stained", "manchada": "stained",
    "anos": "", "70": "1970s", "setenta": "1970s", "estilo": "style", "brasileiro": "brazilian",
    "brasileira": "brazilian", "simples": "simple", "baixo": "short", "baixa": "short",
    "redondo": "round", "redonda": "round", "quadrado": "square", "quadrada": "square",
})

# corpo e "coisa errada" (para criatura quase humana)
DICIONARIO.update({
    "compridos": "long", "compridas": "long", "demais": "too", "muito": "very", "sorriso": "smile",
    "largo": "wide", "larga": "wide", "boca": "mouth", "olho": "eye", "vazios": "empty", "vazio": "empty",
    "pescoco": "neck", "cabeca": "head", "torta": "tilted", "torto": "tilted", "inclinada": "tilted",
    "joelhos": "knees", "maos": "hands", "mao": "hand", "dedos": "fingers", "unhas": "nails",
    "no": "on", "na": "on", "nos": "on", "nas": "on", "rosto": "face", "pele": "skin", "palida": "pale", "palido": "pale", "cinzenta": "grayish",
    "nua": "naked", "nu": "naked", "roupa": "clothes", "roupas": "clothes", "camisa": "shirt",
    "calca": "pants", "terno": "suit", "pijama": "pajamas", "camisola": "nightgown",
    "parado": "standing still", "parada": "standing still", "curvado": "hunched", "curvada": "hunched",
    "engatinhando": "crawling on all fours", "rastejando": "crawling", "escuro": "dark", "escuros": "dark",
    "pretos": "black", "pretas": "black", "fundo": "sunken", "fundos": "sunken", "estranho": "uncanny",
    "estranha": "uncanny", "errado": "wrong", "errada": "wrong", "esticado": "stretched", "esticada": "stretched",
})

# expressoes de varias palavras (procuradas antes das palavras soltas)
EXPRESSOES = {
    "ao contrario": "bent-backwards", "para tras": "bent-backwards", "sem olhos": "eyeless",
    "sem rosto": "faceless", "olhos fundos": "sunken-eyes", "muito longo": "too-long", "muito longos": "too-long",
    "pia de cozinha": "kitchen-sink", "pia de banheiro": "bathroom-sink", "maquina de costura": "sewing-machine",
    "cadeira de balanco": "rocking-chair", "mesa de cabeceira": "nightstand", "caixa de som": "speaker",
    "anos 70": "1970s", "ferro de passar": "clothes-iron", "guarda chuva": "umbrella",
    "cadeira de rodas": "wheelchair", "espelho de pe": "standing-mirror", "relogio de pendulo": "grandfather-clock",
    "maquina de escrever": "typewriter", "maquina de lavar": "washing-machine", "ventilador de mesa": "desk-fan",
    "toca discos": "record-player", "toca-discos": "record-player", "cavalo de balanco": "rocking-horse",
    "carrinho de bebe": "baby-pram", "anos 50": "1950s", "anos 60": "1960s", "anos 80": "1980s",
    "caixa de musica": "music-box", "porta retrato": "photo-frame", "porta-retrato": "photo-frame",
    "mesa de jantar": "dining-table", "criado mudo": "nightstand", "criado-mudo": "nightstand",
}

# adjetivos (em ingles, ja traduzidos): em portugues vem depois do nome, em ingles antes
ADJETIVOS = {"old", "broken", "rusty", "dirty", "red", "black", "white", "blue", "green", "yellow",
             "brown", "gray", "tall", "thin", "fat", "creepy", "macabre", "small", "big", "wooden",
             "metal", "torn", "rotten", "stained", "1970s", "brazilian", "simple", "short", "round",
             "square", "glass", "plastic", "stone", "iron", "leather", "dark", "open", "closed",
             "dusty", "moldy", "cracked", "twisted", "faded", "painted", "gaunt", "steel", "cream", "porcelain"}

# o que pedir a mais por categoria (detalhe e cor). Sem isso o gerador de imagem faz
# "escultura de catalogo": tudo bege, liso, sem dente nem olho direito.
DETALHE = {
    "fantasia": "anime fantasy game character, expressive detailed face with clear glowing eyes, detailed materials, vivid colors",
    # medo de verdade vem do "quase humano": gente comum com UMA coisa errada (braco longo
    # demais, sorriso largo demais, olho vazio). Monstro de filme com dente e gosma fica
    # generico e nao combina com caso real. Dente/gosma so se o pedido falar.
    "criatura": "uncanny humanlike figure, realistic human skin and body, subtly wrong proportions, pale, full color",
    "personagem": "expressive detailed face with clear eyes, detailed hands, realistic skin and clothes colors",
    "animal": "detailed face with clear eyes, detailed fur, natural colors",
    "movel": "detailed, worn, realistic colors, 1970s",
    "veiculo": "detailed, worn paint, realistic colors",
    "objeto": "detailed, worn, realistic colors",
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


def interpretar(texto: str, estilo: str = "realista", altura_m: float | None = None,
               vista: str | None = None) -> Especificacao:
    """vista: troca o enquadramento padrao da categoria (ex.: "front view" para motores
    que pintam o modelo projetando a imagem de frente)."""
    limpo = _sem_acento(texto.lower())
    for pt, en in EXPRESSOES.items():
        limpo = re.sub(rf"\b{pt}\b", en, limpo)
    palavras = re.findall(r"[a-z0-9\-]+", limpo)
    categoria = "objeto"
    # "velho/velha" depois de um nome e adjetivo ("cadeira velha"), nao personagem
    nomes = [p for i, p in enumerate(palavras) if not (i > 0 and p in ("velho", "velha"))]
    for cat, (chaves, _, _) in CATEGORIAS.items():
        if any(p in chaves for p in nomes):
            categoria = cat
            break
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*(m|metros?|cm)\b", limpo)
    if altura_m is None and m:
        v = float(m.group(1).replace(",", "."))
        altura_m = v / 100 if m.group(2) == "cm" else v
    if altura_m is None:
        altura_m = CATEGORIAS[categoria][1]
    traduzidas, faltando = [], []
    ingles = all(p not in DICIONARIO and p not in EXPRESSOES.values() for p in palavras)   # pedido ja em ingles: passa direto
    for p in palavras:
        if ingles:
            traduzidas.append(p)
        elif p in EXPRESSOES.values():
            traduzidas.append(p.replace("-", " "))
        elif p in DICIONARIO:
            if DICIONARIO[p]:
                en = DICIONARIO[p]
                if p in ("velho", "velha") and traduzidas:
                    en = "old"
                # "pia antiga" -> "old sink": adjetivo depois do nome passa para antes
                if en in ADJETIVOS and traduzidas and traduzidas[-1] not in ("with", "and"):
                    # entra antes do ultimo nome
                    j = len(traduzidas) - 1
                    while j > 0 and traduzidas[j] in ADJETIVOS:
                        j -= 1
                    traduzidas.insert(j, en)
                else:
                    traduzidas.append(en)
        elif not p.isdigit() and p not in ("m", "cm", "metro", "metros"):
            traduzidas.append(p)
            faltando.append(p)
    descricao = " ".join(traduzidas)
    enquadramento = CATEGORIAS[categoria][2]
    if vista:
        enquadramento = re.sub(r"(side )?three-quarter view|front view", vista, enquadramento)
        if vista not in enquadramento:
            enquadramento += ", " + vista
    detalhe = DETALHE.get(categoria, "") if estilo != "ps1" else ""
    foto = "full color photograph" if categoria in ("criatura", "personagem", "animal") else ("game character render" if categoria == "fantasia" else "product photo")
    # o CLIP le so ~77 tokens: o que importa para o 3D (inteiro, isolado no branco) vem antes do detalhe
    prompt = (f"a single {descricao}, {enquadramento}, isolated on plain white background, "
              f"{detalhe + ', ' if detalhe else ''}{ESTILOS.get(estilo, estilo)}, centered, soft studio lighting, {foto}")
    return Especificacao(texto, categoria, round(altura_m, 3), estilo, prompt, faltando)
