# MARÉ MORTA — documento de direção

Este documento cobre a primeira tarefa do briefing: os nove pontos pedidos. Onde algo
**ainda não existe** no protótipo, o texto diz isso.

---

## 1. Visão

Uma estação de pesquisa a 2.300 m de profundidade, a BENTOS-4, estudava um som que vinha
do fundo, o "canto". O projeto tocou gravações de vozes humanas dentro de um tanque, e algo
aprendeu a respondê-las. Hoje a estação está meio alagada. Você acorda num compartimento de
emergência. A única coisa viva além de você **escuta tudo** e **devolve o que ouviu**.

O jogo é sobre **ouvir e decidir em que acreditar**. O medo não vem de ver o monstro: vem de
ouvir uma voz conhecida pedindo ajuda no corredor e não saber se é gente.

## 2. O diferencial real

Muitos jogos têm monstro que escuta. Três coisas juntas tornam este jogo diferente:

1. **A criatura aprende as vozes durante a partida.** Ela não tem um banco fixo de falas.
   Quando o seu rádio toca uma transmissão perto dela, ela memoriza a frase
   (`Creature.learn`) e pode repeti-la mais tarde, espacialmente, de onde estiver. A ajuda que
   você recebe vira isca.
2. **Uma regra legível para separar o real do falso.** O rádio verdadeiro tem chiado e vem do
   aparelho, sem posição no espaço. A imitação vem *do ambiente*, sem chiado. A legenda
   mostra "voz à esquerda, sem chiado". O jogador que presta atenção sobrevive, e o jogo
   ensina a regra por documentos ("Registro de segurança — canal 4"), não por tutorial.
3. **A água como recurso, não como cenário.** Baixar ou subir a água muda quem pode ir aonde.
   Drenar o reservatório abre o caminho, mas a bomba faz o setor inteiro vibrar e acorda a
   criatura. Ligar a energia alaga o corredor, o que deixa você mais lento e mais barulhento
   justamente na fuga.

O conflito central é **progresso custa barulho**. Toda ação que avança o jogo (bomba, portas,
rádio, energia) é um som que ela ouve.

## 3. Arquitetura de gameplay

```
                 ┌───────────── Game (src/game.js) ─────────────┐
 input ─────────►│ PlayerController   InteractionSystem          │──► bus de eventos
                 │ Flashlight  Radio  Inventory  ObjectiveManager │      │
                 │ WaterLevelManager  DoorSystem  Grid (A*/LOS)   │      ├─► AudioManager (Web Audio HRTF)
                 │ NoiseSystem (SoundDetection)   CreatureAI      │      ├─► WorldView (three.js)
                 │ Checkpoint (snapshot/restore)                  │      └─► HUD (DOM)
                 └────────────────────────────────────────────────┘
```

**Regra de ouro:** `Game` e todos os sistemas de lógica são JavaScript puro, sem three.js e
sem navegador. Por isso o jogo inteiro roda no Node e é testado ali, inclusive uma partida
completa até a vitória. Render, áudio e HUD só *escutam* eventos.

| Sistema | Arquivo | Responsabilidade |
|---|---|---|
| PlayerController | `src/player/player.js` | movimento, colisão com a grade, fôlego, passos → ruído |
| InteractionSystem | `src/game.js` (`findInteractable`, `interact`) | o que está na mira e o que acontece ao usar |
| InventorySystem | `src/game.js` (`inventory`, `taken`) | sinalizadores, bobina, itens pegos |
| FlashlightSystem | `src/systems/flashlight.js` | bateria, falhas, interferência perto da criatura |
| Rádio | `src/systems/radio.js` | fila de transmissões; ligado = chiado = ruído |
| ObjectiveManager | `src/systems/objectives.js` | cadeia de objetivos (aceita fora de ordem) |
| WaterLevelManager | `src/world/water.js` | nível por zona; altura contínua para o visual, nível discreto para a lógica |
| DoorSystem / Pressure | `src/world/doors.js` + `Game.doorRule` | portas comuns, estanque (pressão) e comporta (energia) |
| Grid | `src/world/grid.js` | bloqueio por agente, linha de visão, A* com dutos |
| SoundDetectionSystem | `src/systems/noise.js` | eventos de ruído, atenuação, paredes, mascaramento ambiente |
| CreatureAI | `src/ai/creature.js` | máquina de estados, memória, visão, imitação |
| SaveSystem | `Game.snapshot/restore` + `localStorage` em `main.js` | checkpoints |
| AudioManager | `src/audio/audio.js` | todo o som, sintetizado, espacial |
| WorldView | `src/render/scene.js`, `creatureMesh.js`, `textures.js` | cena 3D procedural |
| HUD | `src/ui/hud.js` | objetivo, mira, legendas, medidor, telas |

## 4. Mapa conceitual

### Estação completa (planejada)

```
                  [F] EVACUAÇÃO ── elevador, navegação, comunicação
                        │ (elevador vertical)
 [A] HABITAÇÃO ═══ [B] PESQUISA ═══ [E] CONTENÇÃO (origem)
      │   ╲            │   ╲              ║ dutos inundados
      │    ╲ atalho    │    ╲ laboratório ║
 [C] MANUTENÇÃO ══ [D] PROFUNDIDADE ═════╝
   (bombas, energia)  (alagado, mergulho)
 ═══ passagens que mudam com a água   ── corredores secos
```

Cada setor tem pelo menos duas entradas, e uma delas depende da água. O D só é
explorável drenando a partir do C. O E se liga ao D por dutos que só a criatura usa até o
jogador conseguir o equipamento de mergulho.

### Protótipo: Setor C (8 salas, jogável hoje)

```
################################
#...i#.........L#....i.#########     S  início         D porta comum
#.S..D..tt..tt..D......#########     P  porta estanque B comporta (energia)
#....#.....g.i..#.....d#####...#     K  console        L armário (esconderijo)
#i..d#.d........#L.....#####...#     g  grade de duto  ~ reservatório (fundo → raso)
##D#######D#########D#######...#     ≈  toca (sempre funda)   C bobina
#..........................B..K#     i  item           d documento   t mesa
#..........................#...#
###D##########P#########D###...#     Corredor (linha 6–7): seco → alaga no clímax
#.....L##i~~~~~~~~~~##d...i#...#
#......##~~~~~~~~~~~##.....#####     Dutos (só a criatura): toca ↔ refeitório,
#K.....##~~~d~~~~~~~##....K#####       toca ↔ sala elétrica, toca ↔ controle de pressão
#....g.##~~~~~~~~~~~##.g...#####
#.i..d.##~~~~~~~≈≈≈≈##L....#####
#########~~~~~~~≈≈≈≈############
#########~~~~~~~≈≈g≈############
#########~C~~~~~≈≈≈≈############
```

Há dois caminhos do início ao corredor: pela porta sul ou pelo refeitório e pela sala de
segurança. Os três dutos fazem a criatura aparecer em lugares inesperados. A bobina fica no
canto oposto à toca, a seis tiles de água funda.

## 5. A criatura — O ECO

**Aparência (placeholder procedural no protótipo):** cerca de 2,6 m, magríssima, pernas
digitígradas dobradas para trás, braços que passam dos joelhos, costelas aparentes, pele
pálida e úmida. A cabeça é o elemento reconhecível: um crânio liso sem olhos, uma fenda
vertical escura no lugar do rosto e um **leque de membranas translúcidas** atrás, que são os
órgãos de escuta. As membranas se abrem quando ela escuta. Os movimentos da cabeça são em
trancos curtos e imprevisíveis, e o passo tem ritmo irregular.

**Percepção:**
- *Audição (principal):* `percebido = alcance - distância - 5 se houver parede`, multiplicado
  pela agressividade. O ruído ambiente (bomba, sirene) mascara sons menores por perto. Na
  água, ela ouve melhor os passos na água (+4).
- *Visão (fraca):* vê luz de longe (15 m), movimento só de perto (4,5 m) e quase nada parado
  (2,5 m). Agachar reduz em 30%. A detecção é gradual (`seeMeter`), não instantânea.
- *Memória:* os últimos 4 estímulos, a posição do último som e a "suspeita" (0–100), que
  decai com o tempo.
- **Não sabe onde você está.** Mesmo no clímax ela vai até o painel onde a energia foi ligada,
  não até você.

**Estados** (`src/ai/creature.js`):

| Estado | Comportamento | Sai para |
|---|---|---|
| Oculta | submersa na toca, invisível; ouve mal (−3), exceto água | Patrulha (timer) / Investigação (som > 5) |
| Patrulha | anda entre pontos, para e escuta | Escuta / Investigação / Caça / Retorno |
| Escuta | para, vira a cabeça para o som, abre as membranas | Investigação ou volta |
| Investigação | vai ao som com erro proporcional à fraqueza do som | Busca / Patrulha |
| Aproximação | suspeita alta: lenta, respiração baixa, imita vozes mais vezes | Busca / Caça |
| Caça | som forte: rápida até o ponto | Busca |
| Perseguição | te viu: segue sua posição real; perde após 2,2 s sem ver | Busca |
| Busca | último ponto conhecido, o armário mais próximo (para e escuta) e pontos aleatórios | Retorno |
| Retorno | volta para a toca (geralmente por duto) | Oculta |

**Vantagens ambientais:** na água ela é 35% mais rápida, no seco 10% mais lenta. Usa dutos a
5 m/s e, enquanto está neles, só se percebe pelas batidas nos canos, que são espaciais e
mostram o trajeto. A cada objetivo concluído ela fica mais agressiva: ouve mais, se move mais
rápido, fica menos tempo escondida e busca por mais tempo.

**Esconderijo justo:** o armário é seguro, a menos que (a) ela tenha visto você entrar,
(b) a lanterna esteja ligada lá dentro (a luz vaza pelas frestas) ou (c) o rádio toque com ela
perto.

**Imitação:** a cada 8–26 s, em patrulha, investigação, aproximação ou busca, ela pode
1) repetir uma fala aprendida do seu rádio, 2) repetir uma fala antiga dos funcionários ou
3) imitar passos ou porta. O som sai da posição dela.

## 6. Mecânica de inundação

**Modelo:** cada zona (setor ou sala) tem uma altura de água. A lógica usa três níveis
discretos:

| Nível | Altura | Jogador | Criatura |
|---|---|---|---|
| 0 seco | 0 m | normal | 10% mais lenta |
| 1 raso | 0,45 m | 60% da velocidade, passos ×1,8 mais altos (som de água) | 35% mais rápida, ouve melhor a água |
| 2 fundo | 2,6 m | não entra (sem equipamento de mergulho) | nada, fica invisível |

A transição é animada (`setLevel(zona, nível, duração)`). O nível lógico muda quando a altura
passa de um limiar, e isso dispara eventos. Não há simulação de fluido: a água "flui" porque
os sistemas mudam o alvo das zonas.

**Consequências reais no protótipo:**
- A porta estanque só abre com o reservatório fora do nível 2 (diferencial de pressão). O
  medidor mostra a leitura em bar.
- A navegação (A*) do jogador e da criatura muda: o jogador não atravessa o fundo, a criatura
  prefere a água (custo 0,75).
- A bomba de drenagem gera ruído ambiente que mascara passos perto dela, mas emite pulsos
  que a criatura ouve a 30 m.
- A energia alaga o corredor: a fuga fica lenta e barulhenta.

**Ainda não feito:** objetos flutuando, risco elétrico na água e o nível 2 explorável com
mergulho (oxigênio). O sistema já suporta isso, porque são novos consumidores do mesmo
`tileLevel`.

## 7. Engine: por que Three.js agora e Godot depois

| Critério | Godot 4 | Three.js (navegador) |
|---|---|---|
| Qualidade visual final (GI, volumétricos, pós-processamento) | **melhor** | limitada |
| Ferramentas de level design | **editor completo** | nenhuma: mapa em código |
| Eu consigo rodar, testar e tirar screenshots aqui | não (sem GPU nem tela) | **sim** (Chromium headless) |
| Você jogar sem instalar nada | não | **sim** (abrir um link) |

Escolhi Three.js para o protótipo por causa da regra 2 do briefing: não declarar que algo
funciona sem testar. Godot é a recomendação para a produção. A lógica foi separada da
renderização exatamente para isso: `game.js`, a IA, a água, o som e as portas são
portáveis quase linha a linha para GDScript, porque não usam nada do three.js.

## 8. Estrutura do projeto

```
mare-morta/
  index.html, style.css        página e HUD
  vendor/three.*.js            three.js r187 (MIT), sem build, sem npm install
  src/config.js                todos os números de balanceamento
  src/game.js                  integração + regras + checkpoint
  src/world/  map.js water.js doors.js grid.js
  src/systems/ noise.js flashlight.js radio.js objectives.js
  src/player/player.js
  src/ai/creature.js
  src/render/ scene.js creatureMesh.js textures.js
  src/audio/audio.js
  src/ui/hud.js
  tests/*.test.mjs             testes de lógica (node --test)
  tests/e2e.mjs                navegador real: joga e tira screenshots
  tools/serve.mjs              servidor local
  tools/balance-climax.mjs     bot que simula a fuga final em 40 seeds
```

## 9. Escopo do protótipo (versão mínima jogável) e o que foi verificado

Pedido no briefing → estado atual:

| Item | Estado |
|---|---|
| 1 setor, 5–10 salas interligadas | ✅ 8 salas, 2 rotas, 3 dutos |
| Criatura funcional | ✅ 9 estados, audição, visão, memória, dutos, imitação |
| Lanterna | ✅ bateria, falhas, interferência, denuncia o jogador |
| Rádio | ✅ transmissões, fila quando desligado, faz barulho, ensina falas à criatura |
| Recuperar componente | ✅ bobina de relé |
| Porta bloqueada | ✅ porta estanque (água) e comporta (energia) |
| Área inundada | ✅ reservatório (drenável), toca (sempre funda) e corredor (alaga) |
| Esconderijo | ✅ 4 armários |
| Perseguição | ✅ perseguição, busca e clímax com sirene |
| Condição de vitória | ✅ elevador com contagem de 8 s |
| Checkpoint | ✅ ao pegar a bobina e ao ligar a energia |

**Testado de fato:**
- 24 testes de lógica (`npm test`), incluindo uma partida completa até a vitória, regras de
  água e pressão, cada transição relevante da IA e 10 minutos simulados × 6 seeds sem
  exceção.
- Teste no Chromium headless (`tests/e2e.mjs`): carrega, joga do início à vitória pela API,
  16 screenshots e zero erros no console.
- Balanceamento do clímax (`tools/balance-climax.mjs`, 40 seeds por estratégia):
  correndo, 21 vitórias e 19 mortes; andando, 40/40; com sinalizador, 40/40; agachado,
  0/40, porque é lento demais com a sirene chamando a criatura para o elevador.

**Não testado:**
- Ninguém jogou com mouse e teclado. A sensação, o medo e a dificuldade do começo do jogo
  ainda são hipóteses até um teste humano.
- O áudio foi gerado, mas não ouvido por mim. O teste só garante que não há erro.
- Desempenho em máquina fraca.

## Próximos passos (em ordem)

1. **Você joga 2–3 vezes no celular (APK) e no PC** e anota onde ficou entediado, onde morreu sem entender e o que deu
   medo. Isso vale mais que qualquer item abaixo.
2. **Vozes reais:** gerar as falas da Inês e dos funcionários. Para a imitação funcionar, a voz
   imitada precisa soar igual à original, só que limpa. Hoje é um murmúrio com legenda.
3. Ajustar o agachar no clímax (hoje é armadilha) e a curva de agressividade.
4. Segundo setor (D, Profundidade) com mergulho e oxigênio.
5. Decisão de engine para a produção: portar para Godot quando as mecânicas estiverem
   validadas.

## Lista de assets e licenças

Terceiros: three.js r0.187 (licença MIT, em `vendor/THREE_LICENSE`), incluindo `GLTFLoader`,
`SkeletonUtils`, `BufferGeometryUtils` e o decodificador Meshopt em `vendor/addons/` (mesma
licença e mesmo pacote). Texturas de parede, piso e teto, água e sons continuam procedurais,
gerados por código deste repositório.

### Modelos 3D gerados no Tripo Studio (conta do autor)

Gerados em 11/12/2026 pela conta Tripo do usuário, via MCP: HD v3.1 com textura 2K,
exportados em GLB com compressão Meshopt (textura de 1024 px nos objetos grandes e de 512 px
nos itens). Estão em `assets/models/` e somam 2,6 MB. Se algum arquivo faltar, o jogo volta
para a versão procedural do objeto. **Os termos de uso comercial dependem do plano do Tripo:
confirme no site antes de vender o jogo.**

| Arquivo | O que é | Extras |
|---|---|---|
| `creature.glb` | O Eco | rig bípede do Tripo + animações `walk`, `run`, `look_around` (presets retargetados) |
| `locker.glb` | armário com frestas | — |
| `console.glb` | console com CRT (bomba, painel, elevador) | — |
| `table.glb` | mesa de refeitório com bancos | — |
| `pressuredoor.glb` | porta estanque com visor e roda (também a comporta) | — |
| `crate.glb` | caixote de equipamento (base dos itens e documentos) | — |
| `flashlight.glb`, `radio.glb`, `battery.glb`, `noisemaker.glb`, `component.glb`, `medkit.glb` | itens coletáveis | — |

Créditos gastos, **estimativa pela tabela de referência do Tripo** (o valor real está no
painel do Tripo): 12 modelos × 25 (HD v3.1 15 + textura 2K 10) = 300; rig 20; 3 animações
× 10 = 30; exportações sem custo no plano pago. Total ≈ 350 créditos.

Os .glb exportados olham para +X; `src/render/models.js` gira tudo para +Z (a frente no jogo).
`tools/preview.html?m=nome` mostra um modelo de frente, de lado e de cima, com grade de 1 m.

### Ainda procedural (próximas trocas)

| Necessidade | Onde procurar | Observação |
|---|---|---|
| Texturas PBR (metal oxidado, concreto úmido, pintura descascada) | ambientCG, Poly Haven | historicamente CC0; confirme cada uma |
| Efeitos sonoros (metal, água, ventilação) | Freesound | a licença varia por arquivo (CC0, CC-BY, CC-BY-NC): leia cada um |
| Vozes da Inês e da imitação | ElevenLabs (já conectado nesta sessão) | gasta créditos da sua conta; confirme os termos de uso comercial do seu plano |
| Animações próprias da criatura (emergir, rastejar, sair do duto, pegar o jogador) | Tripo `text_to_motion` ou animação manual no Blender | hoje: presets genéricos + trancos de cabeça por código |

Lista completa por categoria (cenário, objetos, criatura, água):
- **Cenário:** parede modular 2×3 m (4 variações de sujeira), piso de chapa e grade,
  teto técnico, porta estanque com roda e visor, comporta, batentes, 3 tipos de luminária.
- **Objetos:** console de controle (bomba e painel), armário com frestas, mesa de refeitório,
  cama, cadeira, monitor CRT, rádio portátil, lanterna, bateria, sinalizador acústico,
  bobina de relé, caixotes, papéis, tubulações retas, curvas e com flange, cabos.
- **Criatura:** malha esculpida (cerca de 15k tris para jogo), textura de pele úmida (albedo,
  normal, roughness, subsurface), rig com cabeça e membranas independentes, animações
  (andar irregular, rastejar, emergir, escutar, perseguir, pegar o jogador, sair do duto),
  sons (respiração, cliques de ecolocalização, guincho, batida no cano, deslocamento na água).
- **Água:** shader de superfície com normal animada e reflexo, partículas de sujeira em
  suspensão, bolhas, cáusticas no teto, efeito de submersão (filtro e abafamento do áudio).
