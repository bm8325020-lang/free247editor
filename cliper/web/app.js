"use strict";
const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const fmt = (t) => { if (t == null) return "—"; const m = Math.floor(t / 60), s = t - m * 60; return `${m}:${s.toFixed(2).padStart(5, "0")}`; };

async function api(path, opts = {}) {
  const init = { ...opts };
  if (opts.json !== undefined) { init.method = init.method || "POST"; init.headers = { "Content-Type": "application/json" }; init.body = JSON.stringify(opts.json); }
  const r = await fetch(path, init);
  const ct = r.headers.get("content-type") || "";
  const body = ct.includes("json") ? await r.json() : await r.text();
  if (!r.ok) throw new Error(typeof body === "string" ? body : (body.detail ? JSON.stringify(body.detail) : JSON.stringify(body)));
  return body;
}
function toast(msg, ms = 3500) { const t = $("#toast"); t.textContent = msg; t.style.display = "block"; clearTimeout(toast._t); toast._t = setTimeout(() => (t.style.display = "none"), ms); }
const guard = (fn) => async (...a) => { try { await fn(...a); } catch (e) { toast("Erro: " + e.message, 7000); console.error(e); } };

const state = { sources: [], tracks: [], project: null, scenes: [], sceneOffset: 0, player: null };

/* ------------------------------------------------------------ tabs */
$$("nav button").forEach((b) => b.addEventListener("click", () => showTab(b.dataset.tab)));
function showTab(name) {
  $$("nav button").forEach((b) => b.classList.toggle("active", b.dataset.tab === name));
  $$(".tab").forEach((t) => t.classList.toggle("active", t.id === "tab-" + name));
  if (name === "scenes" && !state.scenes.length) loadScenes(true);
  if (name === "edit") loadProjects();
  if (name === "queue") loadQueue();
}

/* ------------------------------------------------------------ library */
async function loadLibrary() {
  const [h, sources, tracks] = await Promise.all([api("/api/health"), api("/api/sources"), api("/api/tracks")]);
  state.sources = sources; state.tracks = tracks;
  $("#lib-paths").textContent = `vídeos: ${h.library.join(", ")} · músicas: ${h.music.join(", ")}`;
  $("#tbl-sources tbody").innerHTML = sources.map((s) => `<tr>
    <td title="${esc(s.path)}">${esc(s.title)}</td><td>${esc(s.series || "")}</td><td>${s.episode ?? ""}</td>
    <td>${fmt(s.duration)}</td><td>${s.scene_count}</td><td>${s.transcript_lines}</td>
    <td class="status-${s.status}" title="${esc(s.error || "")}">${s.status}</td>
    <td><button data-act="scenes" data-id="${s.id}">Cenas</button> <button data-act="transcribe" data-id="${s.id}">Transcrever</button>
        <button data-act="reindex" data-id="${s.id}">Reindexar</button></td></tr>`).join("");
  $("#tbl-tracks tbody").innerHTML = tracks.map((t) => `<tr>
    <td title="${esc(t.path)}">${esc(t.title)}</td><td>${fmt(t.duration)}</td><td>${t.tempo ? t.tempo.toFixed(1) : "—"}</td>
    <td>${t.beat_count ?? "—"}</td><td class="status-${t.status}" title="${esc(t.error || "")}">${t.status}</td>
    <td><button data-act="analyze" data-id="${t.id}">Analisar</button> <button data-act="lyrics" data-id="${t.id}">Transcrever letra</button></td></tr>`).join("");
  const fs = $("#f-source"), cur = fs.value;
  fs.innerHTML = `<option value="">Todos os vídeos</option>` + sources.filter((s) => s.status === "ready")
    .map((s) => `<option value="${s.id}">${esc(s.series ? `${s.series} ${s.episode ?? ""}` : s.title)}</option>`).join("");
  fs.value = cur;
  const pt = $("#p-track"), curT = pt.value;
  pt.innerHTML = `<option value="">— sem música —</option>` + tracks.filter((t) => t.status === "ready")
    .map((t) => `<option value="${t.id}">${esc(t.title)} (${t.tempo?.toFixed(0)} BPM)</option>`).join("");
  pt.value = curT;
}
$("#tab-library").addEventListener("click", guard(async (e) => {
  const b = e.target.closest("button[data-act]"); if (!b) return;
  const id = +b.dataset.id;
  if (b.dataset.act === "scenes") { $("#f-source").value = id; showTab("scenes"); return loadScenes(true); }
  if (b.dataset.act === "transcribe") { await api("/api/transcribe", { json: { kind: "source", owner_id: id } }); toast("Transcrição enfileirada"); }
  if (b.dataset.act === "lyrics") { await api("/api/transcribe", { json: { kind: "track", owner_id: id } }); toast("Transcrição da letra enfileirada"); }
  if (b.dataset.act === "reindex") { await api(`/api/sources/${id}/reindex`, { method: "POST" }); toast("Reindexação enfileirada"); }
  if (b.dataset.act === "analyze") { await api(`/api/tracks/${id}/analyze`, { method: "POST" }); toast("Análise enfileirada"); }
}));
$("#btn-scan").addEventListener("click", guard(async () => { const r = await api("/api/library/scan", { method: "POST" }); toast(`${r.videos} vídeos, ${r.tracks} músicas, ${r.jobs.length} jobs`); loadLibrary(); }));
for (const [id, kind] of [["#up-video", "video"], ["#up-music", "music"]]) {
  $(id).addEventListener("change", guard(async (e) => {
    const f = e.target.files[0]; if (!f) return;
    const fd = new FormData(); fd.append("file", f);
    toast(`Enviando ${f.name}…`, 60000);
    await api(`/api/upload/${kind}`, { method: "POST", body: fd });
    toast(`${f.name} enviado e enfileirado`); e.target.value = ""; loadLibrary();
  }));
}

/* ------------------------------------------------------------ scenes grid */
$("#f-motion").addEventListener("input", (e) => ($("#f-motion-v").textContent = e.target.value));
$("#btn-filter").addEventListener("click", () => loadScenes(true));
$("#f-q").addEventListener("keydown", (e) => e.key === "Enter" && loadScenes(true));
$("#btn-more").addEventListener("click", () => loadScenes(false));
const PAGE = 120;
const loadScenes = guard(async (reset) => {
  if (reset) { state.scenes = []; state.sceneOffset = 0; $("#grid").innerHTML = ""; }
  const p = new URLSearchParams({ min_motion: $("#f-motion").value, min_duration: $("#f-dur").value || 0, order: $("#f-order").value, limit: PAGE, offset: state.sceneOffset });
  if ($("#f-source").value) p.set("source_id", $("#f-source").value);
  if ($("#f-tag").value.trim()) p.set("tag", $("#f-tag").value.trim());
  if ($("#f-q").value.trim()) p.set("q", $("#f-q").value.trim());
  const list = await api("/api/scenes?" + p);
  state.scenes.push(...list); state.sceneOffset += list.length;
  $("#grid").insertAdjacentHTML("beforeend", list.map(cardHTML).join(""));
  $("#btn-more").classList.toggle("hidden", list.length < PAGE);
  $("#scene-count").textContent = `${state.scenes.length} cenas`;
});
function cardHTML(s) {
  return `<div class="card" data-id="${s.id}">
    ${s.tags ? `<span class="tags">${esc(s.tags)}</span>` : ""}
    <button class="add" title="adicionar à montagem" data-add="${s.id}">+</button>
    <img loading="lazy" src="${s.thumb_url || ""}" alt="">
    <div class="motion" style="width:${Math.round(s.motion_pct * 100)}%"></div>
    <div class="meta"><span>${esc(s.source_title)}</span><span class="mono">${fmt(s.start)} · ${s.duration.toFixed(2)}s${s.rating > 0 ? " · " + "★".repeat(s.rating) : ""}</span></div></div>`;
}
$("#grid").addEventListener("click", guard(async (e) => {
  const add = e.target.closest("[data-add]");
  const card = e.target.closest(".card"); if (!card) return;
  const sc = state.scenes.find((x) => x.id === +card.dataset.id);
  if (add) { e.stopPropagation(); await addItem({ source_id: sc.source_id, scene_id: sc.id, start: sc.start, end: sc.end }); return; }
  openPlayer(sc);
}));

/* ------------------------------------------------------------ player & marking */
const video = $("#pl-video");
function srcFps(sourceId) { return state.sources.find((s) => s.id === sourceId)?.fps || 24; }
async function openPlayer(scene) {
  const src = state.sources.find((s) => s.id === scene.source_id);
  state.player = { scene, in: scene.start, out: scene.end, fps: srcFps(scene.source_id) };
  $("#pl-title").textContent = `${src ? src.title : ""} — cena ${scene.idx} (${fmt(scene.start)}–${fmt(scene.end)})`;
  $("#pl-tags").value = scene.tags || ""; $("#pl-rating").value = String(scene.rating || 0);
  const url = `/api/media/${scene.source_id}`;
  if (!video.src.endsWith(url)) video.src = url;
  video.addEventListener("loadedmetadata", () => { video.currentTime = scene.start + 0.001; }, { once: true });
  if (video.readyState >= 1) video.currentTime = scene.start + 0.001;
  $("#player").showModal(); updatePl(); loadMarks(scene.source_id);
}
function updatePl() {
  const p = state.player; if (!p) return;
  $("#pl-time").textContent = `${fmt(video.currentTime)} (q ${Math.round(video.currentTime * p.fps)})`;
  $("#pl-range").textContent = `[${fmt(p.in)} → ${fmt(p.out)}] ${(p.out - p.in).toFixed(3)}s`;
}
video.addEventListener("timeupdate", updatePl);
const step = (n) => { video.pause(); video.currentTime = Math.max(0, video.currentTime + n / state.player.fps); };
$$("[data-step]").forEach((b) => b.addEventListener("click", () => step(+b.dataset.step)));
$("#pl-play").addEventListener("click", () => (video.paused ? video.play() : video.pause()));
$("#pl-in").addEventListener("click", () => { state.player.in = video.currentTime; if (state.player.out <= state.player.in) state.player.out = state.player.in + 1; updatePl(); });
$("#pl-out").addEventListener("click", () => { state.player.out = video.currentTime; updatePl(); });
$("#pl-close").addEventListener("click", () => { video.pause(); $("#player").close(); });
$("#player").addEventListener("close", () => video.pause());
document.addEventListener("keydown", (e) => {
  if (!$("#player").open || ["INPUT", "TEXTAREA", "SELECT"].includes(document.activeElement.tagName)) return;
  const k = e.key.toLowerCase();
  if (k === " ") { e.preventDefault(); $("#pl-play").click(); }
  else if (k === "arrowleft") { e.preventDefault(); e.shiftKey ? (video.currentTime -= 1) : step(-1); }
  else if (k === "arrowright") { e.preventDefault(); e.shiftKey ? (video.currentTime += 1) : step(1); }
  else if (k === "i") $("#pl-in").click();
  else if (k === "o") $("#pl-out").click();
  else if (k === "a") $("#pl-add").click();
});
async function loadMarks(sourceId) {
  const marks = await api(`/api/marks?source_id=${sourceId}`);
  $("#pl-marks").innerHTML = marks.length ? "Marcações: " + marks.map((m) =>
    `<button data-mark="${m.id}" data-s="${m.start}" data-e="${m.end}">${esc(m.label || "#" + m.id)} ${fmt(m.start)}–${fmt(m.end)}</button>`).join(" ") : "";
}
$("#pl-marks").addEventListener("click", (e) => {
  const b = e.target.closest("[data-mark]"); if (!b) return;
  Object.assign(state.player, { in: +b.dataset.s, out: +b.dataset.e, mark_id: +b.dataset.mark });
  video.currentTime = +b.dataset.s; updatePl();
});
$("#pl-mark").addEventListener("click", guard(async () => {
  const p = state.player;
  const m = await api("/api/marks", { json: { source_id: p.scene.source_id, start: p.in, end: p.out, label: $("#pl-label").value } });
  p.mark_id = m.id; toast("Marcação salva"); loadMarks(p.scene.source_id);
}));
$("#pl-add").addEventListener("click", guard(async () => {
  const p = state.player;
  await addItem({ source_id: p.scene.source_id, scene_id: p.scene.id, mark_id: p.mark_id || null, start: p.in, end: p.out });
}));
$("#pl-save-scene").addEventListener("click", guard(async () => {
  const p = state.player;
  const sc = await api(`/api/scenes/${p.scene.id}`, { method: "PATCH", json: { tags: $("#pl-tags").value, rating: +$("#pl-rating").value } });
  Object.assign(p.scene, sc); toast("Cena salva");
  const card = $(`.card[data-id="${sc.id}"]`); if (card) card.outerHTML = cardHTML({ ...p.scene, source_title: p.scene.source_title });
}));

/* ------------------------------------------------------------ projects */
async function ensureProject() {
  if (state.project) return state.project;
  const list = await api("/api/projects");
  state.project = list.length ? await api(`/api/projects/${list[0].id}`) : await api("/api/projects", { json: { name: "Meu clipe" } });
  return state.project;
}
async function addItem(item) {
  const p = await ensureProject();
  state.project = await api(`/api/projects/${p.id}/items`, { json: item });
  toast(`Adicionado a "${state.project.name}" (${state.project.items.length} itens)`);
  if ($("#tab-edit").classList.contains("active")) renderProject();
}
const loadProjects = guard(async () => {
  await loadLibrary();
  const list = await api("/api/projects");
  if (!state.project && list.length) state.project = await api(`/api/projects/${list[0].id}`);
  $("#p-select").innerHTML = list.map((p) => `<option value="${p.id}">${esc(p.name)} (${p.item_count})</option>`).join("");
  if (state.project) { $("#p-select").value = state.project.id; state.project = await api(`/api/projects/${state.project.id}`); }
  renderProject();
});
$("#p-select").addEventListener("change", guard(async (e) => { state.project = await api(`/api/projects/${e.target.value}`); renderProject(); }));
$("#btn-new").addEventListener("click", guard(async () => {
  state.project = await api("/api/projects", { json: { name: $("#p-name").value || "Novo clipe" } }); loadProjects();
}));
$("#btn-del").addEventListener("click", guard(async () => {
  if (!state.project || !confirm(`Excluir "${state.project.name}"?`)) return;
  await api(`/api/projects/${state.project.id}`, { method: "DELETE" }); state.project = null; loadProjects();
}));

function renderProject() {
  const p = state.project, f = $("#p-settings");
  if (!p) { $("#items").innerHTML = "<li class='muted'>Crie um projeto ou adicione cenas pela aba Cenas.</li>"; return; }
  $("#p-name").value = p.name;
  const st = p.settings;
  f.mode.value = st.mode; f.track_id.value = p.track_id ?? "";
  f.music_start.value = st.music_start === "auto" ? "" : st.music_start;
  f.duration.value = st.duration ?? ""; f.pace.value = String(st.pace); f.fps.value = String(st.fps);
  f.reframe.value = st.reframe; f.subtitles.value = st.subtitles;
  f.custom_subs.value = (st.custom_subs || []).map((c) => `${c.start} | ${c.end} | ${c.text}`).join("\n");
  f.music_gain.value = st.music_gain; f.source_gain.value = st.source_gain;
  f.query.value = st.query || ""; f.tags.value = st.tags || ""; f.min_motion.value = st.min_motion; f.seed.value = st.seed;
  $$("input[name=aspect]", f).forEach((c) => (c.checked = st.aspects.includes(c.value)));
  $$(".auto-only", f).forEach((el) => (el.style.opacity = st.mode === "auto" ? 1 : 0.45));
  $("#items").innerHTML = p.items.map((it, i) => `<li draggable="true" data-i="${i}">
      <img src="${it.thumb_url || ""}" alt=""><span class="grow">${esc(it.source_title)}<br>
      <span class="mono muted">${fmt(it.start)} → ${fmt(it.end)} · ${(it.end - it.start).toFixed(2)}s</span></span>
      <button data-rm="${i}">remover</button></li>`).join("") || "<li class='muted'>Sem itens. No modo manual, adicione cenas ou trechos marcados.</li>";
}
function readSettings() {
  const f = $("#p-settings");
  const subs = f.custom_subs.value.split("\n").map((l) => l.split("|").map((x) => x.trim())).filter((a) => a.length >= 3)
    .map(([s, e, ...t]) => ({ start: +s, end: +e, text: t.join(" | ") }));
  return {
    mode: f.mode.value, music_start: f.music_start.value.trim() === "" ? "auto" : +f.music_start.value,
    duration: f.duration.value === "" ? null : +f.duration.value, pace: f.pace.value === "auto" ? "auto" : +f.pace.value,
    fps: f.fps.value, reframe: f.reframe.value, subtitles: f.subtitles.value, custom_subs: subs,
    music_gain: +f.music_gain.value, source_gain: +f.source_gain.value, query: f.query.value.trim(), tags: f.tags.value.trim(),
    min_motion: +f.min_motion.value, seed: +f.seed.value,
    aspects: $$("input[name=aspect]:checked", f).map((c) => c.value),
  };
}
async function saveProject() {
  const p = state.project, f = $("#p-settings");
  state.project = await api(`/api/projects/${p.id}`, { method: "PUT", json: {
    name: $("#p-name").value || p.name, track_id: f.track_id.value ? +f.track_id.value : null, settings: readSettings(),
    items: p.items.map((it) => ({ source_id: it.source_id, scene_id: it.scene_id, mark_id: it.mark_id, start: it.start, end: it.end })) } });
  renderProject();
}
$("#btn-save").addEventListener("click", guard(async () => { await saveProject(); toast("Projeto salvo"); }));
$("#p-settings").addEventListener("change", (e) => { if (e.target.name === "mode") $$(".auto-only").forEach((el) => (el.style.opacity = e.target.value === "auto" ? 1 : 0.45)); });
$("#items").addEventListener("click", guard(async (e) => {
  const b = e.target.closest("[data-rm]"); if (!b) return;
  state.project.items.splice(+b.dataset.rm, 1); await saveProject();
}));
let dragFrom = null;
$("#items").addEventListener("dragstart", (e) => { const li = e.target.closest("li"); dragFrom = +li.dataset.i; li.classList.add("drag"); });
$("#items").addEventListener("dragend", (e) => e.target.closest("li")?.classList.remove("drag"));
$("#items").addEventListener("dragover", (e) => { e.preventDefault(); $$("#items li").forEach((l) => l.classList.remove("over")); e.target.closest("li")?.classList.add("over"); });
$("#items").addEventListener("drop", guard(async (e) => {
  e.preventDefault(); const li = e.target.closest("li"); if (!li || dragFrom == null) return;
  const to = +li.dataset.i, items = state.project.items; const [m] = items.splice(dragFrom, 1); items.splice(to, 0, m);
  dragFrom = null; await saveProject();
}));

$("#btn-plan").addEventListener("click", guard(async () => {
  await saveProject();
  const plan = await api(`/api/projects/${state.project.id}/plan`);
  const track = plan.track_id ? await api(`/api/tracks/${plan.track_id}`) : null;
  drawPlan(plan, track);
  $("#plan-info").textContent = `${plan.clips.length} cortes · ${plan.duration.toFixed(3)}s · ${plan.total_frames} quadros @ ${plan.fps}` +
    (track ? ` · música a partir de ${plan.music_start.toFixed(2)}s (${track.tempo.toFixed(1)} BPM)` : "") +
    (plan.warnings?.length ? " · ⚠ " + plan.warnings.join("; ") : "");
}));
function drawPlan(plan, track) {
  const c = $("#plan-canvas"), dpr = devicePixelRatio || 1, W = c.clientWidth, H = 110;
  c.width = W * dpr; c.height = H * dpr; const g = c.getContext("2d"); g.scale(dpr, dpr); g.clearRect(0, 0, W, H);
  const x = (t) => (t / plan.duration) * W;
  if (track) {
    const hop = track.energy_hop, e0 = Math.floor(plan.music_start / hop), n = Math.ceil(plan.duration / hop);
    g.fillStyle = "#2b3242"; g.beginPath(); g.moveTo(0, H);
    for (let i = 0; i <= n; i++) g.lineTo(x(i * hop), H - (track.energy[e0 + i] ?? 0) * (H - 30));
    g.lineTo(W, H); g.fill();
    g.strokeStyle = "#475066"; g.lineWidth = 1;
    for (const b of track.beats) { const t = b - plan.music_start; if (t < 0 || t > plan.duration) continue; g.beginPath(); g.moveTo(x(t), H - 14); g.lineTo(x(t), H); g.stroke(); }
    g.strokeStyle = "#8a93a6";
    for (const b of track.downbeats) { const t = b - plan.music_start; if (t < 0 || t > plan.duration) continue; g.beginPath(); g.moveTo(x(t), H - 24); g.lineTo(x(t), H); g.stroke(); }
  }
  const colors = ["#ff4d6d", "#4dabf7", "#35c28a", "#f0b429", "#b197fc", "#ff922b"];
  plan.clips.forEach((cl, i) => {
    const [fn, fd] = plan.fps.split("/").map(Number); const d = cl.frames / (fn / (fd || 1));
    g.fillStyle = colors[cl.source_id % colors.length] + (i % 2 ? "cc" : "88");
    g.fillRect(x(cl.out_start), 4, Math.max(1, x(d) - 1), 22);
    if (cl.speed < 0.999) { g.fillStyle = "#fff"; g.fillText("slow", x(cl.out_start) + 3, 19); }
  });
  g.fillStyle = "#fff"; for (const t of plan.cuts) g.fillRect(x(t), 0, 1, 30);
}
$("#btn-render").addEventListener("click", guard(async () => {
  await saveProject();
  const r = await api(`/api/projects/${state.project.id}/render`, { json: { aspects: readSettings().aspects } });
  toast(`Render enfileirado: jobs ${r.job_ids.join(", ")}`); showTab("queue");
}));

/* ------------------------------------------------------------ queue */
async function loadQueue() {
  const [jobs, renders] = await Promise.all([api("/api/jobs?limit=60"), api("/api/renders")]);
  const active = jobs.filter((j) => j.status === "queued" || j.status === "running").length;
  $("#qbadge").textContent = active ? `(${active})` : "";
  if (!$("#tab-queue").classList.contains("active")) return active;
  $("#tbl-jobs tbody").innerHTML = jobs.map((j) => {
    const target = j.payload.project_id ? `projeto ${j.payload.project_id} ${j.payload.aspect}` : j.payload.source_id ? `vídeo ${j.payload.source_id}` :
      j.payload.track_id ? `música ${j.payload.track_id}` : `${j.payload.kind || ""} ${j.payload.owner_id || ""}`;
    return `<tr><td>${j.id}</td><td>${j.kind}</td><td>${esc(target)}</td>
      <td class="status-${j.status}" title="${esc(j.error || "")}">${j.status}${j.error ? " ⓘ" : ""}</td>
      <td><span class="bar-prog"><i style="width:${Math.round(j.progress * 100)}%"></i></span> <span class="muted">${esc(j.message)}</span></td>
      <td>${["queued", "running"].includes(j.status) ? `<button data-cancel="${j.id}">cancelar</button>` : j.result?.url ? `<a href="${j.result.url}" target="_blank">abrir</a>` : ""}</td></tr>`;
  }).join("");
  const have = new Set($$("#renders figure").map((f) => f.dataset.id));
  const want = renders.map((r) => String(r.id));
  if (want.join() !== [...have].join()) {
    $("#renders").innerHTML = renders.map((r) => `<figure data-id="${r.id}"><video controls preload="metadata" src="${r.url}"></video>
      <figcaption class="muted">#${r.id} · projeto ${r.project_id} · ${r.aspect} · ${r.duration?.toFixed(2)}s · <a href="${r.url}" download>baixar</a></figcaption></figure>`).join("");
  }
  return active;
}
$("#tbl-jobs").addEventListener("click", guard(async (e) => {
  const b = e.target.closest("[data-cancel]"); if (!b) return;
  await api(`/api/jobs/${b.dataset.cancel}/cancel`, { method: "POST" }); loadQueue();
}));

/* ------------------------------------------------------------ polling */
let lastActive = 0;
async function poll() {
  try {
    const active = await loadQueue();
    if (active !== lastActive && $("#tab-library").classList.contains("active")) await loadLibrary();
    lastActive = active;
  } catch (e) { console.warn(e); }
  setTimeout(poll, 2000);
}
guard(loadLibrary)(); poll();
