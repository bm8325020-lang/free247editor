// Rádio: transmissões reais têm chiado e vêm do aparelho (não espaciais).
// Enquanto toca, o rádio faz barulho — a criatura pode ouvir. Desligado, as
// transmissões ficam na fila até ser ligado de novo.

export const TRANSMISSIONS = {
  intro: [
    { speaker: 'Inês (rádio)', text: '...canal 2... alguém no Setor C? Se estiver ouvindo, não responda. Só escuta.', dur: 5 },
    { speaker: 'Inês (rádio)', text: 'O elevador de evacuação está sem energia. A bobina do relé de reserva ficou no Reservatório 2.', dur: 5.5 },
    { speaker: 'Inês (rádio)', text: 'O reservatório está alagado. Drene pela bomba no Controle de Pressão. Depois instale a bobina na Sala Elétrica.', dur: 6 },
    { speaker: 'Inês (rádio)', text: 'E se ouvir minha voz sem chiado... não sou eu.', dur: 4.5 },
  ],
  pump: [
    { speaker: 'Inês (rádio)', text: 'Estou ouvindo a bomba daqui. Ele também está. Sai daí.', dur: 4.5 },
  ],
  component: [
    { speaker: 'Inês (rádio)', text: 'Você pegou a bobina? Sala Elétrica, fim do corredor. Vai devagar na água: ele sente a água mexer.', dur: 6 },
  ],
  power: [
    { speaker: 'Inês (rádio)', text: 'Energia voltando. A sirene vai chamar ele. Corre pro elevador. Não para.', dur: 5 },
  ],
};

export class Radio {
  constructor() {
    this.owned = false;
    this.on = true;
    this.queue = [];
    this.playing = null;
    this.lineIdx = 0;
    this.t = 0;
    this.heard = [];
  }

  receive(id) {
    if (!TRANSMISSIONS[id]) throw new Error(`transmissão desconhecida: ${id}`);
    this.queue.push(id);
  }

  toggle() {
    if (!this.owned) return 'none';
    this.on = !this.on;
    if (!this.on) this.playing = null;
    return this.on ? 'on' : 'off';
  }

  // Retorna eventos { type: 'line', line } | { type: 'end', id }.
  update(dt) {
    const ev = [];
    if (!this.owned || !this.on) return ev;
    if (!this.playing && this.queue.length) {
      this.playing = this.queue.shift();
      this.lineIdx = 0;
      this.t = 0;
      const line = TRANSMISSIONS[this.playing][0];
      this.heard.push(line);
      ev.push({ type: 'line', line, id: this.playing });
      return ev;
    }
    if (!this.playing) return ev;
    this.t += dt;
    const lines = TRANSMISSIONS[this.playing];
    if (this.t >= lines[this.lineIdx].dur) {
      this.t = 0;
      this.lineIdx++;
      if (this.lineIdx >= lines.length) {
        ev.push({ type: 'end', id: this.playing });
        this.playing = null;
      } else {
        this.heard.push(lines[this.lineIdx]);
        ev.push({ type: 'line', line: lines[this.lineIdx], id: this.playing });
      }
    }
    return ev;
  }
}
