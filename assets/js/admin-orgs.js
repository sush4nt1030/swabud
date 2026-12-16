/* SWABUD admin panel: "Organizers" (admin.html#orgs and admin.html#org=<id>).
   Approve organizer accounts, check the events they send (one click fills in the listing editor; publishing links the
   listing to their page), answer their requests, switch plans on after payment, link and feature listings.
   Every action is checked again in the database (supabase/organizers.sql): only admins can do any of this. */
(function () {
  "use strict";
  var SW = window.SWABUD || {}, A = SW.auth;
  if (!A || !document.getElementById("admin-app")) return;
  var K = function () { return SW.adminKit; };
  var O = function () { return SW.orgs; };
  var V = { orgs: null, events: null, requests: null, listings: null, featured: null, payments: null, error: "", loading: null, q: "", show: "all" };
  var CAT = { hackathons: "Hackathon", ctf: "CTF", internships: "Fellowship or internship", scholarships: "Scholarship", events: "Event", courses: "Course", volunteering: "Volunteering", programs: "Programme" };
  var REQ = { claim: "Link a listing", change: "Change a listing", upgrade: "Plan request", remove: "Remove a listing", other: "Message" };
  var METHODS = ["eSewa", "Khalti", "Bank transfer", "Cash", "Other"];

  function esc(s) { return K().esc(s); }
  function icon(n) { return K().icon(n); }
  function toast(m) { K().toast(m); }
  function num(n) { return Number(n || 0).toLocaleString("en-IN"); }
  function when(iso) { return iso ? K().when(iso) : ""; }
  function fdate(iso) { return O().fdate(iso); }
  function day(s) { return s ? K().fdate(String(s).slice(0, 10)) : ""; }
  function api() { return O().api; }
  function orgById(id) { return (V.orgs || []).filter(function (o) { return o.id === id; })[0]; }
  function planName(k) { return (O().PLANS[k] || {}).name || k; }
  function daysLeft(iso) { return O().daysLeft(iso); }

  /* ---------- loading ---------- */
  function load(force) {
    if (V.loading && !force) return V.loading;
    V.error = "";
    V.loading = Promise.all([api().adminOrgs(), api().adminEvents(), api().adminRequests(), api().adminListings(), api().adminFeatured(), api().adminPayments()]).then(function (r) {
      V.orgs = r[0] || []; V.events = r[1] || []; V.requests = r[2] || []; V.listings = r[3] || []; V.featured = r[4] || []; V.payments = r[5] || [];
      count();
    }).catch(function (e) { V.error = e.code === "no_table" ? "setup" : (e.message || "Couldn't load organizers."); V.loading = null; });
    return V.loading;
  }
  function waiting() {
    return (V.orgs || []).filter(function (o) { return o.status === "pending"; }).length +
      (V.events || []).filter(function (e) { return e.status === "review"; }).length +
      (V.requests || []).filter(function (r) { return r.status === "open"; }).length;
  }
  function count() {
    SW.adminOrgsWaiting = waiting();
    var t = document.querySelector('.adm-tab[href="#orgs"]');
    if (!t) return;
    var c = t.querySelector(".adm-count");
    if (!c) { c = document.createElement("span"); t.appendChild(document.createTextNode(" ")); t.appendChild(c); }
    c.className = "adm-count" + (SW.adminOrgsWaiting ? " hot" : "");
    c.textContent = SW.adminOrgsWaiting;
  }
  SW.adminOrgsChanged = function () { V.loading = null; load(true); };

  /* ---------- pieces ---------- */
  function statusBadge(o) {
    var m = { pending: ["b-draft", "Waiting"], approved: ["b-new", "Approved"], rejected: ["b-removed", "Changes asked"], suspended: ["b-removed", "Suspended"] }[o.status] || ["", o.status];
    return '<span class="adm-badge ' + m[0] + '">' + m[1] + "</span>";
  }
  function planText(o) {
    if (o.plan !== "free") {
      var left = daysLeft(o.plan_until);
      return "<b>" + esc(planName(o.plan)) + (o.plan_source === "trial" ? " trial" : "") + "</b><br><small" + (left <= 14 ? ' class="org-soon"' : "") + ">until " + esc(fdate(o.plan_until)) + " (" + left + "d)</small>";
    }
    if (o.plan_stored !== "free" && o.plan_until) return "<b>Free</b><br><small>" + esc(planName(o.plan_stored)) + " ended " + esc(fdate(o.plan_until)) + "</small>";
    return "<b>Free</b>";
  }
  function dl(pairs) {
    return "<dl>" + pairs.filter(function (p) { return p[1]; }).map(function (p) { return "<div><dt>" + esc(p[0]) + "</dt><dd>" + p[1] + "</dd></div>"; }).join("") + "</dl>";
  }
  function link(url) { return /^https:\/\//i.test(url || "") ? '<a href="' + esc(url) + '" target="_blank" rel="noopener noreferrer nofollow">' + esc(url) + "</a>" : esc(url || ""); }
  function slugTitle(slug) { return K().title(slug); }
  function noteDialog(title, text, ok, placeholder, required) {
    return new Promise(function (resolve) {
      var m = K().modal('<div class="adm-dialog" role="dialog" aria-modal="true"><h2>' + esc(title) + "</h2><p>" + esc(text) + '</p><textarea class="input" id="ao-note" rows="3" maxlength="600" placeholder="' + esc(placeholder || "") + '"></textarea>' +
        '<div class="gate-actions"><button class="btn btn-ghost" type="button" data-close>Cancel</button><button class="btn btn-navy" type="button" data-ok>' + esc(ok) + "</button></div></div>");
      var ta = m.querySelector("#ao-note"); ta.focus();
      m.querySelector("[data-ok]").addEventListener("click", function () {
        var v = ta.value.trim();
        if (required && !v) { ta.focus(); return; }
        m.close(); resolve(v);
      });
    });
  }

  /* ---------- the main view ---------- */
  function view() {
    var k = K();
    if (!V.orgs && !V.error) { k.shell("orgs", '<p class="admin-loading">Loading organizers...</p>'); load().then(view); return; }
    if (V.error === "setup") {
      k.shell("orgs", '<div class="adm-gate" style="max-width:none"><h2>One more step: switch on organizer accounts</h2><p>Run <code>supabase/organizers.sql</code> in the Supabase SQL Editor (New query, paste the whole file, Run), then reload this page.</p></div>');
      return;
    }
    if (V.error) { k.shell("orgs", '<div class="adm-warn">' + esc(V.error) + '</div><p style="margin-top:1rem"><button class="btn btn-ghost btn-sm" type="button" data-ao-refresh>Try again</button></p>'); return; }
    var orgs = V.orgs, pend = orgs.filter(function (o) { return o.status === "pending"; });
    var evs = V.events.filter(function (e) { return e.status === "review"; }).sort(function (a, b) {
      var pa = (orgById(a.org_id) || {}).plan === "free" ? 1 : 0, pb = (orgById(b.org_id) || {}).plan === "free" ? 1 : 0;
      return pa - pb || String(a.created_at).localeCompare(String(b.created_at));
    });
    var reqs = V.requests.filter(function (r) { return r.status === "open"; }).sort(function (a, b) { return String(a.created_at).localeCompare(String(b.created_at)); });
    var paid = orgs.filter(function (o) { return o.plan !== "free" && o.plan_source !== "trial"; }).length;
    var trials = orgs.filter(function (o) { return o.plan !== "free" && o.plan_source === "trial"; }).length;
    var soon = orgs.filter(function (o) { return o.plan !== "free" && daysLeft(o.plan_until) <= 14; });
    var yearStart = new Date().getFullYear() + "-01-01";
    var income = V.payments.filter(function (p) { return String(p.created_at) >= yearStart; }).reduce(function (s, p) { return s + Number(p.amount_npr || 0); }, 0);
    var html = '<div class="adm-stats">' +
      stat(orgs.filter(function (o) { return o.status === "approved"; }).length, "approved organizers") + stat(pend.length, "waiting for approval", pend.length) +
      stat(evs.length, "events to check", evs.length) + stat(reqs.length, "open requests", reqs.length) +
      stat(paid + " + " + trials, "paid plans + trials") + stat("NPR " + num(income), "recorded this year") + "</div>" +
      '<div class="ao-bar"><p>Organizers send events here; nothing goes on the site until you publish it. Pro and Campus events are listed first (same-day review).</p><button class="btn btn-ghost btn-sm" type="button" data-ao-refresh>' + icon("clock") + "Check for new</button></div>";

    if (pend.length) html += '<h2 class="ao-h">Organizer accounts to approve</h2><div class="adm-subs">' + pend.map(orgCard).join("") + "</div>";
    if (evs.length) html += '<h2 class="ao-h">Events to check</h2><div class="adm-subs">' + evs.map(eventCard).join("") + "</div>";
    if (reqs.length) html += '<h2 class="ao-h">Requests</h2><div class="adm-subs">' + reqs.map(requestCard).join("") + "</div>";
    if (!pend.length && !evs.length && !reqs.length) html += '<div class="adm-list" style="margin:1rem 0 2rem"><div class="adm-empty">' + icon("check") + " Nothing waiting. New accounts, events and requests show up here.</div></div>";
    if (soon.length) html += '<h2 class="ao-h">Plans ending in the next 14 days</h2><div class="adm-list">' + soon.map(function (o) {
      return '<div class="adm-row ao-row"><div class="adm-title"><a href="#org=' + esc(o.id) + '">' + esc(o.name) + "</a><small>" + esc(o.contact_email || o.owner_email || "") + "</small></div>" +
        '<div class="adm-meta">' + planText(o) + '</div><div class="adm-actions"><button class="adm-btn" type="button" data-ao-plan="' + esc(o.id) + '">' + icon("spark") + "Extend plan</button></div></div>";
    }).join("") + '</div><p class="ao-small">There are no automatic emails yet: contact them yourself about renewing. When a plan ends they move to Free by themselves.</p>';

    var q = V.q.trim().toLowerCase();
    var shown = orgs.filter(function (o) {
      if (V.show !== "all" && (V.show === "paid" ? o.plan === "free" : o.status !== V.show)) return false;
      return !q || (o.name + " " + o.slug + " " + (o.owner_email || "") + " " + (o.contact_email || "")).toLowerCase().indexOf(q) !== -1;
    });
    html += '<h2 class="ao-h">All organizers</h2><div class="adm-tools"><div class="field field-search"><label for="ao-q">Search</label><input class="input" id="ao-q" type="search" value="' + esc(V.q) + '" placeholder="Name, address or email"></div>' +
      '<div class="field"><label for="ao-show">Show</label><select class="input" id="ao-show">' + [["all", "Everyone"], ["approved", "Approved"], ["pending", "Waiting"], ["rejected", "Changes asked"], ["suspended", "Suspended"], ["paid", "On Pro or Campus"]].map(function (s) {
        return '<option value="' + s[0] + '"' + (V.show === s[0] ? " selected" : "") + ">" + s[1] + "</option>"; }).join("") + "</select></div></div>" +
      '<div class="adm-list"><div class="adm-row adm-head ao-row"><span>Organizer</span><span>Status</span><span>Plan</span><span>Numbers</span><span></span></div>' +
      (shown.length ? shown.map(function (o) {
        return '<div class="adm-row ao-row"><div class="adm-title"><a href="#org=' + esc(o.id) + '">' + esc(o.name) + "</a><small>" + esc(o.slug) + " · " + esc(o.owner_email || "no owner") + "</small></div>" +
          '<div class="adm-meta">' + statusBadge(o) + (o.verified ? ' <span class="adm-badge b-new">' + icon("check") + "Verified</span>" : "") + "</div>" +
          '<div class="adm-meta">' + planText(o) + "</div>" +
          '<div class="adm-meta"><small>' + num(o.listings) + " listings · " + num(o.followers) + " followers · " + num(o.members) + " team</small></div>" +
          '<div class="adm-actions"><a class="adm-btn" href="#org=' + esc(o.id) + '">' + icon("settings") + "Manage</a></div></div>";
      }).join("") : '<div class="adm-empty">No organizers match.</div>') + "</div>";
    k.shell("orgs", html);
    var qIn = document.getElementById("ao-q");
    qIn.addEventListener("input", function () { V.q = qIn.value; var pos = qIn.selectionStart; view(); var n = document.getElementById("ao-q"); n.focus(); try { n.setSelectionRange(pos, pos); } catch (e) { /* ignore */ } });
    document.getElementById("ao-show").addEventListener("change", function (e) { V.show = e.target.value; view(); });
  }
  function stat(n, label, hot) { return '<div class="adm-stat' + (hot ? " hot" : "") + '"><b>' + esc(String(n)) + "</b><span>" + esc(label) + "</span></div>"; }

  function orgCard(o) {
    return '<article class="adm-sub"><header><div><h3>' + esc(o.name) + '</h3><p class="ao-sub">' + esc(O().KINDS[o.kind] || o.kind) + " · swabud.tech/org/" + esc(o.slug) + " · sent " + esc(when(o.created_at)) + "</p></div>" + statusBadge(o) + "</header>" +
      dl([["Website", link(o.website)], ["City", esc([o.city, O().PROV[o.province]].filter(Boolean).join(", "))], ["Contact", esc([o.contact_email, o.contact_phone].filter(Boolean).join(" · "))], ["Account", esc(o.owner_email || "")]]) +
      (o.about ? '<p class="desc">' + esc(o.about) + "</p>" : '<p class="desc ao-muted">No description.</p>') +
      '<p class="ao-small">Check that the website or page is real and that the person runs it (for example, email them at an official address). Approving starts their 60-day Pro trial.</p>' +
      '<div class="adm-actions"><button class="adm-btn primary" type="button" data-ao-approve="' + esc(o.id) + '">' + icon("check") + "Approve</button>" +
      '<button class="adm-btn" type="button" data-ao-reject="' + esc(o.id) + '">Ask for changes</button>' +
      '<button class="adm-btn danger" type="button" data-ao-delete="' + esc(o.id) + '">' + icon("close") + "Delete (spam)</button></div></article>";
  }
  function eventCard(e) {
    var o = orgById(e.org_id) || { name: "Unknown organizer", plan: "free" };
    var fast = o.plan !== "free";
    return '<article class="adm-sub"><header><div><h3>' + esc(e.title) + '</h3><p class="ao-sub">' + esc(o.name) + " · " + esc(CAT[e.category] || e.category) + " · sent " + esc(when(e.created_at)) +
      (e.updated_at && e.updated_at !== e.created_at ? " · edited " + esc(when(e.updated_at)) : "") + "</p></div>" +
      '<span class="adm-badge ' + (fast ? "b-new" : "b-draft") + '">' + (fast ? esc(planName(o.plan)) + " · same day" : "Free · 1 to 2 days") + "</span></header>" +
      dl([["Official page", link(e.link)], ["Opens", day(e.opens)], ["Deadline", day(e.deadline)], ["Starts", day(e.start_date)], ["Ends", day(e.end_date)],
        ["Format", esc(e.mode + (e.location ? " · " + e.location : ""))], ["Cost", esc(e.cost + (e.free ? " (free)" : ""))], ["Level", esc(e.level)], ["Who", esc(e.who)], ["Benefits", esc(e.benefits)], ["Note to you", esc(e.note)]]) +
      '<p class="desc">' + esc(e.summary) + "</p>" +
      '<div class="adm-actions"><button class="adm-btn primary" type="button" data-ao-publish="' + e.id + '">' + icon("pen") + "Check and publish</button>" +
      '<button class="adm-btn" type="button" data-ao-changes="' + e.id + '">Ask for changes</button>' +
      '<button class="adm-btn danger" type="button" data-ao-decline="' + e.id + '">' + icon("close") + "Don't list</button></div></article>";
  }
  function requestCard(r) {
    var o = orgById(r.org_id) || { name: "Unknown organizer" };
    var what = r.kind === "upgrade" ? esc(planName(r.plan_wanted || "pro")) + (r.months ? ", " + r.months + (r.months === 1 ? " month" : " months") : "") : "";
    var main = r.kind === "upgrade" ? '<button class="adm-btn primary" type="button" data-ao-plan="' + esc(r.org_id) + '" data-req="' + r.id + '">' + icon("spark") + "Payment received: switch on</button>"
      : (r.kind === "claim" && r.slug ? '<button class="adm-btn primary" type="button" data-ao-claim="' + r.id + '">' + icon("check") + "Link it to them</button>" : "");
    return '<article class="adm-sub"><header><div><h3>' + esc(REQ[r.kind] || r.kind) + (what ? ": " + what : "") + '</h3><p class="ao-sub"><a href="#org=' + esc(r.org_id) + '">' + esc(o.name) + "</a> · " + esc(when(r.created_at)) + "</p></div>" +
      '<span class="adm-badge b-draft">Open</span></header>' +
      dl([["Listing", r.slug ? '<a href="' + esc(K().listingURL(r.slug)) + '" target="_blank" rel="noopener">' + esc(slugTitle(r.slug)) + "</a>" : ""], ["Contact", esc(o.contact_email || o.owner_email || "")]]) +
      (r.message ? '<p class="desc">' + esc(r.message) + "</p>" : "") +
      (r.kind === "upgrade" ? '<p class="ao-small">Reply to them with the payment details. Once the money arrives, switch the plan on here: it records the payment and they see it straight away.</p>' : "") +
      '<div class="adm-actions">' + main + '<button class="adm-btn" type="button" data-ao-done="' + r.id + '">' + icon("check") + "Mark done</button>" +
      '<button class="adm-btn danger" type="button" data-ao-reqno="' + r.id + '">Decline</button></div></article>';
  }

  /* ---------- one organizer ---------- */
  function orgView(id) {
    var k = K();
    if (!V.orgs && !V.error) { k.shell("orgs", '<p class="admin-loading">Loading...</p>'); load().then(function () { orgView(id); }); return; }
    var o = orgById(id);
    if (!o) { k.shell("orgs", '<p><a class="ins-back" href="#orgs">' + icon("arrow") + "All organizers</a></p><div class=\"adm-empty\">This organizer wasn't found.</div>"); return; }
    var mine = V.listings.filter(function (l) { return l.org_id === o.id; });
    var feats = V.featured.filter(function (f) { return f.org_id === o.id || mine.some(function (l) { return l.slug === f.slug; }); });
    var evs = V.events.filter(function (e) { return e.org_id === o.id; });
    var pays = V.payments.filter(function (p) { return p.org_id === o.id; });
    var reqs = V.requests.filter(function (r) { return r.org_id === o.id; });
    var titles = K().all();
    var html = '<p><a class="ins-back" href="#orgs">' + icon("arrow") + "All organizers</a></p>" +
      '<div class="ao-head">' + O().monogram(o.name, "lg") + "<div><h2>" + esc(o.name) + "</h2><p>" + statusBadge(o) + (o.verified ? ' <span class="adm-badge b-new">' + icon("check") + "Verified</span>" : "") +
      ' <span class="ao-sub">swabud.tech/org/' + esc(o.slug) + "</span></p></div>" +
      (o.status === "approved" ? '<a class="adm-btn" href="' + esc(k.base + "org.html?o=" + encodeURIComponent(o.slug)) + '" target="_blank" rel="noopener">' + icon("eye") + "Public page</a>" : "") + "</div>" +
      '<div class="ao-grid"><section class="adm-card"><h2>Account</h2>' +
      dl([["Type", esc(O().KINDS[o.kind] || o.kind)], ["Website", link(o.website)], ["City", esc([o.city, O().PROV[o.province]].filter(Boolean).join(", "))], ["Contact", esc([o.contact_email, o.contact_phone].filter(Boolean).join(" · "))],
        ["Owner", esc(o.owner_email || "")], ["Team", num(o.members)], ["Followers", num(o.followers)], ["Created", esc(fdate(o.created_at))], ["Approved", esc(fdate(o.approved_at))], ["Note to them", esc(o.review_note)]]) +
      (o.about ? '<p class="desc">' + esc(o.about) + "</p>" : "") +
      '<div class="adm-actions">' +
      (o.status !== "approved" ? '<button class="adm-btn primary" type="button" data-ao-approve="' + esc(o.id) + '">' + icon("check") + (o.status === "suspended" ? "Restore" : "Approve") + "</button>" : "") +
      (o.status === "pending" ? '<button class="adm-btn" type="button" data-ao-reject="' + esc(o.id) + '">Ask for changes</button>' : "") +
      (o.status === "approved" ? '<button class="adm-btn" type="button" data-ao-verify="' + esc(o.id) + '">' + icon("check") + (o.verified ? "Remove verified tick" : "Mark as verified") + "</button>" : "") +
      (o.status === "approved" ? '<button class="adm-btn danger" type="button" data-ao-suspend="' + esc(o.id) + '">Suspend</button>' : "") +
      '<button class="adm-btn" type="button" data-ao-rename="' + esc(o.id) + '">' + icon("pen") + "Name or address</button>" +
      '<button class="adm-btn danger" type="button" data-ao-delete="' + esc(o.id) + '">' + icon("close") + "Delete</button></div>" +
      '<p class="ao-small">The verified tick shows on Pro and Campus plans, once you have confirmed who runs the account.</p></section>' +
      '<section class="adm-card"><h2>Plan</h2><p class="ao-plan-now">' + planText(o) + "</p>" +
      '<div class="adm-actions"><button class="adm-btn primary" type="button" data-ao-plan="' + esc(o.id) + '">' + icon("spark") + "Switch on or extend a plan</button>" +
      (o.plan !== "free" ? '<button class="adm-btn danger" type="button" data-ao-endplan="' + esc(o.id) + '">End plan now</button>' : "") + "</div>" +
      (pays.length ? '<table class="adm-table ao-table"><thead><tr><th>Date</th><th>Plan</th><th>Period</th><th>Amount</th><th>Method</th></tr></thead><tbody>' + pays.map(function (p) {
        return "<tr><td>" + esc(fdate(p.created_at)) + "</td><td>" + esc(planName(p.plan)) + "</td><td>" + (p.plan === "free" ? "Ended" : esc(fdate(p.starts_at)) + " to " + esc(fdate(p.ends_at))) + "</td><td>" + (p.amount_npr ? "NPR " + num(p.amount_npr) : "Free") + "</td><td>" + esc([p.method, p.reference].filter(Boolean).join(" · ")) + "</td></tr>";
      }).join("") + "</tbody></table>" : '<p class="ao-small">No payments recorded.</p>') + "</section></div>" +
      '<section class="adm-card"><h2>Listings linked to this organizer</h2>' +
      (mine.length ? '<div class="adm-list">' + mine.map(function (l) {
        var f = feats.filter(function (x) { return x.slug === l.slug && Date.parse(x.ends_at) > Date.now(); })[0];
        return '<div class="adm-row ao-row"><div class="adm-title"><a href="' + esc(K().listingURL(l.slug)) + '" target="_blank" rel="noopener">' + esc(slugTitle(l.slug)) + "</a><small>" + esc(l.slug) + " · " + esc({ posted: "sent by them", claimed: "claimed", admin: "linked by SWABUD" }[l.source] || l.source) + "</small></div>" +
          '<div class="adm-meta">' + (f ? '<span class="adm-badge b-new">Featured until ' + esc(fdate(f.ends_at)) + "</span>" : "") + "</div><div></div><div></div>" +
          '<div class="adm-actions">' + (f ? '<button class="adm-btn" type="button" data-ao-unfeature="' + f.id + '">Stop featuring</button>' : '<button class="adm-btn" type="button" data-ao-feature="' + esc(l.slug) + '" data-org="' + esc(o.id) + '">' + icon("spark") + "Feature</button>") +
          '<button class="adm-btn danger" type="button" data-ao-unlink="' + esc(l.slug) + '">Unlink</button></div></div>';
      }).join("") + "</div>" : '<p class="ao-small">No listings linked yet.</p>') +
      '<form class="ao-inline" id="ao-link"><label for="ao-link-in">Link a listing</label><input class="input" id="ao-link-in" list="ao-titles" placeholder="Listing title or web address"><datalist id="ao-titles">' +
      titles.map(function (t) { return '<option value="' + esc(t.slug) + '">' + esc(t.title) + "</option>"; }).join("") + '</datalist><button class="btn btn-ghost btn-sm" type="submit">Link</button></form></section>' +
      '<section class="adm-card"><h2>Events they sent</h2>' + (evs.length ? '<div class="adm-list">' + evs.map(function (e) {
        var b = { review: ["b-draft", "To check"], changes: ["b-draft", "Changes asked"], published: ["b-new", "Published"], rejected: ["b-removed", "Not listed"], withdrawn: ["b-removed", "Withdrawn"] }[e.status] || ["", e.status];
        return '<div class="adm-row ao-row"><div class="adm-title"><span>' + esc(e.title) + "</span><small>" + esc(CAT[e.category] || "") + " · " + esc(when(e.created_at)) + (e.review_note ? " · note: " + esc(e.review_note) : "") + "</small></div>" +
          '<div class="adm-meta"><span class="adm-badge ' + b[0] + '">' + b[1] + "</span></div><div></div><div></div>" +
          '<div class="adm-actions">' + (e.status === "review" || e.status === "changes" ? '<button class="adm-btn" type="button" data-ao-publish="' + e.id + '">Check and publish</button>' : "") +
          (e.listing_slug ? '<a class="adm-btn" href="' + esc(K().listingURL(e.listing_slug)) + '" target="_blank" rel="noopener">' + icon("eye") + "View</a>" : "") + "</div></div>";
      }).join("") + "</div>" : '<p class="ao-small">None yet.</p>') + "</section>" +
      (reqs.length ? '<section class="adm-card"><h2>Requests</h2><div class="adm-list">' + reqs.map(function (r) {
        return '<div class="adm-row ao-row"><div class="adm-title"><span>' + esc(REQ[r.kind] || r.kind) + (r.slug ? ": " + esc(slugTitle(r.slug)) : "") + "</span><small>" + esc(r.message || "") + "</small></div>" +
          '<div class="adm-meta"><span class="adm-badge ' + (r.status === "open" ? "b-draft" : (r.status === "done" ? "b-new" : "b-removed")) + '">' + esc(r.status) + "</span></div><div class=\"adm-meta\"><small>" + esc(when(r.created_at)) + "</small></div><div></div><div></div></div>";
      }).join("") + "</div></section>" : "");
    k.shell("orgs", html);
    document.getElementById("ao-link").addEventListener("submit", function (ev) {
      ev.preventDefault();
      var v = document.getElementById("ao-link-in").value.trim(), hit = titles.filter(function (t) { return t.slug === v || t.title.toLowerCase() === v.toLowerCase(); })[0];
      if (!hit) { toast("Pick a listing from the suggestions."); return; }
      var other = V.listings.filter(function (l) { return l.slug === hit.slug && l.org_id !== o.id; })[0];
      var doIt = function () { api().adminLink(hit.slug, o.id, "admin").then(function () { toast("Linked"); return reload(); }).then(function () { orgView(o.id); }).catch(function (e) { toast(e.message); }); };
      if (other) K().confirmBox("Move this listing?", "It's linked to " + ((orgById(other.org_id) || {}).name || "another organizer") + " now. Link it to " + o.name + " instead?", "Move it", doIt); else doIt();
    });
  }
  function reload() { V.loading = null; return load(true); }
  function after(p, msg, back) {
    return p.then(function () { toast(msg); return reload(); }).then(function () { if (back) orgView(back); else view(); }).catch(function (e) { toast(e.message || K().errText(e)); });
  }

  /* ---------- plan dialog ---------- */
  function planDialog(orgId, reqId) {
    var o = orgById(orgId); if (!o) return;
    var r = reqId ? V.requests.filter(function (x) { return String(x.id) === String(reqId); })[0] : null;
    var want = r && r.plan_wanted ? r.plan_wanted : (o.plan === "free" ? "pro" : o.plan), months = r && r.months ? r.months : 12;
    var price = function (p, m) { return p === "campus" ? Math.round(49999 * m / 12) : (m === 12 ? 19999 : 2499 * m); };
    var m = K().modal('<div class="adm-dialog" role="dialog" aria-modal="true" aria-labelledby="ao-plan-h"><h2 id="ao-plan-h">Plan for ' + esc(o.name) + "</h2>" +
      "<p>Now: " + planText(o).replace(/<br>/g, " ") + ". If they're already on the same plan, the months are added to the end of it; otherwise it starts today.</p>" +
      '<div class="adm-grid"><div class="field"><label for="ap-plan">Plan</label><select class="input" id="ap-plan"><option value="pro"' + (want === "pro" ? " selected" : "") + '>Pro</option><option value="campus"' + (want === "campus" ? " selected" : "") + ">Campus Partner</option></select></div>" +
      '<div class="field"><label for="ap-months">Months</label><input class="input" id="ap-months" type="number" min="1" max="36" value="' + months + '"></div>' +
      '<div class="field"><label for="ap-amount">Amount received (NPR)</label><input class="input" id="ap-amount" type="number" min="0" max="10000000" value="' + price(want, months) + '"><span class="help">0 for a free extension or gift.</span></div>' +
      '<div class="field"><label for="ap-method">Method</label><input class="input" id="ap-method" list="ap-methods" maxlength="40" value="Bank transfer"><datalist id="ap-methods">' + METHODS.map(function (x) { return '<option value="' + x + '">'; }).join("") + "</datalist></div>" +
      '<div class="field full"><label for="ap-ref">Reference</label><input class="input" id="ap-ref" maxlength="120" placeholder="Transaction ID or receipt number"></div></div>' +
      '<p class="ao-small" id="ap-end"></p><div class="gate-actions"><button class="btn btn-ghost" type="button" data-close>Cancel</button><button class="btn btn-lime" type="button" data-ok>' + icon("spark") + "Switch on</button></div></div>");
    var g = function (id) { return m.querySelector("#" + id); };
    var preview = function () {
      var pl = g("ap-plan").value, mo = Math.max(1, Math.min(36, parseInt(g("ap-months").value, 10) || 1));
      var start = o.plan === pl && Date.parse(o.plan_until) > Date.now() ? new Date(o.plan_until) : new Date();
      var end = new Date(start.getTime()); end.setMonth(end.getMonth() + mo);
      g("ap-end").textContent = "Runs until " + fdate(end.toISOString()) + ".";
    };
    ["ap-plan", "ap-months"].forEach(function (id) { g(id).addEventListener("input", function () { g("ap-amount").value = price(g("ap-plan").value, parseInt(g("ap-months").value, 10) || 1); preview(); }); });
    preview();
    m.querySelector("[data-ok]").addEventListener("click", function () {
      var pl = g("ap-plan").value, mo = parseInt(g("ap-months").value, 10), amt = parseInt(g("ap-amount").value, 10) || 0;
      if (!(mo >= 1 && mo <= 36)) { toast("Choose 1 to 36 months."); return; }
      this.disabled = true;
      var job = api().adminSetPlan(o.id, pl, mo, amt, g("ap-method").value.trim(), g("ap-ref").value.trim());
      if (r) job = job.then(function () { return api().adminUpdateRequest(r.id, { status: "done", admin_note: planName(pl) + " switched on" }); });
      m.close();
      after(job, planName(pl) + " switched on for " + o.name, location.hash.indexOf("#org=") === 0 ? o.id : null);
    });
  }

  /* ---------- an organizer's event into the listing editor ---------- */
  function publishEvent(id) {
    var e = V.events.filter(function (x) { return String(x.id) === String(id); })[0]; if (!e) return;
    var o = orgById(e.org_id) || { name: "" }, k = K(), f = k.blank();
    f.isNew = true; f.origin = "new"; f.orgEventId = e.id; f.orgName = o.name;
    f.title = e.title; f.slug = k.slugify(e.title); f.category = e.category; f.organizer = o.name; f.link = e.link; f.summary = e.summary; f.who = e.who;
    f.mode = e.mode === "Hybrid" ? "Online or in person" : e.mode; f.region = e.region; f.location = e.location || (e.mode === "Online" ? "Online" : "");
    f.opens = e.opens || ""; f.deadline = e.deadline || ""; f.start = e.start_date || ""; f.end = e.end_date || "";
    f.cost = e.cost; f.free = !!e.free; f.benefits = e.benefits; f.level = e.level || "All levels";
    f.base = f.deadline || f.start ? "open" : "upcoming"; f.dates = k.datesText(f); f.verified = "";
    if (k.taken(f.slug)) f.slug = (f.slug + "-" + new Date().getFullYear()).slice(0, 80);
    k.editorView(f);
    window.scrollTo(0, 0);
  }

  /* ---------- clicks ---------- */
  document.getElementById("admin-app").addEventListener("click", function (ev) {
    var b = ev.target.closest("[data-ao-refresh],[data-ao-approve],[data-ao-reject],[data-ao-delete],[data-ao-verify],[data-ao-suspend],[data-ao-rename],[data-ao-plan],[data-ao-endplan],[data-ao-publish],[data-ao-changes],[data-ao-decline],[data-ao-claim],[data-ao-done],[data-ao-reqno],[data-ao-feature],[data-ao-unfeature],[data-ao-unlink]");
    if (!b) return;
    var back = location.hash.indexOf("#org=") === 0 ? decodeURIComponent(location.hash.slice(5)) : null;
    var id = function (k) { return b.getAttribute(k); };
    if (b.hasAttribute("data-ao-refresh")) { b.disabled = true; reload().then(function () { toast("Updated"); if (back) orgView(back); else view(); }); return; }
    if (b.hasAttribute("data-ao-approve")) {
      var oa = orgById(id("data-ao-approve"));
      K().confirmBox((oa.status === "suspended" ? "Restore " : "Approve ") + oa.name + "?", oa.trial_used ? "Their page goes live again." : "Their page goes live and their 60-day Pro trial starts today.", oa.status === "suspended" ? "Restore" : "Approve", function () {
        after(api().adminUpdateOrg(oa.id, { status: "approved", review_note: "" }), oa.name + " approved", back);
      });
      return;
    }
    if (b.hasAttribute("data-ao-reject")) {
      noteDialog("Ask for changes", "They see your note in their dashboard, and the account comes back to you when they save their profile.", "Send note", "For example: add your college's official website or Facebook page.", true)
        .then(function (n) { after(api().adminUpdateOrg(id("data-ao-reject"), { status: "rejected", review_note: n }), "Note sent", back); });
      return;
    }
    if (b.hasAttribute("data-ao-suspend")) {
      noteDialog("Suspend this organizer?", "Their public page and the Posted by links disappear straight away. Their listings stay on SWABUD. They see your note.", "Suspend", "Reason", true)
        .then(function (n) { after(api().adminUpdateOrg(id("data-ao-suspend"), { status: "suspended", review_note: n }), "Suspended", back); });
      return;
    }
    if (b.hasAttribute("data-ao-verify")) {
      var ov = orgById(id("data-ao-verify"));
      after(api().adminUpdateOrg(ov.id, { verified: !ov.verified }), ov.verified ? "Verified tick removed" : "Marked as verified", back);
      return;
    }
    if (b.hasAttribute("data-ao-delete")) {
      var od = orgById(id("data-ao-delete"));
      K().confirmBox("Delete " + od.name + "?", "The account, its team, events, follows and listing links are deleted. Listings stay on SWABUD. Payment records are kept. This can't be undone.", "Delete", function () {
        after(api().adminDeleteOrg(od.id), "Deleted", null).then(function () { if (back) location.hash = "orgs"; });
      }, true);
      return;
    }
    if (b.hasAttribute("data-ao-rename")) {
      var orr = orgById(id("data-ao-rename"));
      var m = K().modal('<div class="adm-dialog" role="dialog" aria-modal="true"><h2>Name and page address</h2><p>Changing the address breaks links they already shared.</p>' +
        '<div class="field"><label for="ao-rn">Name</label><input class="input" id="ao-rn" maxlength="100" value="' + esc(orr.name) + '"></div>' +
        '<div class="field" style="margin-top:.75rem"><label for="ao-rs">Page address</label><input class="input" id="ao-rs" maxlength="40" value="' + esc(orr.slug) + '"></div>' +
        '<div class="gate-actions"><button class="btn btn-ghost" type="button" data-close>Cancel</button><button class="btn btn-navy" type="button" data-ok>Save</button></div></div>');
      m.querySelector("[data-ok]").addEventListener("click", function () {
        var nm = m.querySelector("#ao-rn").value.trim(), sl = m.querySelector("#ao-rs").value.trim().toLowerCase(), prob = O().slugProblem(sl);
        if (nm.length < 2 || prob) { toast(prob || "Add a name."); return; }
        m.close(); after(api().adminUpdateOrg(orr.id, { name: nm, slug: sl }), "Saved", back);
      });
      return;
    }
    if (b.hasAttribute("data-ao-plan")) { planDialog(id("data-ao-plan"), id("data-req")); return; }
    if (b.hasAttribute("data-ao-endplan")) {
      var oe = orgById(id("data-ao-endplan"));
      K().confirmBox("End " + oe.name + "'s plan now?", "They move to Free straight away. Nothing is deleted. Use this for refunds or mistakes.", "End plan", function () {
        after(api().adminSetPlan(oe.id, "free", 0, 0, "", "ended by admin"), "Plan ended", back);
      }, true);
      return;
    }
    if (b.hasAttribute("data-ao-publish")) { publishEvent(id("data-ao-publish")); return; }
    if (b.hasAttribute("data-ao-changes")) {
      noteDialog("Ask for changes", "They see your note next to the event and can edit it. It comes back here when they save.", "Send note", "For example: the link doesn't mention the deadline. Add the official registration page.", true)
        .then(function (n) { after(api().adminUpdateEvent(Number(id("data-ao-changes")), { status: "changes", review_note: n }), "Note sent", back); });
      return;
    }
    if (b.hasAttribute("data-ao-decline")) {
      noteDialog("Don't list this event?", "They see your reason next to the event.", "Don't list", "For example: we couldn't confirm it on an official page, or it charges students to apply.", true)
        .then(function (n) { after(api().adminUpdateEvent(Number(id("data-ao-decline")), { status: "rejected", review_note: n }), "Marked as not listed", back); });
      return;
    }
    if (b.hasAttribute("data-ao-claim")) {
      var rc = V.requests.filter(function (x) { return String(x.id) === id("data-ao-claim"); })[0];
      K().confirmBox("Link \"" + slugTitle(rc.slug) + "\" to " + ((orgById(rc.org_id) || {}).name || "them") + "?", "Check first that they really run it (their official page or email should match).", "Link it", function () {
        after(api().adminLink(rc.slug, rc.org_id, "claimed").then(function () { return api().adminUpdateRequest(rc.id, { status: "done", admin_note: "Linked" }); }), "Linked", back);
      });
      return;
    }
    if (b.hasAttribute("data-ao-done")) {
      noteDialog("Mark as done", "Optional: a short note they'll see.", "Mark done", "For example: dates updated.", false)
        .then(function (n) { after(api().adminUpdateRequest(Number(id("data-ao-done")), { status: "done", admin_note: n }), "Done", back); });
      return;
    }
    if (b.hasAttribute("data-ao-reqno")) {
      noteDialog("Decline this request?", "They see your note.", "Decline", "Reason", true)
        .then(function (n) { after(api().adminUpdateRequest(Number(id("data-ao-reqno")), { status: "declined", admin_note: n }), "Declined", back); });
      return;
    }
    if (b.hasAttribute("data-ao-feature")) {
      var sl = id("data-ao-feature"), org = id("data-org");
      K().confirmBox("Feature \"" + slugTitle(sl) + "\" for 14 days?", "It shows first in the opportunities list with a Sponsored label. This doesn't use up their monthly featured listing.", "Feature", function () {
        after(api().adminFeature(sl, org, 14), "Featured for 14 days", back);
      });
      return;
    }
    if (b.hasAttribute("data-ao-unfeature")) { after(api().adminEndFeature(Number(id("data-ao-unfeature"))), "No longer featured", back); return; }
    if (b.hasAttribute("data-ao-unlink")) {
      var su = id("data-ao-unlink");
      K().confirmBox("Unlink \"" + slugTitle(su) + "\"?", "The listing stays on SWABUD; it just won't show Posted by this organizer any more.", "Unlink", function () { after(api().adminUnlink(su), "Unlinked", back); }, true);
    }
  });

  SW.adminViews = SW.adminViews || {};
  SW.adminViews.orgs = function () { view(); };
  SW.adminViews.org = function (id) { orgView(decodeURIComponent(id)); };

  /* the tab's counter: what's waiting, loaded once the admin panel has started */
  A.ready.then(function () {
    if (!A.user || !SW.orgs || !SW.orgs.live()) return;
    setTimeout(function () { if (document.querySelector(".adm-tabs") && !V.orgs) load(); }, 1200);
  });
})();
