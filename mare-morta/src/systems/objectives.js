// ObjectiveManager: lista ordenada de objetivos do protótipo.

export const OBJECTIVES = [
  { id: 'flashlight', text: 'Encontre uma fonte de luz.' },
  { id: 'radio', text: 'Procure um jeito de falar com alguém.' },
  { id: 'pump', text: 'Drene o Reservatório 2 pela bomba no Controle de Pressão.' },
  { id: 'component', text: 'Recupere a bobina de relé no Reservatório 2.' },
  { id: 'power', text: 'Instale a bobina no painel da Sala Elétrica.' },
  { id: 'escape', text: 'Chegue ao elevador de evacuação e ative-o.' },
];

export class ObjectiveManager {
  constructor(list = OBJECTIVES) {
    this.list = list;
    this.index = 0;
  }

  get current() {
    return this.list[this.index] || null;
  }

  get progress() {
    return this.index / this.list.length;
  }

  // Conclui um objetivo se for o atual. Objetivos fora de ordem também avançam
  // (ex.: pegar o rádio antes da lanterna), sem pular os pendentes.
  complete(id) {
    const i = this.list.findIndex((o) => o.id === id);
    if (i < 0 || this.done(id)) return false;
    if (!this.completed) this.completed = new Set();
    this.completed.add(id);
    while (this.current && this.completed.has(this.current.id)) this.index++;
    return true;
  }

  done(id) {
    return !!(this.completed && this.completed.has(id));
  }

  serialize() {
    return [...(this.completed || [])];
  }

  restore(ids) {
    this.completed = new Set(ids);
    this.index = 0;
    while (this.current && this.completed.has(this.current.id)) this.index++;
  }
}
