// Проверка орфографии ключевых слов (как в macOS): словари Hunspell внутри программы — английский (en_US) и русский (ru_RU),
// слово проверяется на том языке, на каком написано. Неправильные слова подчёркиваются волнистой линией выбранного цвета.
// Слово с маленькой буквы не считается ошибкой, если с большой оно написано верно (christmas, paris, москва).
// Слова короче трёх букв, аббревиатуры, слова с цифрами и смесь алфавитов не проверяются.
// Русский словарь большой (3,5 МБ) и загружается только когда встречается русское слово.
var MFSpell = (() => {
  const dicts = {}, loading = {}, cache = new Map();
  // Частые термины стоковой тематики, которых нет в общем словаре
  const EXTRA = { en: ["cybersecurity", "smartphone", "smartphones", "online", "offline", "timelapse", "bokeh", "selfie", "wifi", "ecommerce", "blockchain", "cryptocurrency", "startup", "startups", "livestream",
    "podcast", "hashtag", "emoji", "vlog", "infographic", "mockup", "workflow", "workflows", "drone", "drones", "footage", "webcam", "username", "login", "popup", "backend", "frontend", "devops", "fintech", "biotech"], ru: [] };
  const FILES = { en: "en_US", ru: "ru_RU" };
  function load(lang) {
    lang = lang || "en";
    if (dicts[lang]) return Promise.resolve(dicts[lang]);
    if (!loading[lang]) loading[lang] = (async () => {
      try {
        const [aff, dic] = await Promise.all([".aff", ".dic"].map((e) => fetch("vendor/" + FILES[lang] + e).then((r) => { if (!r.ok) throw new Error(FILES[lang] + e); return r.text(); })));
        const s = window.nspell(aff, dic); for (const w of EXTRA[lang]) s.add(w);
        dicts[lang] = s; cache.clear(); if (typeof S !== "undefined") S.items.forEach((i) => patchCard(i));
      } catch (e) { loading[lang] = null; console.warn("spell dictionary " + lang + ":", e); }
      return dicts[lang] || null;
    })();
    return loading[lang];
  }
  function bad(word) {
    if (!CFG.spellCheck) return false;
    if (cache.has(word)) return cache.get(word);
    const w = word.replace(/’/g, "'");
    const lang = /^[A-Za-z][A-Za-z']*$/.test(w) ? "en" : /^[А-Яа-яЁё]+$/.test(w) ? "ru" : null;
    if (!lang || w.length < 3 || w === w.toUpperCase()) { cache.set(word, false); return false; }
    const sp = dicts[lang];
    if (!sp) { load(lang); return false; }   // словарь ещё грузится: после загрузки карточки перерисуются
    let ok = sp.correct(w);
    if (!ok && w === w.toLowerCase()) ok = sp.correct(w[0].toUpperCase() + w.slice(1));
    cache.set(word, !ok); return !ok;
  }
  return { load, bad };
})();
if (CFG.spellCheck) MFSpell.load("en");
