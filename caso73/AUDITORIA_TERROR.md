# Auditoria do terror psicológico (CASO 73)

Godot 4.8, renderizador de compatibilidade, alvo principal Android. Feita antes de mexer em qualquer código, sobre o que o projeto realmente tem.

## O que já existia (não foi refeito)

| Pedido da lista | Onde está | Situação |
|---|---|---|
| Diretor de terror com ciclos | `terror/diretor_terror.gd` | Já existia: calma, crescendo, pico e alívio, em Timer de 0,5 s, com pausas depois de objetivo e de susto roteirizado. |
| Gerenciador de eventos e anti-repetição | `terror/eventos_terror.gd` | Já existia: catálogo com intensidade, tipo, zonas, recarga, peso, únicos, os 4 últimos bloqueados e o mesmo tipo seguido pesando menos. |
| Presença sem perseguir | `terror/presenca.gd` | Já existia: passos atrás que imitam os seus, ronda no cômodo ao lado e vulto quando você olha para trás. |
| Objetos que se mexem | `terror/perturbacao.gd` | Já existia: cadeira, copo, lâmpada balançando, porta abrindo e quadro caindo, com aceleração plausível. |
| A casa muda quando não se olha | `noite.gd: _casa_muda` | Já existia: porta ou boneca mudando de lugar fora da vista. |
| Áudio em camadas | buses Amb/Musica/Sfx/Susto/Chuva e `audio_terror.gd` | Já existia: o ambiente abafa com a tensão, há silêncio antes do pico e a geladeira que para. |
| Imitação de voz | `noite.gd` (voz falsa do Rafa) e mensagens falsas no celular | Já existia. |
| Descobertas que mudam | `terror/descobertas.gd` | Já existia: foto da família que muda por ato, marcas no batente, rádio e espelho. |
| TV paranormal | `main.capturar_tv` | Já existia, só no videogame do Ato 1. |
| Medição do jogo | `terror/analise.gd` | Já existia: tempo sem nada acontecer, eventos repetidos e cômodos ignorados, no menu de pausa. |

## O que faltava de verdade

1. **A casa não aprendia nada.** O diretor escolhia eventos sem saber o que o jogador costuma fazer.
2. **Não havia eventos encadeados.** Cada evento era isolado e não dependia da reação do jogador.
3. **Espelho e TV eram fixos.** Faziam uma coisa roteirizada e nunca mais reagiam.
4. **A tensão não tinha número nem nome legível** para medir o jogo.

## O que foi implementado nesta rodada

- **`terror/memoria.gd`: a casa aprende.** Ela registra só o que o jogo consegue observar e reage a isso. Sem registro, não há reação: o teste confirma que, antes do hábito existir, o evento não pode acontecer.
  - **Olhar para trás muitas vezes** (3 ou mais em 5 min): ela passa a vir pela frente. São passos saindo do escuro à frente, que param a 3 m, sem nada lá.
  - **Esconderijo de sempre** (2 usos ou mais): deixa de ser seguro. Ela ouve de mais longe (raio de 5 m em vez de 3,5 m) e arranha a madeira antes de chegar.
  - **A luz que você sempre acende:** é essa que ela apaga quando você está longe, no máximo 2 vezes por partida.
  - **Cômodo onde você mais passa** (depois de 2 min de dados): os eventos pesam 1,5 vez mais ali.
  - **Fotos com o celular** (2 ou mais): o celular tira uma foto sozinho, do lugar onde você está, visto de trás. Você não aparece nela.
  - **Espelho** (a partir do Ato 2, uma vez): o reflexo mostra alguém atrás do seu ombro.
- **`terror/cadeias.gd`: eventos encadeados.** Cada passo depende de onde o jogador está e para onde olha. Os passos têm tempo limite e variações sorteadas.
  - **Cozinha:** a luz pisca, vem um barulho na cozinha e a cadeira aparece puxada. Quando você olha a cadeira, algo cai atrás de você. Quando sai, uma porta está aberta. Se você não for ver, a cadeia termina de outro jeito.
  - **TV:** a TV liga sozinha e mostra a cozinha com a cadeira puxada e alguém em pé. Ela apaga, e a cadeira fica exatamente como a TV mostrou.
  - **De cima:** passos no andar de cima, um sussurro na escada, a porta trancada bate e a luz de cima apaga.
- **Tensão de 0 a 100** com nome: normalidade, estranheza, suspeita, tensão, manifestação e recuperação. Aparece no log e no relatório do menu de pausa, junto com "o que a casa aprendeu".

## O que não foi feito, e por quê

- **"Se ele fecha portas, ela abre":** o jogador não fecha portas livremente neste jogo, porque as portas são do roteiro. Não há o que registrar, e inventar esse hábito seria mentir no sistema.
- **Cômodos impossíveis (geometria que muda):** a casa é pequena e a navegação dos testes automáticos e da Coisa depende das portas fixas. O risco de prender o jogador numa parede é alto para o ganho. A versão estável disso já existe: a casa muda quando você não olha.
- **Espelho em tempo real (reflexo atrasado contínuo):** custaria renderizar a cena duas vezes por quadro no Android. O que foi feito é uma imagem renderizada uma vez, quando você olha o espelho.
- **Partículas e poeira:** não entraram. O filtro PS1 já pesa no celular, e poeira não resolve nenhum problema medido.

## Como verificar

- `--teste-memoria` (com `CASO73_SHOT=pasta` para as fotos): confere cada hábito, as duas cadeias, a foto sozinha e o espelho.
- `--teste-terror`: 900 s de jogo simulado, com a lista de eventos e repetições.
