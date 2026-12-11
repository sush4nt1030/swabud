/* SWABUD Nepali dates (Bikram Sambat, B.S.).
   Converts a date in the Gregorian calendar (YYYY-MM-DD) to B.S. and fills it into the page:
   - <span data-bs="2026-12-19"></span>       -> पुस ४, २०८३
   - <span data-bs="..." data-bs-en></span>   -> 4 Poush 2083
   - <span data-bs="..." data-bs-short></span> -> पुस ४
   - <span data-bs-today></span>              -> today's date in Nepal, in B.S.
   - <dd data-bs-dates="deadline|start|end">  -> "Apply by पुस ४, २०८३ · Runs पुस २३ to २५, २०८३"
   Month lengths for 2082 to 2090 B.S. come from the nepali-date-converter table, checked against known dates
   (1 Baisakh 2082 = 14 Apr 2025, Vijaya Dashami 2082 = 16 Asoj = 2 Oct 2025, 1 Baisakh 2083 = 14 Apr 2026).
   Dates outside that range are left blank rather than guessed. */
(function () {
  "use strict";
  var SW = window.SWABUD = window.SWABUD || {};
  var FIRST_YEAR = 2082, FIRST_DAY = Date.UTC(2025, 3, 14); /* 1 Baisakh 2082 */
  var DAYS = [
    [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30], /* 2082 */
    [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30], /* 2083 */
    [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 30, 30], /* 2084 */
    [31, 32, 31, 32, 30, 31, 30, 30, 29, 30, 30, 30], /* 2085 */
    [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30], /* 2086 */
    [31, 31, 32, 31, 31, 31, 30, 30, 29, 30, 30, 30], /* 2087 */
    [30, 31, 32, 32, 30, 31, 30, 30, 29, 30, 30, 30], /* 2088 */
    [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30], /* 2089 */
    [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30]  /* 2090 */
  ];
  var NE = ["बैशाख", "जेठ", "असार", "साउन", "भदौ", "असोज", "कात्तिक", "मंसिर", "पुस", "माघ", "फागुन", "चैत"];
  var EN = ["Baisakh", "Jestha", "Asar", "Saun", "Bhadau", "Asoj", "Kartik", "Mangsir", "Poush", "Magh", "Falgun", "Chait"];
  var DIGITS = "०१२३४५६७८९";
  var NPT = 345 * 60000;

  function nd(n) { return String(n).replace(/[0-9]/g, function (c) { return DIGITS[c]; }); }
  function parse(iso) {
    var p = String(iso || "").split("-").map(Number);
    return p.length === 3 && p[0] ? Date.UTC(p[0], p[1] - 1, p[2]) : null;
  }
  /* "2026-12-19" -> { y: 2083, m: 8 (0 = Baisakh), d: 4 } or null */
  function toBS(iso) {
    var t = parse(iso);
    if (t === null) return null;
    var left = Math.round((t - FIRST_DAY) / 86400000);
    if (left < 0) return null;
    for (var yi = 0; yi < DAYS.length; yi++) {
      for (var m = 0; m < 12; m++) {
        if (left < DAYS[yi][m]) return { y: FIRST_YEAR + yi, m: m, d: left + 1 };
        left -= DAYS[yi][m];
      }
    }
    return null;
  }
  function text(iso, english) {
    var b = toBS(iso);
    if (!b) return "";
    return english ? b.d + " " + EN[b.m] + " " + b.y : NE[b.m] + " " + nd(b.d) + ", " + nd(b.y);
  }
  /* a range such as पुस २३ to २५, २०८३ */
  function range(a, z) {
    var x = toBS(a), y = toBS(z);
    if (!x) return "";
    if (!y || a === z) return text(a);
    if (x.y === y.y && x.m === y.m) return NE[x.m] + " " + nd(x.d) + " देखि " + nd(y.d) + ", " + nd(x.y);
    if (x.y === y.y) return NE[x.m] + " " + nd(x.d) + " देखि " + NE[y.m] + " " + nd(y.d) + ", " + nd(x.y);
    return text(a) + " देखि " + text(z);
  }
  function todayISO() { return new Date(Date.now() + NPT).toISOString().slice(0, 10); }

  /* only touch the page when the text really changes, so the observer below doesn't loop */
  function set(el, t) { if (el.textContent !== t) el.textContent = t; if (el.hidden !== !t) el.hidden = !t; }
  function paint(scope) {
    scope = scope || document;
    Array.prototype.forEach.call(scope.querySelectorAll("[data-bs]"), function (el) {
      var iso = el.getAttribute("data-bs"), b = toBS(iso);
      var t = el.hasAttribute("data-bs-short") ? (b ? NE[b.m] + " " + nd(b.d) : "") : text(iso, el.hasAttribute("data-bs-en"));
      set(el, t);
    });
    Array.prototype.forEach.call(scope.querySelectorAll("[data-bs-today]"), function (el) {
      var t = text(todayISO());
      set(el, t ? "आज " + t : "");
    });
    Array.prototype.forEach.call(scope.querySelectorAll("[data-bs-dates]"), function (el) {
      var p = el.getAttribute("data-bs-dates").split("|"), parts = [];
      if (p[0] && toBS(p[0])) parts.push("Apply by " + text(p[0]));
      if (p[1] && toBS(p[1])) parts.push((p[2] && p[2] !== p[1] ? "Runs " : "On ") + range(p[1], p[2] || p[1]));
      var t = parts.join(" · ");
      if (el.textContent !== t) el.textContent = t;
      var row = el.closest("[data-bs-row]");
      if (row && row.hidden !== !t) row.hidden = !t;
    });
  }

  SW.toBS = toBS;
  SW.bsText = text;
  SW.bsRange = range;
  SW.paintBS = paint;
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", function () { paint(); });
  else paint();
  /* live.js draws listings after load: paint them when they appear */
  if (window.MutationObserver) {
    var pending = false;
    new MutationObserver(function () {
      if (pending) return;
      pending = true;
      setTimeout(function () { pending = false; paint(); }, 60);
    }).observe(document.documentElement, { childList: true, subtree: true });
  }
})();
