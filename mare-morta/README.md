# MARÉ MORTA — protótipo jogável

Terror e sobrevivência em primeira pessoa numa estação submarina. Algo vive na água,
mal enxerga, escuta tudo e imita as vozes que ouviu.

O documento de direção (visão, IA, inundação, mapa, engine, escopo e assets) está em
[`docs/DESIGN.md`](docs/DESIGN.md).

## Jogar

Precisa de Node 18+ e de um navegador de computador (teclado e mouse). Não precisa de
`npm install`.

```bash
cd mare-morta
node tools/serve.mjs 8080
# abra http://localhost:8080
```

Use fones de ouvido: o som diz de onde ele vem.

| Tecla | Ação |
|---|---|
| WASD / mouse | mover / olhar |
| Shift | correr (barulhento) |
| C ou Ctrl | agachar (silencioso) |
| E | interagir |
| F | lanterna |
| R | rádio |
| G | arremessar sinalizador acústico |
| Esc | pausa |
| F3 | mostra o estado da criatura (depuração) |

## Testar

```bash
npm test                          # 24 testes de lógica, incluindo uma partida completa
node tools/serve.mjs 8080 &       # depois:
node tests/e2e.mjs shots          # navegador headless: joga até vencer e salva screenshots em shots/
node tools/balance-climax.mjs     # bot simula a fuga final em 40 seeds por estratégia
```

`tests/e2e.mjs` usa o Playwright instalado globalmente na máquina.
