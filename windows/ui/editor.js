// Редактор файла на всё окно (как в macOS): большое превью, поля, сведения о файле и все метаданные.
// Это не отдельное окно, а слой поверх программы. Стрелки ← → листают файлы (пока курсор не в поле),
// «Сохранить» (Ctrl+Enter) записывает изменённые файлы, «Назад» (Esc) возвращает значения как до входа.
Object.assign(TABLE, {
  zoomIn: ["Увеличить", "Zoom in"], zoomOut: ["Уменьшить", "Zoom out"], zoomFit: ["По размеру окна", "Fit to window"], zoomActual: ["Реальный размер (1:1)", "Actual size (1:1)"],
  kindVideo: ["Видео", "Video"],
  kindPhoto: ["Фото", "Photo"],
  editorCounter: ["%d из %d", "%d of %d"],
  tipPrev: ["Предыдущий файл (←)", "Previous file (←)"],
  tipNext: ["Следующий файл (→)", "Next file (→)"],
  tipEditorSave: ["Сохранить изменения в файлы и закрыть редактор (Ctrl+Enter)", "Save changes to the files and close the editor (Ctrl+Enter)"],
  back: ["Назад", "Back"],
  tipBack: ["Вернуться в основное окно без сохранения изменений, сделанных в редакторе (Esc)", "Return to the main window without saving the changes made in the editor (Esc)"],
  tabFields: ["Редактор полей", "Fields"],
  tabInfo: ["Сведения о файле", "File info"],
  ctxAllMeta: ["Показать все метаданные", "Show All Metadata"],
  infoPath: ["Путь", "Path"],
  infoSize: ["Размер", "Size"],
  infoCreated: ["Создан", "Created"],
  infoModified: ["Изменён", "Modified"],
  infoDuration: ["Длительность", "Duration"],
  infoVideoCodec: ["Видеокодек", "Video codec"],
  infoAudioCodec: ["Аудиокодек", "Audio codec"],
  infoResolution: ["Разрешение", "Resolution"],
  infoFrameRate: ["Фреймрейт", "Frame rate"],
  mdFieldName: ["Поле", "Field"],
  mdValue: ["Параметр", "Value"],
  ctxEdit: ["Редактировать", "Edit"],
});

var ED = { active: false, items: [], idx: 0, snaps: new Map(), touched: [], tab: 0, root: null, cache: new Map() };
const edItem = () => (ED.active ? ED.items[ED.idx] : null);

function edVisit(it) {
  if (!ED.snaps.has(it.id)) { ED.snaps.set(it.id, { title: it.values.title, description: it.values.description, keywords: [...it.values.keywords] }); ED.touched.push(it); }
}
function openEditor(it) {
  const items = visibleItems(), idx = items.findIndex((x) => x.id === it.id); if (idx < 0 || ED.active) return;
  if (document.activeElement && document.activeElement.blur) document.activeElement.blur();
  Object.assign(ED, { active: true, items, idx, snaps: new Map(), touched: [], tab: 0, cache: new Map() });
  stopPlayer(it);
  ED.root = el("div", { id: "editor" }); document.body.append(ED.root);
  bindCardEvents(ED.root);
  edVisit(it); renderEditor();
}
function edStep(delta) {
  const n = ED.items.length; if (!n) return;
  if (document.activeElement && document.activeElement.blur) document.activeElement.blur();
  stopPlayer(edItem());
  ED.idx = ((ED.idx + delta) % n + n) % n;
  edVisit(edItem()); renderEditor();
}
function closeEditor() {
  if (!ED.active) return;
  stopPlayer(edItem());
  for (const x of ED.touched) x.edEl = null;
  if (ED.root) ED.root.remove();
  const touched = ED.touched; Object.assign(ED, { active: false, items: [], snaps: new Map(), touched: [], root: null, cache: new Map() });
  touched.forEach((x) => patchCard(x, false, true)); updateBars();
}
// «Назад»: значения всех открывавшихся файлов возвращаются как были при входе в редактор
function editorBack() {
  const ids = new Set();
  for (const x of ED.touched) { const sn = ED.snaps.get(x.id); if (sn) { x.values = { title: sn.title, description: sn.description, keywords: [...sn.keywords] }; x.error = null; ids.add(x.id); } }
  S.undo = S.undo.filter((e) => !e.recs.some((r) => ids.has(r.it.id))); S.redo = S.redo.filter((e) => !e.recs.some((r) => ids.has(r.it.id)));
  closeEditor();
}
async function editorSave() {
  const dirty = ED.touched.filter(isModified);
  const over = dirty.filter(overLimit);
  if (over.length && !(await confirmOver(over))) return;
  closeEditor();
  if (!dirty.length) return;
  const { ok, bad } = await writeItems(dirty, effCopyright());
  flash(bad ? t("saveFailed", bad) : t("saved", ok)); updateBars();
}
function refreshEditorBadge() {
  if (!ED || !ED.active || !ED.root) return;
  const b = $(".edsave .badge", ED.root), n = ED.touched.filter(isModified).length;
  if (b) { b.textContent = String(n); b.style.display = n ? "" : "none"; }
}

// Фото: открывается по размеру окна; колесо мыши и кнопки «−», «+», «По размеру», «1:1» меняют масштаб, перетаскивание сдвигает,
// двойной клик переключает «по размеру» и увеличение
function zoomable(host, src) {
  const img = el("img", { src, draggable: "false", class: "edimg" });
  let s = 1, x = 0, y = 0, pan = null, maxS = 8;
  const label = el("button", { class: "zv", title: t("zoomFit") }, "100%");
  const apply = () => {
    img.style.transform = `translate(${x}px,${y}px) scale(${s})`; img.style.cursor = s > 1 ? "grab" : "zoom-in";
    label.textContent = Math.round(s * 100) + "%";
  };
  const setScale = (ns, cx = 0, cy = 0) => {   // масштаб вокруг точки (cx, cy) относительно центра окна просмотра
    ns = clampN(ns, 1, maxS); x = cx - ((cx - x) * ns) / s; y = cy - ((cy - y) * ns) / s; s = ns;
    if (s === 1) { x = 0; y = 0; } apply();
  };
  const fit = () => setScale(1);
  const actual = () => {   // 1:1 — один пиксель фото на один пиксель экрана
    const r = host.getBoundingClientRect(), nw = img.naturalWidth || 1, nh = img.naturalHeight || 1;
    const shown = Math.min(r.width / nw, r.height / nh); if (shown > 0) { maxS = Math.max(8, 4 / shown); setScale(1 / shown); }
  };
  const btn = (txt, tip, fn) => el("button", { title: tip, onclick: (e) => { e.stopPropagation(); fn(); } }, txt);
  label.onclick = (e) => { e.stopPropagation(); fit(); };
  const ctl = el("div", { class: "zctl" }, btn("−", t("zoomOut"), () => setScale(s / 1.25)), label, btn("+", t("zoomIn"), () => setScale(s * 1.25)), el("i"), btn("1:1", t("zoomActual"), actual), btn("⤢", t("zoomFit"), fit));
  ctl.addEventListener("pointerdown", (e) => e.stopPropagation()); ctl.addEventListener("dblclick", (e) => e.stopPropagation());
  host.append(img, ctl);
  host.addEventListener("wheel", (e) => {
    e.preventDefault(); const r = host.getBoundingClientRect();
    setScale(s * (e.deltaY < 0 ? 1.15 : 1 / 1.15), e.clientX - r.left - r.width / 2, e.clientY - r.top - r.height / 2);
  }, { passive: false });
  host.addEventListener("pointerdown", (e) => { if (s > 1) { capture(host, e); pan = { px: e.clientX, py: e.clientY, x, y }; } });
  host.addEventListener("pointermove", (e) => { if (pan) { x = pan.x + e.clientX - pan.px; y = pan.y + e.clientY - pan.py; apply(); } });
  host.addEventListener("pointerup", () => { pan = null; });
  host.addEventListener("dblclick", (e) => { if (s > 1) fit(); else { const r = host.getBoundingClientRect(); setScale(2.5, e.clientX - r.left - r.width / 2, e.clientY - r.top - r.height / 2); } });
  apply();
}

// Таблица «Поле / Параметр»: границу столбца можно сдвинуть, положение запоминается
function edMetaTable(rows, help) {
  let nameW = clampN(+localStorage.getItem("mf.metaNameW") || 0, 70, 520) || Math.min(340, Math.max(80, ...rows.map((r) => r.name.length * 7 + 14)));
  const box = el("div", { class: "edmeta" }), apply = () => box.style.setProperty("--nw", nameW + "px");
  const rz = el("span", { class: "mrz", title: "↔" });
  rz.addEventListener("pointerdown", (e) => {
    e.preventDefault(); capture(rz, e); const x0 = e.clientX, w0 = nameW;
    const move = (ev) => { nameW = clampN(w0 + ev.clientX - x0, 70, 520); apply(); };
    const up = () => { rz.removeEventListener("pointermove", move); rz.removeEventListener("pointerup", up); localStorage.setItem("mf.metaNameW", String(Math.round(nameW))); };
    rz.addEventListener("pointermove", move); rz.addEventListener("pointerup", up);
  });
  box.append(el("div", { class: "mdrow mdhead" }, help ? el("span", { class: "hq" }) : null, el("span", { class: "mn" }, t("mdFieldName"), rz), el("span", { class: "mv" }, t("mdValue"))));
  const body = el("div", { class: "edmbody" });
  rows.forEach((r, i) => body.append(el("div", { class: "mdrow" + (i % 2 ? " alt" : "") },
    help ? el("button", { class: "hq", title: "?", onclick: (e) => metaHelp(e.currentTarget, r) }, "?") : null,
    el("span", { class: "mn" }, r.name), el("span", { class: "mv" }, r.value))));
  box.append(body); apply(); return box;
}
function edInfoRows(it, rows) {
  const pick = (...names) => { for (const n of names) { const r = rows.find((x) => x.name === n); if (r && r.value) return r.value; } return null; };
  const out = [[t("infoPath"), it.path]], add = (k, v) => { if (v) out.push([t(k), v]); };
  add("infoSize", pick("FileSize")); add("infoCreated", pick("FileCreateDate")); add("infoModified", pick("FileModifyDate"));
  if (it.kind === "video") { add("infoDuration", pick("Duration")); add("infoVideoCodec", pick("CompressorID", "VideoCodec", "CompressorName")); add("infoAudioCodec", pick("AudioFormat", "AudioCodec")); }
  add("infoResolution", pick("ImageSize")); if (it.kind === "video") add("infoFrameRate", pick("VideoFrameRate"));
  return out.map(([name, value]) => ({ group: "File", name, value }));
}

function renderEditor() {
  const it = edItem(), n = ED.items.length; if (!it) return;
  const top = el("div", { class: "edtop" },
    el("span", { class: "edkind", title: it.kind === "video" ? t("kindVideo") : t("kindPhoto"), html: icon(it.kind === "video" ? "film" : "photo") }),
    el("span", { class: "edname", title: it.path }, it.name),
    el("span", { class: "edcount" }, t("editorCounter", ED.idx + 1, n)), el("span", { class: "grow" }),
    el("span", { class: "ednav" }, el("button", { title: t("tipPrev"), html: icon("chevL"), onclick: () => edStep(-1) }), el("i"), el("button", { title: t("tipNext"), html: icon("chevR"), onclick: () => edStep(1) })),
    el("button", { class: "btn primary edsave", title: t("tipEditorSave"), onclick: editorSave }, el("span", {}, t("save")), el("span", { class: "badge" }, "0")),
    el("button", { class: "btn edback", title: t("tipBack"), onclick: editorBack }, el("span", { html: icon("back") }), el("span", {}, t("back"))));

  const prev = el("div", { class: "edprev" }), src = convertFileSrc(it.path);
  if (it.kind === "video") {
    const host = el("div", { class: "edvid" }), v = el("video", { src: it.proxy ? convertFileSrc(it.proxy) : src, preload: "auto" }); host.append(v, el("span", { class: "play" }, "▶")); prev.append(host);
    v.addEventListener("error", () => { stopPlayer(it); if (!it.proxy && !it.converting) prepareProxy(it, host, v, true); });
    host.addEventListener("click", (e) => {
      if (e.target.closest(".vbar")) return;
      if (!it.player) startPlayer(it, host); else if (it.player.v.paused) { const pr = it.player.v.play(); if (pr && pr.catch) pr.catch(() => {}); } else it.player.v.pause();
    });
  } else zoomable(prev, src);

  const strip = el("div", { class: "edstrip" }, [["edit", "tabFields"], ["info", "tabInfo"], ["listrect", "ctxAllMeta"]].map(([ic, tip], i) =>
    el("button", { class: ED.tab === i ? "on" : "", title: t(tip), html: icon(ic), onclick: () => { ED.tab = i; renderEditor(); } })));
  const content = el("div", { class: "edcontent" });
  const bottom = el("div", { class: "edbottom" }, strip, content); if (CFG.editorHeight) bottom.style.height = CFG.editorHeight + "px";

  const div = el("div", { class: "eddiv", title: "↕" }, el("span", {}, "↕"));
  let sy = null;
  div.addEventListener("pointerdown", (e) => { capture(div, e); sy = { y: e.clientY, h: CFG.editorHeight || bottom.offsetHeight }; });
  div.addEventListener("pointermove", (e) => { if (!sy) return; CFG.editorHeight = clampN(sy.h - (e.clientY - sy.y), 160, 520); bottom.style.height = CFG.editorHeight + "px"; });
  div.addEventListener("pointerup", () => { if (sy) { sy = null; saveCfg(); } });
  div.addEventListener("dblclick", () => { CFG.editorHeight = 0; bottom.style.height = ""; saveCfg(); });

  if (ED.tab === 0) {
    const c = el("div", { class: "card edcard", "data-id": it.id }, buildFields(it)); it.edEl = c; content.append(c); patchCard(it, true, true);
  } else {
    it.edEl = null; content.append(el("div", { class: "hint" }, t("mdLoading")));
    const show = (rows) => { if (edItem() !== it || ED.tab === 0) return; content.replaceChildren(edMetaTable(ED.tab === 1 ? edInfoRows(it, rows) : rows, ED.tab === 2)); };
    const cached = ED.cache.get(it.id);
    if (cached) show(cached); else readAllMeta(it.path).then((rows) => { ED.cache.set(it.id, rows); show(rows); }).catch((e) => { content.replaceChildren(el("div", { class: "hint" }, String(e))); });
  }
  ED.root.replaceChildren(top, prev, div, bottom); refreshEditorBadge();
}

// Клавиши редактора: Esc — назад, Ctrl+Enter / Ctrl+S — сохранить, Ctrl+← → и просто ← → (вне поля ввода) — листать
document.addEventListener("keydown", (e) => {
  if (!ED.active) return;
  const tag = e.target.tagName, typing = tag === "INPUT" || tag === "TEXTAREA" || tag === "CANVAS" || e.target.isContentEditable, mod = e.ctrlKey || e.metaKey;
  const stop = () => { e.preventDefault(); e.stopImmediatePropagation(); };
  if (e.key === "Escape") { if ($(".ov,.cpop,.hpop,.lpop")) return; stop(); editorBack(); }
  else if (mod && (e.key === "Enter" || e.key.toLowerCase() === "s")) { stop(); editorSave(); }
  else if (mod && (e.key === "ArrowLeft" || e.key === "ArrowRight")) { stop(); edStep(e.key === "ArrowLeft" ? -1 : 1); }
  else if (!typing && !mod && !e.altKey && !e.shiftKey && (e.key === "ArrowLeft" || e.key === "ArrowRight")) { stop(); edStep(e.key === "ArrowLeft" ? -1 : 1); }
}, true);
