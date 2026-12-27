// Вкладка настроек «Контекстное меню» (как в macOS): макет меню карточки, пункты и плитки группы «Копировать»
// переставляются перетаскиванием; чего нет в меню — лежит в лотке внизу; брошенное в лоток убирается из меню.
const MENU_ICONS = { title: "textT", description: "alignleft", keywords: "tag", name: "doc" };
const menuName = (id) => t({ edit: "ctxEdit", copyAll: "ctxCopy", pasteAll: "ctxPaste", group: "copyGroup", labels: "labelsMenuName", meta: "ctxAllMeta", finder: "showInExplorer", remove: "removeFromListMenu", sep: "separatorName", title: "title", description: "description", keywords: "keywords", name: "fileName" }[id] || id);

function menuTab() {
  const root = el("div", { class: "set cmtab" });
  const getItems = () => menuList(CFG.cardMenuItems), getTiles = () => menuList(CFG.cardMenuTiles);
  const setItems = (a) => { CFG.cardMenuItems = a.join(","); saveCfg(); draw(); }, setTiles = (a) => { CFG.cardMenuTiles = a.join(","); saveCfg(); draw(); };

  // Перетаскивание: from — {kind:"i"|"t", index} из меню или {kind:"pi"|"pt", id} из лотка
  function drag(e, from, text) {
    if (e.button !== 0) return; e.preventDefault();
    const sx = e.clientX, sy = e.clientY; let moving = false, ghost = null, ins = null, target = null;
    const clean = () => { $$(".cmtarget").forEach((x) => x.classList.remove("cmtarget")); if (ghost) ghost.remove(); if (ins) ins.remove(); };
    const place = (node, x, y, w, h) => { ins.style.cssText = `display:block;left:${x}px;top:${y}px;width:${w}px;height:${h}px`; };
    const move = (ev) => {
      if (!moving) { if (Math.hypot(ev.clientX - sx, ev.clientY - sy) < 5) return; moving = true; ghost = el("div", { class: "ghost" }, text); ins = el("div", { class: "tbins" }); document.body.append(ghost, ins); }
      ghost.style.left = ev.clientX + 12 + "px"; ghost.style.top = ev.clientY + 8 + "px";
      $$(".cmtarget").forEach((x) => x.classList.remove("cmtarget")); ins.style.display = "none"; target = null;
      const under = document.elementFromPoint(ev.clientX, ev.clientY); if (!under) return;
      const tray = under.closest(".cmtray");
      if (tray) { target = { tray: true }; tray.classList.add("cmtarget"); return; }
      const tile = (from.kind === "t" || from.kind === "pt") && under.closest(".cmtiles");
      if (tile) {
        const cells = [...tile.querySelectorAll("[data-t]")]; let idx = cells.length;
        for (let i = 0; i < cells.length; i++) { const r = cells[i].getBoundingClientRect(); if (ev.clientY < r.bottom && ev.clientX < r.left + r.width / 2) { idx = i; break; } if (ev.clientY < r.top) { idx = i; break; } }
        target = { tiles: true, idx }; const ref = cells[Math.min(idx, cells.length - 1)];
        if (ref) { const r = ref.getBoundingClientRect(); place(ins, idx < cells.length ? r.left - 2 : r.right + 1, r.top, 3, r.height); } return;
      }
      const prev = (from.kind === "i" || from.kind === "pi") && under.closest(".cmprev");
      if (prev) {
        const rows = [...prev.querySelectorAll(":scope > [data-i]")]; let idx = rows.length;
        for (let i = 0; i < rows.length; i++) { const r = rows[i].getBoundingClientRect(); if (ev.clientY < r.top + r.height / 2) { idx = i; break; } }
        target = { items: true, idx }; const ref = rows[Math.min(idx, rows.length - 1)], pb = prev.getBoundingClientRect();
        if (ref) { const r = ref.getBoundingClientRect(); place(ins, pb.left + 8, (idx < rows.length ? r.top : r.bottom) - 1, pb.width - 16, 3); }
      }
    };
    const up = () => {
      document.removeEventListener("pointermove", move); document.removeEventListener("pointerup", up);
      const tg = target, did = moving; clean(); if (!did || !tg) return;
      if (from.kind === "i" || from.kind === "pi") {
        const ids = getItems();
        if (from.kind === "i") { const [id] = ids.splice(from.index, 1); if (tg.items) { let to = tg.idx; if (from.index < to) to--; ids.splice(Math.min(to, ids.length), 0, id); } else if (!tg.tray) return; }
        else if (tg.items) { if (from.id !== "sep" && ids.includes(from.id)) return; ids.splice(Math.min(tg.idx, ids.length), 0, from.id); } else return;
        setItems(ids);
      } else {
        const ids = getTiles();
        if (from.kind === "t") { const [id] = ids.splice(from.index, 1); if (tg.tiles) { let to = tg.idx; if (from.index < to) to--; ids.splice(Math.min(to, ids.length), 0, id); } else if (!tg.tray) return; }
        else if (tg.tiles) { if (ids.includes(from.id)) return; ids.splice(Math.min(tg.idx, ids.length), 0, from.id); } else return;
        setTiles(ids);
      }
    };
    document.addEventListener("pointermove", move); document.addEventListener("pointerup", up);
  }

  function draw() {
    const items = getItems(), tiles = getTiles();
    const prev = el("div", { class: "cmprev" });
    items.forEach((id, i) => {
      let row;
      if (id === "sep") row = el("div", { class: "cmrow cmsep" }, el("hr"));
      else if (id === "group") {
        const grid = el("div", { class: "cmtiles" }); if (!tiles.length) grid.append(el("div", { class: "hint" }, t("menuDropHere")));
        tiles.forEach((tid, k) => { const c = el("div", { class: "cmtile", "data-t": k }, el("span", { class: "gl", html: icon(MENU_ICONS[tid]) }), el("span", {}, menuName(tid))); c.addEventListener("pointerdown", (e) => { e.stopPropagation(); drag(e, { kind: "t", index: k }, menuName(tid)); }); grid.append(c); });
        row = el("div", { class: "cmrow" }, el("div", { class: "mcap" }, t("copyGroup")), grid);
      } else if (id === "labels") row = el("div", { class: "cmrow cmdots" }, LABEL_COLORS.map((c) => el("i", { style: `background:${c}` })));
      else row = el("div", { class: "cmrow" }, menuName(id));
      row.dataset.i = i; row.addEventListener("pointerdown", (e) => drag(e, { kind: "i", index: i }, menuName(id))); prev.append(row);
    });
    prev.append(el("div", { class: "cmend" }));
    const chip = (text, kind, id) => { const c = el("div", { class: "tbchip" }, el("span", {}, text)); c.addEventListener("pointerdown", (e) => drag(e, { kind, id }, text)); return c; };
    const tray = el("div", { class: "cmtray" }, el("div", { class: "hint" }, t("trayHint")),
      el("div", { class: "cmchips" }, chip(menuName("sep"), "pi", "sep"),
        MENU_ITEMS.filter((id) => !items.includes(id)).map((id) => chip(menuName(id), "pi", id)),
        MENU_TILES.filter((id) => !tiles.includes(id)).map((id) => chip(menuName(id), "pt", id))));
    root.replaceChildren(el("div", { class: "hint" }, t("menuDragHint")), prev, tray,
      el("div", { class: "rowend" }, el("button", { class: "btn", onclick: () => { CFG.cardMenuItems = DEFAULTS.cardMenuItems; CFG.cardMenuTiles = DEFAULTS.cardMenuTiles; saveCfg(); draw(); } }, t("tbReset"))));
  }
  draw(); return root;
}
