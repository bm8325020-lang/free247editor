// Texturas procedurais (canvas): nada baixado, nenhuma licença de terceiros.
import * as THREE from 'three';

function rng(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 4294967296;
  };
}

function canvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  return [c, c.getContext('2d')];
}

function toTex(c, repeat = [1, 1], color = true) {
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.repeat.set(repeat[0], repeat[1]);
  t.anisotropy = 4;
  if (color) t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

function grime(ctx, w, h, r, amount, colors) {
  for (let i = 0; i < amount; i++) {
    ctx.fillStyle = colors[Math.floor(r() * colors.length)];
    ctx.globalAlpha = 0.04 + r() * 0.08;
    const x = r() * w;
    const y = r() * h;
    const s = 4 + r() * 40;
    ctx.beginPath();
    ctx.ellipse(x, y, s, s * (0.4 + r()), r() * Math.PI, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.globalAlpha = 1;
}

function streaks(ctx, w, h, r, n, color, from = 0) {
  for (let i = 0; i < n; i++) {
    const x = r() * w;
    const y = from + r() * h * 0.3;
    const len = 40 + r() * h * 0.7;
    const g = ctx.createLinearGradient(x, y, x, y + len);
    g.addColorStop(0, color);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.globalAlpha = 0.25 + r() * 0.35;
    ctx.fillRect(x, y, 2 + r() * 6, len);
  }
  ctx.globalAlpha = 1;
}

// Parede: painéis metálicos verde-industrial, rebites, ferrugem escorrendo, sal na base.
export function wallTextures() {
  const r = rng(11);
  const [c, ctx] = canvas(512, 768);
  const [b, bx] = canvas(512, 768);
  ctx.fillStyle = '#3e4a44';
  ctx.fillRect(0, 0, 512, 768);
  bx.fillStyle = '#808080';
  bx.fillRect(0, 0, 512, 768);
  // painéis
  const rows = [0, 300, 560, 768];
  for (let i = 0; i < rows.length - 1; i++) {
    for (const [x0, x1] of [[0, 256], [256, 512]]) {
      const y0 = rows[i];
      const y1 = rows[i + 1];
      const shade = 52 + Math.floor(r() * 14);
      ctx.fillStyle = `rgb(${shade - 6},${shade + 8},${shade})`;
      ctx.fillRect(x0 + 6, y0 + 6, x1 - x0 - 12, y1 - y0 - 12);
      bx.fillStyle = '#a0a0a0';
      bx.fillRect(x0 + 6, y0 + 6, x1 - x0 - 12, y1 - y0 - 12);
      bx.fillStyle = '#303030';
      bx.fillRect(x0, y0, x1 - x0, 6);
      bx.fillRect(x0, y0, 6, y1 - y0);
      for (let k = 0; k < 6; k++) {
        const rx = x0 + 16 + (k % 2) * (x1 - x0 - 32);
        const ry = y0 + 16 + Math.floor(k / 2) * ((y1 - y0 - 32) / 2);
        ctx.fillStyle = '#6b6e66';
        ctx.beginPath(); ctx.arc(rx, ry, 4, 0, Math.PI * 2); ctx.fill();
        bx.fillStyle = '#e0e0e0';
        bx.beginPath(); bx.arc(rx, ry, 4, 0, Math.PI * 2); bx.fill();
      }
    }
  }
  // faixa de pintura descascada
  ctx.fillStyle = '#8a8466';
  ctx.fillRect(0, 560, 512, 22);
  for (let i = 0; i < 40; i++) {
    ctx.fillStyle = '#3a3d36';
    ctx.fillRect(r() * 512, 560 + r() * 22, 4 + r() * 20, 2 + r() * 8);
  }
  grime(ctx, 512, 768, r, 220, ['#1c2420', '#2a1f14', '#4a3420', '#101614']);
  streaks(ctx, 512, 768, r, 26, 'rgba(110,60,25,0.9)', 0);
  // sal e resíduos na base
  const g = ctx.createLinearGradient(0, 640, 0, 768);
  g.addColorStop(0, 'rgba(200,205,190,0)');
  g.addColorStop(1, 'rgba(185,190,175,0.35)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 640, 512, 128);
  return { map: toTex(c), bump: toTex(b, [1, 1], false) };
}

// Piso: chapa xadrez com grade de drenagem, sujeira molhada.
export function floorTextures() {
  const r = rng(23);
  const [c, ctx] = canvas(512, 512);
  const [b, bx] = canvas(512, 512);
  ctx.fillStyle = '#34383a';
  ctx.fillRect(0, 0, 512, 512);
  bx.fillStyle = '#707070';
  bx.fillRect(0, 0, 512, 512);
  for (let y = 0; y < 512; y += 24) {
    for (let x = (y / 24) % 2 ? 12 : 0; x < 512; x += 24) {
      ctx.fillStyle = '#464b4c';
      ctx.save(); ctx.translate(x + 12, y + 12); ctx.rotate(Math.PI / 4); ctx.fillRect(-7, -2, 14, 4); ctx.restore();
      bx.fillStyle = '#c0c0c0';
      bx.save(); bx.translate(x + 12, y + 12); bx.rotate(Math.PI / 4); bx.fillRect(-7, -2, 14, 4); bx.restore();
    }
  }
  ctx.strokeStyle = '#1a1c1d';
  ctx.lineWidth = 6;
  ctx.strokeRect(0, 0, 512, 512);
  bx.strokeStyle = '#202020';
  bx.lineWidth = 6;
  bx.strokeRect(0, 0, 512, 512);
  grime(ctx, 512, 512, r, 260, ['#15191a', '#2b2117', '#0f1314', '#3a2c1c']);
  return { map: toTex(c), bump: toTex(b, [1, 1], false) };
}

export function ceilingTextures() {
  const r = rng(31);
  const [c, ctx] = canvas(256, 256);
  ctx.fillStyle = '#25292a';
  ctx.fillRect(0, 0, 256, 256);
  ctx.strokeStyle = '#151718';
  ctx.lineWidth = 4;
  for (let i = 0; i <= 256; i += 64) {
    ctx.beginPath(); ctx.moveTo(i, 0); ctx.lineTo(i, 256); ctx.stroke();
  }
  grime(ctx, 256, 256, r, 80, ['#111314', '#2b231a']);
  return { map: toTex(c) };
}

export function waterNormal() {
  const r = rng(47);
  const [c, ctx] = canvas(256, 256);
  ctx.fillStyle = 'rgb(128,128,255)';
  ctx.fillRect(0, 0, 256, 256);
  for (let i = 0; i < 300; i++) {
    const x = r() * 256;
    const y = r() * 256;
    const s = 6 + r() * 26;
    const g = ctx.createRadialGradient(x, y, 0, x, y, s);
    const dx = Math.floor(100 + r() * 56);
    const dy = Math.floor(100 + r() * 56);
    g.addColorStop(0, `rgba(${dx},${dy},255,0.5)`);
    g.addColorStop(1, 'rgba(128,128,255,0)');
    ctx.fillStyle = g;
    ctx.fillRect(x - s, y - s, s * 2, s * 2);
  }
  const t = toTex(c, [3, 3], false);
  return t;
}

export function grateTexture() {
  const [c, ctx] = canvas(128, 128);
  ctx.fillStyle = '#050707';
  ctx.fillRect(0, 0, 128, 128);
  ctx.fillStyle = '#3a3f40';
  for (let i = 0; i < 128; i += 16) ctx.fillRect(i, 0, 5, 128);
  ctx.fillRect(0, 0, 128, 6);
  ctx.fillRect(0, 122, 128, 6);
  ctx.fillRect(0, 0, 6, 128);
  ctx.fillRect(122, 0, 6, 128);
  return toTex(c);
}

export function hazardTexture() {
  const [c, ctx] = canvas(256, 256);
  ctx.fillStyle = '#3d3a30';
  ctx.fillRect(0, 0, 256, 256);
  ctx.fillStyle = '#b08a1e';
  for (let i = -256; i < 512; i += 48) {
    ctx.beginPath();
    ctx.moveTo(i, 200); ctx.lineTo(i + 24, 200); ctx.lineTo(i + 80, 256); ctx.lineTo(i + 56, 256); ctx.fill();
  }
  ctx.fillStyle = '#20231f';
  ctx.fillRect(0, 196, 256, 4);
  const r = rng(5);
  grime(ctx, 256, 256, r, 80, ['#1a1a14', '#3a2a18']);
  streaks(ctx, 256, 256, r, 10, 'rgba(100,55,20,0.9)');
  return toTex(c);
}

export function paperTexture(title) {
  const [c, ctx] = canvas(128, 160);
  ctx.fillStyle = '#c9c4b2';
  ctx.fillRect(0, 0, 128, 160);
  ctx.fillStyle = '#4a4a44';
  for (let y = 24; y < 150; y += 10) ctx.fillRect(10, y, 60 + ((y * 37) % 48), 3);
  ctx.font = 'bold 11px monospace';
  ctx.fillText((title || '').slice(0, 16), 8, 16);
  return toTex(c);
}
