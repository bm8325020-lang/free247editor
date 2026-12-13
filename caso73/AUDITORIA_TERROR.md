# Auditoria técnica: por que o CASO 73 não dá medo (fase 1)

Feita lendo o código. "Testado" aqui só quando o teste foi rodado de verdade.

## 1. Estrutura

- **Godot 4.8**, renderizador GL Compatibility (`project.godot`), exportação Android.
- **Quase não há cenas.** `raiz.tscn` e `main.tscn` são só a casca. A casa, os móveis, as luzes e os personagens são montados por código:

| Script | Linhas | Função |
|---|---|---|
| `main.gd` | 4276 | O jogo todo: atos, sustos, diretor, caçada, áudio, testes |
| `casa.gd` | 1820 | Constrói a casa |
| `ala_oeste.gd` | 289 | Ala oeste |
| `noite.gd` | 698 | Noite dos fusíveis |
| `hud.gd` | 930 | Interface |
| `jogador.gd` | 285 | Jogador |

- Áudio: buses Amb, Musica, Sfx (com reverb leve) e Susto. Loops de ambiente: garoa, chuva, geladeira, TV, drone, tensão e perseguição. Sons 3D posicionados.
- Luz: OmniLights por cômodo, com liga/desliga (`acender`/`apagar`), piscar (`_piscar`) e lanterna.

## 2. O que já existe de paranormal (não reinventar)

| Sistema | Onde | O que faz |
|---|---|---|
| Diretor de sustos | `main.diretor()` | A cada 5 s sorteia, com chance crescente, um de 24 eventos (`_EVENTOS`) sem repetir até a lista acabar. Proíbe evento logo depois de susto forte (45 s). Tem susto falso e silêncio antes do visual (`_vacuo`). |
| Eventos | `main._evento()` | Na maioria, **um som 3D tocado num ponto**: batida, passos no forro, rangido, sussurro, pedra, prato. Visuais: relance no corredor, espiar no batente, vulto na escada e no salão. Físicos: quadro entorta, torneira abre. |
| Susto forte variado | `impacto_coisa()` (3 jeitos) e `_susto_variante()` (3 variantes) | Não repete o anterior. |
| IA da entidade | `main._cacar()` e `noite.destino()` | Rota por portas, apaga luz, fareja o esconderijo. Na noite: patrulha, ouve, vê (raio maior com lanterna) e embosca. |
| A casa muda | `noite._casa_muda()` | Porta, boneca, cadeira de rodas e carrinho mudam quando você não olha. **Só na noite.** |
| Esconderijo e respiração | `_esconder()` e `_prender_respiracao()` | Recém-feito. |

## 3. Por que é repetitivo e não dá medo (motivos técnicos)

1. **O diretor quase nunca está ligado.** `diretor_ativo = true` aparece em só 3 trechos curtos dos atos 1 e 2 (linhas ~1838, ~1896 e ~2115). Na vizinha, no ato 3, na noite e no forro ele fica desligado. Na maior parte do tempo, o que acontece é só o roteiro fixo, sempre igual a cada partida.
2. **O diretor é um cronômetro, não um diretor.** Ele não sabe se o jogador está no escuro, sozinho, parado ou correndo, nem se acabou de levar susto pequeno. Não tem curva de tensão: não constrói, não chega a um pico e não dá descanso. Por isso os eventos parecem soltos, "aleatórios", e não uma presença.
3. **Quase tudo é só som.** De 24 eventos, 17 são `som3d` num ponto. Nada se move de verdade (só o quadro e a torneira). Por isso não parece físico: o jogador ouve uma cadeira, mas a cadeira não existe nem saiu do lugar.
4. **A entidade só existe em dois modos: invisível ou caçando.** Falta o meio-termo que dá medo: a presença que te segue, que para quando você para, que está no cômodo ao lado.
5. **Estrutura de tarefas com seta.** São ~50 `esperar_usar`/`esperar_chegar` com marcador na tela e ~170 falas explicando. O jogador sempre sabe para onde ir e o que vai acontecer. Isso é **roteiro**, não sistema, e não muda nesta missão (ver item 6).
6. **O silêncio é curto e sempre igual.** `_vacuo` dura 2,6 s, só antes dos visuais. O ambiente fica no mesmo volume o tempo todo.

## 4. Conflitos e duplicações

- **Dois agendadores de eventos:** `main.diretor()` e o `_casa_muda`/`_voz_falsa` com timers próprios em `noite.gd`. Eles não se conhecem e podem disparar coisas juntos.
- **Três IAs de perseguição:** `_cacar`, `noite.destino` (que se encaixa dentro de `_cacar`) e `_caca_forro`. Funcionam, e reescrever é risco alto para pouco ganho. Ficam.
- **Coerência:** o diretor pode mostrar um vulto num cômodo enquanto a Coisa está caçando em outro (dois "ela" ao mesmo tempo). Hoje isso não acontece só porque o diretor fica desligado nas caçadas.

## 5. Soluções (fase 2) e onde ficam

Tudo em `scripts/terror/`, reaproveitando `_evento`, `_vacuo`, `som3d`, `_piscar`, `abrir` e as portas e luzes que já existem:

| Sistema pedido | Arquivo | O que faz |
|---|---|---|
| Horror Director + Horror Pacing | `diretor_terror.gd` | Tensão de 0 a 1 calculada a partir do estado do jogador (escuro, sozinho, parado, tempo sem evento). Fases CALMA → CRESCENDO → PICO → ALÍVIO, com descanso mínimo. Substitui o cronômetro do `diretor()` e passa a funcionar em todo trecho livre. |
| Event Manager + Event Variation | `eventos_terror.gd` | Catálogo com intensidade, cômodo, recarga, peso e "precisa que o jogador não esteja olhando". Sorteio ponderado com punição por repetição recente (no lugar de "sem repetir até acabar a lista", que zera e repete em bloco). |
| Environmental Disturbance | `perturbacao.gd` | Objetos que se movem de verdade, com som sincronizado e aceleração plausível: cadeira da cozinha que arrasta, copo que escorrega e quebra, lâmpada pendente que balança, porta que abre devagar, quadro que cai. |
| Entity AI (presença) | `presenca.gd` | Camada fora da caçada: AUSENTE → RONDANDO → SEGUINDO (passos atrás que **param quando você para**) → OBSERVANDO (os relances que já existem). Nunca se mostra junto com a caçada. |
| Dynamic Audio | `audio_terror.gd` | Volume do ambiente e um grave de presença guiados pela tensão. O silêncio antes do pico cresce aos poucos. Atualiza a cada 0,25 s, não por quadro. |

**Regras de coerência:**
- Sem aparição visual durante a caçada.
- No máximo um evento intenso por pico.
- Nada durante fala, leitura ou esconderijo.
- O mesmo tipo de evento não se repete em sequência.
- Evento visual só no cômodo em que o jogador está ou no vizinho.

**Não está nesta missão, mas é o que mais pesa** (você pediu para não remover funcionalidades):
- A seta de objetivo.
- O excesso de falas.
- Ser pego sem consequência real.

Recomendo virar opção depois.

**Backup:** o commit `1b24cb0` é o ponto de volta (`git checkout 1b24cb0 -- caso73/scripts`).

---

# Fase 2: o que foi implementado

## Arquivos

| Arquivo | Novo/alterado | O quê |
|---|---|---|
| `scripts/terror/diretor_terror.gd` | novo | Diretor de tensão e ritmo: CALMA → CRESCENDO → PICO → ALÍVIO, ajustável em `CFG` |
| `scripts/terror/eventos_terror.gd` | novo | Catálogo de 30 eventos (intensidade, tipo, cômodo, recarga, peso, único, pode na caçada) e escolha ponderada anti-repetição |
| `scripts/terror/perturbacao.gd` | novo | Cadeira que arrasta, copo que escorrega/cai/quebra (os cacos ficam), lâmpada que balança com a luz junto, porta que abre devagar, quadro que cai |
| `scripts/terror/presenca.gd` | novo | "Seguindo": passos atrás no seu ritmo, que param quando você para e somem se você olha. "Rondando": passos lentos no cômodo ao lado |
| `scripts/terror/audio_terror.gd` | novo | Ambiente abafa e baixa com a tensão (efeitos no bus Amb), grave de presença, silêncio antes do pico, geladeira que para de repente |
| `scripts/main.gd` | alterado | Cria os módulos; `modo_livre()`, `terror_pode()`, `terror_executar()`; objetivo cumprido pausa o diretor 15 s; `ato_atual`; o `diretor()` antigo não é mais chamado (os eventos dele são reaproveitados); testes `teste-terror` e `teste-perturbacao` |
| `scripts/noite.gd` | alterado | `_casa_muda` consulta o diretor (não empilha com outro evento) e conta como evento |
| `scripts/casa.gd` | alterado | A lâmpada do corredor ficou num pivô (para poder balançar); visual igual |
| `scripts/jogador.gd` | alterado | Sinal `passo_dado`; **passos de volta** (não havia som de passo: os .mp3 esperados nunca existiram) |
| `sons/passo_casa_1..4.wav` | novo | Passos reais CC0 (créditos em sons/CREDITOS.txt) |

## Onde o diretor age

Atos 1 a 3, sempre que o jogador está livre: indo atrás de um objetivo, na noite dos fusíveis ou na caçada das luzes.
Nunca no prólogo nem no forro, e nunca durante fala, leitura, esconderijo ou nos 45 s depois de um susto do roteiro.
Antes, ele ficava ligado em só 3 trechos.

## Testes feitos (de verdade)

- `teste-perturbacao`: foto de cada objeto antes, durante e depois. A cadeira sai do canto, o copo cai e deixa cacos, a lâmpada balança, o quadro vai para o chão e a porta abre. Corrigido: a cadeira estava encavalada nas 4 cadeiras da mesa (o modelo da mesa já tem cadeiras).
- `teste-terror` (15 min de jogo simulado, andando pela casa): fases alternando; 12 a 15 eventos (cerca de 1 por minuto, descanso de 40 a 80 s depois de cada pico); nenhum evento repetido em sequência; custo médio de processamento 0,5 a 0,64 ms por quadro.
  - Corrigido: 3 de 4 picos saíam vazios. Agora não há dois alarmes falsos seguidos, e o pico cai para intensidade 2 ou 1 se a forte não cabe no cômodo.
- O que **não** dá para testar aqui: se assusta. Isso só jogando, de fone.
