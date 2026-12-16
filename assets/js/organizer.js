/* SWABUD organizer dashboard (organizer.html).
   Colleges, clubs, companies and communities create an organizer account, send events for review, see how students
   respond, manage their team and choose a plan. Nothing an organizer writes goes on the site by itself: the SWABUD team
   checks every account and every event first (admin panel, Organizers tab).
   All rules (who can do what, plan limits, protected fields) are enforced in the database: supabase/organizers.sql.
   Shared code and the plan list: assets/js/orgs.js. */
(function () {
  "use strict";
  var SW = window.SWABUD = window.SWABUD || {};
  var A = SW.auth, O = SW.orgs;
  var app = document.getElementById("org-app");
  if (!app) return;
  if (!A || !O) { app.innerHTML = "<p>The organizer dashboard couldn't start. Reload the page.</p>"; return; }
  var api = O.api, PLANS = O.PLANS, KINDS = O.KINDS, PROV = O.PROV, esc = O.esc, icon = O.icon, num = O.num;
  var CATS = [["hackathons", "Hackathon"], ["ctf", "CTF"], ["internships", "Internship or fellowship"], ["scholarships", "Scholarship"], ["events", "Event or workshop"], ["courses", "Course"], ["volunteering", "Volunteering"], ["programs", "Programme"]];
  var CAT = {}; CATS.forEach(function (c) { CAT[c[0]] = c[1]; });
  var LEVELS = ["All levels", "Beginner-friendly", "Beginner to intermediate", "Intermediate", "Advanced"];
  var EV = { review: ["In review", "b-wait"], changes: ["Changes needed", "b-warn"], published: ["Live on SWABUD", "b-ok"], rejected: ["Not listed", "b-off"], withdrawn: ["Withdrawn", "b-off"] };
  var REQ = { claim: "Link a listing", change: "Change a listing", upgrade: "Plan", remove: "Remove a listing", other: "Message" };
  var TABS = [["overview", "Overview", "compass"], ["events", "Events", "calendar"], ["stats", "Stats", "chart"], ["team", "Team", "users"], ["profile", "Profile", "settings"], ["plan", "Plan", "spark"]];
  var HTTPS = /^https:\/\/[a-z0-9.-]+\.[a-z]{2,}(\/[^\s<>"]*)?$/i;
  var S = { orgs: [], invites: [], cur: null, tab: "overview", events: null, requests: null, team: null, stats: null, days: 30, payments: null, eventForm: null, busy: false };
  var CUR_KEY = "swabud-org-current";

  /* ---------- helpers ---------- */
  function $(sel, scope) { return (scope || document).querySelector(sel); }
  function each(sel, fn, scope) { Array.prototype.forEach.call((scope || document).querySelectorAll(sel), fn); }
  function toast(m) { if (SW.toast) SW.toast(m); }
  function lsGet(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
  function lsSet(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* ignore */ } }
  function base() { return A.base || ""; }
  function fdate(s) { return O.fdate(s); }
  function day(s) { if (!s) return ""; var p = String(s).slice(0, 10).split("-").map(Number); var M = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]; return p[2] + " " + M[p[1] - 1] + " " + p[0]; }
  function todayISO() { return new Date(Date.now() + 345 * 60000).toISOString().slice(0, 10); }
  function plan(o) { return PLANS[o.plan] || PLANS.free; }
  function isOwner() { return S.cur && S.cur.role === "owner"; }
  function approved() { return S.cur && S.cur.status === "approved"; }
  function field(id, label, input, help, req, cls) {
    return '<div class="field' + (cls ? " " + cls : "") + '"><label for="' + id + '">' + label + (req ? " (required)" : "") + "</label>" + input + (help ? '<span class="hint">' + help + "</span>" : "") + "</div>";
  }
  function input(id, name, v, attrs) { return '<input class="input" id="' + id + '" name="' + name + '" value="' + esc(v == null ? "" : v) + '"' + (attrs || "") + ">"; }
  function area(id, name, v, rows, max) { return '<textarea class="input" id="' + id + '" name="' + name + '" rows="' + rows + '" maxlength="' + max + '">' + esc(v || "") + "</textarea>"; }
  function select(id, name, v, opts) { return '<select class="input" id="' + id + '" name="' + name + '">' + opts.map(function (o) { return '<option value="' + esc(o[0]) + '"' + (o[0] === v ? " selected" : "") + ">" + esc(o[1]) + "</option>"; }).join("") + "</select>"; }
  function formData(form) { var d = {}; Array.prototype.forEach.call(form.elements, function (el) { if (!el.name) return; d[el.name] = el.type === "checkbox" ? el.checked : el.value.trim(); }); return d; }
  function formError(form, msg) { var p = form.querySelector("[data-form-error]"); if (p) { p.textContent = msg; p.hidden = !msg; if (msg) p.scrollIntoView({ block: "nearest", behavior: "smooth" }); } }
  function busy(btn, on, label) {
    if (!btn) return;
    if (on) { btn.disabled = true; btn.setAttribute("data-label", btn.innerHTML); btn.textContent = label || "Saving..."; }
    else { btn.disabled = false; if (btn.getAttribute("data-label")) btn.innerHTML = btn.getAttribute("data-label"); }
  }
  function statusChip(o) {
    var m = { pending: ["Waiting for approval", "b-wait"], approved: ["Approved", "b-ok"], rejected: ["Changes needed", "b-warn"], suspended: ["Suspended", "b-off"] }[o.status] || [o.status, ""];
    return '<span class="od-badge ' + m[1] + '">' + esc(m[0]) + "</span>";
  }
  function planChip(o) {
    var p = plan(o), txt = p.name + (o.plan !== "free" && o.plan_source === "trial" ? " trial" : "");
    return '<span class="od-badge b-plan-' + esc(o.plan) + '">' + icon("spark") + esc(txt) + "</span>";
  }
  function gate(html) { app.innerHTML = '<div class="od-gate">' + html + "</div>"; }
  /* a small dialog instead of the browser's confirm() and prompt(); resolves with true, the typed text, or null */
  function dialog(title, text, ok, opts) {
    opts = opts || {};
    return new Promise(function (resolve) {
      var wrap = document.createElement("div"), back = document.activeElement;
      wrap.className = "od-modal";
      wrap.innerHTML = '<div class="od-dialog" role="dialog" aria-modal="true" aria-labelledby="od-dlg-h"><h2 id="od-dlg-h">' + esc(title) + "</h2><p>" + esc(text) + "</p>" +
        (opts.input ? '<label class="visually-hidden" for="od-dlg-in">' + esc(opts.input) + '</label><textarea class="input" id="od-dlg-in" rows="3" maxlength="1000" placeholder="' + esc(opts.input) + '"></textarea>' : "") +
        '<div class="od-form-actions"><button class="btn ' + (opts.danger ? "btn-navy" : "btn-lime") + '" type="button" data-dlg-ok>' + esc(ok) + '</button><button class="btn btn-ghost" type="button" data-dlg-no>Cancel</button></div></div>';
      document.body.appendChild(wrap);
      var inp = wrap.querySelector("textarea");
      function close(v) { document.removeEventListener("keydown", key); if (wrap.parentNode) wrap.parentNode.removeChild(wrap); if (back && back.focus) back.focus(); resolve(v); }
      function key(e) { if (e.key === "Escape") close(null); }
      document.addEventListener("keydown", key);
      wrap.addEventListener("click", function (e) {
        if (e.target === wrap || e.target.closest("[data-dlg-no]")) close(null);
        else if (e.target.closest("[data-dlg-ok]")) { if (inp && !inp.value.trim()) { inp.focus(); return; } close(inp ? inp.value.trim() : true); }
      });
      (inp || wrap.querySelector("[data-dlg-ok]")).focus();
    });
  }
  function setupNote(e) {
    if (e && e.code === "no_table") { gate("<h2>Organizer accounts are almost ready</h2><p>We're switching them on. Please check back soon, or write to <a href=\"mailto:info@swabud.tech\">info@swabud.tech</a> in the meantime.</p>"); return true; }
    return false;
  }

  /* ---------- routing ---------- */
  function readHash() {
    var h = (location.hash || "").replace(/^#/, "");
    var m = /^org=([0-9a-f-]{36})$/.exec(h);
    if (m) { lsSet(CUR_KEY, m[1]); return "overview"; }
    if (h === "new") return "new";
    return TABS.some(function (t) { return t[0] === h; }) ? h : "overview";
  }
  function go(tab) { if (location.hash !== "#" + tab) location.hash = tab; else render(); }
  window.addEventListener("hashchange", function () { S.tab = readHash(); render(); });

  /* ---------- loading ---------- */
  function pickCurrent() {
    var want = lsGet(CUR_KEY);
    S.cur = S.orgs.filter(function (o) { return o.id === want; })[0] || S.orgs[0] || null;
    if (S.cur) lsSet(CUR_KEY, S.cur.id);
  }
  function resetOrgData() { S.events = S.requests = S.team = S.stats = S.payments = null; S.eventForm = null; }
  function load() {
    return Promise.all([api.myOrgs(), api.myInvites().catch(function () { return []; })]).then(function (r) {
      var before = S.cur && S.cur.id;
      S.orgs = r[0] || []; S.invites = r[1] || [];
      pickCurrent();
      if (!S.cur || S.cur.id !== before) resetOrgData();
    });
  }
  function stats(days) {
    days = days || S.days;
    if (S.stats && S.stats.days === days) return Promise.resolve(S.stats);
    return api.stats(S.cur.id, days).then(function (st) { if (days === S.days) S.stats = st || {}; return st || {}; });
  }
  function need(key, fn) {
    if (S[key] !== null) return Promise.resolve(S[key]);
    return fn().then(function (d) { S[key] = d || (key === "stats" || key === "team" ? {} : []); return S[key]; });
  }

  /* ---------- page ---------- */
  function render() {
    if (!S.cur || S.tab === "new") { createView(); return; }
    var o = S.cur;
    var switcher = S.orgs.length > 1 ? '<label class="visually-hidden" for="od-switch">Organizer account</label><select class="input od-switch" id="od-switch">' +
      S.orgs.map(function (x) { return '<option value="' + esc(x.id) + '"' + (x.id === o.id ? " selected" : "") + ">" + esc(x.name) + "</option>"; }).join("") + "</select>" : "";
    var pub = approved() ? '<a class="btn btn-ghost btn-sm" href="' + base() + "org.html?o=" + encodeURIComponent(o.slug) + '" target="_blank" rel="noopener">' + icon("eye") + "Public page</a>" : "";
    var waiting = (S.events || []).filter(function (e) { return e.status === "review" || e.status === "changes"; }).length;
    app.innerHTML = invitesHTML() +
      '<div class="od-top">' + O.monogram(o.name, "lg") + '<div class="od-who"><h2>' + esc(o.name) + (o.verified && o.plan !== "free" ? " " + O.badge(true) : "") + "</h2>" +
      '<p>' + statusChip(o) + planChip(o) + '<span class="od-addr">swabud.tech/org/' + esc(o.slug) + "</span></p></div>" +
      '<div class="od-top-actions">' + switcher + pub + '<a class="btn btn-ghost btn-sm" href="#new">' + icon("plus") + "New account</a></div></div>" +
      '<nav class="tabs od-tabs" aria-label="Organizer sections">' + TABS.map(function (t) {
        return '<a class="tab" href="#' + t[0] + '"' + (S.tab === t[0] ? ' aria-current="page" aria-selected="true"' : "") + ">" + icon(t[2]) + t[1] +
          (t[0] === "events" && waiting ? ' <span class="tab-count">' + waiting + "</span>" : "") + "</a>";
      }).join("") + "</nav>" +
      '<div class="od-panel" id="od-panel" aria-live="polite"><p class="od-loading">' + icon("clock") + "Loading...</p></div>";
    var sw = $("#od-switch");
    if (sw) sw.addEventListener("change", function () { lsSet(CUR_KEY, sw.value); pickCurrent(); resetOrgData(); go("overview"); });
    var view = { overview: overviewView, events: eventsView, stats: statsView, team: teamView, profile: profileView, plan: planView }[S.tab] || overviewView;
    view();
  }
  function panel(html) { var p = $("#od-panel"); if (p) p.innerHTML = html; return p; }
  function panelError(e) { if (!setupNote(e)) panel('<div class="od-callout warn"><p>' + esc(e.message) + '</p><button class="btn btn-ghost btn-sm" type="button" data-reload>Try again</button></div>'); }

  /* ---------- invites to join someone else's team ---------- */
  function invitesHTML() {
    if (!S.invites.length) return "";
    return S.invites.map(function (i) {
      return '<div class="od-invite">' + icon("users") + "<p><strong>" + esc(i.name) + "</strong> invited you to their organizer team as " + (i.role === "owner" ? "an owner" : "an editor") + ".</p>" +
        '<div><button class="btn btn-lime btn-sm" type="button" data-accept="' + esc(i.org_id) + '">Join team</button><button class="btn btn-ghost btn-sm" type="button" data-decline="' + esc(i.org_id) + '">Decline</button></div></div>';
    }).join("");
  }

  /* ---------- create an organizer account ---------- */
  function createView() {
    var first = !S.orgs.length, u = A.user || {};
    var plansHTML = '<ul class="od-steps">' +
      "<li><b>1. Tell us who you are.</b> Your organizer page needs a name, a short description and a website or social page we can check.</li>" +
      "<li><b>2. We check it, usually within 1 to 2 days.</b> We may contact you to confirm who runs the account.</li>" +
      "<li><b>3. Start sending events.</b> Once approved, you get <strong>Pro free for 60 days</strong>: full stats, a featured listing and 3 team members. After that you stay on Free unless you choose a plan. Nothing is deleted.</li></ul>";
    app.innerHTML = invitesHTML() + '<div class="od-create">' +
      '<form class="form-card" id="od-create" novalidate><h2>' + (first ? "Create your organizer account" : "Create another organizer account") + "</h2>" +
      "<p class=\"od-lead\">For colleges, student clubs, companies, communities and non-profits that run opportunities for students in Nepal.</p>" +
      '<div class="form-grid">' +
      field("oc-name", "Organization name", input("oc-name", "name", "", ' required maxlength="100" autocomplete="organization" placeholder="Kathmandu University Computer Club"'), "", true, "full") +
      field("oc-slug", "Page address", '<div class="pp-handle-row"><span class="mono">swabud.tech/org/</span>' + input("oc-slug", "slug", "", ' required maxlength="40" autocomplete="off" spellcheck="false"') + "</div>", '<span data-slug-hint>Lowercase letters, numbers and hyphens. It can\'t change after approval.</span>', true, "full") +
      field("oc-kind", "Type", select("oc-kind", "kind", "college", Object.keys(KINDS).map(function (k) { return [k, KINDS[k]]; })), "", true) +
      field("oc-city", "City", input("oc-city", "city", "", ' maxlength="60" placeholder="Dhulikhel"')) +
      field("oc-prov", "Province", select("oc-prov", "province", "", [["", "Choose one"]].concat(Object.keys(PROV).map(function (k) { return [k, PROV[k]]; })))) +
      field("oc-web", "Website or official social page", input("oc-web", "website", "", ' type="url" maxlength="300" placeholder="https://"'), "Helps us confirm who you are. Must start with https://", false) +
      field("oc-about", "About", area("oc-about", "about", "", 4, 800), "What you do and who your events are for. Shown on your public page.", false, "full") +
      field("oc-email", "Contact email for SWABUD", input("oc-email", "contact_email", u.email || "", ' type="email" maxlength="200" autocomplete="email"'), "Only the SWABUD team sees this.", false) +
      field("oc-phone", "Contact phone", input("oc-phone", "contact_phone", "", ' type="tel" maxlength="24" autocomplete="tel" placeholder="+977"'), "Only the SWABUD team sees this.", false) +
      '<label class="check full"><input type="checkbox" name="agree" required><span>I run or represent this organization, and I agree to the <a href="' + base() + 'terms.html#organizers" target="_blank" rel="noopener">organizer terms</a>.</span></label>' +
      "</div>" +
      '<p class="error" data-form-error role="alert" hidden></p>' +
      '<div class="od-form-actions"><button class="btn btn-lime" type="submit">' + icon("send") + "Send for approval</button>" + (first ? "" : '<a class="btn btn-ghost" href="#overview">Cancel</a>') + "</div></form>" +
      '<aside class="od-aside"><h3>How it works</h3>' + plansHTML + '<p class="od-small"><a class="link-arrow" href="' + base() + 'organizers.html#plans">Compare plans ' + icon("arrow") + "</a></p></aside></div>";
    var form = $("#od-create"), nameIn = $("#oc-name"), slugIn = $("#oc-slug"), hint = $("[data-slug-hint]"), touched = false;
    nameIn.addEventListener("input", function () { if (!touched) { slugIn.value = O.slugify(nameIn.value); slugCheck(); } });
    slugIn.addEventListener("input", function () { touched = true; slugIn.value = slugIn.value.toLowerCase().replace(/[^a-z0-9-]/g, ""); slugCheck(); });
    function slugCheck() { var p = slugIn.value ? O.slugProblem(slugIn.value) : ""; hint.textContent = p || "Your page: swabud.tech/org/" + (slugIn.value || "your-name"); hint.classList.toggle("bad", !!p); }
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var d = formData(form), btn = form.querySelector('[type="submit"]');
      var err = d.name.length < 2 ? "Add your organization's name." : (O.slugProblem(d.slug) || (d.website && !HTTPS.test(d.website) ? "Use the full website address, starting with https://" : "") ||
        (d.contact_email && !/^[^@\s<>"]+@[^@\s<>"]+\.[^@\s<>"]+$/.test(d.contact_email) ? "Check the contact email." : "") || (!d.agree ? "Please confirm you represent this organization." : ""));
      if (err) { formError(form, err); return; }
      formError(form, "");
      busy(btn, true, "Sending...");
      var row = { name: d.name, slug: d.slug, kind: d.kind, city: d.city, province: d.province, website: d.website, about: d.about, contact_email: d.contact_email.toLowerCase(), contact_phone: d.contact_phone };
      api.createOrg(row).then(load).then(function () {
        var made = S.orgs.filter(function (x) { return x.slug === row.slug; })[0];
        if (made) { lsSet(CUR_KEY, made.id); pickCurrent(); resetOrgData(); }
        toast("Sent. We'll check your organizer account within 1 to 2 days.");
        go("overview");
      }).catch(function (x) { busy(btn, false); formError(form, x.message); });
    });
  }

  /* ---------- overview ---------- */
  function planBanner(o) {
    if (o.status !== "approved") return "";
    var left = O.daysLeft(o.plan_until);
    if (o.plan !== "free" && o.plan_source === "trial")
      return '<div class="od-callout plan">' + icon("spark") + "<div><strong>Pro trial: " + left + (left === 1 ? " day" : " days") + " left</strong><p>Free until " + esc(fdate(o.plan_until)) + ". After that you move to the Free plan automatically. Your page, events and followers stay.</p></div>" +
        '<a class="btn btn-navy btn-sm" href="#plan">See plans</a></div>';
    if (o.plan !== "free")
      return '<div class="od-callout ' + (left <= 14 ? "warn" : "plan") + '">' + icon("spark") + "<div><strong>" + esc(plan(o).name) + " plan until " + esc(fdate(o.plan_until)) + "</strong><p>" +
        (left <= 14 ? left + (left === 1 ? " day" : " days") + " left. Renew to keep your full stats, badge and featured listings." : "Prepaid. It never renews by itself.") + "</p></div>" +
        (left <= 14 ? '<a class="btn btn-navy btn-sm" href="#plan">Renew</a>' : "") + "</div>";
    if (o.plan_stored !== "free" && o.plan_until)
      return '<div class="od-callout">' + icon("spark") + "<div><strong>Your " + esc((PLANS[o.plan_stored] || PLANS.pro).name) + " plan ended on " + esc(fdate(o.plan_until)) + "</strong><p>You're on Free now. Everything is still here: your page, events, team and followers.</p></div>" +
        '<a class="btn btn-navy btn-sm" href="#plan">Renew</a></div>';
    return '<div class="od-callout">' + icon("spark") + "<div><strong>Free plan</strong><p>Upgrade for full stats, the Verified organizer badge, featured listings and a bigger team.</p></div>" +
      '<a class="btn btn-navy btn-sm" href="#plan">See plans</a></div>';
  }
  function overviewView() {
    var o = S.cur;
    if (o.status === "pending") {
      panel('<div class="od-callout">' + icon("clock") + "<div><strong>We're checking your organizer account</strong><p>This usually takes 1 to 2 days. We may contact you at " + esc(o.contact_email || "your email") +
        " to confirm who runs it. You can still edit your profile in the meantime.</p></div></div>" +
        '<div class="od-next"><h3>While you wait</h3><ul class="checklist">' +
        "<li>" + icon("check") + "<span>Add a short description and a website or social page, so we can check you quickly. <a href=\"#profile\">Edit profile</a></span></li>" +
        "<li>" + icon("check") + "<span>Once approved you get <strong>Pro free for 60 days</strong>, starting on the day we approve you.</span></li>" +
        "<li>" + icon("check") + "<span>Then send your first event from the Events tab.</span></li></ul></div>");
      return;
    }
    if (o.status === "rejected") {
      panel('<div class="od-callout warn">' + icon("alert") + "<div><strong>We need a few changes before we can approve this account</strong>" +
        (o.review_note ? '<p class="od-note">' + esc(o.review_note) + "</p>" : "<p>Add more details about your organization.</p>") +
        "<p>Update your profile and save it: it comes straight back to us.</p></div><a class=\"btn btn-navy btn-sm\" href=\"#profile\">Edit profile</a></div>");
      return;
    }
    if (o.status === "suspended") {
      panel('<div class="od-callout warn">' + icon("alert") + "<div><strong>This organizer account is suspended</strong>" + (o.review_note ? '<p class="od-note">' + esc(o.review_note) + "</p>" : "") +
        '<p>Its public page is hidden. Write to <a href="mailto:info@swabud.tech">info@swabud.tech</a> if you think this is a mistake.</p></div></div>');
      return;
    }
    panel(planBanner(o) + '<div class="od-kpis" data-kpis>' + kpi("Views", "…", "Last 30 days") + kpi("Followers", "…", "") + kpi("Listings", "…", "Linked to your page") + kpi("Waiting", "…", "Events in review") + "</div>" +
      '<div class="od-two"><div class="panel-card"><div class="panel-head"><div><h2>Get the most out of SWABUD</h2></div></div><ul class="checklist od-todo" data-todo></ul></div>' +
      '<div class="panel-card"><div class="panel-head"><div><h2>Your requests to SWABUD</h2><p>Plans, listing links and changes.</p></div></div><div data-reqs><p class="od-small">Loading...</p></div></div></div>');
    Promise.all([stats(), need("events", function () { return api.events(o.id); }), need("requests", function () { return api.requests(o.id); })]).then(function (r) {
      var st = r[0], evs = r[1], waiting = evs.filter(function (e) { return e.status === "review" || e.status === "changes"; }).length;
      var k = $("[data-kpis]"); if (!k) return;
      k.innerHTML = kpi("Views", num(st.views), "Last " + st.days + " days") + kpi("Followers", num(st.followers), st.new_followers ? "+" + num(st.new_followers) + " this month" : "") +
        kpi("Listings", num((st.listings || []).length), "Linked to your page") + kpi("Waiting", num(waiting), waiting === 1 ? "Event in review" : "Events in review");
      var todo = [
        [!!(o.about && o.website), "Complete your profile with a description and website.", "#profile"],
        [evs.length > 0, "Send your first event for review.", "#events"],
        [Number(o.members) > 1 || PLANS[o.plan].members === 1, "Invite a teammate to help post events.", "#team"],
        [(st.listings || []).length > 0, "Have a listing linked to your page (send an event, or claim one already on SWABUD).", "#events"],
        [Number(st.followers) > 0, "Share your page link so students can follow you: swabud.tech/org/" + o.slug, ""]
      ];
      var t = $("[data-todo]");
      if (t) t.innerHTML = todo.map(function (x) { return '<li class="' + (x[0] ? "done" : "") + '">' + icon(x[0] ? "check" : "arrow") + "<span>" + (x[2] && !x[0] ? '<a href="' + x[2] + '">' + esc(x[1]) + "</a>" : esc(x[1])) + "</span></li>"; }).join("");
      requestsBox();
    }).catch(panelError);
  }
  function kpi(label, val, sub) { return '<div class="od-kpi"><span>' + esc(label) + "</span><b>" + val + "</b><small>" + esc(sub || "") + "</small></div>"; }
  function requestsBox() {
    var box = $("[data-reqs]"); if (!box) return;
    var list = S.requests || [];
    if (!list.length) { box.innerHTML = '<p class="od-small">No requests yet. Ask for a plan in the Plan tab, or link a listing in the Events tab.</p>'; return; }
    box.innerHTML = '<ul class="od-reqs">' + list.slice(0, 8).map(function (r) {
      var st = { open: ["Waiting", "b-wait"], done: ["Done", "b-ok"], declined: ["Declined", "b-off"] }[r.status];
      return "<li><div><b>" + esc(REQ[r.kind] || r.kind) + (r.kind === "upgrade" && r.plan_wanted ? ": " + esc(PLANS[r.plan_wanted].name) + (r.months ? ", " + r.months + (r.months === 1 ? " month" : " months") : "") : "") + "</b>" +
        (r.slug ? " · " + esc(r.slug) : "") + "<small>" + esc(fdate(r.created_at)) + (r.admin_note ? " · SWABUD: " + esc(r.admin_note) : "") + "</small></div>" +
        '<span class="od-badge ' + st[1] + '">' + st[0] + "</span>" + (r.status === "open" ? '<button class="od-link" type="button" data-req-cancel="' + r.id + '">Cancel</button>' : "") + "</li>";
    }).join("") + "</ul>";
  }

  /* ---------- events ---------- */
  function blankEvent() { return { title: "", category: "events", link: "", summary: "", who: "", mode: "In person", region: "nepal", location: S.cur.city || "", opens: "", deadline: "", start_date: "", end_date: "", cost: "Free", free: true, level: "All levels", benefits: "", note: "" }; }
  function eventFormHTML(ev) {
    var editing = !!ev.id;
    return '<form class="form-card od-event-form" id="od-event" novalidate><h2>' + (editing ? "Edit your event" : "Send an event for review") + "</h2>" +
      '<p class="od-lead">The SWABUD team checks it on your official page, then publishes it as a listing' + (S.cur.plan !== "free" ? " (Pro: the same working day)" : " (usually within 1 to 2 days)") + ". You'll see the status here.</p>" +
      '<div class="form-grid">' +
      field("ev-title", "Title", input("ev-title", "title", ev.title, ' required maxlength="140" placeholder="KU Hackathon 2027"'), "The official name, with the year.", true, "full") +
      field("ev-cat", "Category", select("ev-cat", "category", ev.category, CATS), "", true) +
      field("ev-level", "Level", select("ev-level", "level", LEVELS.indexOf(ev.level) === -1 ? "All levels" : ev.level, LEVELS.map(function (l) { return [l, l]; }))) +
      field("ev-link", "Official page", input("ev-link", "link", ev.link, ' type="url" required maxlength="500" placeholder="https://"'), "Your own registration or event page, starting with https://. Students apply there.", true, "full") +
      field("ev-summary", "What it is", area("ev-summary", "summary", ev.summary, 4, 1200), "Two or three plain sentences.", true, "full") +
      field("ev-who", "Who can take part", area("ev-who", "who", ev.who, 2, 800), "Age, level of study, team size, any fee.", false, "full") +
      field("ev-mode", "Format", select("ev-mode", "mode", ev.mode, [["In person", "In person"], ["Online", "Online"], ["Hybrid", "In person and online"]])) +
      field("ev-region", "Where", select("ev-region", "region", ev.region, [["nepal", "In Nepal"], ["online", "Online"], ["abroad", "Abroad"]])) +
      field("ev-loc", "Venue or city", input("ev-loc", "location", ev.location, ' maxlength="160" placeholder="Dhulikhel, Kavre"'), "", false, "full") +
      field("ev-opens", "Applications open", input("ev-opens", "opens", ev.opens, ' type="date"')) +
      field("ev-deadline", "Deadline", input("ev-deadline", "deadline", ev.deadline, ' type="date"')) +
      field("ev-start", "Starts", input("ev-start", "start_date", ev.start_date, ' type="date"')) +
      field("ev-end", "Ends", input("ev-end", "end_date", ev.end_date, ' type="date"')) +
      field("ev-cost", "Cost", input("ev-cost", "cost", ev.cost, ' maxlength="160" placeholder="Free, or Rs 500 per team"')) +
      '<div class="field" style="align-self:end"><label class="check"><input type="checkbox" name="free"' + (ev.free ? " checked" : "") + "><span>It's free for students</span></label></div>" +
      field("ev-benefits", "What participants get", area("ev-benefits", "benefits", ev.benefits, 2, 600), "Prizes, certificates, mentoring, funding.", false, "full") +
      field("ev-note", "Note for the SWABUD team", area("ev-note", "note", ev.note, 2, 600), "Anything that helps us check it. Not shown on the site.", false, "full") +
      "</div>" +
      '<p class="error" data-form-error role="alert" hidden></p>' +
      '<div class="od-form-actions"><button class="btn btn-lime" type="submit">' + icon("send") + (editing ? "Save and send again" : "Send for review") + '</button><button class="btn btn-ghost" type="button" data-ev-cancel>Cancel</button></div></form>';
  }
  function validEvent(d) {
    if (d.title.length < 3) return "Add the event's title.";
    if (!HTTPS.test(d.link)) return "Add the official page, starting with https://";
    if (d.summary.length < 20) return "Write at least a full sentence (20+ characters) about what it is.";
    if (d.start_date && d.end_date && d.end_date < d.start_date) return "The end date is before the start date.";
    if (d.opens && d.deadline && d.deadline < d.opens) return "The deadline is before applications open.";
    if (d.deadline && d.deadline < todayISO()) return "The deadline has already passed.";
    if (!d.deadline && !d.start_date && !d.opens) return "Add at least one date: the deadline, the start date or when applications open.";
    return "";
  }
  function eventsView() {
    var o = S.cur;
    if (o.status !== "approved") { panel('<div class="od-callout">' + icon("clock") + "<div><strong>Events open once we approve your account</strong><p>We'll check it within 1 to 2 days.</p></div></div>"); return; }
    Promise.all([need("events", function () { return api.events(o.id); }), stats(), need("requests", function () { return api.requests(o.id); })]).then(function () { paintEvents(); }).catch(panelError);
  }
  function paintEvents() {
    var o = S.cur, evs = S.events || [], st = S.stats || {}, linked = st.listings || [];
    var BY = {}; (window.SWABUD_DATA || []).forEach(function (x) { BY[x.s] = x; });
    var quota = PLANS[o.plan].featured, used = (st.featured || []).filter(function (f) { var d = new Date(Date.now() + 345 * 60000), s = new Date(Date.parse(f.starts_at) + 345 * 60000); return s.getUTCFullYear() === d.getUTCFullYear() && s.getUTCMonth() === d.getUTCMonth(); }).length;
    var activeFeat = {}; (st.featured || []).forEach(function (f) { if (Date.parse(f.ends_at) > Date.now()) activeFeat[f.slug] = f.ends_at; });
    var html = S.eventForm ? eventFormHTML(S.eventForm) : '<div class="od-bar"><button class="btn btn-lime" type="button" data-ev-new>' + icon("plus") + "Send an event</button><p>Hackathons, CTFs, workshops, internships, scholarships, courses and volunteer calls.</p></div>";
    html += '<h3 class="od-h3">Sent to SWABUD</h3>' + (evs.length ? '<ul class="od-events">' + evs.map(function (e) {
      var b = EV[e.status] || [e.status, ""];
      var dates = [e.deadline ? "Deadline " + day(e.deadline) : "", e.start_date ? "Starts " + day(e.start_date) : ""].filter(Boolean).join(" · ");
      var acts = "";
      if (e.status === "review" || e.status === "changes") acts += '<button class="btn btn-ghost btn-sm" type="button" data-ev-edit="' + e.id + '">' + icon("pen") + "Edit</button>" + '<button class="btn btn-ghost btn-sm" type="button" data-ev-withdraw="' + e.id + '">Withdraw</button>';
      if (e.status === "published" && e.listing_slug) acts += '<a class="btn btn-ghost btn-sm" href="' + base() + (BY[e.listing_slug] ? "opportunities/" + encodeURIComponent(e.listing_slug) + ".html" : "listing.html?id=" + encodeURIComponent(e.listing_slug)) + '" target="_blank" rel="noopener">' + icon("eye") + "View listing</a>";
      if (e.status === "rejected" || e.status === "withdrawn") acts += '<button class="btn btn-ghost btn-sm" type="button" data-ev-copy="' + e.id + '">' + icon("plus") + "Send again as new</button><button class=\"od-link\" type=\"button\" data-ev-delete=\"" + e.id + "\">Delete</button>";
      return '<li class="od-event"><div class="od-event-main"><span class="opp-cat">' + esc(CAT[e.category] || e.category) + "</span><b>" + esc(e.title) + "</b><small>" + esc(dates || "No dates") + " · sent " + esc(fdate(e.created_at)) + "</small>" +
        (e.review_note && (e.status === "changes" || e.status === "rejected") ? '<p class="od-note">' + icon("alert") + "<span><strong>SWABUD:</strong> " + esc(e.review_note) + "</span></p>" : "") + "</div>" +
        '<span class="od-badge ' + b[1] + '">' + esc(b[0]) + '</span><div class="od-event-acts">' + acts + "</div></li>";
    }).join("") + "</ul>" : '<p class="od-small">Nothing sent yet.</p>');
    html += '<h3 class="od-h3">Your listings on SWABUD</h3>' +
      (quota ? '<p class="od-small">' + icon("spark") + " Featured listings show first in the opportunities list with a Sponsored label for 14 days. You've used " + used + " of " + quota + " this month.</p>"
        : '<p class="od-small">Featured listings come with Pro and Campus plans. <a href="#plan">See plans</a></p>') +
      (linked.length ? '<ul class="od-events">' + linked.map(function (s) {
        var x = BY[s], feat = activeFeat[s];
        return '<li class="od-event"><div class="od-event-main"><b>' + esc(x ? x.t : s) + "</b><small>" + esc(x ? x.w || "" : "New listing") + (feat ? " · Featured until " + esc(fdate(feat)) : "") + "</small></div>" +
          '<div class="od-event-acts">' + (quota && !feat && used < quota ? '<button class="btn btn-navy btn-sm" type="button" data-feature="' + esc(s) + '">' + icon("spark") + "Feature it</button>" : "") +
          '<button class="btn btn-ghost btn-sm" type="button" data-change="' + esc(s) + '">Request a change</button></div></li>';
      }).join("") + "</ul>" : '<p class="od-small">No listings linked yet. When we publish one of your events, it appears here.</p>') +
      '<form class="od-claim" id="od-claim" novalidate><h3 class="od-h3">Already on SWABUD?</h3><p class="od-small">If we listed one of your events before you joined, ask us to link it to your page.</p>' +
      '<div class="od-inline"><label class="visually-hidden" for="od-claim-in">Listing</label><input class="input" id="od-claim-in" name="q" list="od-claim-list" placeholder="Start typing the listing title" maxlength="140">' +
      '<datalist id="od-claim-list">' + (window.SWABUD_DATA || []).map(function (x) { return '<option value="' + esc(x.t) + '">'; }).join("") + "</datalist>" +
      '<button class="btn btn-ghost" type="submit">Ask to link it</button></div><p class="error" data-form-error role="alert" hidden></p></form>';
    panel(html);
    var form = $("#od-event");
    if (form) {
      form.addEventListener("submit", function (ev) {
        ev.preventDefault();
        var d = formData(form), btn = form.querySelector('[type="submit"]'), err = validEvent(d);
        if (err) { formError(form, err); return; }
        var row = { title: d.title, category: d.category, link: d.link, summary: d.summary, who: d.who, mode: d.mode, region: d.region, location: d.location,
          opens: d.opens || null, deadline: d.deadline || null, start_date: d.start_date || null, end_date: d.end_date || null, cost: d.cost, free: !!d.free, level: d.level, benefits: d.benefits, note: d.note };
        busy(btn, true, "Sending...");
        var p = S.eventForm.id ? api.updateEvent(S.eventForm.id, row) : api.addEvent(Object.assign({ org_id: S.cur.id }, row));
        p.then(function () { S.eventForm = null; S.events = null; toast("Sent. We'll check it and let you know here."); return need("events", function () { return api.events(S.cur.id); }); })
          .then(function () { render(); window.scrollTo(0, 0); })
          .catch(function (x) { busy(btn, false); formError(form, x.message); });
      });
      form.scrollIntoView({ block: "start", behavior: "smooth" });
    }
    var claim = $("#od-claim");
    claim.addEventListener("submit", function (ev) {
      ev.preventDefault();
      var t = claim.q.value.trim().toLowerCase(), hit = (window.SWABUD_DATA || []).filter(function (x) { return x.t.toLowerCase() === t; })[0];
      if (!hit) { formError(claim, "Pick a listing from the suggestions."); return; }
      if (linked.indexOf(hit.s) !== -1) { formError(claim, "That listing is already linked to your page."); return; }
      sendRequest({ kind: "claim", slug: hit.s, message: "Please link \"" + hit.t + "\" to our organizer page." }, "Sent. We'll check it's yours and link it.", claim);
    });
  }
  function sendRequest(row, done, form) {
    return api.addRequest(Object.assign({ org_id: S.cur.id }, row)).then(function () {
      S.requests = null; toast(done);
      return need("requests", function () { return api.requests(S.cur.id); });
    }).then(function () { render(); }).catch(function (x) { if (form) formError(form, x.message); else toast(x.message); });
  }

  /* ---------- stats ---------- */
  function statsView() {
    var o = S.cur;
    if (o.status !== "approved") { panel('<div class="od-callout">' + icon("clock") + "<div><strong>Stats start once we approve your account</strong></div></div>"); return; }
    stats().then(paintStats).catch(panelError);
  }
  function bars(daily) {
    var max = Math.max.apply(null, daily.map(function (d) { return d.views; }).concat([1]));
    return '<div class="od-chart" role="img" aria-label="Views per day">' + daily.map(function (d) {
      var h = Math.round(d.views / max * 100);
      return '<span title="' + esc(day(d.day) + ": " + d.views + (d.views === 1 ? " view" : " views")) + '"><i style="height:' + Math.max(h, d.views ? 4 : 1) + '%"></i></span>';
    }).join("") + '</div><div class="od-chart-axis"><span>' + esc(day(daily[0] && daily[0].day)) + "</span><span>" + esc(day(daily[daily.length - 1] && daily[daily.length - 1].day)) + "</span></div>";
  }
  function topList(list, empty) {
    if (!list || !list.length) return '<p class="od-small">' + esc(empty) + "</p>";
    var max = Math.max.apply(null, list.map(function (x) { return x.n; }));
    return '<ul class="od-top-list">' + list.map(function (x) { return "<li><span>" + esc(x.name || x.host) + '</span><i style="width:' + Math.round(x.n / max * 100) + '%"></i><b>' + num(x.n) + "</b></li>"; }).join("") + "</ul>";
  }
  function paintStats(st) {
    var o = S.cur, BY = {}; (window.SWABUD_DATA || []).forEach(function (x) { BY[x.s] = x; });
    var period = '<div class="od-bar"><label for="od-days">Period</label><select class="input" id="od-days">' + [[7, "Last 7 days"], [30, "Last 30 days"], [90, "Last 90 days"], [365, "Last 12 months"]].map(function (p) {
      return '<option value="' + p[0] + '"' + (p[0] === S.days ? " selected" : "") + ">" + p[1] + "</option>"; }).join("") + "</select>" +
      (st.full ? '<button class="btn btn-ghost btn-sm" type="button" data-csv>' + icon("download") + "Download report (CSV)</button>" : "") + "</div>";
    var html = period + '<div class="od-kpis">' + kpi("Views", num(st.views), "Listing pages opened") + kpi("Visitors", num(st.visitors), "Different browsers") +
      kpi("Followers", num(st.followers), st.new_followers ? "+" + num(st.new_followers) + " in this period" : "");
    if (!st.full) {
      html += "</div>" + '<div class="od-locked">' + icon("lock") + "<div><h3>See what happens after the click</h3><p>Pro shows how many students saved and applied to your listings, poster QR scans, which colleges and cities they come from, day-by-day views and where visitors came from, with a downloadable report.</p>" +
        '<a class="btn btn-lime btn-sm" href="#plan">See plans</a></div></div>';
      panel(html); bindDays(); return;
    }
    html += kpi("Saves", num(st.saves), "Students who saved a listing") + kpi("Applied", num(st.applied), "Marked as applied") + kpi("Poster scans", num(st.scans), "QR codes on notice boards") + "</div>";
    html += '<div class="panel-card od-wide"><div class="panel-head"><div><h2>Views per day</h2></div></div>' + bars(st.daily || []) + "</div>";
    html += '<div class="panel-card od-wide"><div class="panel-head"><div><h2>By listing</h2></div></div>' + ((st.per_listing || []).length ? '<div class="od-table-wrap"><table class="od-table"><thead><tr><th>Listing</th><th>Views</th><th>Saves</th><th>Applied</th><th>Scans</th></tr></thead><tbody>' +
      st.per_listing.map(function (r) { return "<tr><td>" + esc(BY[r.slug] ? BY[r.slug].t : r.slug) + "</td><td>" + num(r.views) + "</td><td>" + num(r.saves) + "</td><td>" + num(r.applied) + "</td><td>" + num(r.scans) + "</td></tr>"; }).join("") +
      "</tbody></table></div>" : '<p class="od-small">No listings linked yet.</p>') + "</div>";
    html += '<div class="od-two"><div class="panel-card"><div class="panel-head"><div><h2>Colleges</h2><p>Of students who saved your listings. Shown when 3 or more students share one.</p></div></div>' + topList(st.colleges, "Not enough students yet to show this without identifying anyone.") + "</div>" +
      '<div class="panel-card"><div class="panel-head"><div><h2>Cities</h2><p>Same rule: groups of 3 or more.</p></div></div>' + topList(st.cities, "Not enough students yet to show this without identifying anyone.") + "</div>" +
      '<div class="panel-card"><div class="panel-head"><div><h2>Where visitors came from</h2></div></div>' + topList((st.sources || []).map(function (x) { return { name: x.host === "direct" ? "Direct or app" : x.host, n: x.n }; }), "No visits in this period.") + "</div>" +
      '<div class="panel-card"><div class="panel-head"><div><h2>Devices</h2></div></div>' + topList(Object.keys(st.devices || {}).map(function (k) { return { name: k.charAt(0).toUpperCase() + k.slice(1), n: st.devices[k] }; }).sort(function (a, b) { return b.n - a.n; }), "No visits in this period.") + "</div></div>";
    html += '<p class="od-small od-privacy">' + icon("shield") + " SWABUD never shows organizers who a student is. Saves and applications are counted from students' own trackers; visits are counted without IP addresses. Saves and applications are all-time totals.</p>";
    panel(html); bindDays();
    var csvBtn = $("[data-csv]");
    if (csvBtn) csvBtn.addEventListener("click", function () { downloadCSV(st, BY); });
  }
  function bindDays() {
    var sel = $("#od-days");
    if (sel) sel.addEventListener("change", function () { S.days = Number(sel.value) || 30; S.stats = null; panel('<p class="od-loading">' + icon("clock") + "Loading...</p>"); statsView(); });
  }
  function cell(v) { var s = String(v == null ? "" : v); if (/^[=+\-@\t\r]/.test(s)) s = "'" + s; return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s; }
  function downloadCSV(st, BY) {
    var lines = [["SWABUD report", S.cur.name], ["Period", "Last " + st.days + " days"], ["Made", new Date().toISOString().slice(0, 10)], [],
      ["Listing", "Address", "Views", "Saves", "Applied", "Poster scans"]];
    (st.per_listing || []).forEach(function (r) { lines.push([BY[r.slug] ? BY[r.slug].t : r.slug, "https://swabud.tech/opportunities/" + r.slug + ".html", r.views, r.saves, r.applied, r.scans]); });
    lines.push([], ["Totals", "", st.views, st.saves, st.applied, st.scans], ["Followers", st.followers], ["New followers", st.new_followers], [], ["Day", "Views"]);
    (st.daily || []).forEach(function (d) { lines.push([d.day, d.views]); });
    lines.push([], ["College (3+ students)", "Students"]); (st.colleges || []).forEach(function (x) { lines.push([x.name, x.n]); });
    lines.push([], ["City (3+ students)", "Students"]); (st.cities || []).forEach(function (x) { lines.push([x.name, x.n]); });
    var blob = new Blob(["﻿" + lines.map(function (l) { return l.map(cell).join(","); }).join("\r\n")], { type: "text/csv;charset=utf-8" });
    var a = document.createElement("a");
    a.href = URL.createObjectURL(blob); a.download = "swabud-" + S.cur.slug + "-" + new Date().toISOString().slice(0, 10) + ".csv";
    document.body.appendChild(a); a.click();
    setTimeout(function () { URL.revokeObjectURL(a.href); a.parentNode.removeChild(a); }, 1000);
  }

  /* ---------- team ---------- */
  function teamView() {
    var o = S.cur;
    need("team", function () { return api.team(o.id); }).then(function (t) {
      var members = t.members || [], invites = t.invites || [], lim = PLANS[o.plan].members, used = members.length + invites.length;
      var owners = members.filter(function (m) { return m.role === "owner"; }).length;
      var html = '<div class="od-bar"><p><strong>' + used + " of " + lim + "</strong> " + (lim === 1 ? "seat" : "seats") + " used on " + esc(plan(o).name) + "." +
        (used > lim ? " Everyone keeps access, but you can't add more people until you upgrade." : "") + "</p></div>" +
        '<ul class="od-members">' + members.map(function (m) {
          var ctl = "";
          if (isOwner() && !m.me) ctl = '<label class="visually-hidden" for="role-' + esc(m.user_id) + '">Role</label><select class="input od-role" id="role-' + esc(m.user_id) + '" data-role="' + esc(m.user_id) + '"><option value="editor"' + (m.role === "editor" ? " selected" : "") + '>Editor</option><option value="owner"' + (m.role === "owner" ? " selected" : "") + ">Owner</option></select>" +
            '<button class="od-link" type="button" data-remove="' + esc(m.user_id) + '" data-name="' + esc(m.name) + '">Remove</button>';
          if (m.me && !(m.role === "owner" && owners === 1)) ctl = '<button class="od-link" type="button" data-leave>Leave team</button>';
          return "<li>" + O.monogram(m.name, "sm") + "<div><b>" + esc(m.name) + (m.me ? " (you)" : "") + "</b><small>" + esc(m.email) + "</small></div><span class=\"od-badge\">" + (m.role === "owner" ? "Owner" : "Editor") + "</span>" + ctl + "</li>";
        }).join("") + "</ul>" +
        '<p class="od-small">Owners can edit the profile, manage the team and see payments. Editors can send and edit events and see stats.</p>';
      if (isOwner()) {
        if (o.status !== "approved") html += '<p class="od-small">You can invite your team once we approve your account.</p>';
        else if (used >= lim) html += '<div class="od-callout">' + icon("users") + "<div><strong>Your plan's seats are full</strong><p>" + esc(plan(o).name) + " includes " + lim + (lim === 1 ? " person" : " people") + ". Pro includes 3, Campus Partner 10.</p></div><a class=\"btn btn-navy btn-sm\" href=\"#plan\">See plans</a></div>";
        else html += '<form class="form-card od-invite-form" id="od-invite" novalidate><h3>Invite someone</h3><div class="od-inline">' +
          '<label class="visually-hidden" for="inv-email">Email</label><input class="input" id="inv-email" name="email" type="email" required maxlength="200" placeholder="their.email@example.com" autocomplete="off">' +
          '<label class="visually-hidden" for="inv-role">Role</label><select class="input" id="inv-role" name="role"><option value="editor">Editor</option><option value="owner">Owner</option></select>' +
          '<button class="btn btn-lime" type="submit">' + icon("plus") + 'Invite</button></div><p class="error" data-form-error role="alert" hidden></p>' +
          '<p class="od-small">They join by logging in to SWABUD with this email and opening swabud.tech/organizer.html. We don\'t email invites yet, so send them the link yourself.</p></form>';
        if (invites.length) html += '<h3 class="od-h3">Invited</h3><ul class="od-members">' + invites.map(function (i) {
          return "<li>" + O.monogram(i.email, "sm") + "<div><b>" + esc(i.email) + "</b><small>Invited " + esc(fdate(i.created_at)) + " · waiting for them to join</small></div><span class=\"od-badge\">" + (i.role === "owner" ? "Owner" : "Editor") + '</span><button class="od-link" type="button" data-uninvite="' + i.id + '">Cancel</button></li>';
        }).join("") + "</ul>";
      }
      panel(html);
      var f = $("#od-invite");
      if (f) f.addEventListener("submit", function (e) {
        e.preventDefault();
        var d = formData(f), btn = f.querySelector('[type="submit"]');
        if (!/^[^@\s<>"]+@[^@\s<>"]+\.[^@\s<>"]+$/.test(d.email)) { formError(f, "Check the email address."); return; }
        busy(btn, true, "Inviting...");
        api.invite(o.id, d.email, d.role).then(function () { S.team = null; toast("Invited. Send them the link swabud.tech/organizer.html"); teamView(); })
          .catch(function (x) { busy(btn, false); formError(f, x.message); });
      });
      each("[data-role]", function (s) {
        s.addEventListener("change", function () {
          api.setRole(o.id, s.getAttribute("data-role"), s.value).then(function () { S.team = null; toast("Role updated"); teamView(); }).catch(function (x) { toast(x.message); S.team = null; teamView(); });
        });
      });
    }).catch(panelError);
  }

  /* ---------- profile ---------- */
  function profileView() {
    var o = S.cur, locked = o.status === "approved" || o.status === "suspended";
    if (!isOwner()) { panel('<div class="od-callout">' + icon("lock") + "<div><strong>Only owners can edit the profile</strong><p>Ask an owner of " + esc(o.name) + " to make changes.</p></div></div>"); return; }
    var html = '<form class="form-card" id="od-profile" novalidate><div class="form-grid">' +
      field("op-name", "Organization name", input("op-name", "name", o.name, ' required maxlength="100"' + (locked ? " readonly" : "")), locked ? "Changed only by SWABUD after approval, so students can trust the name. Send a request below." : "", true, "full") +
      field("op-slug", "Page address", '<div class="pp-handle-row"><span class="mono">swabud.tech/org/</span>' + input("op-slug", "slug", o.slug, ' required maxlength="40"' + (locked ? " readonly" : "")) + "</div>", locked ? "Fixed after approval so shared links keep working." : "", true, "full") +
      field("op-kind", "Type", select("op-kind", "kind", o.kind, Object.keys(KINDS).map(function (k) { return [k, KINDS[k]]; }))) +
      field("op-city", "City", input("op-city", "city", o.city, ' maxlength="60"')) +
      field("op-prov", "Province", select("op-prov", "province", o.province, [["", "Choose one"]].concat(Object.keys(PROV).map(function (k) { return [k, PROV[k]]; })))) +
      field("op-web", "Website or official social page", input("op-web", "website", o.website, ' type="url" maxlength="300" placeholder="https://"'), "Must start with https://") +
      field("op-about", "About", area("op-about", "about", o.about, 5, 800), "Shown on your public page.", false, "full") +
      field("op-email", "Contact email for SWABUD", input("op-email", "contact_email", o.contact_email, ' type="email" maxlength="200"'), "Only the SWABUD team sees this.") +
      field("op-phone", "Contact phone", input("op-phone", "contact_phone", o.contact_phone, ' type="tel" maxlength="24"'), "Only the SWABUD team sees this.") +
      '</div><p class="error" data-form-error role="alert" hidden></p><div class="od-form-actions"><button class="btn btn-lime" type="submit">' + icon("check") + (o.status === "rejected" ? "Save and send for approval" : "Save profile") + "</button></div></form>";
    if (locked) html += '<form class="form-card od-request" id="od-namechange" novalidate><h3>Change the name or page address</h3><div class="od-inline"><label class="visually-hidden" for="nc-msg">What should change</label><input class="input" id="nc-msg" name="message" maxlength="1000" placeholder="New name or address, and why"><button class="btn btn-ghost" type="submit">Send request</button></div><p class="error" data-form-error role="alert" hidden></p></form>';
    if (o.status === "pending" || o.status === "rejected") html += '<div class="od-danger"><h3>Delete this organizer account</h3><p>It isn\'t live yet, so you can delete it straight away.</p><button class="btn btn-ghost btn-sm" type="button" data-org-delete>Delete account</button></div>';
    else html += '<p class="od-small">To close an approved organizer account, write to <a href="mailto:info@swabud.tech">info@swabud.tech</a>. We remove the public page. Payment records are kept for our accounts.</p>';
    panel(html);
    var form = $("#od-profile");
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var d = formData(form), btn = form.querySelector('[type="submit"]');
      var err = (!locked && d.name.length < 2 ? "Add your organization's name." : "") || (!locked ? O.slugProblem(d.slug) : "") || (d.website && !HTTPS.test(d.website) ? "Use the full website address, starting with https://" : "") ||
        (d.contact_email && !/^[^@\s<>"]+@[^@\s<>"]+\.[^@\s<>"]+$/.test(d.contact_email) ? "Check the contact email." : "");
      if (err) { formError(form, err); return; }
      var row = { kind: d.kind, city: d.city, province: d.province, website: d.website, about: d.about, contact_email: d.contact_email.toLowerCase(), contact_phone: d.contact_phone };
      if (!locked) { row.name = d.name; row.slug = d.slug; }
      busy(btn, true);
      api.updateOrg(o.id, row).then(load).then(function () { toast(o.status === "rejected" ? "Saved and sent back to SWABUD for approval." : "Profile saved"); render(); })
        .catch(function (x) { busy(btn, false); formError(form, x.message); });
    });
    var nc = $("#od-namechange");
    if (nc) nc.addEventListener("submit", function (e) { e.preventDefault(); var m = nc.message.value.trim(); if (m.length < 5) { formError(nc, "Write what should change."); return; } sendRequest({ kind: "change", message: "Profile: " + m }, "Sent. We'll get back to you.", nc); });
  }

  /* ---------- plan ---------- */
  function planView() {
    var o = S.cur;
    var cards = ["free", "pro", "campus"].map(function (k) {
      var p = PLANS[k], cur = o.plan === k;
      return '<div class="od-plan' + (cur ? " current" : "") + (k === "pro" ? " popular" : "") + '">' + (cur ? '<span class="od-plan-tag">Your plan</span>' : (k === "pro" ? '<span class="od-plan-tag">Most popular</span>' : "")) +
        "<h3>" + esc(p.name) + '</h3><p class="od-price"><b>' + esc(p.price) + "</b> " + esc(p.per) + "</p>" + (p.alt ? '<p class="od-small">' + esc(p.alt) + "</p>" : "") +
        '<ul class="checklist">' + p.perks.map(function (x) { return "<li>" + icon("check") + "<span>" + esc(x) + "</span></li>"; }).join("") + "</ul></div>";
    }).join("");
    var cur = o.plan === "free" ? "You're on the Free plan." : "You're on " + plan(o).name + (o.plan_source === "trial" ? " (free trial)" : "") + " until " + fdate(o.plan_until) + " (" + O.daysLeft(o.plan_until) + " days left).";
    var html = planBanner(o) + '<p class="od-lead">' + esc(cur) + " Plans are prepaid in Nepali rupees and never renew by themselves. When a plan ends you move to Free, and nothing is deleted.</p>" +
      '<div class="od-plans">' + cards + "</div>";
    if (o.status !== "approved") html += '<p class="od-small">You can choose a plan once we approve your account. You start with Pro free for 60 days.</p>';
    else if (!isOwner()) html += '<p class="od-small">Ask an owner of ' + esc(o.name) + " to choose a plan.</p>";
    else html += '<form class="form-card od-upgrade" id="od-upgrade" novalidate><h3>Choose a plan</h3><div class="form-grid">' +
      field("up-plan", "Plan", select("up-plan", "plan", "pro", [["pro", "Pro"], ["campus", "Campus Partner"]])) +
      field("up-months", "For", select("up-months", "months", "12", [["1", "1 month: NPR 2,499"], ["3", "3 months: NPR 7,497"], ["6", "6 months: NPR 14,994"], ["12", "12 months: NPR 19,999"]])) +
      field("up-msg", "Message (optional)", area("up-msg", "message", "", 2, 1000), "For example, how you would like to pay, or who should get the bill.", false, "full") +
      '</div><p class="error" data-form-error role="alert" hidden></p><div class="od-form-actions"><button class="btn btn-lime" type="submit">' + icon("send") + 'Send request</button></div>' +
      '<ol class="od-steps small"><li>We reply within 1 working day with the payment details and the total.</li><li>Your plan starts as soon as we confirm the payment. If you still have time left on the same plan, the new months are added on top.</li><li>The payment then shows in this tab.</li></ol></form>';
    html += '<div data-payments></div>';
    panel(html);
    var f = $("#od-upgrade");
    if (f) {
      var pl = f.plan, mo = f.months;
      var sync = function () {
        if (pl.value === "campus") { mo.innerHTML = '<option value="12">12 months: NPR 49,999</option>'; }
        else if (mo.options.length === 1) { mo.innerHTML = '<option value="1">1 month: NPR 2,499</option><option value="3">3 months: NPR 7,497</option><option value="6">6 months: NPR 14,994</option><option value="12" selected>12 months: NPR 19,999</option>'; }
      };
      pl.addEventListener("change", sync);
      f.addEventListener("submit", function (e) {
        e.preventDefault();
        var d = formData(f), open = (S.requests || []).some(function (r) { return r.kind === "upgrade" && r.status === "open"; });
        if (open) { formError(f, "You already have a plan request waiting. We'll be in touch soon."); return; }
        sendRequest({ kind: "upgrade", plan_wanted: d.plan, months: Number(d.months), message: d.message }, "Request sent. We'll reply within 1 working day.", f);
      });
      need("requests", function () { return api.requests(o.id); }).catch(function () { /* checked again on send */ });
    }
    if (isOwner()) need("payments", function () { return api.payments(o.id); }).then(function (list) {
      var box = $("[data-payments]"); if (!box || !list.length) return;
      box.innerHTML = '<h3 class="od-h3">Payments</h3><div class="od-table-wrap"><table class="od-table"><thead><tr><th>Date</th><th>Plan</th><th>Period</th><th>Amount</th><th>Reference</th></tr></thead><tbody>' +
        list.map(function (p) { return "<tr><td>" + esc(fdate(p.created_at)) + "</td><td>" + esc((PLANS[p.plan] || {}).name || p.plan) + "</td><td>" + (p.plan === "free" ? "Ended" : esc(fdate(p.starts_at)) + " to " + esc(fdate(p.ends_at))) + "</td><td>" + (p.amount_npr ? "NPR " + num(p.amount_npr) : "Free") + "</td><td>" + esc(p.reference || p.method || "") + "</td></tr>"; }).join("") +
        "</tbody></table></div>";
    }).catch(function () { /* payments are optional here */ });
  }

  /* ---------- clicks ---------- */
  app.addEventListener("click", function (e) {
    var b = e.target.closest("button");
    if (!b || b.disabled) return;
    if (b.hasAttribute("data-reload")) { location.reload(); return; }
    if (b.hasAttribute("data-accept")) {
      b.disabled = true;
      api.acceptInvite(b.getAttribute("data-accept")).then(function (r) { lsSet(CUR_KEY, r.id); return load(); }).then(function () { pickCurrent(); resetOrgData(); toast("You've joined the team."); go("overview"); })
        .catch(function (x) { b.disabled = false; toast(x.message); });
      return;
    }
    if (b.hasAttribute("data-decline")) {
      b.disabled = true;
      api.declineInvite(b.getAttribute("data-decline")).then(load).then(function () { toast("Invite declined"); render(); }).catch(function (x) { b.disabled = false; toast(x.message); });
      return;
    }
    if (b.hasAttribute("data-ev-new")) { S.eventForm = blankEvent(); paintEvents(); return; }
    if (b.hasAttribute("data-ev-cancel")) { S.eventForm = null; paintEvents(); return; }
    var evId = b.getAttribute("data-ev-edit") || b.getAttribute("data-ev-copy");
    if (evId) {
      var src = (S.events || []).filter(function (x) { return String(x.id) === evId; })[0]; if (!src) return;
      var f = blankEvent(); Object.keys(f).forEach(function (k) { if (src[k] != null) f[k] = src[k]; });
      if (b.hasAttribute("data-ev-edit")) f.id = src.id;
      S.eventForm = f; paintEvents(); return;
    }
    if (b.hasAttribute("data-ev-withdraw")) {
      dialog("Withdraw this event?", "We'll stop checking it. You can send it again later as a new event.", "Withdraw", { danger: true }).then(function (ok) {
        if (!ok) return;
        b.disabled = true;
        api.updateEvent(Number(b.getAttribute("data-ev-withdraw")), { status: "withdrawn" }).then(function () { S.events = null; toast("Withdrawn"); eventsView(); }).catch(function (x) { b.disabled = false; toast(x.message); });
      });
      return;
    }
    if (b.hasAttribute("data-ev-delete")) {
      dialog("Delete this event from your list?", "This can't be undone.", "Delete", { danger: true }).then(function (ok) {
        if (!ok) return;
        b.disabled = true;
        api.deleteEvent(Number(b.getAttribute("data-ev-delete"))).then(function () { S.events = null; toast("Deleted"); eventsView(); }).catch(function (x) { b.disabled = false; toast(x.message); });
      });
      return;
    }
    if (b.hasAttribute("data-feature")) {
      var slug = b.getAttribute("data-feature");
      dialog("Feature this listing for 14 days?", "It shows first in the opportunities list, with a Sponsored label, from now until 14 days from today.", "Feature it").then(function (ok) {
        if (!ok) return;
        b.disabled = true;
        api.feature(S.cur.id, slug).then(function (r) { S.stats = null; toast("Featured until " + fdate(r.ends_at) + "."); eventsView(); }).catch(function (x) { b.disabled = false; toast(x.message); });
      });
      return;
    }
    if (b.hasAttribute("data-change")) {
      var target = b.getAttribute("data-change");
      dialog("Request a change", "Tell us what should change on this listing: dates, link, details. We check it and update the listing.", "Send request", { input: "What should change" }).then(function (what) {
        if (what) sendRequest({ kind: "change", slug: target, message: what.slice(0, 1000) }, "Sent. We'll update the listing after checking.");
      });
      return;
    }
    if (b.hasAttribute("data-req-cancel")) {
      b.disabled = true;
      api.cancelRequest(Number(b.getAttribute("data-req-cancel"))).then(function () { S.requests = null; return need("requests", function () { return api.requests(S.cur.id); }); }).then(function () { toast("Request cancelled"); requestsBox(); })
        .catch(function (x) { b.disabled = false; toast(x.message); });
      return;
    }
    if (b.hasAttribute("data-uninvite")) {
      b.disabled = true;
      api.cancelInvite(Number(b.getAttribute("data-uninvite"))).then(function () { S.team = null; toast("Invite cancelled"); teamView(); }).catch(function (x) { b.disabled = false; toast(x.message); });
      return;
    }
    if (b.hasAttribute("data-remove")) {
      dialog("Remove " + (b.getAttribute("data-name") || "this person") + " from the team?", "They lose access to this organizer account straight away.", "Remove", { danger: true }).then(function (ok) {
        if (!ok) return;
        b.disabled = true;
        api.removeMember(S.cur.id, b.getAttribute("data-remove")).then(function () { S.team = null; toast("Removed"); teamView(); }).catch(function (x) { b.disabled = false; toast(x.message); });
      });
      return;
    }
    if (b.hasAttribute("data-leave")) {
      dialog("Leave " + S.cur.name + "?", "You'll need a new invite to come back.", "Leave team", { danger: true }).then(function (ok) {
        if (!ok) return;
        b.disabled = true;
        api.removeMember(S.cur.id, A.user.id).then(load).then(function () { toast("You left the team."); resetOrgData(); go("overview"); }).catch(function (x) { b.disabled = false; toast(x.message); });
      });
      return;
    }
    if (b.hasAttribute("data-org-delete")) {
      dialog("Delete " + S.cur.name + "?", "The account and everything sent from it are deleted. This can't be undone.", "Delete account", { danger: true }).then(function (ok) {
        if (!ok) return;
        b.disabled = true;
        api.deleteOrg(S.cur.id).then(load).then(function () { toast("Organizer account deleted"); resetOrgData(); go("overview"); }).catch(function (x) { b.disabled = false; toast(x.message); });
      });
    }
  });

  /* ---------- start ---------- */
  function gateLogin() {
    var g = document.getElementById("tpl-google");
    gate("<h2>Log in to manage your organizer account</h2><p>Use your SWABUD account. New here? Create a free account first, then come back to this page.</p>" +
      '<div class="gate-actions"><button class="btn btn-google" type="button" data-google-signin data-next="organizer.html">' + (g ? g.innerHTML : "") + "Continue with Google</button>" +
      '<a class="btn btn-navy" href="' + base() + 'login.html" data-set-next="organizer.html">' + icon("user") + "Log in with email</a>" +
      '<a class="btn btn-ghost" href="' + base() + 'signup.html" data-set-next="organizer.html">Create an account</a></div>');
  }
  S.tab = readHash();
  A.ready.then(function () {
    if (!O.live()) { gate("<h2>Organizer accounts work on the live site</h2><p>Open <a href=\"https://swabud.tech/organizer.html\">swabud.tech/organizer.html</a> to create or manage an organizer account.</p>"); return; }
    if (!A.user) { gateLogin(); return; }
    return load().then(render);
  }).catch(function (e) {
    if (!setupNote(e)) gate("<h2>We couldn't open your organizer dashboard</h2><p>" + esc(e.message) + '</p><div class="gate-actions"><button class="btn btn-lime" type="button" data-reload>Try again</button></div>');
  });
})();
