/* SWABUD notice-board poster (poster.html): builds a printable A4 poster of open opportunities for one college,
   with a QR code per listing (vendor/qrcode.js, MIT) and deadlines in A.D. and B.S. (nepali-date.js fills [data-bs]).
   Each QR link carries ?src=<college> so scans can be counted (auth.js logs them to poster_scans; no personal data). */
(function () {
  "use strict";
  var D = window.SWABUD_POSTER, SW = window.SWABUD = window.SWABUD || {};
  var sheet = document.getElementById("pm-sheet"), form = document.getElementById("pm-form");
  if (!D || !sheet || !form || typeof window.qrcode !== "function") return;
  var $ = function (id) { return document.getElementById(id); };
  var PROV = {};
  Array.prototype.forEach.call($("pm-prov").options, function (o) { if (o.value) PROV[o.value] = o.textContent; });
  var MON = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  var VERB = { Closes: "Apply by", Opens: "Opens", Starts: "Starts", Ends: "Ends" };

  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function slug(s) { return String(s || "").toLowerCase().normalize("NFKD").replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 60).replace(/-+$/, ""); }
  function fd(iso) { var p = iso.split("-"); return Number(p[2]) + " " + MON[Number(p[1]) - 1] + " " + p[0]; }
  function qr(url, cls) {
    var q = window.qrcode(0, "M"); q.addData(url); q.make();
    return '<span class="' + cls + '">' + q.createSvgTag({ cellSize: 4, margin: 0, scalable: true, alt: "QR code" }) + "</span>";
  }

  function pick() {
    var prov = $("pm-prov").value, n = Number($("pm-n").value) || 8;
    var cats = Array.prototype.map.call(form.querySelectorAll('input[name="cats"]:checked'), function (i) { return i.value; });
    var today = new Date().toISOString().slice(0, 10);
    function score(it) {
      var p = it.p;
      if (prov && p.indexOf(prov) !== -1 && p.indexOf("across") === -1) return 0;
      if (p.indexOf("across") !== -1) return 1;
      if (p.indexOf("anywhere") !== -1) return 2;
      if (!prov) return 1;
      return 9; /* in person in another province: left off */
    }
    var list = D.items.filter(function (it) { return score(it) < 9 && !(it.d && it.d < today && it.v === "Closes"); });
    function order(a, b) {
      var sa = score(a), sb = score(b); if (sa !== sb) return sa - sb;
      var da = a.d || "9999", db = b.d || "9999"; return da < db ? -1 : da > db ? 1 : 0;
    }
    var chosen = cats.length ? list.filter(function (it) { return cats.indexOf(it.c) !== -1; }).sort(order) : [];
    var rest = list.filter(function (it) { return chosen.indexOf(it) === -1; }).sort(order);
    /* keep the mix varied: no more than 3 of one category unless the student asked for it */
    var per = {}, out = chosen.slice(0, n);
    rest.forEach(function (it) {
      if (out.length >= n) return;
      per[it.c] = (per[it.c] || 0) + 1;
      if (per[it.c] <= 3 || cats.indexOf(it.c) !== -1) out.push(it);
    });
    rest.forEach(function (it) { if (out.length < n && out.indexOf(it) === -1) out.push(it); });
    return out.slice(0, n);
  }

  function draw() {
    var campus = $("pm-campus").value.trim(), prov = $("pm-prov").value, src = slug(campus) || "poster";
    if (src.length < 2) src = "poster";
    var tag = "?src=" + encodeURIComponent(src);
    var items = pick();
    var rows = items.map(function (it) {
      var when = it.d ? '<span class="ps-when"><b>' + esc(VERB[it.v] || it.v) + " " + fd(it.d) + '</b><span data-bs="' + esc(it.d) + '" data-bs-short></span></span>'
        : '<span class="ps-when"><b>' + (it.st === "rolling" ? "Open all year" : "Dates on the listing") + "</b></span>";
      return '<li class="ps-item">' + qr(D.site + "/opportunities/" + it.s + ".html" + tag, "ps-qr") +
        '<div class="ps-text"><span class="ps-cat">' + esc(it.cl) + (it.f ? " · Free" : "") + "</span>" +
        "<strong>" + esc(it.t) + "</strong><span class=\"ps-org\">" + esc(it.o) + " · " + esc(it.pl) + "</span>" + when + "</div></li>";
    }).join("");
    var place = campus ? esc(campus) : prov ? esc(PROV[prov]) + " Province" : "students in Nepal";
    sheet.innerHTML =
      '<div class="ps-head"><div><img class="ps-logo" src="assets/img/logo-wordmark.svg" alt="SWABUD" width="148" height="22">' +
      '<p class="ps-kicker">Open now for ' + place + "</p><h2>Opportunities you can apply for this month</h2></div>" +
      '<div class="ps-main">' + qr(D.site + "/" + tag, "ps-qr ps-qr-main") + "<span>Scan for all verified opportunities</span></div></div>" +
      (items.length ? '<ol class="ps-list">' + rows + "</ol>" : '<p class="ps-empty">No open opportunities match these choices right now. Try fewer focus areas.</p>') +
      '<div class="ps-foot"><span><b>swabud.tech</b> · Free for every student · Checked against official sources</span><span>Updated ' + fd(D.built) + ' · <span data-bs="' + D.built + '" data-bs-short></span></span></div>' +
      '<p class="ps-small">Always confirm details on the organizer\'s official website. Never pay anyone to "confirm your selection".</p>';
    if (SW.paintBS) SW.paintBS(sheet);
    document.title = (campus ? campus + " · " : "") + "SWABUD notice-board poster";
  }

  function board() {
    var el = $("pm-board"); if (!el) return;
    if (!SW.auth || !SW.auth.pub) { el.innerHTML = '<li class="pm-board-empty">The leaderboard opens soon.</li>'; return; }
    SW.auth.pub.rpc("poster_leaderboard").then(function (r) {
      r = (Array.isArray(r) ? r : []).filter(function (x) { return x.src && x.src !== "poster"; });
      el.innerHTML = r.length ? r.slice(0, 10).map(function (x, i) {
        var name = x.src.split("-").map(function (w) { return w.charAt(0).toUpperCase() + w.slice(1); }).join(" ");
        return '<li><span class="pm-rank">' + (i + 1) + "</span><span>" + esc(name) + "</span><b>" + x.n + (Number(x.n) === 1 ? " scan" : " scans") + "</b></li>";
      }).join("") : '<li class="pm-board-empty">No scans yet. Print a poster for your college and be first on the board.</li>';
    }).catch(function () { el.innerHTML = '<li class="pm-board-empty">The leaderboard opens soon.</li>'; });
  }

  /* scale the A4 preview to fit the screen (printing always uses the real size) */
  var stage = sheet.parentNode;
  function fit() { var w = stage.clientWidth - 32, full = 794; sheet.style.zoom = w < full ? String(Math.max(0.35, w / full)) : ""; }
  window.addEventListener("resize", fit);
  fit();

  var t;
  form.addEventListener("input", function () { clearTimeout(t); t = setTimeout(draw, 150); });
  form.addEventListener("change", draw);
  form.addEventListener("submit", function (ev) { ev.preventDefault(); });
  $("pm-print").addEventListener("click", function () {
    if (!$("pm-campus").value.trim() && !window.confirm("Add your college name first so scans from your poster are counted for your college. Print anyway?")) { $("pm-campus").focus(); return; }
    draw(); window.print();
  });
  draw();
  board();
})();
