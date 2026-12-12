/* SWABUD Nepal map (home page and demand.html).
   "What's happening": open SWABUD listings by province and city, built into the page (window.SWABUD_DEMAND, from build.py map_model()).
   "What students want": request totals by province and category from demand_summary() (supabase/demand.sql), never names or messages.
   On demand.html there is also a request form (#dm-form) and a "most wanted" list (#dm-top). */
(function () {
  "use strict";
  var D = window.SWABUD_DEMAND, SW = window.SWABUD = window.SWABUD || {};
  var map = document.getElementById("dm-map");
  if (!D || !map) return;
  var $ = function (id) { return document.getElementById(id); };
  var form = $("dm-form"), dots = $("dm-dots"), SVGNS = "http://www.w3.org/2000/svg";
  var NAME = {}, CAT = {}, CITY = {};
  D.provinces.forEach(function (p) { NAME[p.id] = p.name; });
  D.cats.forEach(function (c) { CAT[c.id] = c.name; });
  D.cities.forEach(function (c) { CITY[c.id] = c; });
  var view = "supply", sel = "", selCity = "", rows = [], ready = false, offline = false;

  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }
  function each(s, fn) { Array.prototype.forEach.call(document.querySelectorAll(s), fn); }
  function plural(n, one, many) { return n + " " + (n === 1 ? one : many); }

  function demandBy() {
    var m = {}; D.provinces.forEach(function (p) { m[p.id] = { n: 0, cats: {} }; });
    rows.forEach(function (r) { var p = m[r.province]; if (!p) return; var n = Number(r.n) || 0; p.n += n; p.cats[r.category] = (p.cats[r.category] || 0) + n; });
    return m;
  }
  function count(id, dem) { return view === "demand" ? dem[id].n : D.prov[id].local; }

  /* city dots, drawn once */
  var maxCity = Math.max.apply(null, D.cities.map(function (c) { return c.items.length; }).concat([1]));
  D.cities.slice().sort(function (a, b) { return a.items.length - b.items.length; }).forEach(function (c) {
    var n = c.items.length, g = document.createElementNS(SVGNS, "g");
    g.setAttribute("class", "dm-city" + (n ? " has" : ""));
    g.setAttribute("data-city", c.id);
    g.setAttribute("transform", "translate(" + c.x + " " + c.y + ")");
    if (n) { g.setAttribute("tabindex", "0"); g.setAttribute("role", "button"); g.setAttribute("aria-label", c.name + ": " + plural(n, "opportunity", "opportunities")); }
    var r = n ? 13 + Math.round(Math.sqrt(n / maxCity) * 13) : 5;
    g.innerHTML = '<circle r="' + r + '"></circle>' + (n ? '<text class="dm-cnum" dy="0.36em">' + n + "</text>" : "") +
      (n ? '<text class="dm-cname" ' + (c.side === "b" ? 'y="' + (r + 18) + '" text-anchor="middle"' : 'x="' + (c.side === "l" ? -(r + 6) : r + 6) + '" dy="0.35em"' + (c.side === "l" ? ' text-anchor="end"' : "")) + ">" + esc(c.name.replace(/ \(.*\)$/, "")) + "</text>" : "") +
      "<title>" + esc(c.name) + (n ? ": " + plural(n, "opportunity", "opportunities") : ": nothing listed yet") + "</title>";
    dots.appendChild(g);
  });

  function paint() {
    var dem = demandBy(), max = 0, total = 0;
    D.provinces.forEach(function (p) { var n = count(p.id, dem); max = Math.max(max, n); total += n; });
    each(".dm-prov", function (el) {
      var id = el.getAttribute("data-prov"), n = count(id, dem);
      el.setAttribute("data-level", !n ? 0 : Math.max(1, Math.ceil(n / Math.max(1, max) * 4)));
      el.classList.toggle("is-sel", id === sel);
    });
    each(".dm-city", function (g) { g.classList.toggle("is-sel", g.getAttribute("data-city") === selCity); });
    each("[data-pcount]", function (b) { var id = b.getAttribute("data-pcount"); b.textContent = view === "supply" || ready ? String(count(id, dem)) : "–"; });
    each("[data-pick]", function (b) { var on = b.getAttribute("data-pick") === sel; b.classList.toggle("is-on", on); b.setAttribute("aria-pressed", on ? "true" : "false"); });
    map.setAttribute("data-view", view);
    var cities = D.cities.filter(function (c) { return c.items.length; }).length;
    $("dm-total").textContent = view === "demand"
      ? (offline ? "Requests are opening soon" : !ready ? "Loading..." : plural(total, "request", "requests") + " in the last 6 months")
      : plural(cities, "city", "cities") + " with opportunities · " + D.across.length + " open across Nepal";
    $("dm-legend").innerHTML = view === "demand"
      ? '<span class="dm-key"><i data-level="0"></i>No requests yet</span><span class="dm-key"><i data-level="1"></i>Some</span><span class="dm-key"><i data-level="4"></i>Most wanted</span>'
      : '<span class="dm-key"><i class="dm-dotkey"></i>City with opportunities (tap it)</span><span class="dm-key"><i data-level="0"></i>Nothing with a venue here yet</span><span class="dm-key"><i class="dm-sup4"></i>Most opportunities</span>';
    panel(dem);
    if ($("dm-top")) top();
  }

  function list(items, max) {
    return '<ul class="dm-items">' + items.slice(0, max || 99).map(function (i) {
      return '<li><a href="' + esc(i.u) + '">' + esc(i.t) + "</a><span>" + esc(i.c) + (i.w ? " · " + esc(i.w) : "") + "</span></li>";
    }).join("") + "</ul>";
  }
  function askBtn(prov, label) {
    if (form) return '<button class="btn btn-ghost btn-sm" type="button" data-dm-ask="' + esc(prov) + '">' + icon("plus") + esc(label) + "</button>";
    return '<a class="btn btn-ghost btn-sm" href="demand.html?province=' + esc(prov) + '#ask">' + icon("plus") + esc(label) + "</a>";
  }
  function acrossBlock() {
    if (!D.across.length) return "";
    return '<div class="dm-across"><h3>' + icon("globe") + "Open to students anywhere in Nepal (" + D.across.length + ")</h3>" + list(D.across, 4) +
      (D.across.length > 4 ? '<a class="dm-more" href="opportunities.html">See all, plus ' + D.online + " online " + icon("arrow") + "</a>" : "") + "</div>";
  }
  function bars(cats) {
    var l = Object.keys(cats).map(function (k) { return { k: k, n: cats[k] }; }).sort(function (a, b) { return b.n - a.n; });
    if (!l.length) return "";
    var mx = l[0].n;
    return '<ul class="dm-bars">' + l.slice(0, 5).map(function (x) {
      return '<li><span class="dm-bar-l">' + esc(CAT[x.k] || x.k) + '</span><span class="dm-bar"><i style="width:' + Math.max(6, Math.round(x.n / mx * 100)) + '%"></i></span><b>' + x.n + "</b></li>";
    }).join("") + "</ul>";
  }

  function panel(dem) {
    var el = $("dm-panel"), html;
    if (view === "demand") {
      if (!sel) html = '<p class="dm-hint">' + icon("pin") + "Tap a province to see what students there are asking for.</p>";
      else {
        var p = dem[sel];
        html = '<div class="dm-panel-head"><strong>' + esc(NAME[sel]) + " Province</strong>" + askBtn(sel, "Ask for something here") + "</div>" +
          (p.n ? "<h3>Students here want</h3>" + bars(p.cats) : "<p>No requests from " + esc(NAME[sel]) + " yet. Be the first: your request shows organizers that students here are waiting.</p>");
      }
    } else if (selCity) {
      var c = CITY[selCity];
      html = '<div class="dm-panel-head"><div><strong>' + esc(c.name) + "</strong><span class=\"dm-sub\">" + esc(NAME[c.prov]) + " Province · " + plural(c.items.length, "opportunity", "opportunities") + "</span></div>" +
        askBtn(c.prov, "Ask for more here") + "</div>" + list(c.items) + acrossBlock();
    } else if (sel) {
      var cs = D.cities.filter(function (x) { return x.prov === sel && x.items.length; }).sort(function (a, b) { return b.items.length - a.items.length; });
      var local = D.prov[sel].local;
      html = '<div class="dm-panel-head"><div><strong>' + esc(NAME[sel]) + ' Province</strong><span class="dm-sub">' + plural(local, "opportunity", "opportunities") + " with a venue here · " + D.across.length + " open across Nepal</span></div>" +
        askBtn(sel, "Ask for something here") + "</div>" +
        (cs.length ? cs.map(function (x) { return '<div class="dm-cityblock"><h3>' + icon("pin") + esc(x.name) + " <small>" + x.items.length + "</small></h3>" + list(x.items) + "</div>"; }).join("")
          : '<p class="dm-none">Nothing with a venue in ' + esc(NAME[sel]) + " Province right now. That's exactly what this map is for: ask for what you want, and we'll take it to organizers.</p>") +
        acrossBlock();
    } else {
      var top3 = D.cities.filter(function (x) { return x.items.length; }).sort(function (a, b) { return b.items.length - a.items.length; });
      html = '<p class="dm-hint">' + icon("pin") + "Tap a province or a city to see what's open there.</p>" +
        '<div class="dm-citylist">' + top3.map(function (x) { return '<button type="button" class="dm-citybtn" data-goto-city="' + esc(x.id) + '">' + esc(x.name) + " <b>" + x.items.length + "</b></button>"; }).join("") + "</div>" + acrossBlock();
    }
    el.innerHTML = html;
    Array.prototype.forEach.call(el.querySelectorAll("[data-dm-ask]"), function (b) {
      b.addEventListener("click", function () { $("dm-prov").value = b.getAttribute("data-dm-ask"); form.scrollIntoView({ behavior: "smooth", block: "start" }); setTimeout(function () { $("dm-cat").focus({ preventScroll: true }); }, 400); });
    });
    Array.prototype.forEach.call(el.querySelectorAll("[data-goto-city]"), function (b) {
      b.addEventListener("click", function () { pickCity(b.getAttribute("data-goto-city")); });
    });
  }

  function top() {
    var all = {};
    rows.forEach(function (r) { var k = r.province + "|" + r.category; all[k] = (all[k] || 0) + (Number(r.n) || 0); });
    var l = Object.keys(all).map(function (k) { var x = k.split("|"); return { p: x[0], c: x[1], n: all[k] }; }).sort(function (a, b) { return b.n - a.n; }).slice(0, 6);
    $("dm-top").innerHTML = "<h2>Most wanted right now</h2>" + (l.length
      ? "<ol>" + l.map(function (x) { return "<li><span>" + esc(CAT[x.c] || x.c) + " in " + esc(NAME[x.p] || x.p) + "</span><b>" + x.n + "</b></li>"; }).join("") + "</ol>"
      : '<p class="dm-empty">' + (offline ? "Requests open soon." : "No requests yet. Yours will be the first on the map.") + "</p>");
  }

  function load() {
    if (!SW.auth || !SW.auth.pub) { offline = true; paint(); return; }
    SW.auth.pub.rpc("demand_summary").then(function (r) { rows = Array.isArray(r) ? r : []; ready = true; paint(); })
      .catch(function () { offline = true; ready = true; paint(); });
  }

  function setView(v) {
    view = v; selCity = v === "demand" ? "" : selCity;
    each("[data-dm-view]", function (x) { x.setAttribute("aria-pressed", x.getAttribute("data-dm-view") === v ? "true" : "false"); });
    paint();
  }
  function pick(id) { selCity = ""; sel = sel === id ? "" : id; if (sel && form && !$("dm-prov").value) $("dm-prov").value = sel; paint(); }
  function pickCity(id) { var c = CITY[id]; if (!c || !c.items.length) return; if (view !== "supply") setView("supply"); selCity = selCity === id ? "" : id; sel = selCity ? c.prov : sel; paint(); }

  map.addEventListener("click", function (ev) {
    var c = ev.target.closest("[data-city]");
    if (c && view === "supply" && CITY[c.getAttribute("data-city")].items.length) { pickCity(c.getAttribute("data-city")); return; }
    var p = ev.target.closest("[data-prov]"); if (p) pick(p.getAttribute("data-prov"));
  });
  map.addEventListener("keydown", function (ev) {
    if (ev.key !== "Enter" && ev.key !== " ") return;
    var c = ev.target.closest("[data-city]"); if (!c) return; ev.preventDefault(); pickCity(c.getAttribute("data-city"));
  });
  each("[data-pick]", function (b) { b.addEventListener("click", function () { pick(b.getAttribute("data-pick")); }); });
  each("[data-dm-view]", function (b) { b.addEventListener("click", function () { setView(b.getAttribute("data-dm-view")); }); });

  /* request form (demand.html only) */
  if (form) form.addEventListener("submit", function (ev) {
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
      ready = true; offline = false; sel = row.province; selCity = "";
      setView("demand");
      done.innerHTML = icon("check") + "<span>Added to the map. " + (row.email ? "We'll email you when something matching is listed." : "Share this page with classmates so " + esc(NAME[row.province]) + " moves up the list.") + "</span>";
      done.hidden = false;
      $("dm-wants").value = "";
      if (SW.toast) SW.toast("Request added to the map");
    }).catch(function (e) {
      err.textContent = e && e.code === "no_table" ? "Requests are opening soon. Please try again later." : (e && e.message) || "Couldn't add your request. Try again.";
      err.hidden = false;
    }).then(function () { btn.disabled = false; });
  });

  var q = (location.search.match(/[?&]province=([a-z]+)/) || [])[1];
  if (q && NAME[q]) { sel = q; if (form) $("dm-prov").value = q; }
  paint();
  load();
})();
