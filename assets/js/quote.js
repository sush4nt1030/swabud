/* SWABUD quote checker (quote.html): compares a study-abroad consultancy's bill with the official fees in window.SWABUD_COSTS
   (built from _source/build.py). Everything runs on the visitor's device; nothing typed here is sent anywhere. */
(function () {
  "use strict";
  var D = window.SWABUD_COSTS, form = document.getElementById("qc-form");
  if (!D || !form) return;
  var $ = function (id) { return document.getElementById(id); };
  var linesEl = $("qc-lines"), out = $("qc-result");
  var SYM = { GBP: "£", USD: "$", EUR: "€", AUD: "A$", CAD: "C$", JPY: "¥", NPR: "Rs " };
  var MARKUP = 0.25, SLACK = 1000; /* a line is "marked up" when it is over the official cost by 25% and by more than Rs 1,000 */
  var typed = {};

  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }
  function rs(n) { return "Rs " + Math.round(n).toLocaleString("en-IN"); }
  function num(v) { var n = Number(String(v || "").replace(/[^\d.]/g, "")); return isFinite(n) && n > 0 ? n : 0; }
  function orig(l, mult) { var a = l.amt * (mult || 1); return (SYM[l.cur] || l.cur + " ") + a.toLocaleString("en-IN"); }

  function country() { var id = $("qc-country").value; return D.countries.filter(function (c) { return c.id === id; })[0] || D.countries[0]; }
  function lines() {
    var c = country(), years = Number($("qc-years").value) || 1, t = $("qc-test").value;
    var all = c.lines.map(function (l) { return Object.assign({ mult: l.per === "year" ? years : 1 }, l); });
    all = all.concat(D.common.map(function (l) { return Object.assign({ mult: 1 }, l); }));
    if (t && D.tests[t]) all.push(Object.assign({ mult: 1 }, D.tests[t]));
    all.forEach(function (l) { l.npr = l.amt * l.mult * (D.rates[l.cur] || 1); });
    return all;
  }

  function drawLines() {
    var c = country();
    $("qc-years").closest("[data-qc-years]").hidden = !c.lines.some(function (l) { return l.per === "year"; });
    var rows = lines().map(function (l) {
      var key = c.id + ":" + l.id + ":" + l.label;
      return '<div class="qc-row" role="row">' +
        '<div class="qc-item" role="cell"><strong>' + esc(l.label) + '</strong><a href="' + esc(l.url) + '" target="_blank" rel="noopener noreferrer">Official page ' + icon("external") + "</a>" +
        '<small>' + esc(l.note) + "</small></div>" +
        '<div class="qc-off" role="cell"><span class="qc-k">Official</span><b>' + rs(l.npr) + "</b>" +
        (l.cur !== "NPR" ? "<small>" + esc(orig(l, l.mult)) + (l.mult > 1 ? " (" + l.mult + " years)" : "") + "</small>" : "") + "</div>" +
        '<div class="qc-in" role="cell"><label class="qc-k" for="qc-' + esc(l.id) + '">They asked</label>' +
        '<input class="input" id="qc-' + esc(l.id) + '" data-key="' + esc(key) + '" inputmode="numeric" placeholder="Rs" value="' + esc(typed[key] || "") + '"></div>' +
        '<div class="qc-diff" role="cell" data-diff="' + esc(key) + '"></div></div>';
    }).join("");
    linesEl.innerHTML = '<div class="qc-row qc-headrow" role="row"><span role="columnheader">Cost</span><span role="columnheader">Official</span><span role="columnheader">They asked</span><span role="columnheader">Difference</span></div>' + rows +
      (c.extra ? '<p class="qc-extra">' + icon("alert") + "<span>" + esc(c.extra) + "</span></p>" : "");
    calc();
  }

  function calc() {
    var c = country(), L = lines(), offTotal = 0, askTotal = 0, offOfAsked = 0, over = [], filled = 0;
    L.forEach(function (l) {
      var key = c.id + ":" + l.id + ":" + l.label, ask = num(typed[key]), cell = linesEl.querySelector('[data-diff="' + key.replace(/"/g, '\\"') + '"]');
      offTotal += l.npr;
      if (!ask) { if (cell) { cell.className = "qc-diff"; cell.innerHTML = ""; } return; }
      filled++; askTotal += ask; offOfAsked += l.npr;
      var gap = ask - l.npr, bad = gap > SLACK && gap > l.npr * MARKUP;
      if (bad) over.push({ l: l, ask: ask, gap: gap });
      if (cell) {
        cell.className = "qc-diff " + (bad ? "is-bad" : gap > SLACK ? "is-warn" : "is-ok");
        cell.innerHTML = (gap > 0 ? "+" : gap < 0 ? "−" : "") + rs(Math.abs(gap)) +
          "<small>" + (bad ? Math.round(gap / l.npr * 100) + "% over" : gap > SLACK ? "a little over" : "about right") + "</small>";
      }
    });
    var service = num($("qc-service").value), total = num($("qc-total").value);
    var bad = Array.prototype.map.call(form.querySelectorAll('input[name="bad"]:checked'), function (i) { return i.value; });
    var badItems = D.bad.filter(function (b) { return bad.indexOf(b.id) !== -1; });

    if (!filled && !total && !service && !badItems.length) {
      out.innerHTML = '<div class="qc-empty">' + icon("coin") + "<div><strong>Official costs for " + esc(c.name) + ": " + rs(offTotal) + "</strong>" +
        "<p>That is everything above added up, paid directly on the official sites. Enter what the consultancy asked for to see the difference.</p></div></div>";
      return;
    }

    var level = "ok", head, parts = [];
    var extraFromTotal = total ? total - offTotal - service : 0;
    if (badItems.length) level = "bad";
    if (over.length) level = "bad";
    if (total && extraFromTotal > Math.max(SLACK, offTotal * MARKUP)) level = "bad";
    else if (level === "ok" && (askTotal - offOfAsked > SLACK * 3)) level = "warn";

    if (filled) {
      parts.push('<li><span>Official cost of the lines you entered</span><b>' + rs(offOfAsked) + "</b></li>" +
        '<li><span>What they asked for those lines</span><b>' + rs(askTotal) + "</b></li>" +
        '<li class="qc-sum"><span>Extra on top of official fees</span><b>' + rs(Math.max(0, askTotal - offOfAsked)) + "</b></li>");
    }
    if (total) {
      parts.push('<li><span>Package total they asked for</span><b>' + rs(total) + "</b></li>" +
        '<li><span>All official costs above' + (service ? " + their stated service fee" : "") + '</span><b>' + rs(offTotal + service) + "</b></li>" +
        '<li class="qc-sum"><span>Unexplained amount in the package</span><b>' + rs(Math.max(0, extraFromTotal)) + "</b></li>");
    }
    if (service && !total) parts.push('<li><span>Their own service fee</span><b>' + rs(service) + "</b></li>");

    head = level === "bad" ? "You may be overcharged" : level === "warn" ? "A little above official fees" : "Close to the official fees";
    var lead = level === "bad" ? "Some of what you were asked for is well above the official fees, or shouldn't be charged at all. Ask for an itemised bill before you pay."
      : level === "warn" ? "Small differences can come from bank rates or card charges. Ask what the extra covers."
      : "These amounts are in line with the official fees. Still ask for a receipt for every payment.";

    var overList = over.map(function (o) {
      return "<li>" + icon("alert") + "<span><strong>" + esc(o.l.label) + ":</strong> asked " + rs(o.ask) + ", official " + rs(o.l.npr) + ". You can pay this yourself on the <a href=\"" + esc(o.l.url) + "\" target=\"_blank\" rel=\"noopener noreferrer\">official page</a>.</span></li>";
    }).join("");
    var badList = badItems.map(function (b) { return "<li>" + icon("alert") + "<span><strong>" + esc(b.label) + ":</strong> " + esc(b.why) + "</span></li>"; }).join("");

    var ask = ["Could you send me an itemised bill for my " + c.name + " application, showing each official fee and your service fee separately?"];
    over.forEach(function (o) { ask.push("- " + o.l.label + ": you asked " + rs(o.ask) + ", but the official fee is about " + rs(o.l.npr) + ". What is the difference for?"); });
    if (total && extraFromTotal > SLACK) ask.push("- The package is " + rs(total) + ". Official fees come to about " + rs(offTotal) + (service ? " plus your " + rs(service) + " service fee" : "") + ". What is the remaining " + rs(extraFromTotal) + " for?");
    badItems.forEach(function (b) { ask.push("- Why is there a charge for: " + b.label.toLowerCase() + "?"); });
    ask.push("Please also share your licence number from the Ministry of Education, Science and Technology. Thank you.");
    var msg = ask.join("\n");

    out.innerHTML = '<div class="qc-verdict is-' + level + '">' + icon(level === "ok" ? "check" : "alert") + "<div><strong>" + head + "</strong><p>" + lead + "</p></div></div>" +
      (parts.length ? '<ul class="qc-sums">' + parts.join("") + "</ul>" : "") +
      (overList || badList ? '<ul class="qc-flags">' + overList + badList + "</ul>" : "") +
      '<div class="qc-ask"><div class="qc-ask-head"><strong>Ask them in writing</strong><button class="btn btn-ghost btn-sm" type="button" data-copy-msg>' + icon("send") + "Copy message</button></div>" +
      '<pre id="qc-msg">' + esc(msg) + "</pre></div>";
    out.querySelector("[data-copy-msg]").addEventListener("click", function () {
      var done = function () { if (window.SWABUD && SWABUD.toast) SWABUD.toast("Message copied. Paste it into your chat or email."); };
      if (navigator.clipboard) navigator.clipboard.writeText(msg).then(done, function () { });
    });
  }

  linesEl.addEventListener("input", function (ev) {
    var k = ev.target.getAttribute("data-key"); if (!k) return;
    typed[k] = ev.target.value; calc();
  });
  ["qc-country", "qc-years", "qc-test"].forEach(function (id) { $(id).addEventListener("change", drawLines); });
  form.addEventListener("input", function (ev) { if (!ev.target.getAttribute("data-key")) calc(); });
  form.addEventListener("change", function (ev) { if (ev.target.name === "bad") calc(); });
  form.addEventListener("submit", function (ev) { ev.preventDefault(); });
  var pre = (location.search.match(/[?&]country=([a-z]{2})/) || [])[1];
  if (pre && D.countries.some(function (c) { return c.id === pre; })) $("qc-country").value = pre;
  drawLines();
})();
