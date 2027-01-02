/* SWABUD site script: theme switch, live statuses and countdowns, directory filters, saved listings, copy buttons, forms. */
(function () {
  "use strict";
  /* Short Passport links: swabud.tech/u/<handle> has no page of its own, so the 404 page sends it on to passport.html?u=<handle> */
  var short = /^\/u\/([a-z0-9-]{3,30})\/?$/i.exec(location.pathname);
  if (short) { location.replace("/passport.html?u=" + short[1].toLowerCase()); return; }

  /* Every form on the site is delivered to this inbox through FormSubmit.
     The first submission sends an activation email to info@swabud.tech: click "Activate Form" once.
     After activation FormSubmit can give you a random alias; paste it in place of the address here. */
  var CONTACT_EMAIL = "info@swabud.tech";
  var FORM_ENDPOINT = "https://formsubmit.co/ajax/" + CONTACT_EMAIL;

  var DAY = 86400000;
  /* All dates are Nepal time (UTC+5:45). A deadline closes at 11:59:59 PM on its day. */
  var NPT_OFFSET = 345 * 60000;
  var MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  var LABELS = { open: "Open", closing: "Closing soon", live: "Happening now", upcoming: "Upcoming", rolling: "Always open", recurring: "Opens yearly", closed: "Closed" };
  var RANK = { closing: 0, live: 1, open: 2, rolling: 3, upcoming: 4, recurring: 5, closed: 6 };
  var root = document.documentElement;
  var SW = window.SWABUD = window.SWABUD || {};

  function each(sel, fn, scope) { Array.prototype.forEach.call((scope || document).querySelectorAll(sel), fn); }

  /* ---------- storage ---------- */
  function lsGet(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
  function lsSet(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* ignore */ } }
  function ssSet(k, v) { try { sessionStorage.setItem(k, v); } catch (e) { /* ignore */ } }
  function ssGet(k) { try { return sessionStorage.getItem(k); } catch (e) { return null; } }
  function ssTake(k) { try { var v = sessionStorage.getItem(k); sessionStorage.removeItem(k); return v; } catch (e) { return null; } }

  /* ---------- theme switch ---------- */
  function currentTheme() {
    var t = root.getAttribute("data-theme");
    return t === "light" ? "light" : "dark"; /* dark is the default look */
  }
  function labelTheme() {
    var next = currentTheme() === "dark" ? "light" : "dark";
    each(".theme-toggle", function (b) { b.setAttribute("aria-label", "Switch to " + next + " mode"); b.title = "Switch to " + next + " mode"; });
  }
  each(".theme-toggle", function (b) {
    b.addEventListener("click", function () {
      var next = currentTheme() === "dark" ? "light" : "dark";
      root.setAttribute("data-theme", next);
      lsSet("swabud-theme", next);
      labelTheme();
    });
  });
  labelTheme();
  /* the Dark mode row on the Menu screen flips the same switch */
  document.addEventListener("click", function (e) {
    if (!e.target.closest("[data-theme-switch]")) return;
    var t = document.querySelector(".theme-toggle");
    if (t) t.click();
  });

  /* ---------- phone app shell: back button, title in the top bar once the page title scrolls away ---------- */
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-back]");
    if (!b) return;
    var same = document.referrer && document.referrer.indexOf(location.origin + "/") === 0 && document.referrer !== location.href;
    if (same && history.length > 1) { e.preventDefault(); history.back(); }
  });
  var abTitle = document.querySelector("[data-ab-title]"), bar = document.querySelector(".appbar");
  var bigTitle = document.querySelector(".page-head h1, .auth-card h1");
  if (abTitle && bar) {
    if (bigTitle && window.IntersectionObserver) {
      new IntersectionObserver(function (en) { bar.classList.toggle("show-title", !en[0].isIntersecting); }, { rootMargin: "-64px 0px 0px 0px" }).observe(bigTitle);
    } else bar.classList.add("show-title");
  }
  if (bar) {
    var onScroll = function () { bar.classList.toggle("is-scrolled", window.scrollY > 4); };
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();
  }

  /* ---------- status engine (mirrors phase() in _source/build.py) ---------- */
  function sod(s) {
    if (!s) return null;
    var p = String(s).split("-").map(Number);
    return Date.UTC(p[0], p[1] - 1, p[2]) - NPT_OFFSET;
  }
  function eod(s) { var t = sod(s); return t === null ? null : t + DAY - 1000; }
  function phase(d, now) {
    now = now || Date.now();
    var base = d.base || "open";
    if (base === "closed") return { s: "closed", t: null, v: "", done: "" };
    var op = sod(d.opens);
    if (op !== null && now < op) return { s: "upcoming", t: op, v: "Opens", done: "" };
    if (op !== null && base === "upcoming") base = "open";
    var dl = eod(d.deadline), st = sod(d.start), en = eod(d.end || d.start);
    if (dl !== null) {
      if (now > dl) {
        if (st !== null && st <= now && now <= en) return { s: "live", t: en, v: "Ends", done: "" };
        return { s: "closed", t: null, v: "", done: en !== null && now > en ? "Ended" : "Applications closed" };
      }
      if (dl - now <= 7 * DAY) return { s: "closing", t: dl, v: "Closes", done: "" };
      return { s: base === "upcoming" ? "upcoming" : "open", t: dl, v: "Closes", done: "" };
    }
    if (st !== null) {
      if (now < st) return { s: base, t: st, v: "Starts", done: "" };
      if (now <= en) return { s: "live", t: en, v: "Ends", done: "" };
      return { s: "closed", t: null, v: "", done: "Ended" };
    }
    return { s: base, t: null, v: "", done: "" };
  }
  function plural(n, w) { return n + " " + w + (n === 1 ? "" : "s"); }
  function spanText(ms) {
    var days = Math.floor(ms / DAY);
    if (days >= 1) return plural(days, "day");
    if (ms >= 3600000) return plural(Math.floor(ms / 3600000), "hour");
    return Math.max(1, Math.floor(ms / 60000)) + " min";
  }
  function countdownText(ph, now) {
    if (!ph.t) return ph.done || "";
    return ph.v + " in " + spanText(ph.t - (now || Date.now()));
  }
  function pad(n) { return (n < 10 ? "0" : "") + n; }
  function fineText(ms) {
    var s = Math.max(0, Math.floor(ms / 1000));
    var d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
    return (d ? d + "d " : "") + pad(h) + "h " + pad(m) + "m " + pad(s % 60) + "s";
  }
  /* Format a timestamp as a Nepal-time date, e.g. 31 Oct 2026 */
  function fmtNPT(t, withYear) {
    var x = new Date(t + NPT_OFFSET);
    return x.getUTCDate() + " " + MONTHS[x.getUTCMonth()] + (withYear === false ? "" : " " + x.getUTCFullYear());
  }
  function dayParts(t) { var x = new Date(t + NPT_OFFSET); return { day: x.getUTCDate(), mon: MONTHS[x.getUTCMonth()] }; }
  function dataOf(el) { return { base: el.dataset.base, opens: el.dataset.opens, deadline: el.dataset.deadline, start: el.dataset.start, end: el.dataset.end }; }

  function refreshStatuses(scope) {
    var now = Date.now(), changed = false;
    each("[data-opp]", function (el) {
      var ph = phase(dataOf(el), now), c = countdownText(ph, now);
      if (el.getAttribute("data-live-status") !== ph.s) changed = true;
      el.setAttribute("data-live-status", ph.s);
      el.setAttribute("data-live-target", ph.t || "");
      each(".pill[data-status]", function (p) {
        if (p.closest("[data-opp]") !== el) return;
        p.setAttribute("data-status", ph.s);
        p.textContent = LABELS[ph.s] || ph.s;
      }, el);
      each("[data-countdown]", function (x) {
        if (x.closest("[data-opp]") !== el) return;
        x.textContent = c;
        x.hidden = !c;
      }, el);
    }, scope);
    return changed;
  }

  /* Big ticking countdown on listing pages */
  var TICK_LABEL = { Closes: "Applications close in", Opens: "Applications open in", Starts: "Starts in", Ends: "Happening now · ends in" };
  function tickWhen(v, t) {
    var dt = fmtNPT(t);
    return { Closes: "Deadline " + dt + ", 11:59 PM Nepal time", Opens: "Opens " + dt, Starts: "Starts " + dt, Ends: "Ends " + dt }[v];
  }
  function renderTickers() {
    var now = Date.now();
    each("[data-ticker]", function (box) {
      var host = box.closest("[data-opp]");
      if (!host) return;
      var ph = phase(dataOf(host), now);
      var units = box.querySelector("[data-ticker-units]"), done = box.querySelector("[data-ticker-done]");
      var label = box.querySelector("[data-ticker-label]"), when = box.querySelector("[data-ticker-when]");
      if (ph.t) {
        var s = Math.max(0, Math.floor((ph.t - now) / 1000));
        var vals = { d: Math.floor(s / 86400), h: Math.floor(s % 86400 / 3600), m: Math.floor(s % 3600 / 60), s: s % 60 };
        each("[data-u]", function (b) { b.textContent = pad(vals[b.getAttribute("data-u")]); }, units);
        units.hidden = false; done.hidden = true;
        label.textContent = TICK_LABEL[ph.v];
        when.textContent = tickWhen(ph.v, ph.t); when.hidden = false;
        var st = box.querySelector(".ticker-static"); if (st) st.hidden = true;
      } else if (ph.done) {
        units.hidden = true; done.hidden = false; done.textContent = ph.done;
        label.textContent = "Status";
        var d = dataOf(host);
        if (d.deadline && ph.done !== "Ended") when.textContent = "Deadline was " + fmtNPT(sod(d.deadline));
        else if (d.end || d.start) when.textContent = "Ended " + fmtNPT(sod(d.end || d.start));
        when.hidden = false;
      }
    });
  }
  refreshStatuses();
  renderTickers();
  setInterval(function () { if (document.querySelector("[data-ticker]")) renderTickers(); }, 1000);
  setInterval(function () { if (refreshStatuses() && SW.onStatusChange) SW.onStatusChange(); }, 30000);
  document.addEventListener("visibilitychange", function () { if (!document.hidden) { refreshStatuses(); renderTickers(); } });

  /* ---------- toast + copy ---------- */
  var toastEl;
  function toast(msg) {
    if (!toastEl) {
      toastEl = document.createElement("div");
      toastEl.className = "toast";
      toastEl.setAttribute("role", "status");
      document.body.appendChild(toastEl);
    }
    toastEl.textContent = msg;
    toastEl.classList.add("show");
    clearTimeout(toast._t);
    toast._t = setTimeout(function () { toastEl.classList.remove("show"); }, 2600);
  }
  function selectText(node) {
    try {
      var r = document.createRange();
      r.selectNodeContents(node);
      var sel = window.getSelection();
      sel.removeAllRanges();
      sel.addRange(r);
    } catch (e) { /* ignore */ }
  }
  function copyText(text, fallbackNode, done) {
    function fallback() {
      if (fallbackNode) selectText(fallbackNode);
      toast("Selected. Press Ctrl+C or Cmd+C to copy.");
    }
    try {
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(function () { toast(done || "Copied"); }, fallback);
      } else { fallback(); }
    } catch (e) { fallback(); }
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-copy]");
    if (b) {
      e.preventDefault();
      var target = b.getAttribute("data-copy-target");
      var node = target ? document.querySelector(target) : null;
      copyText(b.getAttribute("data-copy") || (node ? node.textContent : ""), node, b.getAttribute("data-copy-done"));
      return;
    }
    var r = e.target.closest("[data-copy-from-result]");
    if (r) {
      var pre = r.closest(".form-result").querySelector("[data-fallback-body]");
      copyText(pre.textContent, pre, "Message copied");
    }
  });

  /* ---------- nav ---------- */
  var toggle = document.querySelector(".nav-toggle");
  var menu = document.getElementById("nav-menu");
  if (toggle && menu) {
    toggle.addEventListener("click", function () {
      var open = menu.classList.toggle("is-open");
      toggle.setAttribute("aria-expanded", open ? "true" : "false");
    });
    document.addEventListener("keydown", function (e) {
      if (e.key === "Escape" && menu.classList.contains("is-open")) {
        menu.classList.remove("is-open");
        toggle.setAttribute("aria-expanded", "false");
        toggle.focus();
      }
    });
  }

  /* ---------- share (listing action bar): the phone's own share sheet, or copy the link ---------- */
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-share]");
    if (!b) return;
    e.preventDefault();
    var url = b.getAttribute("data-share-url") || location.href, title = b.getAttribute("data-share-title") || document.title;
    if (navigator.share) { navigator.share({ title: title, text: title + " | SWABUD", url: url }).catch(function () { /* closed */ }); }
    else copyText(url, null, "Link copied");
  });

  /* ---------- install the app (browsers that offer it) ---------- */
  var installEvt = null;
  window.addEventListener("beforeinstallprompt", function (e) {
    e.preventDefault();
    installEvt = e;
    each("[data-install]", function (el) { el.hidden = false; });
  });
  document.addEventListener("click", function (e) {
    if (!e.target.closest("[data-install-btn]") || !installEvt) return;
    installEvt.prompt();
    installEvt.userChoice.then(function () { installEvt = null; each("[data-install]", function (el) { el.hidden = true; }); });
  });
  /* the app's service worker: offline screen and faster repeat visits */
  if ("serviceWorker" in navigator && window.isSecureContext) {
    window.addEventListener("load", function () { navigator.serviceWorker.register("/sw.js").catch(function () { /* optional */ }); });
  }
  document.addEventListener("click", function (e) { if (e.target.closest("[data-reload]")) location.reload(); });
  window.addEventListener("appinstalled", function () { each("[data-install]", function (el) { el.hidden = true; }); toast("SWABUD is on your home screen"); });

  /* ---------- saved opportunities ---------- */
  function getSaved() {
    try { var v = JSON.parse(lsGet("swabud-saved") || "[]"); return Array.isArray(v) ? v : []; } catch (e) { return []; }
  }
  function setSaved(list) { lsSet("swabud-saved", JSON.stringify(list)); }
  function paintSaved() {
    var saved = getSaved();
    each("[data-save]", function (b) {
      var on = saved.indexOf(b.getAttribute("data-save")) !== -1;
      b.setAttribute("aria-pressed", on ? "true" : "false");
      var l = b.querySelector("[data-save-label]");
      if (l) l.textContent = on ? "Saved" : "Save";
    });
    each("[data-saved-count]", function (c) { c.textContent = saved.length; c.hidden = saved.length === 0; });
    var list = document.querySelector("[data-saved-list]");
    if (list) {
      var shown = 0;
      each(".opp-card", function (card) {
        var on = saved.indexOf(card.getAttribute("data-slug")) !== -1;
        card.hidden = !on;
        if (on) shown++;
      }, list);
      document.getElementById("saved-count").textContent = shown + " saved";
      document.getElementById("saved-empty").hidden = shown !== 0;
      document.getElementById("saved-clear").hidden = shown === 0;
    }
  }
  function savedChange(slug, on) {
    try { document.dispatchEvent(new CustomEvent("swabud:saved-change", { detail: { slug: slug, saved: on } })); } catch (e) { /* ignore */ }
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-save]");
    if (!b) return;
    e.preventDefault();
    /* saving is a member feature */
    if (!(SW.auth && SW.auth.user)) {
      ssSet("swabud-next", location.pathname.replace(/^.*?([a-z0-9\-]+\/)?([a-z0-9\-]+\.html)$/i, "$1$2") || "profile.html");
      ssSet("swabud-flash", "Sign in or create a free account to save opportunities.");
      location.href = (SW.auth && SW.auth.base || "") + "login.html";
      return;
    }
    var slug = b.getAttribute("data-save"), saved = getSaved(), i = saved.indexOf(slug);
    if (i === -1) { saved.push(slug); toast("Saved to your tracker"); }
    else { saved.splice(i, 1); toast("Removed from saved"); }
    setSaved(saved);
    paintSaved();
    savedChange(slug, i === -1);
  });
  var clearBtn = document.getElementById("saved-clear");
  if (clearBtn) clearBtn.addEventListener("click", function () {
    var old = getSaved();
    setSaved([]); paintSaved(); toast("Saved list cleared");
    old.forEach(function (s) { savedChange(s, false); });
  });
  paintSaved();

  /* ---------- home search ---------- */
  var heroSearch = document.getElementById("hero-search");
  if (heroSearch) {
    heroSearch.addEventListener("submit", function (e) {
      e.preventDefault();
      ssSet("swabud-q", (document.getElementById("hero-q").value || "").trim());
      var cat = document.getElementById("hero-cat").value;
      window.location.href = "opportunities.html" + (cat ? "#" + cat : "");
    });
  }

  /* ---------- dashboards: sidebar menu on phones, top bar title follows the section ---------- */
  var appEl = document.querySelector(".app");
  if (appEl) {
    var appSide = document.getElementById("app-side"), appMenu = document.querySelector("[data-app-menu]"), appScrim = document.querySelector("[data-app-close]");
    var appTitle = document.getElementById("app-top-title");
    var appOpen = function (o) {
      appEl.classList.toggle("is-open", o);
      appMenu.setAttribute("aria-expanded", o ? "true" : "false");
      appScrim.hidden = !o;
      if (o) { var f = appSide.querySelector("[aria-selected=true], [aria-current=page], a, button"); if (f) f.focus(); }
    };
    appMenu.addEventListener("click", function () { appOpen(!appEl.classList.contains("is-open")); });
    appScrim.addEventListener("click", function () { appOpen(false); });
    document.addEventListener("keydown", function (e) { if (e.key === "Escape" && appEl.classList.contains("is-open")) { appOpen(false); appMenu.focus(); } });
    appSide.addEventListener("click", function (e) { if (e.target.closest("[data-tab], .adm-tab")) appOpen(false); });
    var syncAppTitle = function () {
      var cur = appSide.querySelector('[data-tab][aria-selected="true"] span');
      if (cur && appTitle) appTitle.textContent = cur.textContent;
    };
    if (window.MutationObserver) new MutationObserver(syncAppTitle).observe(appSide, { attributes: true, subtree: true, attributeFilter: ["aria-selected"] });
    syncAppTitle();
  }

  /* ---------- home page board: every listing, by status ---------- */
  var board = document.getElementById("board");
  if (board) {
    var bList = document.getElementById("board-list");
    var bRows = Array.prototype.slice.call(bList.querySelectorAll(".ob-row"));
    bRows.forEach(function (r, i) { r._i = i; });
    var bTabs = Array.prototype.slice.call(board.querySelectorAll("[data-board-tab]"));
    var bMore = board.querySelector("[data-board-more]"), bLock = board.querySelector("[data-board-lock]");
    var bEmpty = board.querySelector("[data-board-empty]"), bAll = board.querySelector("[data-board-all]"), bLeft = board.querySelector("[data-board-left]");
    var GROUP = {
      all: function (s) { return s !== "closed"; },
      open: function (s) { return s === "open" || s === "closing" || s === "rolling"; },
      closing: function (s) { return s === "closing"; },
      live: function (s) { return s === "live"; },
      upcoming: function (s) { return s === "upcoming" || s === "recurring"; },
      rolling: function (s) { return s === "rolling"; }
    };
    var DIR_HASH = { open: "open", closing: "closing", live: "live", upcoming: "upcoming" };
    var B_FIRST = 12, B_PAGE = 24, B_VISITOR = 9, bTab = "all", bLimit = B_FIRST;
    function bTarget(r) { var t = Number(r.getAttribute("data-live-target")); return t || Infinity; }
    function bApply() {
      var member = root.getAttribute("data-access") === "full", lim = member ? bLimit : B_VISITOR;
      bRows.sort(function (a, b) {
        var ra = RANK[a.getAttribute("data-live-status")], rb = RANK[b.getAttribute("data-live-status")];
        return (ra - rb) || (bTarget(a) - bTarget(b)) || (a._i - b._i);
      });
      var counts = {}, f = GROUP[bTab], shown = 0, total = 0;
      Object.keys(GROUP).forEach(function (k) { counts[k] = 0; });
      bRows.forEach(function (r) {
        var s = r.getAttribute("data-live-status");
        Object.keys(GROUP).forEach(function (k) { if (GROUP[k](s)) counts[k]++; });
        var ok = f(s);
        if (ok) total++;
        r.hidden = !(ok && shown < lim);
        if (!r.hidden) shown++;
        bList.appendChild(r);
      });
      each("[data-board-count]", function (el) {
        var c = counts[el.getAttribute("data-board-count")]; el.textContent = c;
        var g = el.closest(".glance-item"); if (g) g.classList.toggle("is-zero", !c);
      });
      bTabs.forEach(function (t) { t.setAttribute("aria-selected", t.getAttribute("data-board-tab") === bTab ? "true" : "false"); });
      var left = total - shown;
      bEmpty.hidden = total > 0;
      bMore.hidden = !member || left <= 0;
      if (!bMore.hidden) bMore.querySelector("span").textContent = "Show " + Math.min(B_PAGE, left) + " more (" + left + " left)";
      bLock.hidden = member || left <= 0;
      if (bLeft) bLeft.textContent = total;
      bAll.setAttribute("href", "opportunities.html" + (DIR_HASH[bTab] ? "#" + DIR_HASH[bTab] : ""));
    }
    function bSet(tab) { bTab = GROUP[tab] ? tab : "all"; bLimit = B_FIRST; bApply(); }
    bTabs.forEach(function (t) { t.addEventListener("click", function () { bSet(t.getAttribute("data-board-tab")); }); });
    board.querySelector("[role=tablist]").addEventListener("keydown", function (e) {
      if (e.key !== "ArrowRight" && e.key !== "ArrowLeft") return;
      var i = bTabs.indexOf(document.activeElement); if (i < 0) return;
      var n = bTabs[(i + (e.key === "ArrowRight" ? 1 : bTabs.length - 1)) % bTabs.length];
      n.focus(); n.click(); e.preventDefault();
    });
    each("[data-board-jump]", function (b) {
      b.addEventListener("click", function () {
        bSet(b.getAttribute("data-board-jump"));
        board.scrollIntoView({ behavior: "smooth", block: "start" });
      });
    });
    bMore.addEventListener("click", function () { bLimit += B_PAGE; bApply(); });
    bApply();
    SW.onStatusChange = bApply;
    document.addEventListener("swabud:auth", bApply);
  }

  /* ---------- home: the three next deadlines in the hero, ticking every second ---------- */
  var heroCards = document.querySelectorAll(".hero-card");
  if (heroCards.length) {
    var HC_VERB = { Closes: "Closes", Opens: "Opens", Starts: "Starts", Ends: "Ends" };
    var hcTick = function () {
      var now = Date.now();
      Array.prototype.forEach.call(heroCards, function (card) {
        var ph = phase(dataOf(card), now);
        card.setAttribute("data-live-status", ph.s);
        if (!ph.t) { card.hidden = true; return; }
        var sec = Math.max(0, Math.floor((ph.t - now) / 1000));
        var v = { d: Math.floor(sec / 86400), h: Math.floor(sec % 86400 / 3600), m: Math.floor(sec % 3600 / 60) };
        each("[data-u]", function (b) { b.textContent = pad(v[b.getAttribute("data-u")]); }, card);
        var w = card.querySelector("[data-hc-when]");
        if (w) w.textContent = (LABELS[ph.s] || ph.s) + ", " + (HC_VERB[ph.v] || ph.v).toLowerCase() + " " + fmtNPT(ph.t, false);
      });
    };
    hcTick();
    setInterval(hcTick, 1000);
  }

  /* ---------- directory ---------- */
  var dir = document.getElementById("directory");
  if (dir) {
    var PAGE_SIZE = 24, limit = PAGE_SIZE, VISITOR_LIMIT = 9;
    var lockMore = document.querySelector(".dir-lock [data-lock-more]");
    function isMember() { return root.getAttribute("data-access") === "full"; }
    var cards = Array.prototype.slice.call(dir.querySelectorAll(".opp-card"));
    var qIn = document.getElementById("f-q"), stIn = document.getElementById("f-status"), regIn = document.getElementById("f-region");
    var lvIn = document.getElementById("f-level"), sortIn = document.getElementById("f-sort"), freeIn = document.getElementById("f-free");
    var placeIn = document.getElementById("f-place"), paidIn = document.getElementById("f-paid");
    var chips = Array.prototype.slice.call(document.querySelectorAll(".chip[data-cat]"));
    var countEl = document.getElementById("result-count"), emptyEl = document.getElementById("empty"), moreBtn = document.getElementById("show-more");
    var cat = "";
    function setCat(c, push) {
      cat = c || "";
      chips.forEach(function (ch) { ch.setAttribute("aria-pressed", ch.dataset.cat === cat ? "true" : "false"); });
      if (push) { try { history.replaceState(null, "", cat ? "#" + cat : location.pathname); } catch (e) { /* ignore */ } }
      limit = PAGE_SIZE;
      apply();
    }
    function matchStatus(s, f) {
      if (!f || f === "all") return true;
      if (f === "open") return s === "open" || s === "closing" || s === "rolling";
      if (f === "upcoming") return s === "upcoming" || s === "recurring";
      return s === f;
    }
    /* plain-language search: "free online ctf for beginners closing this month" becomes
       category CTF, online, free, beginner-friendly and a deadline within 31 days, plus any words left over */
    var understoodEl = document.getElementById("f-understood");
    var NL = [
      ["paid", 1, /\b(paid)\b/],
      ["place", "outside", /\b(outside (the )?(kathmandu )?valley|outside kathmandu|out of (the )?valley)\b/],
      ["place", "valley", /\b(kathmandu valley|in (the )?valley|kathmandu|lalitpur|bhaktapur|patan)\b/],
      ["place", "koshi", /\b(koshi|biratnagar|dharan|itahari|jhapa|morang|sunsari|ilam|damak)\b/],
      ["place", "madhesh", /\b(madhesh|janakpur|birgunj|dhanusha|parsa|rajbiraj|siraha|saptari)\b/],
      ["place", "gandaki", /\b(gandaki|pokhara|kaski|gorkha|lamjung|syangja|tanahun)\b/],
      ["place", "lumbini", /\b(lumbini|butwal|bhairahawa|rupandehi|nepalgunj|banke|dang|ghorahi|palpa|tansen)\b/],
      ["place", "karnali", /\b(karnali|surkhet|birendranagar|jumla)\b/],
      ["place", "sudurpashchim", /\b(sudurpashchim|sudurpaschim|far ?west|dhangadhi|kailali|mahendranagar|kanchanpur)\b/],
      ["place", "bagmati", /\b(bagmati|chitwan|bharatpur|hetauda|makwanpur|dhulikhel|kavre|banepa)\b/],
      ["cat", "hackathons", /\b(hackathons?|hack ?fests?|competitions?|contests?|ideathons?|game ?jams?)\b/],
      ["cat", "ctf", /\b(ctfs?|capture the flag|wargames?)\b/],
      ["cat", "internships", /\b(internships?|interns?|fellowships?|fellows?)\b/],
      ["cat", "jobs", /\b(jobs?|vacanc(y|ies)|trainee(ship)?s?|careers?|hiring|lok ?sewa|government posts?)\b/],
      ["cat", "scholarships", /\b(scholarships?|study abroad|masters? degrees?|phd|bachelor'?s degrees?|funding|stipends?)\b/],
      ["cat", "events", /\b(events?|conferences?|meetups?|summits?|workshops?|expos?|seminars?|talks?)\b/],
      ["cat", "courses", /\b(courses?|certifications?|certificates?|classes|tutorials?|learn(ing)?|bootcamps?|mooc)\b/],
      ["cat", "volunteering", /\b(volunteer(ing|s)?|social work|community service)\b/],
      ["cat", "programs", /\b(programs?|programmes?|perks?|student packs?|free licen[cs]es?|ambassadors?)\b/],
      ["region", "online", /\b(online|remote|virtual|from home)\b/],
      ["region", "abroad", /\b(abroad|international|overseas|foreign|outside nepal)\b/],
      ["region", "nepal", /\b(in nepal|nepal|local)\b/],
      ["free", 1, /\b(free|no fees?|free of cost|without fees?|zero cost)\b/],
      ["level", "beginner", /\b(beginners?|newbies?|no experience|first[- ]timers?|easy|starter)\b/],
      ["within", 0, /\b(today|tonight)\b/],
      ["within", 7, /\b(this week|next 7 days|7 days|closing soon|urgent|soon)\b/],
      ["within", 31, /\b(this month|next month|30 days|31 days)\b/],
      ["open", 1, /\b(open now|still open|open|accepting)\b/]
    ];
    var STOP = /\b(show|find|me|i|want|need|looking|for|the|a|an|and|or|with|of|to|in|on|at|that|which|are|is|any|some|all|students?|opportunit(y|ies)|please|best|good|latest|new|upcoming|closing|deadlines?|apply|available)\b/g;
    function esc(x) { return String(x).replace(/[&<>"]/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]; }); }
    var CAT_NAME = {}; chips.forEach(function (c) { if (c.dataset.cat) CAT_NAME[c.dataset.cat] = c.textContent; });
    function understand(raw) {
      var q = " " + raw.toLowerCase().replace(/[^a-z0-9'\s-]+/g, " ") + " ", got = {};
      NL.forEach(function (r) {
        if (got[r[0]] !== undefined && r[0] !== "within") return;
        var m = q.match(r[2]);
        if (!m) return;
        if (r[0] === "within") got.within = got.within === undefined ? r[1] : Math.min(got.within, r[1]);
        else got[r[0]] = r[1];
        q = q.replace(r[2], " ");
      });
      got.words = q.replace(STOP, " ").split(/\s+/).filter(function (w) { return w.length > 1; });
      got.smart = Object.keys(got).length > 1;
      return got;
    }
    function describe(u) {
      var bits = [];
      if (u.cat) bits.push(CAT_NAME[u.cat] || u.cat);
      if (u.region) bits.push({ nepal: "In Nepal", online: "Online", abroad: "Abroad" }[u.region]);
      if (u.place) bits.push({ outside: "Outside the Kathmandu valley", valley: "Kathmandu valley" }[u.place] || (u.place.charAt(0).toUpperCase() + u.place.slice(1) + " Province"));
      if (u.paid) bits.push("Paid");
      if (u.free) bits.push("Free");
      if (u.level) bits.push("Beginner-friendly");
      if (u.within !== undefined) bits.push(u.within === 0 ? "Closes today" : "Closes within " + u.within + " days");
      else if (u.open) bits.push("Open now");
      if (u.words.length) bits.push("\u201C" + u.words.join(" ") + "\u201D");
      return bits;
    }
    function apply() {
      cards = Array.prototype.slice.call(dir.querySelectorAll(".opp-card")); /* live.js can add cards after load */
      var raw = (qIn.value || "").trim(), q = raw.toLowerCase(), matches = [], member = isMember();
      var u = raw ? understand(raw) : { words: [], smart: false }, now = Date.now();
      /* a listing's own name (say "Learning Planet") is searched as typed */
      if (u.smart && cards.some(function (c) { return (c.dataset.title || "").indexOf(q) !== -1; })) u = { words: [], smart: false };
      var terms = q.split(/\s+/).filter(Boolean);
      function has(text, w) { return text.indexOf(w) !== -1; }
      if (understoodEl) {
        var bits = u.smart ? describe(u) : [];
        understoodEl.hidden = !bits.length;
        if (bits.length) understoodEl.innerHTML = "<span>Searching for</span> " + bits.map(function (b) { return '<b class="tag">' + esc(b) + "</b>"; }).join(" ");
      }
      function smartOk(d, s, card) {
        if (u.cat && d.cat !== u.cat) return false;
        if (u.paid && d.paid !== "1") return false;
        if (u.place && (" " + (d.place || "") + " ").indexOf(" " + u.place + " ") === -1) return false;
        if (u.region && d.region !== u.region) return false;
        if (u.free && d.free !== "1") return false;
        if (u.level && !/beginner|all levels/i.test(d.level || "")) return false;
        if (u.within !== undefined) {
          var t = Number(card.getAttribute("data-live-target") || 0);
          if (!(s === "open" || s === "closing") || !t || t - now > (u.within + 1) * DAY) return false;
        }
        if (u.open && !(s === "open" || s === "closing" || s === "rolling" || s === "live")) return false;
        return u.words.every(function (w) { return has(d.search, w); });
      }
      cards.forEach(function (card) {
        var d = card.dataset, s = card.getAttribute("data-live-status");
        /* visitors can search and pick a category; the other filters are for members */
        /* where you can join from, and paid internships: open to everyone */
        var pl = placeIn ? placeIn.value : "all";
        var placeOk = pl === "all" || (" " + (d.place || "") + " ").indexOf(" " + pl + " ") !== -1;
        var ok = placeOk && (!paidIn || !paidIn.checked || d.paid === "1") && (!cat || d.cat === cat) && (!q || (u.smart ? smartOk(d, s, card) : terms.every(function (w) { return has(d.search, w); }))) && (!member || (matchStatus(s, stIn.value) &&
          (regIn.value === "all" || d.region === regIn.value) &&
          (lvIn.value === "all" || d.level === lvIn.value) &&
          (!freeIn.checked || d.free === "1")));
        card.hidden = true;
        if (ok) matches.push(card);
      });
      var by = member ? sortIn.value : "deadline";
      function target(c) { var t = c.getAttribute("data-live-target"); return t ? Number(t) : 9e15; }
      var sorted = cards.slice().sort(function (a, b) {
        if (by === "az") return a.dataset.title.localeCompare(b.dataset.title);
        if (by === "reco" && SW.recoScore) return SW.recoScore(b) - SW.recoScore(a) || (RANK[a.getAttribute("data-live-status")] || 0) - (RANK[b.getAttribute("data-live-status")] || 0) || target(a) - target(b);
        if (by === "verified") return (b.dataset.verified || "").localeCompare(a.dataset.verified || "") || a.dataset.title.localeCompare(b.dataset.title);
        var ra = RANK[a.getAttribute("data-live-status")] || 0, rb = RANK[b.getAttribute("data-live-status")] || 0;
        return ra - rb || target(a) - target(b) || a.dataset.title.localeCompare(b.dataset.title);
      });
      /* only move cards when the order really changed, so a click in progress isn't interrupted */
      var current = Array.prototype.slice.call(dir.children);
      if (sorted.some(function (c, i) { return current[i] !== c; })) sorted.forEach(function (c) { dir.appendChild(c); });
      var ordered = Array.prototype.filter.call(dir.children, function (c) { return matches.indexOf(c) !== -1; });
      var lim = member ? limit : VISITOR_LIMIT;
      ordered.forEach(function (c, i) { c.hidden = i >= lim; });
      var shown = Math.min(lim, ordered.length);
      countEl.textContent = (ordered.length > shown ? shown + " of " : "") + ordered.length + (ordered.length === 1 ? " opportunity" : " opportunities");
      emptyEl.hidden = ordered.length !== 0;
      var left = ordered.length - shown;
      moreBtn.hidden = left <= 0 || !member;
      if (lockMore) lockMore.textContent = left > 0
        ? "You are seeing " + shown + " of " + ordered.length + (q || cat ? " matching" : "") + " opportunities. " + left + " more are waiting."
        : "You are seeing a preview.";
      moreBtn.querySelector("span").textContent = "Show " + Math.min(PAGE_SIZE, left) + " more (" + left + " left)";
      sheetSync(ordered.length);
    }
    /* phones: the filters other than search and category live in a bottom sheet */
    var sheet = document.getElementById("filter-sheet"), sheetBtn = document.querySelector("[data-sheet-open]"), scrim = document.querySelector(".sheet-scrim");
    var filterN = document.querySelector("[data-filter-n]"), showBtn = document.querySelector("[data-sheet-show]");
    function sheetSync(n) {
      var member = isMember(), k = 0;
      if (placeIn && placeIn.value !== "all") k++;
      if (paidIn && paidIn.checked) k++;
      if (member) { if (stIn.value !== "all") k++; if (regIn.value !== "all") k++; if (lvIn.value !== "all") k++; if (freeIn.checked) k++; if (sortIn.value !== "deadline") k++; }
      if (filterN) { filterN.textContent = k; filterN.hidden = k === 0; }
      if (showBtn) showBtn.textContent = n === 0 ? "No matches, change filters" : "Show " + n + (n === 1 ? " result" : " results");
    }
    function sheetOpen(open) {
      if (!sheet) return;
      sheet.classList.toggle("is-open", open);
      if (open) { sheet.setAttribute("role", "dialog"); sheet.setAttribute("aria-modal", "true"); } else { sheet.removeAttribute("role"); sheet.removeAttribute("aria-modal"); }
      if (scrim) scrim.hidden = !open;
      root.classList.toggle("sheet-open", open);
      if (sheetBtn) sheetBtn.setAttribute("aria-expanded", open ? "true" : "false");
      if (open) { var c = sheet.querySelector("[data-sheet-close]"); if (c) c.focus(); } else if (sheetBtn && document.activeElement && sheet.contains(document.activeElement)) sheetBtn.focus();
    }
    if (sheetBtn) sheetBtn.addEventListener("click", function () { sheetOpen(true); });
    each("[data-sheet-close]", function (b) { b.addEventListener("click", function () { sheetOpen(false); }); });
    each("[data-sheet-clear]", function (b) { b.addEventListener("click", function () { document.getElementById("f-reset").click(); }); });
    document.addEventListener("keydown", function (e) { if (e.key === "Escape" && sheet && sheet.classList.contains("is-open")) sheetOpen(false); });
    window.addEventListener("resize", function () { if (sheet && sheet.classList.contains("is-open") && innerWidth > 860) sheetOpen(false); });
    function reset() { limit = PAGE_SIZE; apply(); }
    moreBtn.addEventListener("click", function () { limit += PAGE_SIZE; apply(); });
    chips.forEach(function (ch) { ch.addEventListener("click", function () { setCat(ch.dataset.cat, true); }); });
    qIn.addEventListener("input", reset);
    [stIn, regIn, lvIn, sortIn, freeIn, placeIn, paidIn].forEach(function (el) { if (el) el.addEventListener("change", reset); });
    document.getElementById("f-reset").addEventListener("click", function () {
      qIn.value = ""; stIn.value = "all"; regIn.value = "all"; lvIn.value = "all"; sortIn.value = "deadline"; freeIn.checked = false;
      if (placeIn) placeIn.value = "all"; if (paidIn) paidIn.checked = false; setCat("", true);
    });
    var stored = ssTake("swabud-q");
    if (stored) qIn.value = stored;
    /* links from the app Home screen: ?search opens the keyboard, ?place=valley sets "Join from" */
    var qs = location.search || "";
    var pm = /[?&]place=([a-z]+)/.exec(qs);
    if (pm && placeIn && placeIn.querySelector('option[value="' + pm[1] + '"]')) placeIn.value = pm[1];
    if (/[?&]search\b/.test(qs)) setTimeout(function () { qIn.focus(); }, 60);
    var h = (location.hash || "").replace("#", "");
    if (h === "closing" || h === "live" || h === "open" || h === "upcoming") { stIn.value = h; h = ""; }
    setCat(chips.some(function (c) { return c.dataset.cat === h; }) ? h : "", false);
    window.addEventListener("hashchange", function () {
      var hh = (location.hash || "").replace("#", "");
      if (chips.some(function (c) { return c.dataset.cat === hh; })) setCat(hh, false);
    });
    SW.onStatusChange = apply;
    SW.applyDirectory = reset;
    document.addEventListener("swabud:auth", reset);
  }

  /* ---------- sending to info@swabud.tech ---------- */
  function sendToInbox(data, subject) {
    var payload = {};
    Object.keys(data).forEach(function (k) { payload[k] = data[k]; });
    payload._subject = subject;
    payload._template = "table";
    payload._captcha = "false";
    if (data.email) payload._replyto = data.email;
    return new Promise(function (resolve) {
      var settled = false;
      function finish(v) { if (!settled) { settled = true; clearTimeout(timer); resolve(v); } }
      var timer = setTimeout(function () { finish({ ok: false, reason: "The form service did not answer in time." }); }, 15000);
      try {
        fetch(FORM_ENDPOINT, {
          method: "POST",
          headers: { "Content-Type": "application/json", "Accept": "application/json" },
          body: JSON.stringify(payload)
        }).then(function (r) { return r.json().catch(function () { return { success: r.ok }; }); })
          .then(function (j) {
            var ok = j && (j.success === true || j.success === "true");
            finish(ok ? { ok: true } : { ok: false, reason: "We couldn't send this automatically right now." });
          })
          .catch(function () { finish({ ok: false, reason: "We couldn't reach the form service from this page." }); });
      } catch (err) { finish({ ok: false, reason: "We couldn't reach the form service from this page." }); }
    });
  }

  /* ---------- forms (all delivered to info@swabud.tech) ---------- */
  function labelFor(form, el) {
    var l = el.id ? form.querySelector('label[for="' + el.id + '"]') : null;
    var t = l ? l.textContent : el.name;
    return t.replace(/\s*\((required|optional)\)\s*/i, "").replace(/\s+/g, " ").trim();
  }
  function collect(form) {
    var data = {}, lines = [];
    Array.prototype.forEach.call(form.elements, function (el) {
      if (!el.name || el.name === "_honey" || el.type === "submit" || el.type === "button") return;
      if ((el.type === "checkbox" || el.type === "radio") && !el.checked) return;
      var v = (el.value || "").trim();
      if (!v) return;
      if (el.name === "consent") { data.consent = "Yes"; return; }
      if (data[el.name]) data[el.name] += ", " + v; else data[el.name] = v;
    });
    Object.keys(data).forEach(function (k) {
      var el = form.elements[k], lab = el && el.length && !el.tagName ? (k.charAt(0).toUpperCase() + k.slice(1)) : (el ? labelFor(form, el) : k);
      lines.push(lab + ": " + data[k]);
    });
    return { data: data, text: lines.join("\n") };
  }
  function emit(form, name, detail) {
    try { form.dispatchEvent(new CustomEvent(name, { detail: detail, bubbles: true })); } catch (e) { /* ignore */ }
  }
  each("form[data-form]", function (form) {
    var errBox = form.querySelector("[data-form-error]");
    var result = form.querySelector(".form-result");
    var okBox = result.querySelector(".ok"), fb = result.querySelector(".fallback");
    var btn = form.querySelector('button[type="submit"]');
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (!form.checkValidity()) {
        errBox.hidden = false;
        errBox.textContent = "Please fill in the fields marked as required. Links must start with https://.";
        var bad = form.querySelector(":invalid");
        if (bad) bad.focus();
        return;
      }
      errBox.hidden = true;
      var honey = form.querySelector('[name="_honey"]');
      var c = collect(form);
      var titleField = form.getAttribute("data-title-field");
      var subject = "SWABUD: " + form.getAttribute("data-subject") + (titleField && c.data[titleField] ? " - " + c.data[titleField] : "");
      function showOk() {
        result.hidden = false; fb.hidden = true; okBox.hidden = false;
        okBox.querySelector("[data-result-title]").textContent = "Sent to " + CONTACT_EMAIL;
        okBox.querySelector("[data-result-text]").textContent = c.data.email
          ? "Thank you. We'll reply to " + c.data.email + " if we need anything else."
          : "Thank you. We read every message.";
        form.reset();
        btn.disabled = false;
        emit(form, "swabud:form-sent", { data: c.data });
      }
      function showFallback(reason) {
        result.hidden = false; okBox.hidden = true; fb.hidden = false;
        fb.querySelector("[data-fallback-text]").textContent = reason + " Please send it by email instead: your message is ready below.";
        fb.querySelector("[data-fallback-body]").textContent = c.text;
        fb.querySelector("[data-fallback-mail]").href = "mailto:" + CONTACT_EMAIL + "?subject=" + encodeURIComponent(subject) + "&body=" + encodeURIComponent(c.text);
        btn.disabled = false;
      }
      if (honey && honey.value) { showOk(); return; }
      emit(form, "swabud:form-submit", { data: c.data, kind: form.getAttribute("data-form") });
      btn.disabled = true;
      result.hidden = false; okBox.hidden = false; fb.hidden = true;
      okBox.querySelector("[data-result-title]").textContent = "Sending...";
      okBox.querySelector("[data-result-text]").textContent = "";
      sendToInbox(c.data, subject).then(function (r) { if (r.ok) showOk(); else showFallback(r.reason); });
    });
  });

  /* ---------- flash messages carried across a page change ---------- */
  var flash = ssTake("swabud-flash");
  if (flash) setTimeout(function () { toast(flash); }, 300);

  /* ---------- footer year ---------- */
  each("[data-year]", function (el) { el.textContent = new Date().getFullYear(); });

  /* ---------- shared helpers for auth.js and profile.js ---------- */
  SW.CONTACT_EMAIL = CONTACT_EMAIL;
  SW.DAY = DAY;
  SW.LABELS = LABELS;
  SW.RANK = RANK;
  SW.phase = phase;
  SW.countdownText = countdownText;
  SW.fineText = fineText;
  SW.fmtNPT = fmtNPT;
  SW.dayParts = dayParts;
  SW.sod = sod;
  SW.toast = toast;
  SW.copyText = copyText;
  SW.getSaved = getSaved;
  SW.setSaved = setSaved;
  SW.paintSaved = paintSaved;
  SW.refreshStatuses = refreshStatuses;
  SW.renderTickers = renderTickers;
  SW.sendToInbox = sendToInbox;
  SW.lsGet = lsGet; SW.lsSet = lsSet; SW.ssSet = ssSet; SW.ssGet = ssGet; SW.ssTake = ssTake;
})();
