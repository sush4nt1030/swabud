/* SWABUD "Is this real?" checker (check.html).
   A student pastes a link, a message, a poster's text or an offer letter. Everything runs in the browser: nothing is sent anywhere.
   1. Links are compared with the official links of SWABUD's verified listings and sources (window.SWABUD_CHECK, built by build.py).
   2. Web addresses that borrow a verified organizer's name but aren't its real site are flagged as look-alikes.
   3. The text is scanned for the warning signs seen in Nepal's study and scholarship scams.
   The result is a guide, not proof: the page always says to confirm on the official site. */
(function () {
  "use strict";
  var form = document.getElementById("check-form");
  var C = window.SWABUD_CHECK;
  if (!form || !C) return;
  var input = document.getElementById("check-text"), out = document.getElementById("check-result");

  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }

  /* web addresses: full links, and bare domains such as chevening.org or abc-university.ae */
  var SLD = ["com", "edu", "org", "gov", "net", "ac", "co", "mil"];
  function hostOf(u) {
    var m = String(u).toLowerCase().match(/^(?:[a-z][a-z0-9+.-]*:\/\/)?(?:[^@\/\s]+@)?([a-z0-9.-]+\.[a-z]{2,})(?::\d+)?(\/[^\s]*)?/);
    if (!m) return null;
    return { host: m[1].replace(/^www\./, "").replace(/\.$/, ""), path: (m[2] || "/").replace(/[).,;'"]+$/, "") };
  }
  function base(host) { /* registrable domain: hackathon.bic.edu.np -> bic.edu.np, x.y.com -> y.com */
    var p = host.split(".");
    if (p.length >= 3 && p[p.length - 1].length === 2 && SLD.indexOf(p[p.length - 2]) !== -1) return p.slice(-3).join(".");
    return p.slice(-2).join(".");
  }
  function label(host) { return base(host).split(".")[0]; }
  function findLinks(text) {
    var seen = {}, res = [];
    var re = /\b(?:https?:\/\/)?(?:[a-z0-9-]+\.)+[a-z]{2,}(?:\/[^\s<>"']*)?/gi, m;
    while ((m = re.exec(text))) {
      var raw = m[0];
      if (/@/.test(text.charAt(m.index - 1))) continue; /* part of an email address */
      if (!/^https?:\/\//i.test(raw) && !/\.(com|org|net|edu|gov|np|ae|uk|jp|au|ca|de|io|in|info|me|ly|gl|gg|co|ac|dev|tech|site|online|xyz)(\/|$)/i.test(raw)) continue;
      var h = hostOf(raw);
      if (h && !seen[h.host + h.path]) { seen[h.host + h.path] = 1; res.push(Object.assign({ raw: raw }, h)); }
    }
    return res;
  }

  function checkLink(l) {
    var gen = C.generic.indexOf(l.host) !== -1 || C.generic.indexOf(base(l.host)) !== -1;
    var short = C.short.indexOf(l.host) !== -1;
    if (short) return { level: "warn", text: "<strong>" + esc(l.host) + "</strong> is a link shortener, so you can't see where it really goes. Ask for the full official link, or find the opportunity on the organizer's own site." };
    var hit = null;
    C.official.forEach(function (o) {
      if (hit) return;
      var oh = o.h;
      if (gen) { if (l.host === oh && (l.path + "/").indexOf(o.p.replace(/\/$/, "") + "/") === 0 && o.p !== "/") hit = o; }
      else if (l.host === oh || l.host.slice(-(oh.length + 1)) === "." + oh || base(l.host) === base(oh) && C.generic.indexOf(base(oh)) === -1) hit = o;
    });
    if (hit) return { level: "ok", text: "<strong>" + esc(l.host) + "</strong> matches the official site of " + (hit.u ? '<a href="' + esc(hit.u) + '">' + esc(hit.t) + "</a>" : esc(hit.t)) + ", which SWABUD has checked." };
    if (gen) return { level: "info", text: "<strong>" + esc(l.host) + "</strong> is a platform where anyone can make a page or form. It may be genuine, but check that the organizer links to it from their own website or verified account." };
    var lab = label(l.host), look = null;
    C.brands.forEach(function (b) {
      if (!look && lab !== b.l && l.host.indexOf(b.l) !== -1 && base(l.host) !== b.b) look = b;
    });
    if (look) return { level: "bad", text: "<strong>" + esc(l.host) + "</strong> uses the name “" + esc(look.l) + "” but it is <strong>not</strong> the official site. The real one is <strong>" + esc(look.b) + "</strong>. Look-alike addresses are a common trick." };
    if (/\.(ae)$/.test(l.host)) return { level: "warn", text: "<strong>" + esc(l.host) + "</strong> is a UAE address. In 2025 Nepali students lost lakhs to fake institutes in UAE free zones. Check the institute with the Ministry of Education (moest.gov.np) before you pay anything." };
    return { level: "unknown", text: "<strong>" + esc(l.host) + "</strong> is not one of the official sites SWABUD has checked. That doesn't make it fake, but confirm it yourself." };
  }

  /* warning signs in the text (English, romanised Nepali and Nepali) */
  var SIGNS = [
    ["bad", "Asks you to pay to apply, confirm or reserve a seat", /\b(processing|registration|application|confirmation|reservation|booking|service|admission|visa) (fee|fees|charge|charges)\b|\bpay (rs\.?|npr|usd|\$|inr)|\bdeposit\b|\b(seat|slot) (booking|reservation|confirm)|\bconfirm (your|ur) (seat|selection|admission)|शुल्क|पैसा (तिर्|बुझा)|paisa (tirnu|tirnus|bujhau)/i,
      "Real scholarships and fellowships don't charge you to receive them. A fee to “confirm” a prize or seat is the most common scam."],
    ["bad", "Promises a guaranteed visa, job, admission or scholarship", /\bguarantee(d|s)?\b|\b100 ?% (visa|job|placement|scholarship|admission|success)|\bsure ?shot\b|पक्का|pakka (visa|job)/i,
      "Nobody honest can guarantee a visa or a selection. Embassies and universities decide that."],
    ["bad", "Asks for ID documents, bank details or passwords", /\b(citizenship|nagarikta)\b|नागरिकता|\bpassport (copy|number|scan)|\bbank (account|details|statement|login)|\botp\b|\bpassword\b|\bpin (code|number)\b|\bcvv\b/i,
      "Never send your citizenship, passport, bank details or any code by chat. Official programmes collect documents through their own secure portal."],
    ["bad", "Says you won something you never applied for", /\byou (have )?(won|been selected|been awarded|been shortlisted)\b|\bcongratulations?\b.*\b(selected|winner|won|awarded)\b|\blucky (winner|draw)\b/i,
      "If you didn't apply, you can't have been selected."],
    ["warn", "Pushes you to hurry", /\b(only|last) (\d+ )?(seats?|slots?|hours?|days?) (left|remaining)\b|\btoday only\b|\bact (now|fast)\b|\blimited seats?\b|\bimmediately\b|\burgent(ly)?\b|\bwithin 24 hours\b|\bdeadline today\b/i,
      "Pressure to decide fast is how scammers stop you from checking."],
    ["warn", "Contact is only a personal phone, WhatsApp or free email", /\b(whatsapp|viber|telegram|imo)\b|@(gmail|yahoo|hotmail|outlook|proton(mail)?)\.(com|me)|\b9[78]\d{8}\b/i,
      "Real organizations use their own email domain and website. A Gmail address or a WhatsApp number alone is not enough."],
    ["warn", "Mentions a study-abroad agent or consultancy", /\bconsult(ancy|ancies|ant|ants)\b|\b(agent|agency)\b|\bvisa process(ing)?\b|\bfile (open|opening|processing)\b/i,
      "Check that the consultancy holds a valid licence from the Ministry of Education, and never pay an agent for a scholarship. Scholarships like Chevening, Fulbright, MEXT or Gates Cambridge are applied for directly, for free."],
    ["warn", "Mentions a UAE free-zone institute", /\b(ajman|sharjah|dubai|ras al ?khaimah|rak|fujairah|umm al ?quwain)\b[\s\S]{0,80}\b(free ?zone|university|college|institute|campus)\b|\bfree ?zone\b[\s\S]{0,40}\b(university|college|institute)\b/i,
      "In 2025 many Nepali students paid up to Rs 15 lakh to fake institutes in UAE free zones. The Ministry of Education started listing them. Check before paying."]
  ];

  function run(text) {
    var links = findLinks(text), linkRes = links.slice(0, 8).map(checkLink);
    var signs = SIGNS.filter(function (s) { return s[2].test(text); });
    var bad = signs.some(function (s) { return s[0] === "bad"; }) || linkRes.some(function (r) { return r.level === "bad"; });
    var warn = signs.length > 0 || linkRes.some(function (r) { return r.level === "warn"; });
    var ok = linkRes.length > 0 && linkRes.every(function (r) { return r.level === "ok"; });
    var v;
    if (bad) v = ["bad", "alert", "Warning signs found", "This has signs we see in scams. Don't pay anything or send documents until you have confirmed it on the organizer's official website."];
    else if (ok && !warn) v = ["ok", "check", "The link matches a verified official site", "Good sign. Still open the link yourself and make sure the dates and details match the message."];
    else if (warn) v = ["warn", "alert", "Be careful", "We found things worth checking before you go further."];
    else v = ["unknown", "shield", "We couldn't confirm this", "Nothing obviously wrong, but it isn't something SWABUD has verified. Find it on the organizer's own website before you apply."];

    var html = '<div class="ck-verdict" data-level="' + v[0] + '">' + icon(v[1]) + "<div><h2>" + v[2] + "</h2><p>" + v[3] + "</p></div></div>";
    if (linkRes.length) html += '<h3 class="ck-h">Links</h3><ul class="ck-list">' + linkRes.map(function (r) { return '<li data-level="' + r.level + '">' + r.text + "</li>"; }).join("") + "</ul>";
    if (signs.length) html += '<h3 class="ck-h">Warning signs in the text</h3><ul class="ck-list">' + signs.map(function (s) { return '<li data-level="' + s[0] + '"><strong>' + esc(s[1]) + ".</strong> " + esc(s[3]) + "</li>"; }).join("") + "</ul>";
    if (!links.length) html += '<p class="ck-tip">' + icon("compass") + "Tip: paste the link too, if there is one. Links are the easiest thing to check.</p>";
    html += '<div class="ck-next"><h3 class="ck-h">What to do next</h3><ul class="checklist">' +
      "<li>" + icon("check") + "<span>Search for the opportunity on SWABUD, or on the organizer's official website, and compare the details.</span></li>" +
      "<li>" + icon("check") + "<span>Never pay to receive a scholarship, prize or selection, and never send passwords, OTP codes or ID copies by chat.</span></li>" +
      "<li>" + icon("check") + '<span>Not sure? <a href="contact.html">Send it to SWABUD</a> and we will look into it. You can also report fraud to the Nepal Police Cyber Bureau.</span></li></ul></div>';
    out.innerHTML = html;
    out.hidden = false;
    out.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  form.addEventListener("submit", function (ev) {
    ev.preventDefault();
    var t = (input.value || "").trim();
    if (t.length < 4) { input.focus(); return; }
    run(t);
  });
  Array.prototype.forEach.call(document.querySelectorAll("[data-check-example]"), function (b) {
    b.addEventListener("click", function () { input.value = b.getAttribute("data-check-example"); run(input.value); });
  });
  var pre = new URLSearchParams(location.search).get("q");
  if (pre) { input.value = pre.slice(0, 2000); run(input.value); }
})();
