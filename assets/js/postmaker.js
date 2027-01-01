/* SWABUD post maker.
   Turns a listing (or the next deadlines) into a branded image for Instagram, Facebook or WhatsApp Status,
   drawn in the browser on a <canvas>: no server, no upload.
   - Listing pages: a "Make a post" button carries the listing's details in data-post (JSON).
   - Opportunities page: a "Make a deadlines post" button (data-post-roundup) uses window.SWABUD_DATA (data.js).
   Sizes: square post 1080 x 1080 and Story 1080 x 1920. Styles: Navy, Lime and Light. */
(function () {
  "use strict";
  var SW = window.SWABUD = window.SWABUD || {};
  var SCRIPT = document.currentScript && document.currentScript.src;
  var BASE = SCRIPT ? SCRIPT.replace(/assets\/js\/postmaker\.js.*$/, "") : "";
  var DAY = 86400000, NPT = 345 * 60000;
  var MON = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  var SIZES = { square: [1080, 1080], story: [1080, 1920] };
  var THEMES = {
    navy: { bg: "#101C30", ink: "#F3F6FA", muted: "#A8B5C7", accent: "#C6F36A", blockBg: "#C6F36A", blockInk: "#101C30", blockMuted: "#2B4206", line: "rgba(255,255,255,0.14)", dot: "rgba(255,255,255,0.07)", logo: "white" },
    lime: { bg: "#C6F36A", ink: "#101C30", muted: "#2B3B54", accent: "#101C30", blockBg: "#101C30", blockInk: "#F3F6FA", blockMuted: "#C6F36A", line: "rgba(16,28,48,0.18)", dot: "rgba(16,28,48,0.08)", logo: "navy" },
    light: { bg: "#F4F7FA", ink: "#101C30", muted: "#56657A", accent: "#3B6609", blockBg: "#101C30", blockInk: "#F3F6FA", blockMuted: "#C6F36A", line: "rgba(16,28,48,0.14)", dot: "rgba(16,28,48,0.06)", logo: "navy" }
  };
  var F = { display: '"Unbounded", "Arial Black", sans-serif', body: '"Manrope", "Segoe UI", sans-serif', mono: '"JetBrains Mono", Menlo, Consolas, monospace' };

  /* ---------- helpers ---------- */
  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }
  function ymd(s) { var p = String(s || "").split("-").map(Number); return p.length === 3 && p[0] ? { y: p[0], m: p[1] - 1, d: p[2] } : null; }
  function fdate(s) { var x = ymd(s); return x ? x.d + " " + MON[x.m] + " " + x.y : ""; }
  function fts(t) { var x = new Date(t + NPT); return x.getUTCDate() + " " + MON[x.getUTCMonth()] + " " + x.getUTCFullYear(); }
  function phase(o) {
    var d = { base: o.b, opens: o.op, deadline: o.dl, start: o.st, end: o.en };
    return SW.phase ? SW.phase(d) : { s: o.b || "open", t: null, v: "", done: "" };
  }
  function toast(m) { if (SW.toast) SW.toast(m); }
  function slugify(s) { return String(s || "swabud").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 60) || "swabud"; }

  var logos = {};
  function logo(kind) {
    if (!logos[kind]) {
      logos[kind] = new Promise(function (resolve) {
        var img = new Image();
        img.onload = function () { resolve(img); };
        img.onerror = function () { resolve(null); };
        img.src = BASE + "assets/img/logo-wordmark" + (kind === "white" ? "-white" : "") + ".svg";
      });
    }
    return logos[kind];
  }
  var fontsReady;
  function fonts() {
    if (!fontsReady) {
      var list = ["700 80px Unbounded", "600 40px Unbounded", "600 32px Manrope", "800 32px Manrope", "500 24px 'JetBrains Mono'"];
      fontsReady = document.fonts && document.fonts.load
        ? Promise.race([Promise.all(list.map(function (f) { return document.fonts.load(f).catch(function () {}); })), new Promise(function (r) { setTimeout(r, 2500); })])
        : Promise.resolve();
    }
    return fontsReady;
  }

  /* ---------- canvas drawing ---------- */
  function setFont(ctx, weight, size, family, spacing) {
    ctx.font = weight + " " + size + "px " + family;
    if ("letterSpacing" in ctx) ctx.letterSpacing = (spacing || 0) + "px";
  }
  function rrect(ctx, x, y, w, h, r) {
    ctx.beginPath();
    ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r);
    ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath();
  }
  function wrap(ctx, text, maxW) {
    var words = String(text || "").split(/\s+/).filter(Boolean), lines = [], line = "";
    words.forEach(function (w) {
      var test = line ? line + " " + w : w;
      if (ctx.measureText(test).width <= maxW || !line) line = test;
      else { lines.push(line); line = w; }
    });
    if (line) lines.push(line);
    return lines;
  }
  function clip(ctx, text, maxW) {
    text = String(text || "");
    if (ctx.measureText(text).width <= maxW) return text;
    while (text.length > 1 && ctx.measureText(text + "…").width > maxW) text = text.slice(0, -1);
    return text.replace(/[\s,.;:·-]+$/, "") + "…";
  }
  function limitLines(ctx, lines, max, maxW) {
    if (lines.length <= max) return lines;
    var out = lines.slice(0, max);
    out[max - 1] = clip(ctx, out[max - 1] + " " + lines.slice(max).join(" "), maxW);
    return out;
  }
  function background(ctx, W, H, th) {
    ctx.fillStyle = th.bg; ctx.fillRect(0, 0, W, H);
    ctx.fillStyle = th.dot;
    for (var y = 18; y < H; y += 30) for (var x = 18; x < W; x += 30) { ctx.fillRect(x, y, 3, 3); }
  }
  function brackets(ctx, W, H, pad, th) {
    var L = 130, T = 10, o = pad - 34;
    ctx.fillStyle = th.accent;
    ctx.fillRect(o, o, L, T); ctx.fillRect(o, o, T, L);
    ctx.fillRect(W - o - L, H - o - T, L, T); ctx.fillRect(W - o - T, H - o - L, T, L);
  }
  function header(ctx, W, pad, top, th, img, chip) {
    var lh = 44;
    if (img) ctx.drawImage(img, pad, top, lh * (1674 / 243), lh);
    else { setFont(ctx, "700", 40, F.display); ctx.fillStyle = th.ink; ctx.textBaseline = "top"; ctx.fillText("SWABUD", pad, top); }
    if (!chip) return;
    setFont(ctx, "600", 24, F.mono, 2);
    var tw = ctx.measureText(chip).width, cw = tw + 74, ch = 52, cx = W - pad - cw, cy = top - 4;
    rrect(ctx, cx, cy, cw, ch, 26); ctx.fillStyle = th.blockBg; ctx.fill();
    ctx.fillStyle = th.blockInk; ctx.beginPath(); ctx.arc(cx + 30, cy + ch / 2, 7, 0, Math.PI * 2); ctx.fill();
    ctx.textBaseline = "middle"; ctx.fillText(chip, cx + 50, cy + ch / 2 + 1);
  }
  function footer(ctx, W, H, pad, bottom, th, url) {
    var y = H - bottom;
    ctx.fillStyle = th.line; ctx.fillRect(pad, y - 74, W - pad * 2, 2);
    ctx.textBaseline = "alphabetic";
    setFont(ctx, "600", 30, F.display); ctx.fillStyle = th.ink;
    ctx.fillText("swabud.tech", pad, y - 6);
    setFont(ctx, "500", 22, F.mono, 1); ctx.fillStyle = th.muted;
    var tag = url || "Discover. Connect. Grow.";
    tag = clip(ctx, tag, W - pad * 2 - 300);
    ctx.fillText(tag, W - pad - ctx.measureText(tag).width, y - 8);
  }

  /* the big countdown block, e.g. "8 days left to apply" */
  function countdownParts(o) {
    var ph = phase(o), now = Date.now();
    var labels = { Closes: "left to apply", Opens: "until it opens", Starts: "until it starts", Ends: "left · happening now" };
    if (ph.t) {
      var left = ph.t - now, n, unit;
      if (left >= DAY) { n = Math.floor(left / DAY); unit = n === 1 ? "day" : "days"; }
      else { n = Math.max(1, Math.floor(left / 3600000)); unit = n === 1 ? "hour" : "hours"; }
      var sub = ph.v === "Closes" ? "Apply by " + fts(ph.t - 1) : ph.v === "Opens" ? "Opens " + fts(ph.t) : ph.v === "Ends" ? "Ends " + fts(ph.t - 1) : "Starts " + fts(ph.t);
      return { big: String(n), unit: unit + " " + (labels[ph.v] || "to go"), sub: sub, status: ph.s };
    }
    var word = { rolling: "Always open", recurring: "Opens yearly", closed: ph.done || "Closed", open: "Open now", upcoming: "Coming soon" }[ph.s] || "Open now";
    return { big: "", unit: word, sub: "", status: ph.s };
  }
  var CHIP = { open: "OPEN", closing: "CLOSING SOON", live: "HAPPENING NOW", upcoming: "UPCOMING", rolling: "ALWAYS OPEN", recurring: "OPENS YEARLY", closed: "CLOSED" };

  function drawListing(ctx, W, H, th, img, o) {
    var story = H > W, pad = 96, top = story ? 210 : 96, bottom = story ? 250 : 92;
    var maxW = W - pad * 2, cd = countdownParts(o);
    background(ctx, W, H, th); brackets(ctx, W, H, story ? pad : pad, th);
    header(ctx, W, pad, top, th, img, CHIP[cd.status] || "");

    /* facts, from the bottom up */
    var facts = [];
    if (o.w && o.w.toLowerCase().indexOf(cd.unit.toLowerCase()) === -1) facts.push(["WHEN", o.w]);
    var where = o.loc && o.loc !== o.mode ? o.loc : (o.mode || "");
    if (where) facts.push(["WHERE", where]);
    facts.push(["COST", o.f ? "Free" : "See details"]);
    if (story && o.lv) facts.push(["LEVEL", o.lv]);
    var rowH = story ? 66 : 54, factsH = facts.length * rowH;
    var footTop = H - bottom - 74;
    var factsTop = footTop - (story ? 56 : 40) - factsH;
    setFont(ctx, "500", story ? 24 : 21, F.mono, 2);
    var labW = story ? 170 : 150;
    facts.forEach(function (f, i) {
      var y = factsTop + i * rowH;
      ctx.textBaseline = "middle";
      setFont(ctx, "500", story ? 24 : 21, F.mono, 2); ctx.fillStyle = th.muted; ctx.fillText(f[0], pad, y + rowH / 2);
      setFont(ctx, "700", story ? 36 : 31, F.body); ctx.fillStyle = th.ink; ctx.fillText(clip(ctx, f[1], maxW - labW), pad + labW, y + rowH / 2);
    });

    /* countdown block */
    var blockH = cd.big ? (story ? 300 : 200) : (story ? 210 : 150);
    var blockTop = factsTop - (story ? 56 : 34) - blockH;
    rrect(ctx, pad, blockTop, maxW, blockH, 26); ctx.fillStyle = th.blockBg; ctx.fill();
    var bx = pad + (story ? 52 : 40);
    ctx.textBaseline = "alphabetic";
    if (cd.big) {
      setFont(ctx, "700", story ? 190 : 128, F.display, -4); ctx.fillStyle = th.blockInk;
      var by = blockTop + blockH / 2 + (story ? 66 : 44);
      ctx.fillText(cd.big, bx, by);
      var nw = ctx.measureText(cd.big).width + (story ? 40 : 30);
      setFont(ctx, "600", story ? 44 : 32, F.display); ctx.fillStyle = th.blockInk;
      var uLines = limitLines(ctx, wrap(ctx, cd.unit, maxW - (bx - pad) - nw - 30), 2, maxW - (bx - pad) - nw - 30);
      var uy = blockTop + blockH / 2 - (uLines.length - 1) * (story ? 26 : 19) - (story ? 14 : 10);
      uLines.forEach(function (l, i) { ctx.fillText(l, bx + nw, uy + i * (story ? 52 : 38)); });
      setFont(ctx, "500", story ? 28 : 22, F.mono, 1); ctx.fillStyle = th.blockMuted;
      ctx.fillText(cd.sub, bx + nw, uy + uLines.length * (story ? 52 : 38) + (story ? 10 : 6));
    } else {
      setFont(ctx, "700", story ? 70 : 54, F.display); ctx.fillStyle = th.blockInk;
      ctx.fillText(clip(ctx, cd.unit, maxW - 80), bx, blockTop + blockH / 2 + (cd.sub ? 0 : (story ? 24 : 18)));
      if (cd.sub) { setFont(ctx, "500", story ? 28 : 22, F.mono, 1); ctx.fillStyle = th.blockMuted; ctx.fillText(clip(ctx, cd.sub, maxW - 80), bx, blockTop + blockH / 2 + (story ? 54 : 42)); }
    }

    /* eyebrow, title and organizer fill the space above the block */
    var y = top + (story ? 150 : 108);
    setFont(ctx, "600", story ? 30 : 24, F.mono, 5); ctx.fillStyle = th.accent; ctx.textBaseline = "top";
    ctx.fillText("▲ " + String(o.cl || "Opportunity").toUpperCase(), pad, y);
    y += story ? 70 : 54;
    var orgSize = story ? 36 : 28;
    var room = blockTop - (story ? 60 : 36) - y - (orgSize * 1.35 + (story ? 28 : 18));
    var size = story ? 112 : 84, lines, lh;
    for (; size >= 40; size -= 4) {
      setFont(ctx, "700", size, F.display, -1);
      lines = wrap(ctx, o.t, maxW); lh = size * 1.1;
      if (lines.length * lh <= room && lines.length <= (story ? 6 : 4)) break;
    }
    setFont(ctx, "700", size, F.display, -1);
    lines = limitLines(ctx, wrap(ctx, o.t, maxW), Math.max(1, Math.floor(room / lh)), maxW);
    ctx.fillStyle = th.ink;
    lines.forEach(function (l, i) { ctx.fillText(l, pad, y + i * lh); });
    y += lines.length * lh + (story ? 28 : 18);
    setFont(ctx, "600", orgSize, F.body); ctx.fillStyle = th.muted;
    ctx.fillText(clip(ctx, "By " + o.o, maxW), pad, y);

    footer(ctx, W, H, pad, bottom, th, o.u ? o.u.replace(/^https?:\/\/(www\.)?/, "") : "");
  }

  function drawRoundup(ctx, W, H, th, img, items) {
    var story = H > W, pad = 96, top = story ? 210 : 96, bottom = story ? 250 : 92, maxW = W - pad * 2;
    background(ctx, W, H, th); brackets(ctx, W, H, pad, th);
    header(ctx, W, pad, top, th, img, "");
    var y = top + (story ? 150 : 104);
    ctx.textBaseline = "top";
    setFont(ctx, "600", story ? 30 : 24, F.mono, 5); ctx.fillStyle = th.accent;
    ctx.fillText("▲ DEADLINES · CHECKED " + fts(Date.now()).toUpperCase(), pad, y);
    y += story ? 66 : 50;
    var hs = story ? 92 : 64, headText = "Apply before it's too late";
    setFont(ctx, "700", hs, F.display, -1);
    while (hs > 50 && ctx.measureText(headText).width > maxW) { hs -= 2; setFont(ctx, "700", hs, F.display, -1); }
    ctx.fillStyle = th.ink;
    var head = wrap(ctx, headText, maxW);
    head.forEach(function (l, i) { ctx.fillText(l, pad, y + i * hs * 1.1); });
    y += head.length * hs * 1.1 + (story ? 50 : 34);
    var footTop = H - bottom - 74, rowH = story ? 150 : 104;
    var n = Math.max(1, Math.min(items.length, Math.floor((footTop - 30 - y) / rowH)));
    items.slice(0, n).forEach(function (o, i) {
      var ry = y + i * rowH, bw = story ? 124 : 92, bh = rowH - (story ? 24 : 16);
      rrect(ctx, pad, ry, bw, bh, 18); ctx.fillStyle = th.blockBg; ctx.fill();
      var x = ymd(o.dl) || { d: "", m: 0 };
      ctx.fillStyle = th.blockInk; ctx.textAlign = "center"; ctx.textBaseline = "middle";
      setFont(ctx, "700", story ? 50 : 36, F.display); ctx.fillText(String(x.d), pad + bw / 2, ry + bh / 2 - (story ? 14 : 10));
      setFont(ctx, "600", story ? 22 : 17, F.mono, 2); ctx.fillStyle = th.blockMuted; ctx.fillText(MON[x.m].toUpperCase(), pad + bw / 2, ry + bh / 2 + (story ? 30 : 22));
      ctx.textAlign = "left";
      var tx = pad + bw + (story ? 34 : 26), tw = maxW - (tx - pad);
      setFont(ctx, "800", story ? 38 : 29, F.body); ctx.fillStyle = th.ink;
      ctx.fillText(clip(ctx, o.t, tw), tx, ry + bh / 2 - (story ? 20 : 15));
      var ph = phase(o), left = ph.t ? Math.max(0, Math.floor((ph.t - Date.now()) / DAY)) : 0;
      var meta = (o.cl || "") + " · " + (left < 1 ? "closes today" : left === 1 ? "1 day left" : left + " days left") + (o.f ? " · Free" : "");
      setFont(ctx, "500", story ? 25 : 19, F.mono, 1); ctx.fillStyle = th.muted;
      ctx.fillText(clip(ctx, meta, tw), tx, ry + bh / 2 + (story ? 26 : 19));
    });
    footer(ctx, W, H, pad, bottom, th, "Full details and more on swabud.tech");
  }

  /* ---------- captions ---------- */
  var TAGS = { hackathons: "#Hackathon", ctf: "#CTF #CyberSecurity", internships: "#Internship #Fellowship", jobs: "#Jobs #Vacancy #NepalJobs", scholarships: "#Scholarship #StudyAbroad",
    events: "#TechEvents", courses: "#FreeCourses #Learning", volunteering: "#Volunteering", programs: "#StudentPrograms" };
  function captionListing(o) {
    var cd = countdownParts(o), lines = [o.t, "By " + o.o, ""];
    var bs = SW.bsText && o.dl ? SW.bsText(o.dl) : "";
    if (cd.big) lines.push(cd.big + " " + cd.unit + " (" + cd.sub + (bs && cd.sub.indexOf("Apply by") === 0 ? " / " + bs : "") + ", Nepal time)");
    else if (cd.unit) lines.push(cd.unit);
    if (o.w) lines.push("When: " + o.w);
    if (o.loc || o.mode) lines.push("Where: " + (o.loc || o.mode));
    if (o.f) lines.push("Cost: Free");
    lines.push("", "Full details, eligibility and how to apply: " + (o.u || "swabud.tech"), "Always confirm on the official page before applying.", "",
      "#SWABUD #NepalStudents #Nepal " + (TAGS[o.c] || "#Opportunities"));
    return lines.join("\n");
  }
  function captionRoundup(items) {
    var lines = ["Deadlines coming up on SWABUD:", ""];
    items.forEach(function (o) { lines.push("• " + o.t + ": apply by " + fdate(o.dl)); });
    lines.push("", "Every listing is checked at the source. Full details on swabud.tech", "", "#SWABUD #NepalStudents #Nepal #Opportunities #Deadlines");
    return lines.join("\n");
  }

  /* ---------- dialog ---------- */
  var dlg, canvas, state = { size: "square", theme: "navy", kind: "listing", data: null, file: "" };
  function build() {
    dlg = document.createElement("dialog");
    dlg.className = "pm-dialog";
    dlg.setAttribute("aria-labelledby", "pm-title");
    var sizeBtns = [["square", "Square post", "1080 × 1080"], ["story", "Story", "1080 × 1920"]].map(function (s) {
      return '<label class="pm-opt"><input type="radio" name="pm-size" value="' + s[0] + '"><span><strong>' + s[1] + "</strong><small>" + s[2] + "</small></span></label>";
    }).join("");
    var themeBtns = [["navy", "Navy"], ["lime", "Lime"], ["light", "Light"]].map(function (t) {
      return '<label class="pm-swatch"><input type="radio" name="pm-theme" value="' + t[0] + '"><span class="pm-sw pm-sw-' + t[0] + '" aria-hidden="true"></span><span>' + t[1] + "</span></label>";
    }).join("");
    dlg.innerHTML =
      '<div class="pm-head"><h2 id="pm-title">' + icon("instagram") + "Make a post</h2>" +
      '<button class="pm-close" type="button" data-pm-close aria-label="Close">' + icon("close") + "</button></div>" +
      '<div class="pm-body"><div class="pm-preview"><canvas aria-label="Post preview" role="img"></canvas></div>' +
      '<div class="pm-controls">' +
      '<fieldset><legend>Size</legend><div class="pm-opts">' + sizeBtns + "</div></fieldset>" +
      '<fieldset><legend>Style</legend><div class="pm-swatches">' + themeBtns + "</div></fieldset>" +
      '<div class="pm-actions"><button class="btn btn-lime" type="button" data-pm-download>' + icon("download") + "Download image</button>" +
      '<button class="btn btn-ghost" type="button" data-pm-share hidden>' + icon("share") + "Share</button></div>" +
      '<div class="field"><label for="pm-caption">Caption</label><textarea class="input" id="pm-caption" rows="7"></textarea>' +
      '<button class="btn btn-ghost btn-sm pm-copy" type="button" data-pm-copy>Copy caption</button></div>' +
      '<p class="pm-tip">Tip: links in Instagram captions aren\'t clickable. Add a link sticker to your Story, or put swabud.tech in your bio.</p>' +
      "</div></div>";
    document.body.appendChild(dlg);
    canvas = dlg.querySelector("canvas");
    dlg.addEventListener("change", function (e) {
      if (e.target.name === "pm-size") { state.size = e.target.value; render(); }
      if (e.target.name === "pm-theme") { state.theme = e.target.value; render(); }
    });
    dlg.addEventListener("click", function (e) {
      if (e.target === dlg || e.target.closest("[data-pm-close]")) close();
      if (e.target.closest("[data-pm-download]")) download();
      if (e.target.closest("[data-pm-share]")) share();
      if (e.target.closest("[data-pm-copy]")) {
        var t = dlg.querySelector("#pm-caption").value;
        if (SW.copyText) SW.copyText(t, null, "Caption copied");
        else if (navigator.clipboard) navigator.clipboard.writeText(t).then(function () { toast("Caption copied"); });
      }
    });
    dlg.addEventListener("close", function () { document.documentElement.classList.remove("pm-open"); });
    if (navigator.share && navigator.canShare) {
      try {
        var probe = new File([new Blob(["x"], { type: "image/png" })], "x.png", { type: "image/png" });
        if (navigator.canShare({ files: [probe] })) dlg.querySelector("[data-pm-share]").hidden = false;
      } catch (e) { /* no file sharing here */ }
    }
  }
  function sync() {
    dlg.querySelector('input[name="pm-size"][value="' + state.size + '"]').checked = true;
    dlg.querySelector('input[name="pm-theme"][value="' + state.theme + '"]').checked = true;
  }
  function render() {
    var sz = SIZES[state.size], th = THEMES[state.theme];
    canvas.width = sz[0]; canvas.height = sz[1];
    canvas.parentNode.setAttribute("data-size", state.size);
    return Promise.all([fonts(), logo(th.logo)]).then(function (r) {
      var ctx = canvas.getContext("2d");
      ctx.save();
      if (state.kind === "roundup") drawRoundup(ctx, sz[0], sz[1], th, r[1], state.data);
      else drawListing(ctx, sz[0], sz[1], th, r[1], state.data);
      ctx.restore();
    });
  }
  function fileName() { return "swabud-" + state.file + "-" + state.size + ".png"; }
  function blob() { return new Promise(function (res) { canvas.toBlob(res, "image/png"); }); }
  function download() {
    render().then(blob).then(function (b) {
      if (!b) return toast("Couldn't make the image in this browser");
      var a = document.createElement("a");
      a.href = URL.createObjectURL(b); a.download = fileName();
      document.body.appendChild(a); a.click(); a.remove();
      setTimeout(function () { URL.revokeObjectURL(a.href); }, 4000);
      toast("Image downloaded");
    });
  }
  function share() {
    render().then(blob).then(function (b) {
      if (!b) return;
      var file = new File([b], fileName(), { type: "image/png" });
      navigator.share({ files: [file], text: dlg.querySelector("#pm-caption").value }).catch(function () { /* cancelled */ });
    });
  }
  function open(kind, data, caption, file) {
    if (!dlg) build();
    state.kind = kind; state.data = data; state.file = file;
    sync();
    dlg.querySelector("#pm-caption").value = caption;
    document.documentElement.classList.add("pm-open");
    if (dlg.showModal) dlg.showModal(); else dlg.setAttribute("open", "");
    render();
  }
  function close() { if (dlg.close) dlg.close(); else dlg.removeAttribute("open"); }

  /* the next deadlines that are still open, from data.js */
  function upcoming(max) {
    var now = Date.now();
    return (window.SWABUD_DATA || []).filter(function (o) {
      var ph = phase(o); return o.dl && ph.t && ph.v === "Closes" && ph.t > now;
    }).sort(function (a, b) { return a.dl < b.dl ? -1 : a.dl > b.dl ? 1 : 0; }).slice(0, max);
  }

  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-post], [data-post-roundup]");
    if (!b) return;
    e.preventDefault();
    if (b.hasAttribute("data-post-roundup")) {
      var items = upcoming(8);
      if (!items.length) return toast("No open deadlines to share right now");
      open("roundup", items, captionRoundup(items.slice(0, 6)), "deadlines-" + new Date().toISOString().slice(0, 10));
      return;
    }
    var o;
    try { o = JSON.parse(b.getAttribute("data-post")); } catch (err) { return; }
    open("listing", o, captionListing(o), slugify(o.s || o.t));
  });

  SW.openPostMaker = open;
})();
