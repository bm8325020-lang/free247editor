# Último Sinal

Sobrevivência zumbi em primeira pessoa, numa cidade à noite, para Roblox. Saia da casa sitiada, chegue ao abrigo, resgate três sobreviventes, conserte a torre de rádio, aguente o cerco e embarque no helicóptero.

![Rua principal](docs/v3.jpg)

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

## A campanha

1. **A casa**: você acorda com um pé de cadeira. A porta cede em segundos. Lute, saia pelos fundos e siga o marcador.
2. **A oficina**: ache Neto no posto, proteja-o da horda e pegue a bateria.
3. **A delegacia**: sargento Rocha e o módulo de antena.
4. **O hospital**: doutora Lívia e o fusível industrial.
5. **A torre**: instale as peças e segure 95 segundos, em cinco ondas. Não se tranque na estação: recue, circule e atire.
6. **O helicóptero**: corra até o heliponto militar.

No **Abrigo 89** zumbi não entra e a vida volta aos poucos. Matar, vasculhar e cumprir capítulos rende sucata, que compra comida, armas, munição e duas melhorias. Cada pessoa resgatada abre uma banca. Ao morrer você volta sozinho em 8 segundos (ou no botão) ao abrigo, a campanha continua, a mochila fica onde você caiu e 15% da sucata se perde. Quem joga junto divide os capítulos.

## Zumbis e animação

- Zumbis, sobreviventes e os braços em primeira pessoa usam corpos humanos com textura, guardados como texto dentro do próprio arquivo (`ReplicatedStorage.Bodies`) e montados na tela de cada jogador por `src/client/Controllers/Bodies.luau`. Nada precisa ser enviado para a conta Roblox. Se o aparelho não conseguir montar, aparece o corpo padrão da Roblox.
- `src/client/Controllers/Motion.luau` guarda os movimentos: jeitos de andar e correr, ataques, poses de espera, susto, procura, e o conjunto do jogador. Os ciclos de base são animações publicadas pela Roblox.
- Cada zumbi recebe um número fixo (`Seed`) ao nascer, que define como ele anda. Todos os jogadores veem o mesmo.

## Visual

- Fachadas, asfalto, calçada, tijolo e reboco são fotos de domínio público, também guardadas como texto (`ReplicatedStorage.Pictures`) e montadas por `Pictures.luau`.
- Noite com neblina, lanterna, postes e fogo. Sombras dinâmicas, desfoque e brilho ficam desligados para o celular.
- O mapa tem cerca de 3,2 mil peças (o anterior passava de 16 mil). `Culling.luau` tira do mundo, só na tela de quem joga, o que está longe.

## Onde mexer

- `src/shared/Config.luau`: dificuldade, zumbis, fome, duração do dia, cerco, abrigo.
- `src/shared/Story.luau` e `Shop.luau`: falas, capítulos, preços.
- `src/shared/Items.luau`, `Weapons.luau`, `Sounds.luau`: itens, armas e sons.
- `src/server`: regras do jogo. `AI/Brain` decide, `AI/Navigator` anda, `AI/Senses` enxerga. `Services/` cuida de saque, combate, portas, objetivo e sobrevivência.
- `src/client`: câmera, animação, efeitos, som e interface. O servidor valida tudo que o cliente pede.
- `tools/`: geradores do mapa e dos modelos, rodados pelo MCP do Rustudio com `tools/build.py`. Dependem dos pacotes de arte originais, que não estão neste repositório; para editar o mapa, use o `.rbxl`.
- `tests/`: roteiros Luau de teste. `s_*` roda no servidor e `c_*` no cliente, por `rustudio --luau server|client ARQUIVO@SEGUNDO`. Os `h_*` precisam ser colados como Script em ServerScriptService numa cópia do jogo, nunca no arquivo final.

`default.project.json` é um projeto Rojo só dos scripts. Não gere o jogo só com ele: o mapa está no `.rbxl`.

Créditos e licenças: [CREDITS.md](CREDITS.md).
