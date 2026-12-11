// Ícones SVG simples desenhados aqui (sem fontes ou imagens externas, funciona offline no APK).
const S = (body, vb = '0 0 24 24') => `<svg viewBox="${vb}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`;

export const ICONS = {
  heart: S('<path fill="currentColor" stroke="none" d="M12 21s-7.5-4.6-9.6-9.2C.9 8.4 3 4.5 6.7 4.5c2.2 0 3.6 1.3 4.3 2.5h2c.7-1.2 2.1-2.5 4.3-2.5 3.7 0 5.8 3.9 4.3 7.3C19.5 16.4 12 21 12 21z"/>'),
  bolt: S('<path fill="currentColor" stroke="none" d="M13.5 2 4 13.5h6.5L9 22l10-12.5h-6.6z"/>'),
  battery: S('<rect x="2" y="7" width="17" height="10" rx="2"/><path d="M21 10.5v3"/><rect x="4.5" y="9.5" width="10" height="5" fill="currentColor" stroke="none"/>'),
  alert: S('<path d="M12 3 2 20h20z" fill="currentColor" fill-opacity="0.15"/><path d="M12 9v5M12 17.2v.3"/>'),
  gear: S('<circle cx="12" cy="12" r="3.2"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1"/><circle cx="12" cy="12" r="6.5"/>'),
  bag: S('<path d="M5 9a3 3 0 0 1 3-3h8a3 3 0 0 1 3 3v10a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2z"/><path d="M9 6V4.5a3 3 0 0 1 6 0V6M8 13h8M10 13v2.5"/>'),
  map: S('<path d="M3 6.5 9 4l6 2.5L21 4v13.5L15 20l-6-2.5L3 20z"/><path d="M9 4v13.5M15 6.5V20"/>'),
  hand: S('<path d="M8 13V5.5a1.5 1.5 0 0 1 3 0V11M11 10.5V4a1.5 1.5 0 0 1 3 0v6.5M14 10.5V5.5a1.5 1.5 0 0 1 3 0V13M17 11a1.5 1.5 0 0 1 3 0v3.5c0 4-3 7-7 7h-1c-2.6 0-4.2-1.3-5.6-3.3L3.7 14.6a1.5 1.5 0 0 1 2.4-1.8L8 15"/>'),
  flashlight: S('<path d="M7 3h10v4l-2.5 3.5V21h-5V10.5L7 7z"/><path d="M7 7h10M12 13.5v2.5"/>'),
  run: S('<circle cx="15" cy="4.5" r="2"/><path d="M5 11.5 8.5 8l4 .5 2.5 4 3.5 1M12.5 8.5l-2 5 3.5 3-1.5 5M10.5 13.5 8 17.5H4"/>'),
  crouch: S('<circle cx="12" cy="5" r="2"/><path d="M11.5 8 9 13l4.5 2 1 5.5M9 13l-3 3.5 1.5 4M11.5 8l3.5 2.5 3-1"/>'),
  radio: S('<rect x="5" y="8" width="14" height="13" rx="2"/><path d="M8 8l8-5.5M8.5 12h7M8.5 15h7M8.5 18h3"/>'),
  flare: S('<rect x="9" y="8" width="6" height="13" rx="1.5"/><path d="M9 12h6M12 2v2.5M7 4.5l1.5 1.5M17 4.5 15.5 6"/>'),
  medkit: S('<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M9 7V5h6v2M12 10.5v6M9 13.5h6"/>'),
  coil: S('<rect x="5" y="5" width="14" height="14" rx="2"/><path d="M8 8.5h8M8 11h8M8 13.5h8M8 16h8M3 9v6M21 9v6"/>'),
  doc: S('<path d="M6 2.5h8l4 4V21H6z"/><path d="M14 2.5V7h4M9 11h6M9 14h6M9 17h4"/>'),
  door: S('<rect x="5" y="2.5" width="14" height="19" rx="1"/><circle cx="12" cy="9" r="2.5"/><path d="M15.5 13.5v2"/>'),
  locker: S('<rect x="6" y="2.5" width="12" height="19" rx="1"/><path d="M9 6h6M9 8h6M9 10h6M15.5 14v2"/>'),
  console: S('<rect x="3" y="4" width="18" height="11" rx="1.5"/><path d="M8 20h8M12 15v5M6.5 7.5h6M6.5 10.5h3M16 8.5v.1M16 11.5v.1"/>'),
  pad: S('<rect x="2.5" y="7" width="19" height="11" rx="5.5"/><path d="M7 11v3M5.5 12.5h3M15.5 11.5v.1M17.5 13.5v.1"/>'),
  image: S('<rect x="3" y="4.5" width="18" height="15" rx="1.5"/><circle cx="8.5" cy="9.5" r="1.8"/><path d="m3 17 5-4.5 4 3.5 3.5-3 5.5 4.5"/>'),
  sound: S('<path d="M4 9.5h3.5L12 5v14l-4.5-4.5H4z"/><path d="M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11"/>'),
  keys: S('<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6 9.5h.1M9.5 9.5h.1M13 9.5h.1M16.5 9.5h.1M7 14.5h10"/>'),
  globe: S('<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3.2 3 14.8 0 18M12 3c-3 3.2-3 14.8 0 18"/>'),
};

// Preenche todo <i data-icon="nome"> dentro de root.
export function paintIcons(root = document) {
  for (const el of root.querySelectorAll('i[data-icon]')) {
    const svg = ICONS[el.dataset.icon];
    if (svg && !el.firstChild) el.innerHTML = svg;
  }
}

export function icon(name) {
  return ICONS[name] || '';
}
