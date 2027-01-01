/* SWABUD Passport.
   A student's public record of what they've done: hackathons, CTFs, scholarships, courses, volunteering and more,
   with badges, and a "Verified by SWABUD" tick on entries whose proof the SWABUD team checked (admin panel).
   - passport.html?u=<handle>: the public page (read through the passport_public() function, so a private passport,
     proof links and account details are never sent). Without ?u= the page explains the Passport.
   - profile.html#passport: the student builds and shares their passport.
   - A story-sized image (1080x1920) with a QR code, made in the browser, for Instagram and WhatsApp.
   Data: supabase/passport.sql (or this browser in preview mode), through auth.js. */
(function () {
  "use strict";
  var SW = window.SWABUD = window.SWABUD || {};
  var A = SW.auth;
  var DATA = window.SWABUD_DATA || [];
  var BY = {};
  DATA.forEach(function (o) { BY[o.s] = o; });
  var PAGE = document.body.getAttribute("data-page") || "";
  var MON = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

  var CATS = {
    hackathons: ["Hackathon", "code"], ctf: ["CTF", "terminal"], internships: ["Fellowship or internship", "briefcase"], jobs: ["Job or traineeship", "idcard"],
    scholarships: ["Scholarship", "gift"], events: ["Event", "mic"], courses: ["Course", "book"],
    volunteering: ["Volunteering", "heart"], programs: ["Programme", "users"], other: ["Other", "spark"]
  };
  var CAT_ORDER = ["hackathons", "ctf", "scholarships", "internships", "jobs", "programs", "courses", "events", "volunteering", "other"];
  var RESULTS = { participated: "Took part", finalist: "Finalist", winner: "Winner", selected: "Selected", completed: "Completed", volunteered: "Volunteered", organized: "Organized" };
  var RESULT_FOR = {
    hackathons: ["participated", "finalist", "winner", "organized", "volunteered"], ctf: ["participated", "finalist", "winner", "organized"],
    scholarships: ["selected", "completed"], internships: ["selected", "completed"], jobs: ["selected", "completed"], programs: ["selected", "completed", "participated"],
    courses: ["completed"], events: ["participated", "organized", "volunteered", "winner"], volunteering: ["volunteered", "organized"],
    other: ["participated", "completed", "selected", "finalist", "winner", "volunteered", "organized"]
  };
  var PROV = { koshi: "Koshi", madhesh: "Madhesh", bagmati: "Bagmati", gandaki: "Gandaki", lumbini: "Lumbini", karnali: "Karnali", sudurpashchim: "Sudurpashchim" };
  var RESERVED = ["admin", "swabud", "support", "help", "team", "official", "verified", "staff", "moderator", "root", "api", "login", "signup", "passport", "profile", "about", "contact", "null", "undefined"];
  var HANDLE_RE = /^[a-z0-9][a-z0-9-]{1,28}[a-z0-9]$/;

  /* Badges are worked out from the entries: nothing to store, and nothing a student can set by hand.
     Rejected entries never count (they're not in the list). */
  function count(list, fn) { return list.filter(fn).length; }
  var BADGES = [
    { id: "first", name: "First stamp", icon: "flag", how: "Add your first achievement.", test: function (l) { return l.length >= 1; } },
    { id: "builder", name: "Builder", icon: "code", how: "Take part in a hackathon.", test: function (l) { return count(l, function (e) { return e.category === "hackathons"; }) >= 1; } },
    { id: "serial", name: "Serial builder", icon: "code", how: "Take part in 3 hackathons.", test: function (l) { return count(l, function (e) { return e.category === "hackathons"; }) >= 3; } },
    { id: "flag", name: "Flag hunter", icon: "terminal", how: "Play in a CTF.", test: function (l) { return count(l, function (e) { return e.category === "ctf"; }) >= 1; } },
    { id: "podium", name: "Podium", icon: "trophy", how: "Become a finalist or win.", test: function (l) { return count(l, function (e) { return e.result === "finalist" || e.result === "winner"; }) >= 1; } },
    { id: "champion", name: "Champion", icon: "trophy", how: "Win a competition.", test: function (l) { return count(l, function (e) { return e.result === "winner"; }) >= 1; } },
    { id: "scholar", name: "Selected", icon: "gift", how: "Get selected for a scholarship, fellowship or programme.", test: function (l) { return count(l, function (e) { return e.result === "selected"; }) >= 1; } },
    { id: "learner", name: "Lifelong learner", icon: "book", how: "Complete 3 courses.", test: function (l) { return count(l, function (e) { return e.category === "courses" && e.result === "completed"; }) >= 3; } },
    { id: "giver", name: "Gives back", icon: "heart", how: "Volunteer or help organize something.", test: function (l) { return count(l, function (e) { return e.result === "volunteered" || e.result === "organized" || e.category === "volunteering"; }) >= 1; } },
    { id: "explorer", name: "Explorer", icon: "compass", how: "Have achievements in 4 different categories.", test: function (l) { var c = {}; l.forEach(function (e) { c[e.category] = 1; }); return Object.keys(c).length >= 4; } },
    { id: "verified", name: "Verified", icon: "check", how: "Get one achievement verified by SWABUD.", test: function (l) { return count(l, isVerified) >= 1; } },
    { id: "trusted", name: "Trusted", icon: "shield", how: "Get 5 achievements verified by SWABUD.", test: function (l) { return count(l, isVerified) >= 5; } }
  ];
  function isVerified(e) { return e.verified === true || e.status === "verified"; }
  function visible(list) { return (list || []).filter(function (e) { return e.status !== "rejected"; }); }
  function badges(list) {
    var l = visible(list);
    return BADGES.map(function (b) { return { b: b, on: b.test(l) }; });
  }

  /* ---------- helpers ---------- */
  function $(sel, scope) { return (scope || document).querySelector(sel); }
  function each(sel, fn, scope) { Array.prototype.forEach.call((scope || document).querySelectorAll(sel), fn); }
  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }
  function toast(m) { if (SW.toast) SW.toast(m); }
  function base() { return A ? A.base : ""; }
  function ymd(s) { var p = String(s || "").slice(0, 10).split("-").map(Number); return p.length === 3 && p[0] ? { y: p[0], m: p[1] - 1, d: p[2] } : null; }
  function monthYear(s) { var x = ymd(s); return x ? MON[x.m] + " " + x.y : ""; }
  function todayISO() { return new Date(Date.now() + 345 * 60000).toISOString().slice(0, 10); }
  function addDays(iso, n) { var x = ymd(iso); return new Date(Date.UTC(x.y, x.m, x.d + n)).toISOString().slice(0, 10); }
  function initials(name) {
    var w = String(name || "").trim().split(/\s+/).filter(Boolean);
    return ((w[0] || "?").charAt(0) + (w.length > 1 ? w[w.length - 1].charAt(0) : "")).toUpperCase();
  }
  function safeURL(u) { return /^https:\/\/[^\s"'<>]+$/i.test(String(u || "")) ? String(u) : ""; }
  function linkLabel(u) {
    var h = u.replace(/^https:\/\/(www\.)?/i, "").split(/[/?#]/)[0].toLowerCase();
    var known = { "github.com": "GitHub", "linkedin.com": "LinkedIn", "gitlab.com": "GitLab", "behance.net": "Behance", "dribbble.com": "Dribbble", "medium.com": "Medium", "x.com": "X", "twitter.com": "X", "kaggle.com": "Kaggle", "tryhackme.com": "TryHackMe", "hackthebox.com": "Hack The Box", "app.hackthebox.com": "Hack The Box", "devpost.com": "Devpost" };
    return known[h] || h;
  }
  function slugify(t) { return String(t || "").toLowerCase().normalize("NFKD").replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").replace(/-{2,}/g, "-").slice(0, 30).replace(/-+$/, ""); }
  function handleProblem(h) {
    if (!h) return "Choose a handle for your link.";
    if (!HANDLE_RE.test(h) || /--/.test(h)) return "Use 3 to 30 lowercase letters, numbers and single hyphens, starting and ending with a letter or number.";
    if (RESERVED.indexOf(h) !== -1) return "That handle is reserved. Try another one.";
    return "";
  }
  function shareURL(h) { return new URL(base() + "passport.html?u=" + encodeURIComponent(h), location.href).href; }
  function listingURL(slug) {
    var o = BY[slug]; if (!o) return "";
    return base() + (o.x ? "listing.html?id=" + encodeURIComponent(slug) : "opportunities/" + encodeURIComponent(slug) + ".html");
  }
  function qrSVG(url) {
    if (!window.qrcode) return "";
    var q = window.qrcode(0, "M"); q.addData(url); q.make();
    return q.createSvgTag({ cellSize: 4, margin: 0, scalable: true, alt: "QR code for this Passport" });
  }

  /* ---------- shared rendering ---------- */
  function badgeHTML(x) {
    return '<li class="pp-badge' + (x.on ? " on" : "") + '" title="' + esc(x.on ? x.b.name : "Locked: " + x.b.how) + '">' +
      '<span class="pp-badge-ic">' + icon(x.on ? x.b.icon : "lock") + "</span><b>" + esc(x.b.name) + "</b>" +
      (x.on ? "" : '<small>' + esc(x.b.how) + "</small>") + "</li>";
  }
  function resultClass(r) { return r === "winner" ? "gold" : (r === "finalist" || r === "selected" ? "silver" : ""); }
  function entryCore(e) {
    var cat = CATS[e.category] || CATS.other, url = e.slug ? listingURL(e.slug) : "";
    var title = url ? '<a href="' + esc(url) + '">' + esc(e.title) + "</a>" : esc(e.title);
    return '<span class="pp-entry-ic">' + icon(cat[1]) + "</span>" +
      '<div class="pp-entry-body"><h3>' + title + "</h3>" +
      '<p class="pp-entry-meta"><span class="pp-result ' + resultClass(e.result) + '">' + esc(RESULTS[e.result] || e.result) + "</span>" +
      "<span>" + esc(cat[0]) + "</span>" + (e.organizer ? "<span>" + esc(e.organizer) + "</span>" : "") + '<span class="mono">' + esc(monthYear(e.happened_on)) + "</span></p>" +
      (e.note ? '<p class="pp-entry-note">' + esc(e.note) + "</p>" : "");
  }
  function verifiedTag() { return '<span class="pp-ver" title="SWABUD checked the proof for this">' + icon("check") + "Verified by SWABUD</span>"; }

  function viewHTML(p, opts) {
    opts = opts || {};
    var list = visible(p.entries), bs = badges(list), earned = bs.filter(function (x) { return x.on; });
    var ver = count(list, isVerified);
    var where = [p.college, [p.city, PROV[p.province]].filter(Boolean).join(", ")].filter(Boolean);
    var links = (p.links || []).map(safeURL).filter(Boolean);
    var years = {}, order = [];
    list.forEach(function (e) { var y = (ymd(e.happened_on) || { y: "Earlier" }).y; if (!years[y]) { years[y] = []; order.push(y); } years[y].push(e); });
    var timeline = order.map(function (y) {
      return '<li class="pp-year"><h3 class="pp-year-label mono">' + esc(y) + '</h3><ol class="pp-entries">' + years[y].map(function (e) {
        return '<li class="pp-entry">' + entryCore(e) + (isVerified(e) ? verifiedTag() : "") + "</div></li>";
      }).join("") + "</ol></li>";
    }).join("");
    var since = monthYear(p.since);
    return '<section class="navy pp-hero"><div class="navy-pattern"></div><div class="wrap"><div class="frame pp-id">' +
      (opts.example ? '<p class="pp-example-tag">Example</p>' : "") +
      '<span class="pp-avatar" aria-hidden="true">' + esc(initials(p.name)) + "</span>" +
      '<div class="pp-who"><p class="eyebrow">SWABUD Passport' + (since ? " · since " + esc(since) : "") + "</p>" +
      "<h1>" + esc(p.name) + "</h1>" + (p.headline ? '<p class="pp-headline">' + esc(p.headline) + "</p>" : "") +
      (where.length ? '<p class="pp-where">' + icon("pin") + esc(where.join(" · ")) + "</p>" : "") +
      (links.length ? '<p class="pp-links">' + links.map(function (u) { return '<a href="' + esc(u) + '" target="_blank" rel="nofollow noopener noreferrer ugc">' + icon("external") + esc(linkLabel(u)) + "</a>"; }).join("") + "</p>" : "") +
      "</div>" +
      '<div class="pp-stats"><div><b>' + list.length + "</b><span>achievement" + (list.length === 1 ? "" : "s") + "</span></div>" +
      "<div><b>" + ver + "</b><span>verified</span></div><div><b>" + earned.length + "</b><span>badge" + (earned.length === 1 ? "" : "s") + "</span></div></div>" +
      "</div></div></section>" +
      '<section class="section"><div class="wrap pp-layout">' +
      '<div class="pp-main">' +
      (p.bio ? '<div class="panel-card pp-bio"><h2>About</h2><p>' + esc(p.bio) + "</p></div>" : "") +
      '<div class="panel-card"><div class="panel-head"><div><h2>Achievements</h2><p>Most recent first. A <strong>Verified by SWABUD</strong> tick means our team checked the proof.</p></div></div>' +
      (timeline ? '<ol class="pp-timeline">' + timeline + "</ol>" : '<p class="hint">Nothing added yet.</p>') + "</div></div>" +
      '<aside class="pp-side">' +
      '<div class="panel-card"><h2 class="card-title">Badges</h2><ul class="pp-badges pp-badges-sm">' + (earned.length ? earned.map(badgeHTML).join("") : '<li class="hint">No badges yet.</li>') + "</ul></div>" +
      (opts.example ? "" : '<div class="panel-card pp-share-mini"><h2 class="card-title">Share this Passport</h2><div class="pp-qr">' + qrSVG(shareURL(p.handle)) + "</div>" +
        '<button class="btn btn-ghost btn-sm" type="button" data-pp-copy="' + esc(shareURL(p.handle)) + '">' + icon("share") + "Copy link</button>" +
        (opts.mine ? '<a class="btn btn-navy btn-sm" href="' + base() + 'profile.html#passport">' + icon("pen") + "Edit my Passport</a>" : "") + "</div>") +
      '<div class="panel-card pp-cta"><h2 class="card-title">Make your own</h2><p>Every student in Nepal can have a free SWABUD Passport: one link for your CV, LinkedIn and applications.</p>' +
      '<a class="btn btn-lime btn-sm" href="' + base() + 'profile.html#passport">' + icon("spark") + "Create my Passport</a></div>" +
      "</aside></div></section>";
  }

  /* ---------- story image (1080 x 1920) for Instagram and WhatsApp ---------- */
  function wrap(ctx, text, maxW, maxLines) {
    var words = String(text).split(/\s+/), lines = [], cur = "";
    words.forEach(function (w) {
      var t = cur ? cur + " " + w : w;
      if (ctx.measureText(t).width > maxW && cur) { lines.push(cur); cur = w; } else cur = t;
    });
    if (cur) lines.push(cur);
    if (lines.length > maxLines) {
      lines = lines.slice(0, maxLines);
      var last = lines[maxLines - 1];
      while (ctx.measureText(last + "…").width > maxW && last.length > 1) last = last.slice(0, -1);
      lines[maxLines - 1] = last.replace(/\s+$/, "") + "…";
    }
    return lines;
  }
  function fit(ctx, text, maxW) {
    var t = String(text);
    if (ctx.measureText(t).width <= maxW) return t;
    while (ctx.measureText(t + "…").width > maxW && t.length > 1) t = t.slice(0, -1);
    return t.replace(/\s+$/, "") + "…";
  }
  function rr(ctx, x, y, w, h, r) { ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r); ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath(); }
  function storyCanvas(p) {
    var W = 1080, H = 1920, c = document.createElement("canvas");
    c.width = W; c.height = H;
    var ctx = c.getContext("2d");
    var NAVY = "#101C30", NAVY2 = "#182A48", LIME = "#C6F36A", MUTED = "#A8B5C7", WHITE = "#F3F6FA";
    var D = '"Unbounded", "Arial Black", sans-serif', B = '"Manrope", "Segoe UI", sans-serif';
    ctx.fillStyle = NAVY; ctx.fillRect(0, 0, W, H);
    ctx.strokeStyle = "rgba(255,255,255,0.045)"; ctx.lineWidth = 2;
    for (var g = 0; g <= W; g += 60) { ctx.beginPath(); ctx.moveTo(g, 0); ctx.lineTo(g, H); ctx.stroke(); }
    for (var h = 0; h <= H; h += 60) { ctx.beginPath(); ctx.moveTo(0, h); ctx.lineTo(W, h); ctx.stroke(); }
    var grd = ctx.createRadialGradient(W * 0.85, 140, 20, W * 0.85, 140, 700);
    grd.addColorStop(0, "rgba(198,243,106,0.20)"); grd.addColorStop(1, "rgba(198,243,106,0)");
    ctx.fillStyle = grd; ctx.fillRect(0, 0, W, H);

    ctx.textAlign = "left"; ctx.textBaseline = "alphabetic";
    ctx.fillStyle = LIME; ctx.font = "700 34px " + D; ctx.fillText("SWABUD", 80, 140);
    var markW = ctx.measureText("SWABUD").width;
    ctx.fillStyle = MUTED; ctx.font = "600 30px " + B; ctx.fillText("PASSPORT", 80 + markW + 22, 140);

    // avatar + name
    ctx.fillStyle = LIME; ctx.beginPath(); ctx.arc(170, 330, 90, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = NAVY; ctx.font = "700 64px " + D; ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.fillText(initials(p.name), 170, 334);
    ctx.textAlign = "left"; ctx.textBaseline = "alphabetic";
    ctx.fillStyle = WHITE; ctx.font = "700 64px " + D;
    var nameLines = wrap(ctx, p.name, 720, 2), y = nameLines.length > 1 ? 300 : 345;
    nameLines.forEach(function (l, i) { ctx.fillText(l, 290, y + i * 76); });
    y = Math.max(300 + nameLines.length * 76 + 70, 490);
    if (p.headline) {
      ctx.fillStyle = MUTED; ctx.font = "500 36px " + B;
      wrap(ctx, p.headline, 920, 2).forEach(function (l) { ctx.fillText(l, 80, y); y += 50; });
    }
    var where = [p.college, p.city || PROV[p.province]].filter(Boolean).join(" · ");
    if (where) { ctx.fillStyle = MUTED; ctx.font = "500 30px " + B; ctx.fillText(fit(ctx, where, 920), 80, y + 4); y += 50; }

    // stats
    var list = visible(p.entries), bs = badges(list).filter(function (x) { return x.on; }), ver = count(list, isVerified);
    y = Math.max(y + 40, 640);
    [[list.length, "achievements"], [ver, "verified"], [bs.length, "badges"]].forEach(function (s, i) {
      var x = 80 + i * 316;
      ctx.fillStyle = NAVY2; rr(ctx, x, y, 290, 190, 26); ctx.fill();
      ctx.strokeStyle = "rgba(198,243,106,0.25)"; ctx.lineWidth = 2; ctx.stroke();
      ctx.fillStyle = LIME; ctx.font = "700 92px " + D; ctx.fillText(String(s[0]), x + 34, y + 112);
      ctx.fillStyle = MUTED; ctx.font = "600 30px " + B; ctx.fillText(s[1], x + 36, y + 160);
    });
    y += 250;

    // badges
    if (bs.length) {
      ctx.font = "700 30px " + B;
      var bx = 80, by = y;
      bs.slice(0, 8).forEach(function (x) {
        var w = ctx.measureText(x.b.name).width + 64;
        if (bx + w > W - 80) { bx = 80; by += 74; }
        ctx.fillStyle = "rgba(198,243,106,0.14)"; rr(ctx, bx, by, w, 56, 28); ctx.fill();
        ctx.fillStyle = LIME; ctx.fillText("★", bx + 20, by + 38);
        ctx.fillStyle = WHITE; ctx.fillText(x.b.name, bx + 50, by + 38);
        bx += w + 16;
      });
      y = by + 110;
    }

    // top achievements: verified first, then winners, then newest
    var rank = { winner: 0, finalist: 1, selected: 2, completed: 3, organized: 4, volunteered: 5, participated: 6 };
    var top = list.slice().sort(function (a, b) {
      return (isVerified(b) - isVerified(a)) || (rank[a.result] - rank[b.result]) || String(b.happened_on).localeCompare(String(a.happened_on));
    }).slice(0, 4);
    if (top.length) {
      ctx.fillStyle = MUTED; ctx.font = "700 28px " + B; ctx.fillText("HIGHLIGHTS", 80, y); y += 30;
      top.forEach(function (e) {
        y += 22;
        ctx.fillStyle = NAVY2; rr(ctx, 80, y, 920, 128, 22); ctx.fill();
        ctx.fillStyle = WHITE; ctx.font = "700 36px " + B; ctx.fillText(fit(ctx, e.title, isVerified(e) ? 640 : 840), 116, y + 56);
        ctx.fillStyle = MUTED; ctx.font = "500 28px " + B;
        ctx.fillText(fit(ctx, [RESULTS[e.result], monthYear(e.happened_on)].filter(Boolean).join(" · "), 840), 116, y + 100);
        if (isVerified(e)) {
          ctx.font = "700 24px " + B; var vw = ctx.measureText("VERIFIED").width + 64;
          ctx.fillStyle = LIME; rr(ctx, 1000 - 30 - vw, y + 26, vw, 44, 22); ctx.fill();
          ctx.fillStyle = NAVY; ctx.fillText("✓ VERIFIED", 1000 - 30 - vw + 16, y + 57);
        }
        y += 128;
      });
    }

    // QR footer
    var url = shareURL(p.handle), fy = H - 330;
    ctx.fillStyle = WHITE; rr(ctx, 80, fy, 920, 250, 30); ctx.fill();
    if (window.qrcode) {
      var q = window.qrcode(0, "M"); q.addData(url); q.make();
      var n = q.getModuleCount(), size = 190, cell = size / n, qx = 110, qy = fy + 30;
      ctx.fillStyle = NAVY;
      for (var r = 0; r < n; r++) for (var k = 0; k < n; k++) if (q.isDark(r, k)) ctx.fillRect(qx + k * cell, qy + r * cell, Math.ceil(cell), Math.ceil(cell));
    }
    ctx.fillStyle = NAVY; ctx.font = "700 40px " + D; ctx.fillText("Scan to see", 340, fy + 100); ctx.fillText("my Passport", 340, fy + 150);
    ctx.fillStyle = "#56657A"; ctx.font = "600 30px " + B; ctx.fillText("swabud.tech/u/" + p.handle, 340, fy + 205);
    return c;
  }
  function makeStory(p) {
    var fontsReady = document.fonts && document.fonts.load ? Promise.all([document.fonts.load('700 64px "Unbounded"'), document.fonts.load('700 36px "Manrope"'), document.fonts.load('500 30px "Manrope"')]).catch(function () { /* fall back to system fonts */ }) : Promise.resolve();
    return fontsReady.then(function () {
      var c = storyCanvas(p);
      return new Promise(function (res) { c.toBlob(function (b) { res(b); }, "image/png"); });
    });
  }
  function saveStory(p, btn) {
    if (btn) btn.disabled = true;
    makeStory(p).then(function (blob) {
      if (btn) btn.disabled = false;
      if (!blob) { toast("Your browser couldn't make the image."); return; }
      var name = "swabud-passport-" + p.handle + ".png";
      var file = typeof File === "function" ? new File([blob], name, { type: "image/png" }) : null;
      if (file && navigator.canShare && navigator.canShare({ files: [file] }) && /Android|iPhone|iPad/i.test(navigator.userAgent)) {
        navigator.share({ files: [file], title: "My SWABUD Passport" }).catch(function () { /* cancelled */ });
        return;
      }
      var a = document.createElement("a");
      a.href = URL.createObjectURL(blob); a.download = name;
      document.body.appendChild(a); a.click(); a.remove();
      setTimeout(function () { URL.revokeObjectURL(a.href); }, 4000);
      toast("Story image saved");
    });
  }

  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-pp-copy]");
    if (!b) return;
    if (SW.copyText) SW.copyText(b.getAttribute("data-pp-copy"), null, "Link copied");
  });

  /* ================================================================ public page: passport.html */
  function publicPage() {
    var view = $("#pp-view"), landing = $("#pp-landing"), missing = $("#pp-missing");
    var all = $("[data-pp-allbadges]");
    if (all) all.innerHTML = BADGES.map(function (b) { return badgeHTML({ b: b, on: true }).replace("<b>", '<span class="pp-badge-txt"><b>').replace("</b>", "</b><small>" + esc(b.how) + "</small></span>"); }).join("");
    var m = location.search.match(/[?&]u=([^&#]+)/);
    var h = m ? decodeURIComponent(m[1]).toLowerCase().replace(/[^a-z0-9-]/g, "").slice(0, 30) : "";
    var ex = $("[data-pp-example]");
    if (ex && !h) {
      var sample = {
        handle: "example", name: "Example Student", headline: "BIT student · builds web apps · learning security",
        college: "A college in Nepal", city: "Butwal", province: "lumbini", bio: "", links: [], since: addDays(todayISO(), -200),
        entries: [
          { title: "An inter-college hackathon", category: "hackathons", result: "finalist", organizer: "College IT club", happened_on: addDays(todayISO(), -40), verified: true },
          { title: "A beginner CTF", category: "ctf", result: "participated", organizer: "", happened_on: addDays(todayISO(), -75), verified: false },
          { title: "An online cloud course", category: "courses", result: "completed", organizer: "", happened_on: addDays(todayISO(), -120), verified: true }
        ]
      };
      ex.innerHTML = '<div class="pp-example">' + viewHTML(sample, { example: true }) + "</div>";
    }
    if (!h) return;
    var robots = document.createElement("meta"); robots.name = "robots"; robots.content = "noindex";
    document.head.appendChild(robots);
    landing.hidden = true;
    view.hidden = false;
    view.innerHTML = '<section class="section"><div class="wrap"><p class="profile-loading">' + icon("clock") + "Loading this Passport...</p></div></section>";
    var showMissing = function (msg) {
      view.hidden = true; missing.hidden = false;
      if (msg) $("[data-pp-missing-msg]").textContent = msg;
    };
    if (!A || !A.pub) { showMissing("Passports aren't available on this site yet."); return; }
    A.pub.rpc("passport_public", { p_handle: h }).then(function (p) {
      if (!p || !p.handle) { showMissing(); return; }
      document.title = p.name + " · SWABUD Passport";
      var render = function (mine) { view.innerHTML = viewHTML(p, { mine: mine }); };
      render(false);
      A.ready.then(function (ctx) {
        if (!ctx || !ctx.user || !ctx.backend || !ctx.backend.getPassport) return;
        ctx.backend.getPassport().then(function (own) { if (own && own.handle === p.handle) render(true); }).catch(function () { /* ignore */ });
      });
    }).catch(function (e) {
      showMissing(e && e.code === "no_table" ? "Passports are launching soon on SWABUD." : "We couldn't load this Passport. Check your connection and try again.");
    });
  }

  /* ================================================================ profile tab: profile.html#passport */
  function profileTab() {
    var app = $("#pp-app");
    if (!app || !A) return;
    var B = null, USER = null, P = null, ENTRIES = [], SAVED = [], PREFILL = null, PROFILE = {};

    function opts(list, cur, labels) { return list.map(function (k) { return '<option value="' + k + '"' + (k === cur ? " selected" : "") + ">" + esc(labels[k] || k) + "</option>"; }).join(""); }
    function statusChip(e) {
      if (e.status === "verified") return verifiedTag();
      if (e.status === "pending") return '<span class="pp-st pending">' + icon("clock") + "Proof sent · waiting for SWABUD to check</span>";
      if (e.status === "rejected") return '<span class="pp-st rejected">' + icon("alert") + "Not verified" + (e.review_note ? ": " + esc(e.review_note) : "") + " · hidden from your page</span>";
      return '<span class="pp-st">' + icon("user") + "Added by you</span>";
    }
    function linkedIn(e) {
      var d = ymd(e.happened_on) || {};
      var q = { startTask: "CERTIFICATION_NAME", name: e.title + " · " + (RESULTS[e.result] || ""), organizationName: e.organizer || "SWABUD", issueYear: d.y || "", issueMonth: d.m != null ? d.m + 1 : "", certUrl: shareURL(P.handle) };
      return "https://www.linkedin.com/profile/add?" + Object.keys(q).map(function (k) { return k + "=" + encodeURIComponent(q[k]); }).join("&");
    }

    function setupForm() {
      var p = P || {}, name = p.name || PROFILE.full_name || (USER && USER.name) || "";
      var handle = p.handle || slugify(name);
      return '<form class="form-card pp-form" id="pp-setup" novalidate>' +
        "<h2 class=\"card-title\">" + (P ? "Passport details" : "Create your Passport") + "</h2>" +
        (P ? "" : '<p class="hint" style="margin-bottom:1rem">One public link that shows everything you\'ve done. It stays private until you turn <strong>Public</strong> on.</p>') +
        '<div class="form-grid">' +
        '<div class="field full"><label for="pp-handle">Your link (required)</label><div class="pp-handle-row"><span class="mono">swabud.tech/u/</span><input class="input mono" id="pp-handle" name="handle" required maxlength="30" autocomplete="off" spellcheck="false" value="' + esc(handle) + '"></div><span class="hint" data-pp-handle-hint>Lowercase letters, numbers and hyphens.</span></div>' +
        '<div class="field"><label for="pp-name">Name on your Passport (required)</label><input class="input" id="pp-name" name="name" required maxlength="60" value="' + esc(name) + '"></div>' +
        '<div class="field"><label for="pp-headline">Headline</label><input class="input" id="pp-headline" name="headline" maxlength="120" placeholder="e.g. BIT student · web developer · CTF player" value="' + esc(p.headline || "") + '"></div>' +
        '<div class="field"><label for="pp-college">College</label><input class="input" id="pp-college" name="college" maxlength="120" value="' + esc(p.college != null ? p.college : PROFILE.college || "") + '"></div>' +
        '<div class="field"><label for="pp-city">City</label><input class="input" id="pp-city" name="city" maxlength="60" value="' + esc(p.city != null ? p.city : PROFILE.city || "") + '"></div>' +
        '<div class="field"><label for="pp-province">Province</label><select class="input" id="pp-province" name="province"><option value="">Choose</option>' + opts(Object.keys(PROV), p.province || "", PROV) + "</select></div>" +
        '<div class="field full"><label for="pp-bio">About you</label><textarea class="input" id="pp-bio" name="bio" rows="3" maxlength="400" placeholder="Two or three lines: what you study, what you build, what you\'re looking for.">' + esc(p.bio || "") + "</textarea></div>" +
        '<div class="field full"><label for="pp-links">Links (up to 4, one per line, starting with https://)</label><textarea class="input mono" id="pp-links" name="links" rows="3" placeholder="https://github.com/yourname&#10;https://www.linkedin.com/in/yourname">' + esc((p.links || []).join("\n")) + "</textarea></div>" +
        '<label class="check full pp-public" for="pp-public"><input type="checkbox" id="pp-public" name="is_public"' + (p.is_public ? " checked" : "") + "><span><strong>Public</strong>: anyone with the link can see my Passport. Your email is never shown. Search engines are asked not to list it.</span></label>" +
        "</div>" +
        '<p class="error" data-pp-error role="alert" hidden></p>' +
        '<button class="btn btn-lime" type="submit" style="margin-top:1.25rem">' + icon("check") + (P ? "Save details" : "Create my Passport") + "</button></form>";
    }

    function shareCard() {
      var url = shareURL(P.handle);
      if (!P.is_public) {
        return '<div class="panel-card pp-sharecard off"><div><h2 class="card-title">Your Passport is private</h2><p>Only you can see it. Turn on <strong>Public</strong> in the details below when you\'re ready to share it.</p></div>' +
          '<a class="btn btn-ghost btn-sm" href="#pp-setup" data-pp-jump>' + icon("settings") + "Passport details</a></div>";
      }
      var txt = "My SWABUD Passport: " + url;
      return '<div class="panel-card pp-sharecard"><div class="pp-qr">' + qrSVG(url) + "</div><div>" +
        '<h2 class="card-title">Your Passport is live</h2><p class="mono pp-url"><a href="' + esc(url) + '" target="_blank" rel="noopener">' + esc(url.replace(/^https?:\/\//, "")) + "</a></p>" +
        '<div class="pp-share-actions">' +
        '<button class="btn btn-navy btn-sm" type="button" data-pp-copy="' + esc(url) + '">' + icon("share") + "Copy link</button>" +
        '<button class="btn btn-lime btn-sm" type="button" data-pp-story>' + icon("download") + "Story image</button>" +
        '<a class="btn btn-ghost btn-sm" href="https://wa.me/?text=' + encodeURIComponent(txt) + '" target="_blank" rel="noopener">' + icon("whatsapp") + "WhatsApp</a>" +
        '<a class="btn btn-ghost btn-sm" href="https://www.linkedin.com/sharing/share-offsite/?url=' + encodeURIComponent(url) + '" target="_blank" rel="noopener">' + icon("linkedin") + "LinkedIn</a>" +
        '<a class="btn btn-ghost btn-sm" href="' + esc(url) + '" target="_blank" rel="noopener">' + icon("eye") + "View page</a>" +
        "</div><p class=\"hint\">Put this link on your CV, LinkedIn and applications. The story image has a QR code to your page.</p></div></div>";
    }

    function addForm() {
      var pre = PREFILL || {}, cat = pre.category || "hackathons";
      var dl = DATA.map(function (o) { return '<option value="' + esc(o.t) + '"></option>'; }).join("");
      var catOpts = CAT_ORDER.map(function (k) { return '<option value="' + k + '"' + (k === cat ? " selected" : "") + ">" + esc(CATS[k][0]) + "</option>"; }).join("");
      return '<form class="form-card pp-form" id="pp-add" novalidate><h2 class="card-title">Add an achievement</h2>' +
        '<p class="hint" style="margin-bottom:1rem">Start typing to pick something listed on SWABUD, or write your own. Add a proof link to get the <strong>Verified by SWABUD</strong> tick.</p>' +
        '<div class="form-grid">' +
        '<div class="field full"><label for="pa-title">What was it? (required)</label><input class="input" id="pa-title" name="title" list="pa-list" required maxlength="140" autocomplete="off" placeholder="e.g. Godawari Hacks 2.0" value="' + esc(pre.title || "") + '"><datalist id="pa-list">' + dl + "</datalist>" +
        '<input type="hidden" name="slug" value="' + esc(pre.slug || "") + '"><span class="hint" data-pa-linked' + (pre.slug ? "" : " hidden") + ">" + icon("check") + "Linked to the SWABUD listing</span></div>" +
        '<div class="field"><label for="pa-cat">Category</label><select class="input" id="pa-cat" name="category">' + catOpts + "</select></div>" +
        '<div class="field"><label for="pa-result">Your result</label><select class="input" id="pa-result" name="result">' + opts(RESULT_FOR[cat], pre.result || "", RESULTS) + "</select></div>" +
        '<div class="field"><label for="pa-org">Organizer</label><input class="input" id="pa-org" name="organizer" maxlength="120" value="' + esc(pre.organizer || "") + '"></div>' +
        '<div class="field"><label for="pa-date">When (required)</label><input class="input" id="pa-date" name="happened_on" type="date" required min="2000-01-01" max="' + addDays(todayISO(), 31) + '" value="' + esc(pre.happened_on || "") + '"></div>' +
        '<div class="field full"><label for="pa-proof">Proof link (optional)</label><input class="input" id="pa-proof" name="proof_url" type="url" maxlength="500" placeholder="https://drive.google.com/... (certificate, result post or acceptance email screenshot)"><span class="hint">Only the SWABUD team sees this link. Make sure it opens for anyone with the link.</span></div>' +
        '<div class="field full"><label for="pa-note">A line about it (optional)</label><input class="input" id="pa-note" name="note" maxlength="300" placeholder="e.g. Built a bus-tracking app for Pokhara with 3 friends"></div>' +
        "</div>" +
        '<p class="error" data-pp-error role="alert" hidden></p>' +
        '<button class="btn btn-lime" type="submit" style="margin-top:1.25rem">' + icon("plus") + "Add to my Passport</button></form>";
    }

    function suggestions() {
      var have = {};
      ENTRIES.forEach(function (e) { if (e.slug) have[e.slug] = 1; });
      var now = Date.now();
      var list = SAVED.filter(function (r) {
        var o = BY[r.slug]; if (!o || have[r.slug]) return false;
        if (r.status === "accepted") return true;
        if (r.status !== "applied") return false;
        var ph = SW.phase ? SW.phase({ base: o.b, opens: o.op, deadline: o.dl, start: o.st, end: o.en }, now) : { s: "" };
        return ph.s === "closed" || ph.s === "ended";
      }).slice(0, 6);
      if (!list.length) return "";
      return '<div class="panel-card pp-sugg"><div class="panel-head"><div><h2>From your tracker</h2><p>Things you were accepted to or applied for. Did you take part?</p></div></div><ul class="mini-list">' +
        list.map(function (r) { var o = BY[r.slug]; return "<li><span>" + esc(o.t) + '</span><button class="btn btn-ghost btn-sm" type="button" data-pp-suggest="' + esc(r.slug) + '">' + icon("plus") + "Add</button></li>"; }).join("") + "</ul></div>";
    }

    function entriesList() {
      if (!ENTRIES.length) return '<div class="empty small"><p>No achievements yet. Add the first one above: even "took part" counts.</p></div>';
      return '<ol class="pp-entries pp-mine">' + ENTRIES.map(function (e) {
        return '<li class="pp-entry' + (e.status === "rejected" ? " rejected" : "") + '">' + entryCore(e) + statusChip(e) +
          '<div class="pp-entry-actions">' + (e.status === "verified" ? '<a class="btn btn-ghost btn-sm" href="' + esc(linkedIn(e)) + '" target="_blank" rel="noopener">' + icon("linkedin") + "Add to LinkedIn</a>" : "") +
          '<button class="btn btn-ghost btn-sm btn-danger" type="button" data-pp-del="' + esc(e.id) + '">' + icon("close") + "Remove</button></div></div></li>";
      }).join("") + "</ol>";
    }

    function render() {
      if (!P) { app.innerHTML = '<div class="pp-setup-wrap">' + intro() + setupForm() + "</div>"; wireSetup(); return; }
      var bs = badges(ENTRIES), on = bs.filter(function (x) { return x.on; }).length;
      app.innerHTML = shareCard() +
        '<div class="pp-grid"><div class="pp-col">' + addForm() + suggestions() +
        '<div class="panel-card"><div class="panel-head"><div><h2>My achievements <span class="tab-count">' + ENTRIES.length + "</span></h2><p>Entries can't be edited once added, so a verified tick always matches its details. Remove one and add it again to change it.</p></div></div>" + entriesList() + "</div>" +
        '</div><div class="pp-col">' +
        '<div class="panel-card"><div class="panel-head"><div><h2>Badges <span class="tab-count">' + on + "/" + BADGES.length + "</span></h2><p>Earned automatically from your achievements.</p></div></div>" +
        '<ul class="pp-badges">' + bs.map(badgeHTML).join("") + "</ul></div>" +
        '<details class="pp-details"' + (P.is_public ? "" : " open") + "><summary>" + icon("settings") + "Passport details and privacy</summary>" + setupForm() + "</details>" +
        "</div></div>";
      wireSetup(); wireAdd();
    }
    function intro() {
      return '<div class="pp-intro"><p class="eyebrow">New on SWABUD</p><h2>Your SWABUD Passport</h2>' +
        "<p>Show colleges, scholarship panels and employers what you've actually done, in one link.</p><ul>" +
        "<li>" + icon("trophy") + "Add hackathons, CTFs, scholarships, courses and volunteering</li>" +
        "<li>" + icon("check") + "Send proof and get a <strong>Verified by SWABUD</strong> tick</li>" +
        "<li>" + icon("spark") + "Earn badges and share a story image with a QR code</li></ul>" +
        '<a class="link-arrow" href="' + base() + 'passport.html" target="_blank" rel="noopener">See an example ' + icon("arrow") + "</a></div>";
    }

    function formErr(f, m) { var el = $("[data-pp-error]", f); el.textContent = m || ""; el.hidden = !m; }
    function wireSetup() {
      var f = $("#pp-setup"); if (!f) return;
      var hint = $("[data-pp-handle-hint]", f);
      f.elements.handle.addEventListener("input", function () {
        var v = f.elements.handle.value.toLowerCase().replace(/[^a-z0-9-]/g, "");
        if (v !== f.elements.handle.value) f.elements.handle.value = v;
        var pr = handleProblem(v);
        hint.textContent = pr || "Your page: swabud.tech/u/" + v;
        hint.classList.toggle("bad", !!pr);
      });
      f.addEventListener("submit", function (ev) {
        ev.preventDefault();
        var el = f.elements, h = el.handle.value.trim();
        var pr = handleProblem(h); if (pr) { formErr(f, pr); el.handle.focus(); return; }
        var name = el.name.value.trim(); if (name.length < 2) { formErr(f, "Add the name to show on your Passport."); el.name.focus(); return; }
        var links = el.links.value.split(/\s+/).map(function (s) { return s.trim(); }).filter(Boolean);
        if (links.length > 4) { formErr(f, "Add up to 4 links."); return; }
        var badLink = links.filter(function (u) { return !safeURL(u) || u.length > 300; })[0];
        if (badLink) { formErr(f, "Links must start with https:// (" + badLink.slice(0, 60) + ")"); return; }
        formErr(f, "");
        var row = { handle: h, name: name, headline: el.headline.value.trim(), college: el.college.value.trim(), city: el.city.value.trim(), province: el.province.value, bio: el.bio.value.trim(), links: links, is_public: el.is_public.checked };
        var btn = f.querySelector("[type=submit]"); btn.disabled = true;
        var first = !P;
        B.savePassport(row).then(function (saved) {
          P = Object.assign({}, P || {}, row, saved || {});
          toast(first ? "Your Passport is ready" : "Saved");
          render();
          if (first) window.scrollTo({ top: app.getBoundingClientRect().top + window.scrollY - 90, behavior: "smooth" });
        }).catch(function (x) { btn.disabled = false; formErr(f, x.message); });
      });
    }
    function wireAdd() {
      var f = $("#pp-add"); if (!f) return;
      var el = f.elements, linked = $("[data-pa-linked]", f);
      var syncResults = function () {
        var cur = el.result.value, list = RESULT_FOR[el.category.value] || RESULT_FOR.other;
        el.result.innerHTML = opts(list, list.indexOf(cur) !== -1 ? cur : list[0], RESULTS);
      };
      el.category.addEventListener("change", syncResults);
      el.title.addEventListener("input", function () {
        var t = el.title.value.trim(), o = DATA.filter(function (x) { return x.t === t; })[0];
        if (o) {
          el.slug.value = o.s;
          if (CATS[o.c]) { el.category.value = o.c; syncResults(); }
          if (!el.organizer.value) el.organizer.value = o.o || "";
          if (!el.happened_on.value) { var d = o.en || o.st || o.dl; if (d && d <= todayISO()) el.happened_on.value = d; }
        } else el.slug.value = "";
        linked.hidden = !el.slug.value;
      });
      f.addEventListener("submit", function (ev) {
        ev.preventDefault();
        var title = el.title.value.trim(), date = el.happened_on.value, proof = el.proof_url.value.trim();
        if (title.length < 2) { formErr(f, "Add what it was."); el.title.focus(); return; }
        if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) { formErr(f, "Add when it happened."); el.happened_on.focus(); return; }
        if (date > addDays(todayISO(), 31)) { formErr(f, "The date can't be more than a month in the future."); return; }
        if (proof && !safeURL(proof)) { formErr(f, "The proof link must start with https://"); el.proof_url.focus(); return; }
        formErr(f, "");
        var row = { slug: el.slug.value || null, title: title, category: el.category.value, organizer: el.organizer.value.trim(), result: el.result.value, happened_on: date, proof_url: proof || null, note: el.note.value.trim() };
        var btn = f.querySelector("[type=submit]"); btn.disabled = true;
        B.addEntry(row).then(function (saved) {
          ENTRIES.unshift(saved || Object.assign({ id: Date.now(), status: proof ? "pending" : "self" }, row));
          ENTRIES.sort(function (a, b) { return String(b.happened_on).localeCompare(String(a.happened_on)); });
          PREFILL = null;
          toast(proof ? "Added. We'll check your proof soon." : "Added to your Passport");
          render();
        }).catch(function (x) { btn.disabled = false; formErr(f, x.message); });
      });
    }

    app.addEventListener("click", function (e) {
      var d = e.target.closest("[data-pp-del]");
      if (d) {
        if (!d.classList.contains("confirm")) {
          d.classList.add("confirm"); d.lastChild.textContent = "Click again to remove";
          setTimeout(function () { if (d.isConnected) { d.classList.remove("confirm"); d.lastChild.textContent = "Remove"; } }, 5000);
          return;
        }
        var id = d.getAttribute("data-pp-del"); d.disabled = true;
        B.deleteEntry(isNaN(Number(id)) ? id : Number(id)).then(function () {
          ENTRIES = ENTRIES.filter(function (x) { return String(x.id) !== id; }); toast("Removed"); render();
        }).catch(function (x) { d.disabled = false; toast(x.message); });
        return;
      }
      var s = e.target.closest("[data-pp-suggest]");
      if (s) {
        var o = BY[s.getAttribute("data-pp-suggest")], row = SAVED.filter(function (r) { return r.slug === o.s; })[0];
        var date = o.en || o.st || o.dl || "";
        PREFILL = { title: o.t, slug: o.s, category: CATS[o.c] ? o.c : "other", organizer: o.o || "", happened_on: date && date <= todayISO() ? date : "",
          result: row && row.status === "accepted" && /scholarships|internships|jobs|programs/.test(o.c) ? "selected" : "" };
        render();
        var f = $("#pp-add"); f.scrollIntoView({ behavior: "smooth", block: "center" }); f.elements.result.focus();
        return;
      }
      if (e.target.closest("[data-pp-story]")) { saveStory(Object.assign({}, P, { entries: visible(ENTRIES) }), e.target.closest("[data-pp-story]")); return; }
      if (e.target.closest("[data-pp-reload]")) { location.reload(); return; }
      var j = e.target.closest("[data-pp-jump]");
      if (j) { e.preventDefault(); var det = $(".pp-details", app); if (det) det.open = true; var sf = $("#pp-setup"); if (sf) sf.scrollIntoView({ behavior: "smooth", block: "start" }); }
    });

    A.ready.then(function (ctx) {
      if (!ctx || !ctx.user || !ctx.backend || !ctx.backend.getPassport) return;
      B = ctx.backend; USER = ctx.user;
      app.innerHTML = '<p class="profile-loading">' + icon("clock") + "Loading your Passport...</p>";
      Promise.all([B.getPassport(), B.listEntries(), B.listSaved().catch(function () { return []; }), B.getProfile().catch(function () { return {}; })]).then(function (r) {
        P = r[0]; ENTRIES = r[1] || []; SAVED = r[2] || []; PROFILE = r[3] || {};
        render();
      }).catch(function (e) {
        if (e && e.code === "no_table") {
          app.innerHTML = '<div class="pp-setup-wrap">' + intro().replace("New on SWABUD", "Launching soon") +
            '<div class="form-card"><h2 class="card-title">Almost here</h2><p>The SWABUD Passport is being switched on. Check back soon: your achievements, badges and verified ticks will live here.</p></div></div>';
          return;
        }
        app.innerHTML = '<div class="empty"><h3>We couldn\'t load your Passport</h3><p>' + esc(e && e.message) + '</p><button class="btn btn-navy" type="button" data-pp-reload>Try again</button></div>';
      });
    });
  }

  SW.passport = { BADGES: BADGES, CATS: CATS, RESULTS: RESULTS, badges: badges, shareURL: shareURL, viewHTML: viewHTML };
  if (PAGE === "passport") publicPage();
  if (PAGE === "profile") profileTab();
})();
