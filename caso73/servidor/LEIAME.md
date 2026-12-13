# Relay do modo em dupla (CASO 73)

O celular não aceita conexão direta de outro celular (NAT da operadora), então toda sala passa
por este servidor pequeno. Ele só liga 2 jogadores por código de 4 letras; não guarda nada.

## Rodar local (teste)
    cd servidor && npm install && node relay.js      # porta 8787 (variável PORT)

## Publicar (precisa de uma hospedagem sua com suporte a WebSocket)
Qualquer host que rode Node serve (Render, Railway, Fly.io, um VPS...). Comando de start: `node relay.js`.
O host dá uma URL `https://x.exemplo.com`; no jogo use `wss://x.exemplo.com`.

Depois troque `URL_PADRAO` em `scripts/rede.gd` (ou crie `user://rede.cfg` com
`[rede]` / `url="wss://x.exemplo.com"`) e gere o APK de novo.
Planos grátis costumam "dormir" e levar ~30 s para acordar na 1ª conexão.
