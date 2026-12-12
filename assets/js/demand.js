/* SWABUD student demand map (demand.html).
   "What students want": request totals by province and category from demand_summary() (supabase/demand.sql), never names or messages.
   "What's on offer": open SWABUD listings that students in each province can join in person, built into the page (window.SWABUD_DEMAND). */
(function () {
  "use strict";
  var D = window.SWABUD_DEMAND, SW = window.SWABUD = window.SWABUD || {};
  var map = document.getElementById("dm-map"), form = document.getElementById("dm-form");
  if (!D || !map || !form) return;
  var $ = function (id) { return document.getElementById(id); };
  var NAME = {}, CAT = {};
  D.provinces.forEach(function (p) { NAME[p.id] = p.name; });
  D.cats.forEach(function (c) { CAT[c.id] = c.name; });
  var view = "demand", sel = "", rows = [], ready = false, offline = false;

  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }
  function each(sel, fn) { Array.prototype.forEach.call(document.querySelectorAll(sel), fn); }

  function byProv() {
    var m = {}; D.provinces.forEach(function (p) { m[p.id] = { n: 0, cats: {} }; });
    rows.forEach(function (r) { var p = m[r.province]; if (!p) return; var n = Number(r.n) || 0; p.n += n; p.cats[r.category] = (p.cats[r.category] || 0) + n; });
    return m;
  }
  function count(id, dem) { return view === "demand" ? dem[id].n : D.supply[id].n; }

  function paint() {
    var dem = byProv(), max = 0, total = 0;
    D.provinces.forEach(function (p) { var n = count(p.id, dem); max = Math.max(max, n); total += n; });
    each(".dm-prov", function (el) {
      var id = el.getAttribute("data-prov"), n = count(id, dem), lvl = !n ? 0 : Math.max(1, Math.ceil(n / Math.max(1, max) * 4));
      el.setAttribute("data-level", lvl);
      el.classList.toggle("is-sel", id === sel);
      el.setAttribute("aria-pressed", id === sel ? "true" : "false");
      el.setAttribute("aria-label", NAME[id] + " Province: " + n + (view === "demand" ? (n === 1 ? " request" : " requests") : " open to join in person"));
    });
    each("[data-num]", function (t) { var id = t.getAttribute("data-num"); t.textContent = ready || view === "supply" ? String(count(id, dem)) : ""; });
    map.setAttribute("data-view", view);
    $("dm-total").textContent = view === "demand"
      ? (offline ? "Requests are opening soon" : !ready ? "Loading..." : total + (total === 1 ? " request" : " requests") + " in the last 6 months")
      : D.anywhere + " more open to everyone online";
    $("dm-legend").innerHTML = view === "demand"
      ? '<span class="dm-key"><i data-level="0"></i>None yet</span><span class="dm-key"><i data-level="1"></i>Some</span><span class="dm-key"><i data-level="4"></i>Most wanted</span>'
      : '<span class="dm-key"><i data-level="0"></i>None</span><span class="dm-key"><i data-level="1"></i>A few</span><span class="dm-key"><i data-level="4"></i>Most</span><span class="dm-note">Counts listings you can join in person there. Online listings are open from anywhere.</span>';
    panel(dem);
    top(dem);
  }

  function bars(cats) {
    var list = Object.keys(cats).map(function (k) { return { k: k, n: cats[k] }; }).sort(function (a, b) { return b.n - a.n; });
    if (!list.length) return "";
    var max = list[0].n;
    return '<ul class="dm-bars">' + list.slice(0, 5).map(function (x) {
      return '<li><span class="dm-bar-l">' + esc(CAT[x.k] || x.k) + '</span><span class="dm-bar"><i style="width:' + Math.max(6, Math.round(x.n / max * 100)) + '%"></i></span><b>' + x.n + "</b></li>";
    }).join("") + "</ul>";
  }

  function panel(dem) {
    var el = $("dm-panel");
    if (!sel) { el.innerHTML = '<p class="dm-hint">' + icon("pin") + "Tap a province to see what students there want and what's open to them.</p>"; return; }
    var p = dem[sel], s = D.supply[sel];
    var want = p.n ? "<h3>Students here want</h3>" + bars(p.cats)
      : "<h3>No requests from " + esc(NAME[sel]) + " yet</h3><p>Be the first. Your request shows organizers that students here are waiting.</p>";
    var offer = s.items.length ? "<h3>Open to join in person (" + s.n + ")</h3><ul class=\"dm-items\">" + s.items.map(function (i) {
      return '<li><a href="' + esc(i.u) + '">' + esc(i.t) + "</a><span>" + esc(i.c) + (i.k ? " · across Nepal" : "") + "</span></li>";
    }).join("") + "</ul>" : "<h3>Nothing to join in person here right now</h3><p>" + D.anywhere + ' listings are online and open from anywhere. <a href="opportunities.html">Browse them</a>.</p>';
    el.innerHTML = '<div class="dm-panel-head"><strong>' + esc(NAME[sel]) + ' Province</strong><button class="btn btn-ghost btn-sm" type="button" data-dm-ask>' + icon("plus") + "Ask for something here</button></div>" +
      '<div class="dm-cols"><div>' + want + "</div><div>" + offer + "</div></div>";
    el.querySelector("[data-dm-ask]").addEventListener("click", function () { $("dm-prov").value = sel; $("dm-cat").focus(); form.scrollIntoView({ behavior: "smooth", block: "start" }); });
  }

  function top(dem) {
    var all = {};
    rows.forEach(function (r) { var k = r.province + "|" + r.category; all[k] = (all[k] || 0) + (Number(r.n) || 0); });
    var list = Object.keys(all).map(function (k) { var x = k.split("|"); return { p: x[0], c: x[1], n: all[k] }; }).sort(function (a, b) { return b.n - a.n; }).slice(0, 6);
    $("dm-top").innerHTML = "<h2>Most wanted right now</h2>" + (list.length
      ? "<ol>" + list.map(function (x) { return "<li><span>" + esc(CAT[x.c] || x.c) + " in " + esc(NAME[x.p] || x.p) + "</span><b>" + x.n + "</b></li>"; }).join("") + "</ol>"
      : '<p class="dm-empty">' + (offline ? "Requests open soon." : "No requests yet. Yours will be the first on the map.") + "</p>");
  }

  function load() {
    if (!SW.auth || !SW.auth.pub) { offline = true; paint(); return; }
    SW.auth.pub.rpc("demand_summary").then(function (r) { rows = Array.isArray(r) ? r : []; ready = true; paint(); })
      .catch(function () { offline = true; ready = true; paint(); });
  }

  /* map interaction */
  function pick(id) { sel = sel === id ? "" : id; if (sel && !$("dm-prov").value) $("dm-prov").value = sel; paint(); }
  map.addEventListener("click", function (ev) { var p = ev.target.closest("[data-prov]"); if (p) pick(p.getAttribute("data-prov")); });
  map.addEventListener("keydown", function (ev) {
    if (ev.key !== "Enter" && ev.key !== " ") return;
    var p = ev.target.closest("[data-prov]"); if (!p) return; ev.preventDefault(); pick(p.getAttribute("data-prov"));
  });
  each("[data-dm-view]", function (b) {
    b.addEventListener("click", function () {
      view = b.getAttribute("data-dm-view");
      each("[data-dm-view]", function (x) { x.setAttribute("aria-pressed", x === b ? "true" : "false"); });
      paint();
    });
  });

  /* request form */
  form.addEventListener("submit", function (ev) {
    ev.preventDefault();
    var err = form.querySelector("[data-dm-error]"), done = form.querySelector("[data-dm-done]");
    var fd = new FormData(form);
    if (fd.get("_honey")) return;
    var row = { province: fd.get("province"), category: fd.get("category"), level: fd.get("level") || "", paid_only: !!fd.get("paid_only"),
      online_ok: !!fd.get("online_ok"), wants: String(fd.get("wants") || "").trim().slice(0, 160), email: String(fd.get("email") || "").trim().toLowerCase().slice(0, 200) };
    var bad = !row.province ? "Choose your province." : !row.category ? "Choose what you want." : (row.email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(row.email)) ? "Check your email address, or leave it empty." : "";
    if (bad) { err.textContent = bad; err.hidden = false; return; }
    err.hidden = true;
    var key = "swabud-asked-" + row.province + "-" + row.category, last = 0;
    try { last = Number(localStorage.getItem(key)) || 0; } catch (e) { /* ignore */ }
    if (Date.now() - last < 86400000) { err.textContent = "You've already asked for this today. Thank you! Try a different category, or come back tomorrow."; err.hidden = false; return; }
    if (!SW.auth || !SW.auth.pub) { err.textContent = "Requests are opening soon. Please try again later."; err.hidden = false; return; }
    var btn = form.querySelector("button[type=submit]"); btn.disabled = true;
    SW.auth.pub.insert("demand_requests", row).then(function () {
      try { localStorage.setItem(key, String(Date.now())); } catch (e) { /* ignore */ }
      rows.push({ province: row.province, category: row.category, paid_only: row.paid_only, n: 1 });
      ready = true; offline = false; sel = row.province; view = "demand";
      each("[data-dm-view]", function (x) { x.setAttribute("aria-pressed", x.getAttribute("data-dm-view") === "demand" ? "true" : "false"); });
      paint();
      done.innerHTML = icon("check") + "<span>Added to the map. " + (row.email ? "We'll email you when something matching is listed." : "Share this page with classmates so " + esc(NAME[row.province]) + " moves up the list.") + "</span>";
      done.hidden = false;
      form.querySelector("#dm-wants").value = "";
      if (SW.toast) SW.toast("Request added to the map");
    }).catch(function (e) {
      err.textContent = e && e.code === "no_table" ? "Requests are opening soon. Please try again later." : (e && e.message) || "Couldn't add your request. Try again.";
      err.hidden = false;
    }).then(function () { btn.disabled = false; });
  });

  var q = (location.search.match(/[?&]province=([a-z]+)/) || [])[1];
  if (q && NAME[q]) { sel = q; $("dm-prov").value = q; }
  paint();
  load();
})();
