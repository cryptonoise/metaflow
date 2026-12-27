// Проверка орфографии ключевых слов (как в macOS): английский словарь Hunspell (en_US) работает внутри программы,
// неправильные слова подчёркиваются волнистой линией выбранного цвета.
// Слово с маленькой буквы не считается ошибкой, если с большой оно написано верно (christmas, paris).
// Аббревиатуры, слова с цифрами и не латинские слова не проверяются.
var MFSpell = (() => {
  let sp = null, loading = null; const cache = new Map();
  // Частые термины стоковой тематики, которых нет в общем словаре
  const EXTRA = ["cybersecurity", "smartphone", "smartphones", "online", "offline", "timelapse", "bokeh", "selfie", "wifi", "ecommerce", "blockchain", "cryptocurrency", "startup", "startups", "livestream",
    "podcast", "hashtag", "emoji", "vlog", "infographic", "mockup", "workflow", "workflows", "drone", "drones", "footage", "webcam", "username", "login", "popup", "backend", "frontend", "devops", "fintech", "biotech"];
  function load() {
    if (sp) return Promise.resolve(sp);
    if (!loading) loading = (async () => {
      try {
        const [aff, dic] = await Promise.all(["vendor/en_US.aff", "vendor/en_US.dic"].map((u) => fetch(u).then((r) => { if (!r.ok) throw new Error(u); return r.text(); })));
        const s = window.nspell(aff, dic); for (const w of EXTRA) s.add(w);
        sp = s; cache.clear(); if (typeof S !== "undefined") S.items.forEach((i) => patchCard(i));
      } catch (e) { loading = null; console.warn("spell dictionary:", e); }
      return sp;
    })();
    return loading;
  }
  function bad(word) {
    if (!sp || !CFG.spellCheck) return false;
    if (cache.has(word)) return cache.get(word);
    const w = word.replace(/’/g, "'"); let r = false;
    if (w.length >= 2 && /^[A-Za-z][A-Za-z']*$/.test(w) && w !== w.toUpperCase()) {
      let ok = sp.correct(w);
      if (!ok && w === w.toLowerCase()) ok = sp.correct(w[0].toUpperCase() + w.slice(1));
      r = !ok;
    }
    cache.set(word, r); return r;
  }
  return { load, bad };
})();
if (CFG.spellCheck) MFSpell.load();
