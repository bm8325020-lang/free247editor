# MARÉ MORTA — protótipo jogável

Terror e sobrevivência em primeira pessoa numa estação submarina. Algo vive na água,
mal enxerga, escuta tudo e imita as vozes que ouviu.

O documento de direção (visão, IA, inundação, mapa, engine, escopo e assets) está em
[`docs/DESIGN.md`](docs/DESIGN.md).

## Jogar no celular (APK)

O APK pronto fica em `dist/MareMorta-0.2.0-debug.apk`. No Android 8 ou mais novo:
copie o arquivo para o celular, abra e permita "instalar apps desta fonte". O jogo abre
deitado, em tela cheia, com analógico à esquerda, arrastar à direita para olhar e botões de
usar, lanterna, correr, agachar, rádio e sinalizador. O botão voltar do Android abre a pausa.

É uma build de teste (assinada com chave de depuração), não serve para a Play Store.
Precisa do "Android System WebView" atualizado (Play Store), porque o jogo roda nele.

Para gerar de novo (precisa de JDK 17+, Gradle 8.13+ e Android SDK 35):

```bash
cd mare-morta/android
echo "sdk.dir=/caminho/do/android-sdk" > local.properties
gradle assembleDebug     # sai em app/build/outputs/apk/debug/app-debug.apk
```

O Gradle copia `index.html`, `style.css`, `src/`, `vendor/` e `assets/` para dentro do APK;
a `MainActivity` serve esses arquivos por `https://appassets.androidplatform.net` dentro de
uma WebView.

## Jogar no computador

Precisa de Node 18+ e de um navegador. Não precisa de `npm install`.

```bash
cd mare-morta
node tools/serve.mjs 8080
# abra http://localhost:8080
```

Use fones de ouvido: o som diz de onde ele vem.

Vida: ser alcançado pelo Eco fere (60%) e ele recua por um instante; um segundo ataque
mata. Dentro do armário, ser descoberto é morte direta. Kits médicos curam 50%.

| Tecla | Ação |
|---|---|
| WASD / mouse | mover / olhar |
| Shift | correr (barulhento) |
| C ou Ctrl | agachar (silencioso) |
| E | interagir |
| F | lanterna |
| R | rádio |
| G | arremessar sinalizador acústico |
| H | usar kit médico |
| I | inventário |
| M | mapa |
| Esc | pausa (inventário, mapa, configurações) |
| F3 | mostra o estado da criatura (depuração) |

## Testar

```bash
npm test                          # 27 testes de lógica, incluindo uma partida completa
node tools/serve.mjs 8080 &       # depois:
node tests/e2e.mjs shots          # navegador headless: joga até vencer e salva screenshots em shots/
node tests/ui.mjs shots           # telas (HUD, inventário, mapa, pausa, configurações, morte) no PC e no celular
node tools/balance-climax.mjs     # bot simula a fuga final em 40 seeds por estratégia
```

`tests/e2e.mjs` usa o Playwright instalado globalmente na máquina.
