// Relay de salas do CASO 73 (modo em dupla). Nao entende o jogo: so liga 2 jogadores por codigo.
// Rodar:  npm install && node relay.js      (porta: variavel PORT, padrao 8787)
// Protocolo (JSON em texto):
//   cliente -> {t:"criar"}                     servidor -> {t:"sala", c:"ABCD"}
//   cliente -> {t:"entrar", c:"ABCD"}          servidor -> {t:"ok"} e ao dono {t:"entrou"}   | {t:"erro", m:"..."}
//   cliente -> {t:"msg", d:{...}}              servidor -> o OUTRO jogador recebe {t:"msg", d:{...}}
//   quando um sai, o outro recebe {t:"saiu"}
const { WebSocketServer } = require("ws");
const PORT = parseInt(process.env.PORT || "8787", 10);
const LETRAS = "ABCDEFGHJKMNPQRSTUVWXYZ"; // sem I, L, O (confundem com 1 e 0)
const salas = new Map(); // codigo -> {dono, convidado}
const wss = new WebSocketServer({ port: PORT, maxPayload: 8192 });

function codigo() {
  for (;;) {
    let c = "";
    for (let i = 0; i < 4; i++) c += LETRAS[Math.floor(Math.random() * LETRAS.length)];
    if (!salas.has(c)) return c;
  }
}
function enviar(ws, o) { if (ws && ws.readyState === 1) ws.send(JSON.stringify(o)); }
function sair(ws) {
  const c = ws.sala;
  if (!c || !salas.has(c)) return;
  const s = salas.get(c);
  const outro = s.dono === ws ? s.convidado : s.dono;
  enviar(outro, { t: "saiu" });
  if (outro) outro.sala = null;
  salas.delete(c);
  ws.sala = null;
}

wss.on("connection", (ws) => {
  ws.vivo = true;
  ws.on("pong", () => { ws.vivo = true; });
  ws.on("message", (raw) => {
    let m;
    try { m = JSON.parse(raw.toString()); } catch { return; }
    if (m.t === "criar" && !ws.sala) {
      if (salas.size > 500) return enviar(ws, { t: "erro", m: "servidor cheio" });
      const c = codigo();
      salas.set(c, { dono: ws, convidado: null });
      ws.sala = c;
      enviar(ws, { t: "sala", c });
    } else if (m.t === "entrar" && !ws.sala) {
      const c = String(m.c || "").toUpperCase().trim();
      const s = salas.get(c);
      if (!s) return enviar(ws, { t: "erro", m: "sala nao existe" });
      if (s.convidado) return enviar(ws, { t: "erro", m: "sala cheia" });
      s.convidado = ws;
      ws.sala = c;
      enviar(ws, { t: "ok" });
      enviar(s.dono, { t: "entrou" });
    } else if (m.t === "msg" && ws.sala) {
      const s = salas.get(ws.sala);
      if (!s) return;
      enviar(s.dono === ws ? s.convidado : s.dono, { t: "msg", d: m.d });
    }
  });
  ws.on("close", () => sair(ws));
  ws.on("error", () => {});
});

// derruba conexoes mortas (celular que perdeu o sinal)
setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.vivo) { ws.terminate(); continue; }
    ws.vivo = false;
    ws.ping();
  }
}, 15000);
console.log("relay CASO 73 na porta", PORT);
