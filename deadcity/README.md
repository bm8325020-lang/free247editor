# Último Sinal

Sobrevivência zumbi em terceira pessoa para Roblox. Ache três peças, conserte o transmissor, aguente o cerco e embarque no helicóptero.

![Casa sitiada](docs/casa.jpg)

Dica: no cerco final, não se tranque na estação. Recue, circule pelo pátio e atire.

## Jogar

1. Abra `UltimoSinal.rbxl` no Roblox Studio (Arquivo > Abrir do arquivo).
2. Aperte **Play** (F5) e clique em **JOGAR**.

Para testar celular: aba Test > Device. Para salvar recordes: publique e ligue *Enable Studio Access to API Services* em Game Settings > Security.

| Tecla | Ação | Tecla | Ação |
|---|---|---|---|
| WASD / Shift | andar / correr | R | recarregar |
| C ou Ctrl | agachar | E | interagir |
| Mouse esq. / dir. | atacar / mirar | Tab ou I | mochila |
| 1–5, roda | trocar arma | H | curar |
| F | lanterna | Q | empurrar |

No celular os botões aparecem sozinhos. Há suporte a controle, não testado.

## Como começa

Você acorda numa casa sitiada com um pé de cadeira, que quebra com o uso. A porta da frente cede em uns 9 segundos. Lute ou saia pelos fundos. Três golpes seguidos: o terceiro é mais forte e pode derrubar. Para desligar a cena e nascer no acampamento, use `Opening.Enabled = false` em `src/shared/Config.luau`.

## Zumbis e animação

- `tools/build_models.luau` monta os 14 zumbis só com peças: nenhuma imagem para enviar. São 8 comuns, 3 corredores, 2 brutos e 1 ouvinte.
- `src/client/Controllers/Motion.luau` guarda os movimentos: jeitos de andar e correr, ataques, poses de espera, susto, procura, e o conjunto do jogador. Os ciclos de base são animações publicadas pela Roblox.
- Cada zumbi recebe um número fixo (`Seed`) ao nascer, que define como ele anda. Todos os jogadores veem o mesmo.

## Texturas e céu

As imagens ficam na sua conta Roblox, com os números em `tools/visual_assets.json`. Se elas não carregarem, o jogo volta sozinho aos materiais e ao céu padrão da Roblox: funciona, mas fica mais simples. O Studio pode pedir para você entrar na conta dona das imagens.

## Onde mexer

- `src/shared/Config.luau`: dificuldade, zumbis, fome, duração do dia, cerco.
- `src/shared/Items.luau`, `Weapons.luau`, `Sounds.luau`: itens, armas e sons.
- `src/server`: regras do jogo. `AI/Brain` decide, `AI/Navigator` anda, `AI/Senses` enxerga. `Services/` cuida de saque, combate, portas, objetivo e sobrevivência.
- `src/client`: câmera, animação, efeitos, som e interface. O servidor valida tudo que o cliente pede.
- `tools/`: geradores do mapa e dos modelos, rodados pelo MCP do Rustudio com `tools/build.py`. Dependem dos pacotes de arte originais, que não estão neste repositório; para editar o mapa, use o `.rbxl`.
- `tests/`: roteiros Luau de teste. `s_*` roda no servidor e `c_*` no cliente, por `rustudio --luau server|client ARQUIVO@SEGUNDO`.

`default.project.json` é um projeto Rojo só dos scripts. Não gere o jogo só com ele: o mapa está no `.rbxl`.

Créditos e licenças: [CREDITS.md](CREDITS.md).
