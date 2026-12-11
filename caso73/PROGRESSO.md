# CASO 73: progresso da noite

Leia de cima para baixo. A rodada mais nova fica no topo.

## Rodada 2: Ato 3, parte 1 ("O forro", a caçada)

**O que entrou** (corre direto depois do Ato 2; o menu agora também tem "CONTINUAR DO ATO 3"):

1. **Você acorda no chão do corredor.** O Rafa sumiu. No lugar onde ele caiu estão as fitas 4 e 5.
2. **No gravador, o pesquisador conta a regra:** a Coisa não entra onde tem luz. Em 1973 eles acenderam a casa inteira e chamaram a menina pelo nome até o sol nascer. E ela apaga as luzes: "se uma lâmpada ficar apagada quando o dia nascer, ele fica com a pessoa."
3. **A caçada.** Cada cômodo (sala, cozinha, corredor, quarto e banheiro) tem um interruptor, e é preciso acender os 5. A Coisa anda pela casa atrás de você, passando pelas portas:
   - em cômodo aceso ela não entra: para na porta e, depois de uns 8 segundos, apaga a luz;
   - se você acende a luz do cômodo onde ela está, ela guincha e some, e volta pelo quintal;
   - quando ela chega perto, o som da casa some e só fica a respiração dela;
   - se ela te pega no escuro, vem o jumpscare e você volta para a sala, sem perder o progresso.
4. **[SUSTO] Guarda-roupa.** Na 3ª luz, as pancadas vêm pelo corredor: "Esconda-se no guarda-roupa!" Ao abrir, o Rafa já está lá dentro, pálido e de olhos brancos, e diz com a outra voz: "Achou." Depois ele some.
5. **Casa toda acesa:** o alçapão do forro abre sozinho, a escada desce e o Rafa chama lá de cima. A parte termina em "CONTINUA... O FORRO VEM AÍ".

**Bugs achados e corrigidos nesta rodada:**
- A Coisa ficava parada na porta para sempre, sem apagar a luz: o contador de espera zerava a cada recálculo de rota.
- Depois de apagar a luz, ela ficava indo e voltando na porta, porque a rota recalculada a puxava para trás.
- Para pegar o interruptor do banheiro era preciso passar atrás da porta aberta. Mudei o interruptor de lugar.

**Testes:**
- O jogo inteiro, do prólogo ao alçapão, passou no piloto automático.
- Um teste novo da caçada (`teste-caca`) confirma que a Coisa apaga a luz da sala e pega o jogador parado.
- As capturas foram conferidas no build web.

**Ainda falta:** o forro (Ato 3, parte 2), o Amanhecer e os 3 finais. Também falta o esconderijo no beliche e na cortina do box (hoje o único esconderijo é o guarda-roupa, e só na cena do susto).

**Ponto fraco honesto:** a Coisa atravessa móveis (só respeita paredes e portas). No escuro, com a lanterna, quase não dá para perceber, mas dá.

**APK:** `caso73-ato3.apk` na raiz da pasta.

## Rodada 1: Ato 2, "A luz caiu"

**O que entrou no jogo** (corre direto depois do Ato 1, sem tela de fim no meio):

1. **No escuro:** o Rafa confessa que tudo começou quando a família se mudou e que ele te chamou porque não queria ficar sozinho.
2. **Lanterna:** fica em cima da pia. A partir dela, a lanterna presa à câmera é a única luz da casa (com sombra).
3. **Porta dos fundos:** é a mesma que bateu sozinha no Ato 1. Agora ela está só encostada e leva ao quintal. O quintal ganhou colisão nos muros.
4. **Quadro de luz no muro da vizinha. [SUSTO]** Todos os disjuntores estão desligados. Uma mão comprida demais sai da fresta do muro e agarra você, com flash vermelho, tremor e vibração. A Dona Zuleica sussurra: "Ele voltou, né? Igual em 73." Do outro lado do muro só tem mato.
5. **A luz volta, e começam as pedras:** pedras no telhado, cada vez mais. Os pratos do escorredor saem voando da cozinha e se espatifam na sala.
6. **A cortina pega fogo**, com partículas e luz laranja tremendo. Você corre até o tanque, pega o balde e acha a fita 2 no fundo do tanque. Depois volta e apaga o fogo, e a cortina fica preta.
7. **O Rafa aparece com 3 riscos finos no braço**, "como de unha".
8. **A TV liga sozinha**, mesmo fora da tomada. Atrás da tampa está a fita 3. No gravador, o pesquisador diz que não é a casa: "Ele escolhe uma pessoa."
9. **[SUSTO FINAL]** A luz cai de novo. O Rafa está no fim do corredor, de costas, e fala com outra voz: "Você também vai ficar." Ele desaba no chão. A lanterna mostra a Coisa de cabeça para baixo no teto, a lanterna morre e vem o jumpscare.
10. **Tela "FIM DO ATO 2 / O ATO 3 VEM AÍ".**

**Outras melhorias:**
- 11 sons novos sintetizados: pedras, prato quebrando, fogo, vapor, balde, a mão, sussurro, lanterna e a "outra voz". Não usei créditos nem baixei nada do ElevenLabs.
- **Bug corrigido:** um objeto clicável desligado bloqueava a mira de outro atrás dele (por exemplo, a cortina na frente da janela). Agora a mira ignora o que está desligado.
- **Menu novo, com "CONTINUAR DO ATO 1 / ATO 2":** o jogo salva o ato que você alcançou. Quem fechar o app não recomeça do zero.
- **Modos de teste novos:** `teste-ato2`, `teste-ato2-auto` (joga o Ato 2 sozinho) e `teste-ato2-tour` (capturas).

**Pontos fracos (sem enrolar):**
- A mão do muro é feita de caixas. Rápida assusta; parada parece um galho.
- O tanque ainda é um bloco simples.
- A Coisa continua com cara de esqueleto: o Tripo interpretou "costelas aparentes" literalmente. Sem créditos no Tripo, não troquei o modelo.
- Salva só no começo de cada ato. Quem morrer no meio do ato volta para o começo dele.

**Testes:** o jogo inteiro (prólogo, Ato 1 e Ato 2) passou no piloto automático com todos os objetivos alcançados. As capturas foram conferidas no build web.

**APK:** foi o `caso73-ato2.apk`, já substituído pelo da rodada 2.
