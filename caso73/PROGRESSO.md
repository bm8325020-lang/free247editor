# CASO 73: progresso da noite

Leia de cima para baixo. A rodada mais nova fica no topo.

## Rodada 20: polimento visual (auditoria com 50 capturas)

- Backup feito antes de mexer: está em `BACKUPS.md`.
- Criei o modo `--teste-visual`, que fotografa a casa inteira:
  - 29 vistas com luz acesa;
  - 12 vistas à noite, só com a lanterna;
  - 8 objetos de perto;
  - cada personagem de perto.
- **Bugs reais que achei e corrigi:**
  - **Fogão:** o modelo da IA tinha o tampo com a textura toda embaralhada (manchas pretas e brancas). Troquei por um fogão de esmalte de 4 bocas feito em código: trempes, botões, forno com visor e puxador cromado. O da Dona Zuleica é creme.
  - **Entregador sem rosto:** a cabeça era lisa e cinza, parecia manequim. Agora tem sobrancelha, olhos, nariz e bigode, no estilo PS1.
  - **Vasos da frente:** eram dois cubos marrons, um placeholder esquecido. Viraram vasos de barro com planta.
  - **Quadro de luz do quintal:** era um quadrado liso. Ganhou frisos, trinco, plaquinha amarela de perigo, ferrugem e conduíte subindo.
- **Conferi e deixei como está:**
  - biblioteca, hóspedes e forro são escuros de propósito (só lanterna);
  - o brilho fraco no chão do quintal vem da casa da vizinha e soma no clima;
  - a lateral do fogão fica azulada pela luz ambiente, igual às cadeiras.
- **Ponto fraco que continua:** os modelos de IA (geladeira, sofá, Rafa) são "moles" de perto. Sem crédito de IA, só dá pra trocar por modelo feito em código, um por um. Fiz isso só onde estava quebrado.

## Rodada 19: a casa aprende, eventos encadeados, espelho e TV que reagem

- Fiz uma auditoria antes de mexer. Está em `AUDITORIA_TERROR.md`. A maior parte da lista que você mandou já existia (diretor, eventos sem repetição, presença, objetos que se mexem, áudio em camadas, descobertas). Não refiz nada disso.
- **A casa aprende** (`terror/memoria.gd`):
  - quem olha muito para trás passa a ouvir passos vindo pela frente;
  - o esconderijo usado 2 vezes deixa de ser seguro;
  - a luz que você sempre acende é a que ela apaga;
  - no cômodo onde você mais passa, acontece mais coisa;
  - depois de 2 fotos, o celular tira uma sozinho, de trás de você;
  - o espelho mostra alguém atrás do seu ombro.
- **Eventos encadeados** (`terror/cadeias.gd`):
  - cozinha: luz pisca → barulho → cadeira puxada → algo cai atrás → porta aberta;
  - TV: liga sozinha mostrando a cozinha → depois a cozinha fica igual à TV;
  - de cima: passos → sussurro → porta trancada bate → luz apaga.
- **Tensão de 0 a 100** com nome (normalidade, estranheza, suspeita, tensão, manifestação, recuperação). Aparece no relatório do menu de pausa, junto com o que a casa aprendeu sobre você.

## Rodada 18: vizinha suspeita, entregador inocente, pistas, câmera no celular, epílogo, motivo

- **Motivo:** o personagem foi dormir no Rafa porque o pai dele ia buscar as coisas em casa naquela noite.
  - Isso aparece na carta, nas mensagens da mãe e numa conversa com o Rafa depois do truco.
  - No fim, a mãe conta que o pai veio de madrugada quando você não respondia. O epílogo fecha isso.
- **Mais rotina no Ato 1:** depois do truco, o celular vibra e você vai até o portão, onde pega sinal, para responder sua mãe.
- **Dona Zuleica suspeita desde cedo:** no portão, ela está parada na calçada, na garoa, olhando pra você e depois pra janela de cima. O Rafa diz que a mãe dele acha que foi ela que pegou o dinheiro.
  - Depois aparece um bilhete por baixo da porta: "NÃO DEIXEM A CASA NO ESCURO. — Z." Parece ameaça.
  - Na parte da vizinha descobre-se que era aviso. No epílogo, ela passou 50 anos escrevendo esse bilhete.
- **Edson, o entregador, inocente:**
  - às 22:14, o celular dele aparece no quintal, vibrando, com a foto do filho na tela;
  - de manhã, a pizzaria avisa que ele foi achado no ponto de ônibus;
  - ele conta que passou a noite parado no portão porque alguém chamava o nome dele de dentro da casa, com a voz da filha.
- **Pistas novas:** bilhete, celular do Edson e uma luz acesa no quarto trancado de cima, vista da rua. Todas são opcionais.
- **Celular como ferramenta:**
  - **Lanterna** fraca, que gasta a bateria do celular. Ela começa em 64%.
  - **Câmera:** o flash ilumina o cômodo. De madrugada, às vezes aparece alguém em pé no fundo da foto, que não está lá quando você olha.
- **Epílogo em texto** antes dos créditos, nos três finais: o que aconteceu com o Rafa, o Edson, a Dona Zuleica, a casa e o seu pai.

## Rodada 17: carta com seu nome, celular, pistas no lugar de sustos, versão PC

- **Carta:** no MODO HISTÓRIA o jogo pergunta seu nome (ou o do seu canal) e abre com uma carta de quem viveu a história, endereçada a você. O nome fica salvo.
- **Celular:** um botão CELULAR aparece no alto da tela, com conversas da Mãe, do Rafa e da Bella Napoli.
  - Dentro da casa não pega. As mensagens chegam quando você vai para a frente, a rua ou o quintal.
  - Você responde escolhendo uma frase pronta.
  - De madrugada, com o Rafa sumido, mensagens "do Rafa" chegam **sem sinal nenhum**: "to aqui. nao acende a luz", "vem sozinho", "agora sobe".
  - No amanhecer, o Rafa conta que o celular dele morreu às oito e está na gaveta. O celular abre sozinho na conversa dele. Depois chega a enxurrada de mensagens da sua mãe.
- **Menos susto, mais pista:**
  - Os sustos automáticos ficaram mais espaçados: calma de 55 a 100 s, mais alarmes falsos.
  - Às 22:14 a pizzaria manda mensagem: o entregador Edson não voltou. No portão, do lado de dentro, está o capacete dele, ainda morno.
  - Pegadas de barro de pé descalço vão do quintal até a escada.
  - O entregador "suspeito" que ficou de costas no portão vira vítima, não vilão.
- **Versão PC (Windows e Linux):**
  - Clique na tela prende o mouse e o mouse gira a câmera. WASD anda, Shift corre, E ou clique esquerdo usa, F ou clique direito liga a lanterna, B olha para trás, ESC solta o mouse e pausa.
  - Os executáveis ficam em `builds/pc/` e não vão para o git, porque têm mais de 100 MB.
- **O que não testei:** o executável de Windows não rodou aqui, porque não tenho Windows. O mouse no PC também não foi testado com mão humana. Os sons de notificação, como sempre, você julga.

## Rodada 16: truco com o Rafa, trilha de terror real, monstro sem respiração

- **Estudo do vídeo do Jazzghost:** a casa do jogo é pequena como a nossa. O medo vem dos 15 a 20 minutos de convivência com o amigo antes do terror, de uma atividade em cada cômodo e do amigo que deixa de ser ele. Nas cenas de susto, o jogo quase não tem música: é silêncio, um grave baixo e o telefone tocando.
- **Truco na cozinha (Ato 1):**
  - duas mãos de truco mineiro contra o Rafa, com pedido de truco, aceitar ou correr;
  - na terceira mão o Rafa dá carta pra três, e a carta da cadeira vazia vira sozinha: é o zap;
  - os três montes ficam na mesa da cozinha pelo resto do jogo.
- **Trilha:**
  - a "tensão" sintética virou "Ambient Horror Track 01", de cordas dissonantes;
  - a perseguição ganhou "Insistent", que sobe de volume quando a Coisa chega perto, em vez de a música sumir;
  - as duas são CC0, e os créditos estão no fim do jogo e em sons/CREDITOS.txt.
- **Monstro:** a respiração da Coisa saiu. Entraram rosnados graves reais (CC0) com pausas entre eles.

## Rodada 15: modelos da GPU no jogo, 6 luzes, foto vira 3D no app

- **Modelos da GPU no jogo:**
  - fogão, geladeira, TV de madeira (a antiga tinha videocassete, errado para 1973) e cadeira de balanço;
  - máquina de costura, criatura esqueleto, abajur, cama de casal, cômoda e guarda-roupa;
  - balde, mesinha, oratório, poste e moto dos anos 70.
  - O sofá, o telefone e a mesa com cadeiras antigos ficaram melhores, então foram mantidos.
- **Nuca do Rafa:** a textura dele tinha um rosto pintado atrás. Agora é cabelo.
- **6 luzes:** a sexta fica no corredor de cima, e você sobe a escada no escuro.
- **Susto falso seguido de um de verdade:** uns 10 s depois do falso vem um relance real.
- **Fim do sótão:** quem chega é a criatura do susto, recortada contra a luz do amanhecer.
- **APK de 82 MB:** as texturas dos modelos foram comprimidas a 1024 px. Antes ficaria com 125 MB.
- **IA 3D:**
  - O seletor de imagem tratava o fundo cinza de estúdio como objeto e escolhia as piores fotos. Corrigido.
  - Imagens com vários objetos (2 baldes, multidão, colagem) agora são rejeitadas.
  - **Botão FOTO no app:** você escolhe uma foto do celular e ela vira modelo 3D. Testado de ponta a ponta: uns 5 minutos. No celular ainda não foi testado.
- **Ainda ruins (refazendo):** criatura "boca" (sai em dupla), criatura "sorriso" (sai normal demais), Zuleica e filtro de barro.

## Rodada 14: segundo andar, susto do sótão novo, sótão maior e app da IA 3D

- **Segundo andar (sobrado):**
  - escada de verdade;
  - corredor de cima;
  - quarto dos pais;
  - banheiro;
  - quarto trancado com luz por baixo da porta;
  - alçapão do sótão.
- **O andar de cima entra na história.** O diretor de sustos sorteia três eventos novos:
  - um vulto no alto da escada, que some quando você olha;
  - passos em cima da sua cabeça e uma porta que fecha;
  - três batidas de dentro do quarto trancado.
- **Susto do sótão novo:**
  - o Rafa fica de costas;
  - silêncio e ele diz "...tá atrás de você";
  - você vira (ou a cabeça vira sozinha em 6 s) e a criatura está colada na sua cara, com rugido.
  - Depois disso, ela some de verdade.
- **Sótão maior:** de 12,5 m para 18 m, com mais caixas antigas e uma vela atrás do Rafa como único ponto de luz.
- **No ato 3 a casa mudou:**
  - o abajur da sala aparece aceso sozinho;
  - as portas do andar de cima estão trocadas.
  - Não aparece texto, você repara ou não.
- **Modelos humanoides novos feitos pela IA 3D (TripoSG):**
  - quatro criaturas: rastejante, boca, sorriso e esqueleto;
  - móveis: abajur, guarda-roupa, cama de casal e cômoda;
  - o poste.
- **App da IA 3D (APK):**
  - gera o modelo na GPU do Kaggle pelo celular;
  - você vê o modelo em 3D e salva o GLB;
  - a tela foi ajustada para caber no celular.
- **IA 3D:**
  - pipeline na GPU com SDXL e TripoSG em 512³;
  - nas costas da cabeça, a textura usa a cor das bordas da silhueta, então não aparece mais o rosto borrado na nuca.
- **Ainda falta:**
  - revisar o lote de 24 modelos que está na GPU e colocar no jogo;
  - um APK do jogo com tudo isso (o último APK ainda não tem o segundo andar).

## Rodada 13: parte nova "A VIZINHA", monstros com textura e IA 3D com mais detalhe

- **Parte nova: "A VIZINHA"**, entre o Ato 2 e o Ato 3. Dá uns 8 a 10 minutos a mais.
  - O Rafa some, e a voz dele te chama da rua.
  - Na rua: o Rafa parado de costas, a moto do entregador caída com o farol aceso, os postes apagam e ele some.
  - A casa da Dona Zuleica: sala com velas, parede de fotos de 1973, jornais da época e a Coisa na janela da cozinha.
  - Ela está de pé no canto do quarto, de costas, rezando. Conta o que viu em 73 (pedras, dinheiro sumindo, fogo, móveis cortados, o moço do gravador) e te entrega as fitas 4 e 5.
  - Ao sair, as velas apagam e vem o susto forte. Na volta, o entregador está de novo no portão.
- **Monstros:** a imagem de referência agora vira a textura do modelo, e a malha tem 20 mil faces (eram 8 mil). Dentes, olhos e costelas aparecem.
- **Bugs corrigidos:**
  - a câmera olhando para o teto ao levantar no banheiro;
  - o escuro total antes de pegar a lanterna (agora há luar pelas janelas e a lanterna brilha em cima da pia);
  - o marcador de objetivo pequeno demais (agora é maior e vira seta quando está fora da tela);
  - as linhas brancas e amarelas no forro.
- **IA 3D (ia3d):**
  - pede detalhe e cor de acordo com o tipo de objeto;
  - projeta a textura em 1024;
  - entende mais palavras ("camisola", "cabelo", "idosa"...);
  - gerou a Dona Zuleica.
- **Em andamento:** a IA está gerando de novo os 4 monstros, com a cor pedida já na imagem, e os objetos do cenário: poste, Fusca, moto, cadeira de balanço, oratório, filtro de barro, máquina de costura e mesinha.

## Rodada 12: sustos de verdade, monstros novos e a pia antiga de volta

- **A pia do Hunyuan saiu.** Voltou a pia anterior (TripoSR, sem restrição de país). Nunca geramos pia no Tripo; os créditos de lá acabaram.
- **Respiração repetitiva corrigida:** o som não fica mais em loop depois do susto do motoboy. Agora é uma respiração só, de 14 s, que vai de pânico a calma e some.
- **Três jeitos de susto, sorteados sem repetir:**
  - direto, colado na cara;
  - a luz pisca, ela aparece no escuro e, quando a luz volta, está em cima de você;
  - você ouve a respiração atrás de você, a câmera vira sozinha e ela está lá.
  - Nos três, o som ambiente corta antes do grito. Há três gritos novos, mais sujos e graves, e depois do susto fica um zumbido grave no lugar do apito agudo.
- **O susto não fica mais escuro:** a criatura ganha luz própria e contorno claro, e dá para ver o corpo inteiro.
- **Monstros novos gerados pela nossa IA 3D (ia3d):** "boca", "sorriso" e "esqueleto". O susto sorteia uma criatura diferente da última. Medi a parede com um raio, e a criatura não atravessa mais.
- **Susto novo, "espia":** a Coisa fica espiando da porta da cozinha. Se você olhar pra ela, ela recua rápido para o escuro.
- **Fraco ainda:** o monstro "esqueleto", quando aparece atrás de você colado na parede, enche a tela e fica azulado. Os modelos da IA são borrados; o Tripo faria melhor, mas não tem crédito.
- Os bugs das suas capturas estão anotados em `BUGS.md` e ainda não foram corrigidos. A casa maior também fica para depois.

## Rodada 11: IA 3D mais realista (a pia dessa rodada foi removida na 12)
- **IA 3D (ia3d/):** motor novo Hunyuan3D-2mini rodando na CPU em ~2,5 min, gerador de imagem SDXL-Turbo e escolha automática da melhor imagem. Detalhes em `ia3d/documentation/README.md`.
- **Pia da cozinha:** o gabinete agora é o do motor novo, com portas, puxadores e pés. O tampo de inox, a cuba e a torneira que abre continuam feitos no jogo.
- **Licença (importante):** modelos do Hunyuan3D não podem ser usados nem mostrados na União Europeia, no Reino Unido e na Coreia do Sul. Com essa pia no jogo, esses países têm que ficar de fora na Play Store. A alternativa é voltar à pia antiga (TripoSR, sem restrição).
- **Bug de licença evitado:** a biblioteca de remover fundo tinha passado a usar um modelo que não permite uso comercial. Troquei pelo U²-Net (Apache 2.0).

## Rodada 10: pia nova da cozinha, feita com a IA 3D, e a torneira abre

- **O gabinete da pia foi gerado pela nossa IA 3D** (`ia3d/`): portas de madeira e pés. Gerei 4 versões e escolhi a melhor.
- A IA não sabe fazer a cuba funda nem a torneira: a cuba saiu cheia de calombos, e a torneira veio grudada no resto da malha, sem poder se mexer. O script `ferramentas/preparar_pia_ia.py` corta essas partes, gira o modelo e ajusta as medidas à bancada.
- **Tampo de inox, cuba funda e torneira foram feitos à mão no jogo.** A torneira abre de verdade: o registro gira, a água desce do bico, respinga, faz barulho de água correndo e vai enchendo o fundo da cuba. Fechada, a cuba esvazia.
- Depois do prólogo dá para **abrir e fechar a torneira quando quiser** ("ABRIR TORNEIRA" / "FECHAR TORNEIRA").
- No prólogo, "PEGAR ÁGUA" agora abre a torneira de verdade, enquanto o vulto aparece na janela.
- **O susto aleatório "torneira" ficou mais assustador:** ela abre sozinha e fica aberta até você ir lá fechar.
- O shader do jogo passou a ler a cor pintada nos vértices, que é como a IA colore os modelos.
- O escorredor e os pratos do Ato 2 mudaram para a bancada da esquerda.
- Teste novo, `teste-pia-tour`: fotos da pia de 6 ângulos, fechada e aberta.

## Rodada 9: preparação para a Play Store (ícone, vibração, versão)

- **Bug corrigido: a vibração do jumpscare não funcionava no celular.** Faltava a permissão de vibrar no export do Android, e o jogo pedia para vibrar sem poder. Conferi que a permissão está no APK novo.
- **Ícone novo do app:** a Coisa parada na porta do corredor aceso, com os olhos brilhando e "73" em vermelho. A captura vem do próprio jogo, e os olhos continuam visíveis no tamanho pequeno da tela inicial. O ícone antigo era o rosto do esqueleto, ilegível pequeno.
  - Também fiz as versões do ícone adaptativo do Android (corte redondo) e do ícone monocromático do Android 13. Antes, quem usa ícones com tema via o logo do Godot.
  - O gerador fica em `ferramentas/gerar_icone.py`, e a cena em `--teste-icone`.
- **Versão 0.9** (código 2), para o celular aceitar instalar por cima da anterior.

**Decisões que são suas antes de subir na Play Store (eu não decidi por você):**
- **Nome do pacote:** hoje é `com.caso73.prototipo`. Depois do primeiro envio à Play Store ele **nunca mais muda**. Sugiro algo como `com.seunome.caso73`.
- **Chave de assinatura (upload key):** não criei, porque ela é sua e precisa ficar guardada fora deste servidor temporário. Se você perder a chave, perde o controle das atualizações. A Play Store também exige o formato AAB, que pede o "Android build template" do Godot. Isso fica para uma sessão com você acordado.
- **Exigência de API da Play Store:** não verifiquei se o Godot 4.8 já atende ao nível mínimo de API que o Google exige hoje. Preciso conferir antes do envio.

## Rodada 8: 5 recortes de jornal de 1973 (colecionáveis)

- **Na caçada do Ato 3, há 5 recortes de jornal no chão** (sala, cozinha, corredor, quarto e quintal). Olhe para um deles e aparece "LER RECORTE".
- Cada recorte conta uma parte do caso de 1973, de um jornal fictício ("O Diário da Vila"):
  1. chuva de pedras;
  2. fogo nas roupas;
  3. a menina como centro dos fenômenos;
  4. o padre que saiu sem falar;
  5. a família indo embora, com "alguém na janela".
- Eles são opcionais, mas aumentam o tempo de jogo e dão motivo para explorar a casa com a Coisa solta. Durante a leitura a Coisa para, para não ser injusto.
- **Os créditos mostram "Recortes de jornal encontrados: X de 5"**, salvo entre partidas. Isso dá motivo para rejogar, o que é bom para vídeo ("achei todos os recortes").
- A tela de imagem (recortes e foto de 1973) ganhou fundo escuro. Antes o texto ficava por cima do cenário e era difícil de ler.
- Teste novo, `teste-recortes`: confere se a mira acerta cada recorte e se a leitura funciona, com capturas no build web.

## Rodada 7: a Coisa deixou de parecer um esqueleto

O ponto mais fraco do jogo, segundo a minha própria crítica, era a Coisa parecer um esqueleto genérico. Resolvi sem gastar crédito do Tripo:
- **Shader próprio:** o corpo ficou quase preto (uma sombra). Só a borda pega um pouco de luz, então a silhueta aparece contra o fundo, mas as costelas sumiram.
- **Tremor:** a malha "respira" o tempo todo, então ela não parece um boneco parado.
- **Dois olhos brancos brilhando** dentro das órbitas. No corredor escuro e no forro, a primeira coisa que você vê são os olhos.
- Vale para todas as aparições: corredor, quintal, TV, teto, caçada, forro e o jumpscare.
- Teste visual novo, `teste-coisa-tour` (retrato da Coisa de perto e de longe), conferido no build web junto com as capturas do Ato 2, do Ato 3 e do jumpscare.
- Conferi que o APK da rodada 6 tinha mesmo o código novo: abri o script compilado dentro do APK.

**Ainda é o mesmo modelo por baixo.** De muito perto, no jumpscare, dá para notar o formato de costela. Um modelo próprio continua sendo o melhor investimento quando você tiver crédito.

## Rodada 6: opções no menu de pausa

- **SENSIBILIDADE** do olhar: 0.5x, 0.75x, 1x, 1.5x ou 2x. Cada jogador gosta de uma.
- **SOMBRAS: ligadas / desligadas (mais leve)**: as sombras da lanterna e das lâmpadas são o que mais pesa num celular barato. Quem tiver travada desliga.
- As duas opções ficam salvas entre partidas. Testei com toque no build web.
- Texto do forro corrigido: o Rafa agora está "ajoelhado de costas", que é o que o modelo mostra de verdade.
- O jogo inteiro passou de novo no piloto automático.

## Rodada 5: esconderijos na caçada do Ato 3

- **ESCONDER embaixo do beliche e atrás da cortina do box**, durante a caçada das luzes. Escondido, a Coisa não te pega: ela vem até o cômodo, para perto, fareja uns 3 segundos e vai embora pelo quintal. Escondido, você ouve só o seu coração.
- A visão de baixo do beliche ficou o melhor plano do jogo até agora: as pernas dela paradas na porta do quarto. Dá thumbnail de vídeo.
- Na fita 4, o pesquisador agora ensina: "a menina se escondia debaixo da cama ou atrás da cortina do banheiro. Ele passava direto."
- **Testes:**
  - teste novo `teste-esconder`: a Coisa chega a 1 m, desiste e volta para o quintal, sem pegar;
  - o Ato 3 e o jogo inteiro passaram de novo no piloto automático.

## Rodada 4: polimento (sustos aleatórios, pausa, dica do final secreto)

- **19 sustos aleatórios no "diretor"** (antes eram 5): telefone tocando duas vezes e parando, sussurro de um lado só do fone, passos chegando atrás de você e parando, prato quebrando na cozinha, cadeira arrastando, cachorro uivando na rua, respiração na nuca, torneira abrindo sozinha, chuveiro ligando, pedra no telhado, quadro do corredor entortando, a silhueta no fim do corredor (some quando você olha) e o **susto falso** (o som some, o coração bate... e nada acontece).
  - Regras do roteiro aplicadas: nada nos 45 s depois de um susto forte; quanto mais tempo calmo, maior a chance; nunca no meio de uma fala; os visuais não repetem na mesma partida.
  - O sorteio muda a cada partida, então dois youtubers jogando veem coisas diferentes.
- **Botão de pausa** (canto de cima à direita): congela tudo, até as falas, com as opções CONTINUAR e SAIR PARA O MENU. Testei no build web com toque.
- **Dica do final secreto:** na fita 5 o pesquisador agora diz: "Escondi atrás do que ninguém dessa casa limpa."
- **Testes:** os 19 eventos rodaram um por um sem erro (`teste-diretor`). O jogo inteiro passou de novo no piloto automático, do aviso aos créditos.

**APK:** `caso73-completo.apk` atualizado.

## Rodada 3: o forro, o Amanhecer e os 3 finais. O JOGO TEM COMEÇO, MEIO E FIM

**APK novo:** `caso73-completo.apk` na raiz da pasta (substitui os anteriores). Joga do aviso inicial até os créditos.

1. **Antes de subir:** depois que o alçapão abre, a Coisa continua solta e pode apagar luzes. **Se você subir com alguma luz apagada, cai no final ruim.** As frestas do assoalho do forro mostram isso: com a casa toda acesa, passa luz por todas; com alguma luz apagada, uma parte fica escura.
2. **O forro:** tabuas, telhado de telha por dentro, caixas da família antiga e fotos de 1973. O Rafa está sentado de costas no fundo.
3. **[SUSTO] A Coisa aparece inteira pela primeira vez**, entre você e o Rafa: guincho, avanço, a lanterna morre.
4. **Perseguição final:** ela vem por trás enquanto você corre em zigue-zague entre as caixas. Se ela te pegar, você volta para o meio do forro.
5. **Chamar o Rafa pelo nome 4 vezes** ("Rafa!", "RAFAEL! Olha pra mim!"...). A cada grito ela chega um passo mais perto, e o sol começa a entrar entre as telhas.
6. **Os 3 finais (testei os três no piloto automático):**
   - **AMANHECER** (casa toda acesa): a Coisa se desfaz no sol e o Rafa volta chorando. Às 05:47, a Dona Zuleica entrega a foto de 1973, com a família no portão e uma figura alta na janela da sala.
   - **FICA** (alguma luz apagada): a Coisa entra no Rafa, e ele diz com a outra voz: "Valeu por ficar, mano." Três semanas depois chega um áudio: "Mano, meus pais viajaram de novo. Vem dormir aqui hoje?"
   - **ARQUIVO** (secreto): existe uma fita sem data escondida atrás do vaso do banheiro, que dá para pegar durante a caçada. Com ela, a última gravação diz que o pesquisador suspeitava de "alguém vivo, aqui dentro". Na última cena você dorme no sofá e o Rafa fica parado no corredor escuro, olhando, com olhos brancos. Nada é explicado.
7. **Créditos** com o aviso do roteiro: "Inspirado no caso de Guarulhos (1973). Nomes, personagens e acontecimentos foram alterados."

**Testes:** o jogo inteiro, do aviso até os créditos do Amanhecer, passou no piloto automático (48 objetivos). Os finais Fica e Arquivo também foram testados de ponta a ponta, e as capturas do forro e da foto foram conferidas no build web.

**Crítica honesta (o que eu mudaria antes da Play Store):**
- **A Coisa:** é o ponto mais fraco do jogo. O modelo parece um esqueleto genérico, e a revelação no forro, que devia ser o clímax, perde força com ele. Vale gastar créditos do Tripo num modelo melhor, ou modelar a mão.
- **O final secreto é fácil de perder:** nada indica a fita atrás do vaso. Isso é bom para o mistério e para quem grava vídeo, mas talvez valha uma dica numa fita.
- **O Rafa sentado no forro** é o modelo em pé afundado no chão (parece ajoelhado). Ele não tem animação de sentar.
- **O modo com amigos não existe ainda.** Hoje o menu só diz "em breve". É a próxima etapa grande do plano.
- **Tempo de jogo:** pelo ritmo do teste, deve dar uns 40 a 50 minutos jogando normal. O roteiro pedia 75.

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

**APK:** foi o `caso73-ato3.apk`, já substituído.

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

## Rodada 17 — mansão (ala oeste) + silêncio antes do susto
- Ala oeste: salão (lustre, sofás, relógio, espelho), biblioteca, quarto de hóspedes; em cima, corredor longo, suíte e quarto de criança. Arco novo na parede oeste da sala. Luz do salão (7º interruptor).
- Evento do diretor "vulto_salao": vulto parado no fundo do salão, some se você olha.
- Por que o jogo do Jazzghost assusta (estudo): longo tempo de amizade antes do terror (truco já replicado), silêncio quase total com grave baixo, o amigo "deixa de ser ele", sustos pequenos e sutis (rosto na escada, escrita na janela). Aplicado agora: `_vacuo()` — antes dos sustos visuais o som ambiente cai a quase nada por ~2 s e só então o susto cai.
- Testes: teste-ato3-auto 0 erros, sem PRESO; teste-auto 0 erros. Ainda falta playtest humano.

## Rodada 18 — jogo corrido + vistoria visual
- Sem atos: menu agora é "MODO HISTÓRIA" (e "CONTINUAR", que volta ao último ponto salvo). Os cartões "ATO 1/2/3" viraram só o horário (20:51, 22:14, 01:37).
- Teste novo `--teste-vistoria` (com CASO73_SHOT=pasta): 24 fotos da casa inteira com tudo aceso.
- Corrigido: abajur atravessado na passagem sala→corredor (foi para o lado da TV); livros da biblioteca com textura e cor desbotada; cama de casal e cômoda da IA (quebradas) trocadas por versões montadas no código.
- Em aberto: jogador nasce dentro da mesinha no início do Ato 1; trava breve no topo da escada (robô de teste); biblioteca muito escura (decidir no playtest).
- Nota honesta da IA 3D: Tripo 8/10, nossa 5/10 (boa em móvel velho; quebra em formas finas, camas e personagens).

## Rodada 19 — acabamento profissional
- Pausa: VOLUME (100/75/50/25/0%) e BRILHO (80–150%) novos, ao lado de sensibilidade e sombras; tudo salvo. Menu de pausa redimensionado (cabia cortado na tela).
- Menu inicial sem "JOGAR COM AMIGOS (em breve)" — não se anuncia o que não existe.
- FPS limitado a 60 (bateria e aquecimento no celular).
- "Preso na mesinha" era só o robô de teste (rota dele cortava a mesa); corrigido o ponto de chegada do sofá. Ato 1 e final: 0 erros, 0 travadas.
- Teste novo `--teste-pausa` (foto do menu de pausa).

## Rodada 20 — "o Rafa não é o Rafa" + cara dos sustos
- Ato 2, três momentos novos de estranheza do Rafa: (1) quando você volta do quintal ele está parado de cara pra parede, não responde, e se vira normal: "Que foi?"; (2) ele sabe da Dona Zuleica, que só você ouviu ("Sei lá. Chutei."); (3) depois da cortina, repete palavra por palavra a fala do começo da noite ("Bora num truco...") e não lembra de ter falado.
- Sustos colados na tela: só a Coisa (65%) e o alto de boca. Saíram o "sorriso" (parecia um homem comum de camisa), o esqueleto e a rastejante (viravam borrão de perto) — continuam só como vultos de longe. As da ia3d agora aparecem quase em silhueta (sem brilho que expunha os defeitos).
- Teste `--teste-sustos` agora salva a foto de cada susto (CASO73_ROSTOS=n).
- teste-ato2-auto: 0 erros, 0 travadas até o susto final do ato.

## Rodada 21 — correções do playtest do usuário
- "Saia para a rua": o controle era tirado e nunca devolvido (o joystick sumia). Corrigido; varredura no jogo todo não achou outro caso igual.
- Rafa não fica mais dentro da cortina pegando fogo (o lugar dele de "cara pra parede" agora é a porta da frente; e uma trava tira qualquer um de perto do fogo).
- Tanque de cimento novo (pés, cuba, esfregador de frisos, cano e torneira com registro). Escorredor de arame com bandeja, copos de boca pra baixo, caneca e pratos redondos. Torneira da cozinha nova (cromada, bica curva, registro em cruz).
- Modelos da nossa IA estavam pretos porque vinham SEM NORMAIS (a luz não pegava): agora as normais são calculadas ao carregar. Geladeira, fogão, mesinha, abajur etc. aparecem.
- Telefone de disco montado em peças: o fone sai do gancho e vai à orelha esquerda, conchas viradas pro rosto, e volta ao desligar.
- Rafa mais humano: a cabeça dele acompanha você quando você está perto e na frente dele (de costas, não vira — os momentos estranhos continuam).
- Lanterna: luz amarelada de pilha, borda suave, halo fraco em volta, atrasa um pouco atrás do olhar; lanterna na mão aparece no canto da tela; a lanterna da bancada virou uma lanterna de verdade.
- A Coisa na janela da cozinha: agora aparece o corpo (metade atrás do lençol, recortada pelo luar), não só os olhos.
- Testes: teste-auto e teste-ato1-auto 0 erros; ato2 0 erros/0 travadas; vizinha passou pela rua.

## Rodada 22 — forro mais alto
- Cumeeira do forro de 2,1 m para 3 m, telhado mais inclinado, vigas horizontais, mureta lateral até as telhas (antes sobrava um vão preto).

## Rodada 23 — a noite sem roteiro (itens 1 a 10)
Antes de acender as luzes, no Ato 3, agora tem uma noite de verdade (scripts/noite.gd):
1. **A energia cai** e a Coisa arrancou os 3 fusíveis do quadro. Eles ficam em lugares **sorteados** a cada partida (20 pontos pela casa toda, incluindo a ala oeste e o andar de cima). Sem seta: tem que procurar.
2. **Cadeado com código sorteado**: o 3º fusível está sempre no quarto trancado de cima. O código está numa página do diário, **escrito de trás pra frente**.
3. **Sustos com variante**: os "vira e ela está ali" (entregador e banheiro) sorteiam entre vir na hora, vir atrasado depois do alívio, ou ela estar atrás de você de novo. Não repete a mesma seguida.
4. **Diário da menina** (1973, 11 anos): 5 páginas em lugares sorteados, contando o homem alto do lado dela.
5. **Quarto da menina** aberto pela primeira vez: tapete, mesinha, desenhos de giz na parede (a família e um risco preto comprido maior que todos), a boneca na cama.
6. **Pilha da lanterna**: acaba (cerca de 4 min acesa), pisca quando está fraca, apaga. Botão de liga/desliga na tela com a barra de pilha; 3 pares de pilhas escondidos.
7. **Barulho**: joystick no talo = correr (mais rápido, passo mais alto). Ela ouve até 12 m e vai ver. Lanterna acesa, ela te vê de 9 m; apagada, só de perto. Ela patrulha a casa e só caça quem ela vê.
8. **A casa muda quando você não olha**: portas abrem e fecham sozinhas, a boneca aparece em outro lugar, virada para você.
9. **Voz falsa do Rafa**: "Mano...? Tô aqui, na cozinha. Vem." Ela está lá, parada no escuro, esperando.
10. **Ser pego custa caro**: ela arranca um fusível da sua mão e espalha de novo, gasta pilha e fica mais rápida. Na fase das luzes, ela apaga duas que você já tinha acendido.
- Testes: teste-noite-auto (resolve tudo) 0 erros; teste-noite-ia confirma patrulha, ouvir, ver, perseguir, perder o rastro, voz falsa e portas; teste-pontos confere os 20 lugares (livres e visíveis).
- Quarto da menina mobiliado com a biblioteca nova da ia3d: cavalo de balanço, baú, espelho de pé e a boneca de porcelana (que também é a boneca que anda pela casa). Refeitos só na CPU com o reprocessador, versão leve para celular.

## Biblioteca da ia3d (lote de 20 na GPU)
- Bons: cadeira de madeira, cadeira de rodas, bicicleta, carrinho de bebê, cavalo de balanço, espelho de pé, fantasma, lampião, mala, relógio de pêndulo, baú, ventilador.
- Quebrados: berço e caixote (ripas finas viram estilhaço), máquina de escrever (bolha), vitrola (tampa em caco), manequim (saiu duplicado). A boneca ficou mole de forma, mas com textura e no escuro funciona.
- Ficam em ia3d/biblioteca/ só a forma bruta e a imagem (refaz o modelo na CPU em segundos).

## Rodada 24 — a casa mais viva
- Relógio de pêndulo no salão (ia3d) com tique-taque o jogo todo (som gerado por código). Durante a caçada ele **para** quando a Coisa está a menos de 7 m: silêncio do relógio = ela está perto.
- Cadeira de rodas no quarto de hóspedes: na noite, anda na sua direção quando você não olha.
- Carrinho de bebê no quintal, meio escondido atrás do lençol; na noite muda de lugar quando você não olha.
- Dica do cadeado: com 2 fusíveis, o cadeado fechado e a página do código não lida, depois de ~75 s o personagem lembra do diário.
- Testes: noite completa 0 erros; relógio parando confirmado no teste da IA.

## Rodada 25 — prender a respiração (pedido do amigo)
- Escondido (beliche ou box), quando ela chega a 3,5 m aparece **"SEGURE A TELA: PRENDA A RESPIRAÇÃO"** e a barra de **FÔLEGO**.
- Segurando o dedo na tela (ou espaço no PC), a sua respiração some e só o coração fica alto. O ar dura ~12 s; abaixo de 30% a barra pisca em vermelho.
- Respirar com ela a menos de 2 m por mais de 1,2 s: ela te acha e te puxa. Soltar com pouco ar, ou o ar acabar: sai um **arfar** alto; colada em você, ela te acha; mais longe, na noite, ela ouve e vem ver.
- Com ela longe, toque para sair, como antes.
- Som novo `arfar.wav`, gerado por código (ferramentas/gerar_arfar.py).
- Testes: segurando o tempo todo você escapa com ~28% de ar; sem segurar ela te acha. Noite e ato 3 completos com 0 erros.
- Balanço: 12 s é chute; se no teste real ficar fácil demais, baixo para 9–10 s.

## Rodada 26: terror psicológico e fim da monotonia (os dois prompts)
Detalhes em **AUDITORIA_TERROR.md** e **AUDITORIA_MONOTONIA.md**. O resumo:

- **Diretor de tensão** (scripts/terror/): ciclos de calma, crescendo, pico e alívio.
  - Antes, o diretor ficava ligado em só 3 trechos curtos. Agora age em todo trecho livre dos atos 1 a 3.
  - Descanso obrigatório depois de cada pico e de cada susto do roteiro.
  - Nunca dois alarmes falsos seguidos.
- **Objetos que mexem de verdade, e ficam mexidos:**
  - a cadeira da cozinha arrasta;
  - o copo escorrega, cai e quebra (os cacos ficam);
  - a lâmpada do corredor balança, com a luz junto;
  - a porta abre devagar;
  - o quadro cai.
- **A presença:** passos atrás de você, no seu ritmo. Você para, ela dá mais um passo e para. Você olha, não tem nada. Também tem passos lentos no cômodo ao lado.
- **Áudio dinâmico:**
  - o ambiente abafa conforme a tensão sobe;
  - um grave de presença;
  - silêncio antes do pico;
  - a geladeira para de zumbir de repente.
- **Passos de volta:** o jogo não tinha som de passo nenhum. Os arquivos esperados nunca existiram. Agora tem passos reais (CC0).
- **6 descobertas** na casa do Rafa, opcionais, que mudam de ato para ato: a foto da família, as marcas no batente, a gaveta com o bilhete, o calendário de 1973, o rádio e o espelho.
- **Relatório da partida** no menu de pausa: tempo sem nada acontecer, objetivo mais demorado, eventos, descobertas, cômodos onde ninguém entrou. **Tire print e mande.** É o primeiro dado real que a gente vai ter.
- **Testes:**
  - `teste-terror`: 15 min simulados, cerca de 1 evento por minuto, nenhum repetido em sequência, 0,5 ms por quadro;
  - `teste-perturbacao` e `teste-descobertas`, com fotos;
  - noite, ato 3 e esconderijo continuam passando.

## Rodada 27 — os 6 itens (medo no corpo, porta, olhar atrás, sons-sinal, seta opcional, sons reais)

1. **Medo no corpo** (`terror/medo.gd`): um número `p` (0..1) pela distância da Coisa. Coração acelera, bordas escurecem e pulsam, respiração curta, câmera treme, lanterna falha sozinha. Testado: `teste-medo` (p 0,32 longe → 0,55–0,86 perto) + captura.
2. **Segurar a porta** (`terror/porta_segurar.gd`): ela te ouve no quarto/banheiro e fica no corredor; a maçaneta gira e ela empurra em ondas. Segure a tela na onda; segurar cansa. Máx. 3 por partida, intervalo de 90 s. Testes: `teste-porta` (segura → "segurou"), `teste-porta-solta` (não segura → pego).
3. **Olhar para trás**: botão novo (acima da lanterna, tecla B) vira 180° em 0,22 s. Com a presença "seguindo", pode aparecer um vulto 3,5 m atrás por 0,7 s (máx. 2; não aparece se tiver parede no caminho). `teste-tras` com captura.
4. **Sons que informam** (`terror/sinais.gd`): passos graves e lentos na patrulha (param quando ela escuta), rosnado ao "ouvir", rugido + passos rápidos ao "caçar". Cartão de dica uma única vez por tipo.
5. **Seta do objetivo** liga/desliga no menu de pausa.
6. **Sons reais CC0** no lugar dos piores (porta, rangido, pedra, cadeira, prato, batidas...). **Escolhi por palpite; não ouvi.** Os originais estão no git. Passos mantidos (você disse que estavam bons).

## Rodada 28 — NOITE EM DUPLA (online, sala por código) — fase 1
- Menu: "NOITE EM DUPLA (ONLINE)": CRIAR SALA (gera código de 4 letras) / ENTRAR NA SALA / VOLTAR.
- `servidor/relay.js` (Node + ws): liga 2 jogadores por código. `scripts/rede.gd`: cliente WebSocket. `scripts/dupla.gd`: lobby e sincronização.
- O dono da sala roda a IA da Coisa; o convidado recebe a posição dela. Ela persegue quem estiver mais perto (o parceiro também conta; convidado correndo chama a Coisa do dono).
- Mesma noite nos dois (semente): itens e código do cadeado iguais. Sincronizado: parceiro (posição, lanterna), Coisa, itens pegos, fusíveis postos, cadeado, "ela te pegou".
- **Testado:** 2 instâncias do jogo + relay local (`--teste-dupla`): semente e código iguais, parceiro visível, item pego some no outro, Coisa sincronizada.
- **Fase 2 (completa):** também sincronizam luzes (acender/apagar), todas as portas, esconderijo (a Coisa não vê quem está escondido e não "pega" ele), casa muda (boneca, cadeira de rodas, carrinho; só mexe no que NENHUM dos dois está vendo), voz falsa (os dois ouvem), eventos físicos (cadeira, copo, lâmpada, quadro, porta: o dono sorteia e os dois veem), fusível perdido ao ser pego, páginas do diário (o parceiro lê quando estiver seguro), passos do parceiro. Se o parceiro cai, o jogo segue sozinho e a Coisa passa a rodar no celular que ficou.
- Cada um segue com seus próprios sustos psicológicos (presença, vulto, medo no corpo): é de propósito.
- **Limites:** o relay precisa ser hospedado e `URL_PADRAO` em `scripts/rede.gd` ainda aponta para localhost (sem isso não conecta no celular). Nunca testado em 2 celulares reais nem com a latência de dados móveis.

## Rodada 29 — Dupla SEM servidor (mesmo Wi-Fi)
- Padrão agora é sem servidor: quem cria a sala vira o servidor; o código de 4 letras guarda o final do IP dele e o amigo completa com o próprio IP. Funciona no mesmo Wi-Fi ou com um celular de roteador (hotspot). Pela internet (casas diferentes) continua precisando do relay hospedado: é só colocar o endereço wss:// no campo da tela.
- Tela da sala refeita: cabe no celular deitado (antes o título ficava embaixo da barra e o VOLTAR cortava), erro não te expulsa mais da tela, campo de servidor opcional.
- Corrigido: erros "get_nodes_in_group on null" ao voltar ao menu.
- Testado: 2 cópias do jogo sem servidor nenhum: mesma noite, parceiro, luz, porta, esconderijo, boneca, copo, página, fusível perdido. Não testado em 2 celulares reais.
