# CASO 73: bugs e retorno do teste no celular (11/12)

Tirado das capturas que você mandou. Separei o que é bug do que não é.

## Pedidos em aberto (ordem do Bruno)
- [x] **Monstro bem mais bizarro, e vários monstros diferentes**, gerados com a nossa IA 3D.
- [x] Susto escuro demais: a Coisa agora tem luz dura de baixo, contorno forte e pele doentia.
- [ ] **Sustos que dão medo de verdade** (em andamento): 3 jeitos de susto forte sem repetir, silêncio total antes, sons novos. A Coisa já espia da porta da cozinha. Faltam mais pontos de espia e coisas que mudam de lugar.
- [x] Respiração repetitiva e esquisita depois do susto do motoboy: trocada, sem loop.
- [x] **Crescer a casa:** sobrado com segundo andar e sótão de 18 m (rodada 14).
- [x] Pia: a do Hunyuan saiu. Nunca geramos pia na Tripo, e a Tripo está sem créditos.
- [ ] Bugs da lista abaixo.

## Bugs confirmados

1. **Banheiro, acordando no chão: a câmera fica olhando para o teto.**
   Causa achada no código (`main.gd`, cena 7): no chão, a câmera mira a cabeça do Rafa, olhando para cima. Depois o personagem levanta, mas a câmera continua inclinada para cima. Falta mirar de novo o rosto do Rafa depois de levantar.
2. **Sala, fala do Rafa ("Paga no cartão..."): o rosto dele fica fora da tela.**
   A câmera enquadra o corpo do Rafa de perto e corta a cabeça. A mira tem que ir para a altura dos olhos, ou o Rafa tem que ficar mais longe.
3. **"Pegue a lanterna na cozinha": escuro demais.**
   Quase não dá para ver nada além do marcador. Antes de pegar a lanterna, precisa de uma luz mínima, como o luar entrando pela janela.
4. **"Volte e jogue a água na cortina": o jogador se perde.**
   A captura mostra a lanterna apontada para o chão e um canto, sem nenhuma pista de onde fica a cortina. Precisa de marcador de direção ou de um caminho mais claro.
5. **Forro, cena final do Ato 3: riscos brancos e amarelos atravessando a tela.**
   A ideia era a luz do amanhecer entrando entre as telhas, mas no celular parece defeito gráfico. Tem que virar frestas de luz suaves, não linhas.
6. **(melhorado na rodada 14) A Coisa parece sumir no escuro.** No fim do forro, quem chega agora é a criatura do susto, recortada contra a luz do amanhecer.
   Texto original:
   O corpo dela é escuro demais e se mistura com o fundo, então ela some em vez de assustar. Precisa de mais contorno de luz e da silhueta recortada contra algo claro.
7. **(mudado na rodada 14) Parte de acender as luzes pela casa: não funciona bem.** Agora são 6 luzes, e a sexta fica no corredor de cima: você tem que subir a escada no escuro. Falta você jogar e dizer se melhorou.
   Texto original:
   A casa é pequena demais para essa mecânica (retorno seu). Ou a casa cresce, ou essa parte vira outra coisa.

## Objetos feios (não é bug, é arte)
- Gravador da fita: é uma caixa cinza com tampa vermelha.
- A Coisa: no forro, ainda parece um esqueleto escuro.
- Gabinete da pia: nesta versão do APK ainda é o modelo antigo.

## Não é bug
- "PESQUISADOR (fita) / Gra": é o texto aparecendo letra por letra. A captura pegou no meio.
- Cozinha, "Pega o dinheiro aí na mesa?": a câmera mostrando a mesa está certo.

## Design: o mais importante
- **O jogo não dá medo.** Tem poucos sustos, e os que existem são fracos. Nenhum é de pular da cadeira.
- **O jogo é curto.** Está ok para um protótipo.

Ideias para os sustos (para discutir antes de fazer):
- **Silêncio antes do susto:** a música e o ambiente cortam 2 ou 3 segundos antes. O susto em si vem com som alto e a imagem perto da câmera.
- **Susto que quebra uma regra:** algo que você já viu mudar de lugar quando você olha de novo. Exemplos: o Rafa parado no fundo do corredor quando ele devia estar no quarto, ou a porta que você fechou aparecendo aberta.
- **Susto falso antes do verdadeiro:** um gato ou um barulho bobo baixam a guarda; o susto real vem 10 segundos depois.
- **Mais aparições rápidas da Coisa:** de canto de olho, em lugares diferentes, de forma aleatória, para o jogador nunca relaxar.
- **Vibração do celular e tremor de tela** nos sustos grandes.
