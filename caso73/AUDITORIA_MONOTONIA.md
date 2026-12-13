# Auditoria: por que o CASO 73 fica monótono (segundo prompt)

Complementa `AUDITORIA_TERROR.md`. Aqui o foco é o que o jogador **faz** entre um susto e outro.

## Etapa 1: causas (medidas no código)

1. **Quase toda interação é obrigatória.** Na casa do Rafa, das ~30 interações, só 4 eram opcionais:
   - olhar geladeira, olhar janela, sentar, olhar TV.
   - O resto é objetivo do roteiro (`esperar_usar`), ~50 ao todo, com marcador na tela.

   Andar pela casa não rende nada que não esteja na seta. Essa é a causa principal: **exploração sem recompensa**.
2. **As descobertas opcionais ficavam longe.** Os 5 recortes, o diário e a fita secreta existem, mas aparecem só em trechos específicos (noite, ato 3) ou na casa da vizinha. Na casa principal, durante os atos 1 e 2, não havia o que achar.
3. **A casa não mudava entre as visitas.** Volta-se várias vezes aos mesmos cômodos (sala, corredor, cozinha) e eles estavam sempre iguais, fora o que o roteiro muda.
4. **O diretor de eventos quase nunca rodava** (ver a outra auditoria). Daí os longos trechos andando sem nada.
5. **Nenhum dado de jogo real.** Ninguém sabe onde o jogador fica entediado. As decisões até aqui foram chute: meu, e seu.

## Etapa 2: melhorias em ordem de prioridade

| # | Melhoria | Por quê | Situação |
|---|---|---|---|
| 1 | **Análise da partida** no menu de pausa ("RELATÓRIO DA PARTIDA") | Sem dados, todo ajuste é chute. Mede tempo sem nada, objetivo demorado, repetição, cômodos ignorados e descobertas. Quem testa tira print e manda | **feito** (`scripts/terror/analise.gd`) |
| 2 | **Descobertas** na casa do Rafa (6), que **mudam de ato para ato** | Recompensa quem olha com calma, conta a história de 1973 sem fala explicando, e dá motivo para voltar a cômodos já vistos | **feito** (`scripts/terror/descobertas.gd`) |
| 3 | Diretor de tensão ligado em todo trecho livre, com objetos que mexem e ficam mudados | Contraste calma/tensão/intensidade e casa que lembra o que aconteceu | **feito** (primeiro prompt) |
| 4 | Consequência das descobertas | Para a curiosidade ter preço: cada descoberta deixa o diretor menos paciente (calma até 30% mais curta) e entra nos créditos | **feito** |
| 5 | Escolhas com consequência real (ex.: ir ou não atrás da voz do Rafa; ler ou não o diário) | Pedido no prompt | **não feito**: escolha que muda o final exige decidir a história junto com você. Escolha decorativa o prompt proíbe. Proposta abaixo |
| 6 | Seta de objetivo opcional | O marcador tira a exploração | **não feito**: esperando o relatório de um teste real |

### As 6 descobertas

| Descoberta | Onde | O que acrescenta | Muda? |
|---|---|---|---|
| Foto da família | Sala, quadro em cima da escada | Quem morava ali em 1973 | Ato 2: alguém na porta da cozinha. Ato 3: ele está atrás da menina |
| Marcas de altura | Batente do quarto, lado do corredor | O nome da menina (Ana, 11 anos em 1973) e um risco sem nome no alto | Ato 3: o risco de cima subiu |
| Gaveta | Escrivaninha do quarto | Bilhete: "ELE NÃO GOSTA DE LUZ. QUANDO ELE CHEGA, ELE APAGA." É a pista da mecânica das luzes, dada pela história | Ato 2: o "APAGA" foi riscado de novo, rasgando o papel |
| Calendário | Cozinha, parede da direita | Maio de 1973: o 12 riscado, o 15 "MUDANÇA" (bate com o recorte 5) | não |
| Rádio | Em cima da geladeira | Gravação incompleta | Ato 2: voz de menina contando "onze... doze...". Ato 3: "...doze... vem." O rádio desliga sozinho |
| Espelho | Banheiro | — | Ato 2: marcas de dedo por dentro do vidro (as mesmas do quadro de luz) |

## Proposta de escolha real (para decidir com você)

**A voz do Rafa** já existe na noite.
- **Escolha:** responder ou não. Responder chamando o nome dele dá uma pista, mas ela ouve e vem.
- **Consequência:** isso conta no final. Quem respondeu as vozes acaba no final "Fica"; quem não respondeu, no "Amanhecer".

Só faço se você topar, porque mexe em como os finais são decididos.

## Etapa 5: o que ainda deixa o jogo monótono (avaliação honesta)

- **O roteiro continua uma fila de tarefas com seta.** As descobertas e o diretor preenchem o meio, mas a espinha do jogo ainda é "vá até ali, aperte ali".
- **Falas demais** (~170). Muita coisa é explicada em vez de mostrada.
- **Ser pego custa pouco** fora da noite.
- **Eu não consigo medir medo nem tédio.** Os testes automáticos medem se funciona e com que frequência, não se é bom. O relatório da partida existe para isso: o próximo ajuste deve vir de um print dele, de uma partida de verdade.
