# CLIPER

Montagem automatizada de clipes de anime a partir do **seu acervo local**, com saída **9:16** e **16:9**.
Corte por cena, corte sincronizado na batida com precisão de quadro, reframe inteligente vertical,
legendas queimadas, catálogo com busca por falas, fila de render e interface web.

Stack: Python 3.12 · ffmpeg (libass) · PySceneDetect · OpenCV · librosa · faster-whisper · SQLite (WAL + FTS5) ·
FastAPI · HTML/JS puro.

## Instalação

```bash
cd cliper
./install.sh                          # cria .venv, instala dependências, prepara pastas e banco
CLIPER_PREFETCH_WHISPER=1 ./install.sh   # opcional: já baixa o modelo de transcrição
```

Requisitos: Python ≥ 3.12 e ffmpeg com libass (`ffmpeg -filters | grep subtitles`).

## Uso

```bash
./.venv/bin/python -m cliper serve        # API + interface + workers → http://127.0.0.1:8787
```

1. **Acervo**: coloque episódios em `library/video/` e músicas em `library/music/`. Depois clique em *Escanear acervo*
   (ou use *Enviar vídeo* e *Enviar música*). A fila indexa cada episódio e analisa cada faixa.
2. **Cenas**: grade de miniaturas com filtros de movimento, duração, tag e **busca nas falas**. Para buscar falas,
   transcreva o episódio antes (botão *Transcrever*). Clique numa cena para abrir o player:
   `espaço` toca e pausa, `←`/`→` andam um quadro, `Shift+←/→` andam 1 s, `I`/`O` marcam entrada e saída, `A` adiciona
   o trecho à montagem. O botão `+` no card adiciona a cena inteira.
3. **Montagem**: itens em ordem (arraste para reordenar), música, ritmo, reframe, legendas e saídas. *Ver plano*
   desenha a energia da música, as batidas, os tempos fortes e os cortes. *Renderizar* enfileira um job por formato.
   - **Manual**: cada item ocupa um número inteiro de slots de batida e o excesso é aparado no fim. Um item curto pode
     ser desacelerado até `max_slowdown`.
   - **Automático**: escolhe cenas do catálogo casando a energia da música com o movimento da cena. Pode filtrar por
     vídeos, tags, movimento mínimo e **busca nas falas**, por exemplo `Akaza`.
4. **Fila**: progresso, cancelamento e players dos renders (`data/renders/`).

### CLI

```bash
python -m cliper scan --run                       # registra o acervo e processa a fila
python -m cliper index "library/video/ep01.mkv"   # indexa já
python -m cliper analyze "library/music/song.flac"
python -m cliper transcribe source 1 --language ja
python -m cliper auto --track 1 --duration 30 --query Akaza --subtitles track
python -m cliper plan 3                           # EDL em JSON
python -m cliper render 3 --aspect 9:16
```

### Achar cenas de um personagem (ex.: Akaza)

O indexador não reconhece personagens pelo rosto. Há duas formas de chegar às cenas:
1. **Falas**: transcreva os episódios e busque `Akaza` (ou `猗窩座` com `--language ja`). As cenas a até ±2 s da fala
   aparecem na grade. No modo automático, `query` restringe as cenas a ±4 s das falas encontradas.
2. **Tags**: marque as cenas no player (`akaza,luta`) e filtre por tag na grade ou no modo automático.

## Arquitetura

```
cliper/
  schema.sql     sources, scenes, tracks, transcripts(+FTS5), marks, projects, project_items, jobs, renders
  ingest.py      ffprobe → PySceneDetect (AdaptiveDetector) → análise por amostragem (6/s):
                 movimento, brilho, centro de interesse (saliência spectral residual + movimento,
                 janela de corte 9:16 ótima), miniatura, RMS do áudio por cena
  audio.py       librosa: BPM, batidas refinadas no onset (±40 ms), tempos fortes (fase 4/4 por onset + graves),
                 envelope de energia (50 ms), melhor janela da música
  montage.py     grade de cortes nas batidas → arredondada ao quadro de saída (soma de quadros exata);
                 atribuição manual ou automática (energia ↔ percentil de movimento, variedade entre fontes)
  reframe.py     caminho de câmera suavizado (gaussiana 0,5 s, zona morta, pan máx. 0,35 larguras/s) →
                 expressão ffmpeg `crop` por tempo; modos smart / center / blur (fundo desfocado)
  subtitles.py   letra (track), falas (source, remapeadas com velocidade) ou custom → ASS com karaokê por palavra
  render.py      por clipe: seek preciso + `-frames:v N` (quadro exato) → MKV intermediário (x264 CRF 12 + PCM);
                 concat sem recodificar; passe final com legendas, música, mix opcional do áudio original, limiter
  jobs.py        fila em SQLite (claim transacional, dedupe, progresso, cancelamento, recuperação pós-crash)
  api.py         FastAPI: catálogo, busca, marcações, projetos, plano, render, jobs, streaming com Range
web/             interface (grade, player com marcação por quadro, timeline, fila)
tests/e2e.py     teste ponta a ponta
```

### Configuração (variáveis de ambiente)

| Variável | Padrão | |
|---|---|---|
| `CLIPER_HOME` | `./data` | banco, miniaturas, cache, renders |
| `CLIPER_LIBRARY` / `CLIPER_MUSIC` | `./library/video` / `./library/music` | várias pastas separadas por `:` |
| `CLIPER_WHISPER_MODEL` | `small` | `tiny` … `large-v3` |
| `CLIPER_WHISPER_DEVICE` | `auto` | `cpu` / `cuda` |
| `CLIPER_WORKERS` | `1` | workers da fila |
| `CLIPER_DETECTOR` / `CLIPER_DETECTOR_THRESHOLD` | `adaptive` / `3.0` | `content` usa limiar 27 |
| `CLIPER_FONT` | `DejaVu Sans` | fonte da legenda |
| `CLIPER_X264_PRESET` / `CLIPER_CRF` | `medium` / `18` | qualidade do passe final |
| `CLIPER_HOST` / `CLIPER_PORT` | `127.0.0.1` / `8787` | |

## Teste ponta a ponta

```bash
./.venv/bin/python tests/e2e.py            # ~1–2 min, sem rede
./.venv/bin/python tests/e2e.py --whisper  # também transcreve (baixa o modelo tiny)
```

O teste gera um episódio sintético (6 planos com cortes secos e um objeto fora do centro) e uma faixa de 120 BPM.
Depois verifica:
- detecção de todos os cortes (±1,5 quadro) e nome da série e episódio extraídos do arquivo;
- miniaturas e foco do reframe do lado certo;
- BPM, batidas e streaming com Range;
- plano automático com cortes a ≤ ½ quadro das batidas e soma de quadros exata;
- renders 9:16 (1080×1920) e 16:9 (1920×1080) com o número exato de quadros e cortes detectados no arquivo final a
  ≤ 1 quadro do plano;
- legenda queimada;
- projeto manual a partir de um trecho marcado.

## Limites conhecidos

- O reframe usa saliência e movimento, sem detector de personagens. Em planos com dois personagens nas bordas, ele
  escolhe o lado de maior interesse. Use `reframe=blur` nesses casos.
- A detecção de BPM do librosa pode errar por um fator de 2 (dobro ou metade). Nesse caso, ajuste o ritmo para
  1, 2 ou 4 batidas por corte.
- MKV com HEVC 10-bit pode não tocar no player do navegador. A indexação e o render funcionam normalmente.
