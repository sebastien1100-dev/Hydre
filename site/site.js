// Hydre : page de présentation. Français par défaut, anglais pour les navigateurs non français (bouton FR · EN,
// choix gardé) ; version et lien de téléchargement lus dans la dernière publication GitHub (sinon : page des
// publications).
(function () {
  "use strict";
  var EN = {
    nav_modules: "Modules", nav_install: "Install", nav_notes: "What's new",
    hero_title: "All your characters, in one place.",
    hero_lead: "An addon for WoW Forever: one account, many characters, like a hydra has many heads on a single body. Free, in English and French.",
    download: "Download the PC client", github: "See on GitHub", meta: "Windows · WoW Forever",
    modules_title: "Six modules, turned on one by one",
    modules_sub: "Each module can be turned off in the Modules screen; once off, it leaves the menu.",
    m1: "Characters", m1d: "All your characters at a glance: level, gold, rest, professions, where they are and since when.",
    m2: "Treasure and inventory", m2d: "The account's gold over 7 days, and searching an item across every bag, bank and mailbox.",
    m3: "Leveling", m3d: "Spells and talents to learn, what the class trainer still has for you, the account's XP and rest.",
    m4: "Professions", m4d: "Level a profession step by step, what to buy, what the account already owns, disenchanting.",
    m5: "Storage", m5d: "Tidy your bags and bank, and mail each item to the right character.",
    m6: "Quests", m6d: "Every quest of the game on the zone map, done or not, for each character. Needs the QuestieDB addon (free), which the PC client installs for you.",
    install_title: "Install in three steps",
    s1: "Download the PC client", s1d: "Hydre-Client.exe, on the releases page. Free, no account.",
    s2: "It finds WoW Forever", s2d: "and installs Hydre, plus QuestieDB for the Quests module. Your settings are copied before every update.",
    s3: "Start the game", s3d: "Hydre is there: /hydre or the button next to the minimap.",
    smartscreen: "The program is not signed: if Windows shows “Windows protected your PC”, choose “More info” then “Run anyway”.",
    card_title: "Already installed?", card_text: "The client tells you when a version is out, and whether a /reload or a restart is needed.",
    foot1: "Hydre · addon for World of Warcraft (WoW Forever server), made by a player. The characters in the screenshots are made up.",
    foot2: "Hydre is not made or endorsed by Blizzard Entertainment.", foot3: "Open source on GitHub",
    alt_chars: "Hydre, Characters screen", alt_quests: "Hydre, Quests screen", alt_profs: "Hydre, Professions screen", alt_treasure: "Hydre, Treasure screen",
    alt_inv: "Hydre, Inventory screen", alt_prog: "Hydre, Leveling screen", alt_lair: "Hydre, Storage screen"
  };
  var ALT_FR = { alt_chars: "Hydre, écran Personnages", alt_quests: "Hydre, écran Quêtes", alt_profs: "Hydre, écran Métiers",
                 alt_treasure: "Hydre, écran Trésor",
                 alt_inv: "Hydre, écran Inventaire", alt_prog: "Hydre, écran Leveling", alt_lair: "Hydre, écran Rangement" };
  var FR = {};
  document.querySelectorAll("[data-i18n]").forEach(function (el) { FR[el.dataset.i18n] = el.textContent; });
  var version = "";

  function apply(lang) {
    var t = lang === "en" ? EN : FR;
    document.documentElement.lang = lang;
    document.querySelectorAll("[data-i18n]").forEach(function (el) {
      if (t[el.dataset.i18n]) el.textContent = t[el.dataset.i18n];
    });
    document.querySelectorAll("[data-i18n-alt]").forEach(function (el) {
      el.alt = (lang === "en" ? EN : ALT_FR)[el.dataset.i18nAlt] || "";
    });
    document.querySelectorAll(".lang button").forEach(function (b) { b.classList.toggle("on", b.dataset.lang === lang); });
    showVersion(lang);
    try { localStorage.setItem("hydre-lang", lang); } catch (e) { /* navigation privée */ }
  }

  function showVersion(lang) {
    if (!version) return;
    document.querySelector(".js-version").textContent = "version " + version.v + " · " +
      version.d.toLocaleDateString(lang === "en" ? "en-GB" : "fr-FR");
    document.querySelector(".js-version-foot").textContent = "v" + version.v;
  }

  var saved = null;
  try { saved = localStorage.getItem("hydre-lang"); } catch (e) { /* navigation privée */ }
  var lang = saved || ((navigator.language || "fr").slice(0, 2) === "fr" ? "fr" : "en");
  document.querySelectorAll(".lang button").forEach(function (b) {
    b.addEventListener("click", function () { lang = b.dataset.lang; apply(lang); });
  });
  apply(lang);

  // clic sur une capture : en grand par-dessus la page ; clic ou Échap pour fermer
  var zoom = document.createElement("div");
  zoom.className = "zoom";
  var big = document.createElement("img");
  zoom.appendChild(big);
  document.body.appendChild(zoom);
  function close() { zoom.classList.remove("on"); }
  document.querySelectorAll(".shot").forEach(function (img) {
    img.addEventListener("click", function () { big.src = img.src; big.alt = img.alt; zoom.classList.add("on"); });
  });
  zoom.addEventListener("click", close);
  document.addEventListener("keydown", function (e) { if (e.key === "Escape") close(); });

  // montage du haut : les captures se fondent l'une dans l'autre toutes les 5 s (pause au survol et en grand)
  var slides = document.querySelectorAll(".slides .shot"), dots = document.querySelector(".dots"), cur = 0;
  function show(i) {
    slides[cur].classList.remove("on"); dots.children[cur].classList.remove("on");
    cur = (i + slides.length) % slides.length;
    slides[cur].classList.add("on"); dots.children[cur].classList.add("on");
  }
  slides.forEach(function (img, i) {
    var b = document.createElement("button");
    b.setAttribute("aria-label", String(i + 1));
    b.addEventListener("click", function () { show(i); });
    dots.appendChild(b);
  });
  dots.children[0].classList.add("on");
  var hover = false, box = document.querySelector(".slides");
  box.addEventListener("mouseenter", function () { hover = true; });
  box.addEventListener("mouseleave", function () { hover = false; });
  if (!window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    setInterval(function () { if (!hover && !zoom.classList.contains("on")) show(cur + 1); }, 5000);
  }

  // dernière publication : version, date et lien direct vers l'exe du client
  fetch("https://api.github.com/repos/sebastien1100-dev/Hydre/releases/latest")
    .then(function (r) { return r.ok ? r.json() : null; })
    .then(function (rel) {
      if (!rel || !rel.tag_name) return;
      version = { v: rel.tag_name.replace(/^v/, ""), d: new Date(rel.published_at) };
      showVersion(lang);
      var exe = (rel.assets || []).filter(function (a) { return /^Hydre-Client-[\d.]+\.exe$/.test(a.name); })[0];
      if (exe) document.querySelector(".js-download").href = exe.browser_download_url;
    })
    .catch(function () { /* hors ligne : le bouton mène à la page des publications */ });
})();
