// Настройка панелей (как в macOS): полоса под панелью инструментов, в которой кнопки перетаскиваются
// на панель инструментов и на панель быстрого доступа (над списком файлов). Перетаскивание сделано на pointer-событиях:
// системное drag-and-drop в окне с приёмом файлов (Tauri) недоступно.
S.tbEdit = false;

const isPlaced = (kind) => ["toolbar", "quick"].some((b) => getLayout(b).some((x) => x.kind === kind));
function tbCommit() { saveCfg(); renderTop(); renderQuickbar(); updateBars(); if (S.tbEdit) renderTbEditor(); }

function openToolbarEditor() {
  if (S.tbEdit) return;
  S.tbEdit = true; document.body.classList.add("tbedit");
  const strip = el("div", { id: "tbeditor" }); $("#topbar").after(strip);
  renderTbEditor();
}
function closeToolbarEditor() {
  S.tbEdit = false; document.body.classList.remove("tbedit");
  const strip = $("#tbeditor"); if (strip) strip.remove();
}
function chipFor(kind) {
  const k = TB_KINDS[kind];
  return el("div", { class: "tbchip", "data-kind": kind }, k.icon ? el("span", { class: "gl", html: icon(k.icon) }) : null, el("span", {}, t(k.title)));
}
function renderTbEditor() {
  const strip = $("#tbeditor"); if (!strip) return;
  const kinds = Object.keys(TB_KINDS).filter((k) => TB_KINDS[k].spacer || !isPlaced(k));
  const pal = el("div", { class: "tbpalette" }, kinds.map(chipFor));
  pal.addEventListener("pointerdown", (e) => { const c = e.target.closest(".tbchip"); if (c) tbDrag(e, { kind: c.dataset.kind }); });
  const pos = el("div", { class: "tbrow" }, el("b", {}, t("tbLabelPosition")),
    ["left", "right", "bottom"].map((p) => el("label", { class: "chk" }, el("input", { type: "radio", name: "lp", checked: CFG.labelPosition === p, onchange: () => { CFG.labelPosition = p; saveCfg(); applyLabelPos(); } }), t({ left: "labelLeft", right: "labelRight", bottom: "labelBottom" }[p]))));
  const setAll = (v) => { for (const b of ["toolbar", "quick"]) getLayout(b).forEach((x) => { if (!TB_KINDS[x.kind].spacer && x.kind !== "search") x.label = v; }); tbCommit(); };
  const side = el("div", { class: "tbside" }, pos,
    el("div", { class: "tbrow" }, el("button", { class: "btn", onclick: () => setAll(true) }, t("labelsShowAll")), el("button", { class: "btn", onclick: () => setAll(false) }, t("labelsHideAll"))),
    el("div", { class: "tbrow" },
      el("button", { class: "btn", onclick: () => { CFG.toolbarLayout = null; CFG.quickLayout = null; CFG.labelPosition = "bottom"; tbCommit(); } }, t("tbReset")),
      el("button", { class: "btn primary", onclick: closeToolbarEditor }, t("done"))));
  strip.replaceChildren(el("div", { class: "tbhead" }, el("b", {}, t("toolbarEditorTitle")), el("span", { class: "hint" }, t("tbEditorHint"))), el("div", { class: "tbbody" }, pal, side));
}

// Перетаскивание: из области кнопок на панель, внутри панели и обратно в область (убрать)
function tbDrag(e, src) {
  if (e.button !== 0) return; e.preventDefault();
  const sx = e.clientX, sy = e.clientY; let moving = false, ghost = null, ins = null, target = null;
  const clean = () => { $$(".tbtarget").forEach((x) => x.classList.remove("tbtarget")); $$("[data-eid].dragging").forEach((x) => x.classList.remove("dragging")); if (ghost) ghost.remove(); if (ins) ins.remove(); };
  const move = (ev) => {
    if (!moving) {
      if (Math.hypot(ev.clientX - sx, ev.clientY - sy) < 5) return;
      moving = true; ghost = el("div", { class: "ghost" }, t(TB_KINDS[src.kind].title)); ins = el("div", { class: "tbins" }); document.body.append(ghost, ins);
      if (src.id) { const n = document.querySelector(`[data-eid="${src.id}"]`); if (n) n.classList.add("dragging"); }
    }
    ghost.style.left = ev.clientX + 12 + "px"; ghost.style.top = ev.clientY + 8 + "px";
    $$(".tbtarget").forEach((x) => x.classList.remove("tbtarget")); ins.style.display = "none"; target = null;
    const under = document.elementFromPoint(ev.clientX, ev.clientY), barEl = under && under.closest("#topbar,#quickbar"), pal = under && under.closest(".tbpalette");
    if (barEl) {
      const bar = barEl.id === "topbar" ? "toolbar" : "quick", kids = [...barEl.querySelectorAll("[data-eid]")].filter((x) => x.dataset.eid !== src.id);
      let idx = kids.length; for (let i = 0; i < kids.length; i++) { const r = kids[i].getBoundingClientRect(); if (ev.clientX < r.left + r.width / 2) { idx = i; break; } }
      target = { bar, idx, kids }; barEl.classList.add("tbtarget");
      const ref = kids[Math.min(idx, kids.length - 1)], bb = barEl.getBoundingClientRect();
      ins.style.display = "block";
      if (ref) { const r = ref.getBoundingClientRect(); ins.style.left = (idx < kids.length ? r.left - 3 : r.right + 3) + "px"; ins.style.top = bb.top + 8 + "px"; ins.style.height = bb.height - 16 + "px"; }
      else { ins.style.left = bb.left + 60 + "px"; ins.style.top = bb.top + 8 + "px"; ins.style.height = bb.height - 16 + "px"; }
    } else if (pal) { target = { palette: true }; pal.classList.add("tbtarget"); }
  };
  const up = () => {
    document.removeEventListener("pointermove", move); document.removeEventListener("pointerup", up);
    const t0 = target, did = moving; clean();
    if (!did || !t0) return;
    let entry = null;
    if (src.id) for (const b of ["toolbar", "quick"]) { const L = getLayout(b), i = L.findIndex((x) => x.id === src.id); if (i >= 0) { entry = L.splice(i, 1)[0]; break; } }
    if (!t0.palette) {
      const L = getLayout(t0.bar), ref = t0.kids[t0.idx]; let li = ref ? L.findIndex((x) => x.id === ref.dataset.eid) : L.length; if (li < 0) li = L.length;
      L.splice(li, 0, entry || { id: uid(), kind: src.kind, label: !TB_KINDS[src.kind].spacer && src.kind !== "search" });
    }
    tbCommit();
  };
  document.addEventListener("pointermove", move); document.addEventListener("pointerup", up);
}
// В режиме настройки кнопки на панелях можно двигать; вне режима они работают как обычно
for (const id of ["topbar", "quickbar"]) {
  $("#" + id).addEventListener("pointerdown", (e) => {
    if (!S.tbEdit) return; const n = e.target.closest("[data-eid]"); if (!n) return;
    const ent = ["toolbar", "quick"].flatMap(getLayout).find((x) => x.id === n.dataset.eid); if (ent) tbDrag(e, { kind: ent.kind, id: ent.id });
  });
  $("#" + id).addEventListener("contextmenu", (e) => {
    e.preventDefault(); const n = e.target.closest("[data-eid]"); const ent = n && ["toolbar", "quick"].flatMap(getLayout).find((x) => x.id === n.dataset.eid);
    const items = [];
    if (ent && !TB_KINDS[ent.kind].spacer && ent.kind !== "search") items.push({ label: t(ent.label ? "hideLabel" : "showLabel"), fn: () => { ent.label = !ent.label; tbCommit(); } });
    if (ent) items.push({ label: t("removeFromBar"), fn: () => { for (const b of ["toolbar", "quick"]) { const L = getLayout(b), i = L.findIndex((x) => x.id === ent.id); if (i >= 0) L.splice(i, 1); } tbCommit(); } });
    if (items.length) items.push({ sep: true });
    items.push({ label: t("customize"), fn: openToolbarEditor }); showMenu(e.clientX, e.clientY, items);
  });
}
document.addEventListener("keydown", (e) => { if (S.tbEdit && e.key === "Escape" && !$(".ov,.cpop,.hpop,.lpop,#ed")) closeToolbarEditor(); });
