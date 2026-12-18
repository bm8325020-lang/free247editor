# IA 3D: geração de modelos 3D com modelos abertos, na nossa máquina

Texto em português → modelo 3D GLB. Não usa API de terceiros e não gasta créditos.

## Como usar

```bash
cd ia3d
python3 -m venv .venv && . .venv/bin/activate
pip install torch torchvision --index-url https://download.pytorch.org/whl/cpu
pip install diffusers transformers accelerate trimesh huggingface_hub rembg onnxruntime omegaconf einops pillow scikit-image fast-simplification

python -m frontend.interface "cadeira de madeira velha" --estilo ps1 --faces 4000   # linha de comando
python -m frontend.interface --historico
python -m backend.server        # interface web em http://localhost:8730
```

Na primeira geração ele baixa uns 4 GB de modelos. Depois disso, cada geração leva uns **50 segundos em CPU** (4 núcleos), e o processo usa até ~11 GB de RAM.

## Como funciona

1. `backend/prompt_parser.py`: interpreta o texto em português (categoria, altura, estilo) e monta o pedido em inglês, que o modelo de imagem entende melhor. Roda local, sem API. As palavras fora do dicionário passam como estão e aparecem na interface como "sem tradução".
2. `engines/texto_imagem`: texto → imagem de referência (SD-Turbo, 1 passo).
3. Remoção de fundo (rembg) e enquadramento.
4. `engines/triposr`: imagem → malha 3D com cor por vértice (TripoSR, MIT). Duas mudanças no código original: o `torchmcubes` foi trocado pelo scikit-image, que não precisa compilar, e os pesos são convertidos para o transformers 5.
5. `processing/`: conserto de malha (`mesh_repair`), redução de polígonos com a cor preservada e níveis de detalhe (`optimization`), orientação Y para cima, escala em metros e paleta PS1 (`texture`), miniatura sem GPU (`preview`).
6. `backend/generation_manager.py`: fila (uma geração por vez) e registro de tudo em `database/geracoes.db`. A saída fica em `exports/NNNNN/`: `modelo.glb`, `referencia.png`, `objeto.png`, `miniatura.png`.

## Motores

| Motor | Licença | Roda aqui? |
|---|---|---|
| TripoSR | MIT | Sim, em CPU |
| TRELLIS | MIT, mas depende do nvdiffrast (licença da NVIDIA só para pesquisa) | Não, precisa de GPU (~16 GB). Fase 2, no Kaggle |
| TRELLIS.2 | MIT, com a mesma dependência | Não, precisa de GPU (relatos de 24 GB). Fase 2 |
| **Hunyuan3D-2mini turbo** (o mais realista daqui) | Tencent Hunyuan 3D 2.0 Community License. **Não vale na União Europeia, no Reino Unido e na Coreia do Sul**: os modelos não podem ser usados nem exibidos lá. Acima de 1 mi de usuários por mês, precisa de licença da Tencent | Sim, em CPU com bfloat16: ~2,5 min e ~9 GB de RAM. Só a forma; a cor vem da projeção da imagem de referência |

O texto → imagem usa o **SDXL-Turbo** (padrão, em bfloat16) ou o **SD-Turbo**, os dois sob a **Stability AI Community License** (conferida no LICENSE.md do repositório, versão de 5 de julho de 2024):
- uso comercial é grátis para quem fatura menos de US$ 1 mi por ano;
- para uso comercial, **é obrigatório se registrar** em https://stability.ai/community-license;
- quem distribui o modelo ou um produto que o usa precisa incluir um arquivo "Notice" e mostrar "Powered by Stability AI";
- os modelos gerados pertencem a você ("You own any outputs").

Remoção de fundo: **U²-Net** (Apache 2.0). O padrão novo do `rembg` é o BRIA RMBG, que **não** permite uso comercial sem acordo, por isso ele é escolhido à mão.

## Versão 0.2: mais realismo
- Motor Hunyuan3D-2mini: forma com portas, pés, puxadores e torneira, onde o TripoSR fazia uma caixa derretida.
- SDXL-Turbo no lugar do SD-Turbo: obedece "objeto sozinho, fundo liso".
- O app gera 4 imagens candidatas e escolhe a mais isolada (nota pelas bordas na moldura da imagem).
- Interpretador em português: expressões ("pia de cozinha" → "kitchen sink") e adjetivos na ordem do inglês.
- `--imagem foto.png`: gera a partir de uma foto ou imagem pronta.
- Ponto fraco honesto: a cor. Sem GPU não há textura de verdade; os lados e as costas recebem a cor borrada da frente.

## MVP 0.1: critérios

- [x] Gerar um objeto a partir de texto
- [x] Exportar um GLB válido (o arquivo é reaberto pelo trimesh e carregado no visualizador web)
- [x] Visualizar o modelo em 3D (interface web com model-viewer)
- [x] Gerar sem comprar créditos (tudo local, em CPU)
- [x] Registrar os resultados (SQLite: texto, interpretação, motor, tempo, faces, arquivos, erro)
- [x] Testar três categorias: móvel (cadeira), criatura (monstro) e objeto (abajur)

## Limites honestos

- A qualidade é bem menor que a do Tripo pago. Partes finas (braços, dedos, pernas de cadeira) somem ou engrossam, e a parte de trás do objeto é inventada, porque o modelo só vê uma imagem.
- Ainda não há textura UV, só cor por vértice. Para o visual PS1 do CASO 73 isso combina, mas não serve para close.
- Às vezes o modelo de imagem põe coisas junto do objeto, como a mesa do abajur, e elas viram malha.
- Não existe treino próprio: são modelos abertos rodando no nosso código e na nossa máquina.

## Ferramentas que funcionam sem GPU (dez/2026)

- **Normais no GLB**: `texture.exportar_glb` grava sempre as normais suaves. Antes elas não iam,
  e por isso os modelos ficavam escuros no Godot.
- **Clarear textura**: `texture.clarear` sobe o brilho, por gama, da textura que sai escura.
  Não mexe no que já é claro.
- **Forma bruta guardada**: cada modelo novo vem com `bruto.npz` (~150 mil faces, antes do conserto).
  Com ele e o `objeto_rgba.png`, `python -m processing.reprocessar PASTA --faces 8000 --altura 1.2`
  refaz o modelo só na CPU, em segundos. `--suavizar N` só serve para criatura: em móvel de quina
  reta arredonda tudo e estraga (testado na geladeira).
- **Modo CPU do Kaggle**: `python -m nuvem.rodar_gpu pedidos.json SAIDA --cpu` usa uma sessão
  **sem GPU**, que não gasta a cota semanal de GPU. É bem mais lento.
- **Tradutor de pedido**: dicionário e expressões ampliados ("cadeira de rodas", "relógio de
  pêndulo", "anos 50", ...). Antes, palavras em português vazavam para o gerador de imagem.
- **Biblioteca**: `biblioteca/pedidos.json` é o lote gerado na GPU, e os modelos prontos ficam em
  `biblioteca/<nome>/`.

Gerar um objeto NOVO, do zero, continua precisando da IA de imagem e do TripoSG. Isso não roda no
celular. Na GPU leva minutos; na CPU do Kaggle, bem mais.

## Versão 0.3: rosto e acabamento
- **Detalhador de rosto** (`processing/rosto.py`): numa figura de corpo inteiro a cabeça tinha ~60 px e nada depois recuperava olho ou boca. Agora a cabeça é achada (detector de rosto do OpenCV ou, em criatura, a linha dos ombros), ampliada, **redesenhada em alta resolução** pelo SDXL-Turbo em imagem→imagem (mesmos pesos, sem baixar nada) e colada sem costura numa referência 2x maior. Vale para criatura, personagem, animal e fantasia. Desliga com `Gerenciador().detalhar_rosto = False`.
- **Categoria fantasia** e vocabulário de jogo (golem, dragão, guerreiro, cavaleiro, mago, orc, titã, musgo, armadura, olhos brilhantes...). O estilo de terror de "monstro/criatura" continua igual.
- **Acabamento** (`processing/acabamento.py`): tira espinhos e lascas da malha, contraste local (CLAHE), vibrância e nitidez na textura com a paleta cheia (só o estilo PS1 reduz cores), sombra de cavidade nas dobras e brilho nas quinas pintados na textura, e limite de 19.500 triângulos para MeshPart do Roblox (`Gerenciador().destino = "livre"` tira o limite).
- **Render de conferência** (`preview.render_texturizado`): textura amostrada por pixel; a miniatura antiga pintava 1 cor por triângulo e apagava o rosto.
- Limites: o rosto é pintura com relevo leve (TripoSR); as costas continuam inventadas.

![detalhador de rosto](progresso/detalhador_rosto.png)
