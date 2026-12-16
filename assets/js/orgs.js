/* SWABUD for organizers: the shared part (data and security rules: supabase/organizers.sql).
   - SW.orgs.api: every call the organizer dashboard (organizer.js), the admin panel (admin-orgs.js) and the profile make.
   - Listing pages: "Posted by <organizer>" with a Follow button, once the SWABUD team has linked the listing to an organizer.
   - The opportunities list: listings an organizer paid to feature are pinned at the top with a "Sponsored" label.
   - org.html?o=<slug> (short link swabud.tech/org/<slug>): an approved organizer's public page.
   Organizers never see who follows them. Organizer features need the live site's accounts; in preview mode they stay quiet. */
(function () {
  "use strict";
  var SW = window.SWABUD = window.SWABUD || {};
  var A = SW.auth;
  var PAGE = document.body.getAttribute("data-page") || "";
  var MON = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

  /* What each plan includes. The database enforces the limits (team size, featured listings, full stats). */
  var PLANS = {
    free: { name: "Free", price: "NPR 0", per: "forever", members: 1, featured: 0,
      perks: ["Organizer page on SWABUD", "Send events for review (1 to 2 days)", "Views and followers", "1 team member"] },
    pro: { name: "Pro", price: "NPR 2,499", per: "a month", alt: "or NPR 19,999 a year (save 33%)", members: 3, featured: 1,
      perks: ["Everything in Free", "Same-day review", "Full stats: saves, applied, poster scans, colleges and cities", "Download reports (CSV)", "Verified organizer badge", "1 featured listing a month (14 days)", "3 team members"] },
    campus: { name: "Campus Partner", price: "NPR 49,999", per: "a year", members: 10, featured: 2,
      perks: ["Everything in Pro", "2 featured listings a month", "10 team members", "A yearly report on what students want, from the SWABUD team"] }
  };
  var KINDS = { college: "College or university", club: "Student club", company: "Company", community: "Community", ngo: "NGO or non-profit", government: "Government body", other: "Other" };
  var PROV = { koshi: "Koshi", madhesh: "Madhesh", bagmati: "Bagmati", gandaki: "Gandaki", lumbini: "Lumbini", karnali: "Karnali", sudurpashchim: "Sudurpashchim" };
  var RESERVED = ["admin", "swabud", "support", "help", "team", "official", "verified", "staff", "moderator", "root", "api", "login", "signup", "org", "orgs", "organizer", "organizers", "organisation", "organization", "about", "contact", "null", "undefined", "new", "edit", "settings", "dashboard", "pricing", "plans", "billing", "payment", "payments", "security", "privacy", "terms", "opportunities", "listing", "listings", "profile", "passport", "submit", "government", "nepal"];
  var SLUG_RE = /^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/;

  /* ---------- helpers ---------- */
  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }
  function each(sel, fn, scope) { Array.prototype.forEach.call((scope || document).querySelectorAll(sel), fn); }
  function toast(m) { if (SW.toast) SW.toast(m); }
  function fail(message, code) { var e = new Error(message); e.code = code || ""; return e; }
  function base() { return A ? A.base : ""; }
  function num(n) { return Number(n || 0).toLocaleString("en-IN"); }
  function ssJSON(k) { try { return JSON.parse(sessionStorage.getItem(k) || "null"); } catch (e) { return null; } }
  function ssPut(k, v) { try { sessionStorage.setItem(k, JSON.stringify(v)); } catch (e) { /* ignore */ } }
  function ssDel(k) { try { sessionStorage.removeItem(k); } catch (e) { /* ignore */ } }
  function fdate(iso) {
    var t = Date.parse(iso || ""); if (isNaN(t)) return "";
    var d = new Date(t + 345 * 60000); return d.getUTCDate() + " " + MON[d.getUTCMonth()] + " " + d.getUTCFullYear();
  }
  function daysLeft(iso) { var t = Date.parse(iso || ""); return isNaN(t) ? 0 : Math.max(0, Math.ceil((t - Date.now()) / 864e5)); }
  function slugify(t) {
    return String(t || "").toLowerCase().normalize("NFKD").replace(/[\u0300-\u036f]/g, "").replace(/&/g, " and ").replace(/[^a-z0-9]+/g, "-")
      .replace(/^-+|-+$/g, "").replace(/-{2,}/g, "-").slice(0, 40).replace(/-+$/, "");
  }
  function slugProblem(s) {
    if (!SLUG_RE.test(s) || /--/.test(s)) return "Use 3 to 40 lowercase letters, numbers and single hyphens.";
    if (RESERVED.indexOf(s) !== -1) return "That address is reserved. Try another one.";
    return "";
  }
  function initials(name) {
    var w = String(name || "?").replace(/[^A-Za-z0-9 ]+/g, " ").trim().split(/\s+/).filter(function (x) { return !/^(of|the|and|for)$/i.test(x); });
    return ((w[0] || "?").charAt(0) + (w[1] ? w[1].charAt(0) : (w[0] || "").charAt(1) || "")).toUpperCase();
  }
  function tone(name) { var h = 0; String(name || "").split("").forEach(function (c) { h = (h * 31 + c.charCodeAt(0)) % 997; }); return h % 6; }
  /* organizers have no uploaded logos (the site only loads its own images): a monogram in one of six brand colours */
  function monogram(name, size) { return '<span class="org-mono' + (size ? " org-mono-" + size : "") + '" data-tone="' + tone(name) + '" aria-hidden="true">' + esc(initials(name)) + "</span>"; }
  function badge(small) { return '<span class="org-verified' + (small ? " sm" : "") + '" title="Verified organizer: SWABUD checked who runs this account">' + icon("check") + (small ? '<span class="visually-hidden">Verified organizer</span>' : "Verified") + "</span>"; }

  /* ---------- talking to the database ---------- */
  function live() { return !!(A && A.mode === "supabase"); }
  function setupError(e) {
    var code = (e && e.code) || "", m = (e && e.message) || "";
    return /^(PGRST202|PGRST205|42P01|42883)$/.test(code) || /could not find the (function|table)|schema cache/i.test(m);
  }
  function nice(e) {
    if (e && e.code === "preview") return e;
    var m = (e && (e.message || e.error_description)) || "";
    if (setupError(e)) return fail("Organizer accounts are being switched on. Please check back soon.", "no_table");
    if (/swabud_busy: /.test(m)) return fail(m.replace(/^.*swabud_busy: /, ""), "busy");
    if (/organizations_slug_key|duplicate key.*slug/i.test(m)) return fail("That page address is already taken. Try another one.", "taken");
    if (/duplicate key.*org_invites|org_invites_org_id_email_key/i.test(m)) return fail("That email has already been invited.", "taken");
    if (/duplicate key/i.test(m)) return fail("That's already been done.", "taken");
    if (/slug_reserved/i.test(m)) return fail("That address is reserved. Try another one.");
    if (/organizations_slug_check/i.test(m)) return fail("Use 3 to 40 lowercase letters, numbers and single hyphens for the page address.");
    if (/website_check/i.test(m)) return fail("Use the full website address, starting with https://");
    if (/org_events_link_check/i.test(m)) return fail("Use the full official link, starting with https://");
    if (/summary_check/i.test(m)) return fail("Write at least a full sentence (20+ characters) about the event.");
    if (/contact_email_check|email_check/i.test(m)) return fail("That email address doesn't look right.");
    if (/contact_phone_check/i.test(m)) return fail("Use only numbers, spaces, + and brackets for the phone number.");
    if (/check constraint/i.test(m)) return fail("One of the fields isn't in the right format. Check it and try again.");
    if (/row-level security|permission denied|Not allowed/i.test(m)) return fail("Your account isn't allowed to do this.", "denied");
    if (/JWT|jwt expired|not authenticated/i.test(m)) return fail("Please log in again.", "auth");
    if (/failed to fetch|networkerror|load failed/i.test(m)) return fail("We couldn't reach SWABUD. Check your connection and try again.", "offline");
    return fail(m || "Something went wrong. Please try again.", e && e.code);
  }
  function client() {
    if (!live()) return Promise.reject(fail("Organizer accounts work on the live site, swabud.tech.", "preview"));
    return A.backend().then(function (b) { if (!b || !b.client) throw fail("Accounts aren't connected on this site.", "preview"); return b.client(); });
  }
  function q(fn) {
    return client().then(fn).then(function (r) { if (r && r.error) throw r.error; return r ? r.data : null; }).catch(function (e) { throw nice(e); });
  }
  function rpc(fn, args) { return q(function (c) { return c.rpc(fn, args || {}); }); }
  /* public calls: as the signed-in person when there is one (so "following" is right), otherwise anonymously without the SDK */
  function pubRpc(fn, args) {
    if (!live()) return Promise.reject(fail("preview", "preview"));
    return A.ready.then(function () {
      if (A.user) return rpc(fn, args);
      return A.pub.rpc(fn, args || {}).catch(function (e) { throw nice(e); });
    });
  }
  function one(rows, msg) { if (!rows || !rows.length) throw fail(msg || "Your account isn't allowed to change this.", "denied"); return rows[0]; }

  var indexP = null, followsP = null;
  var INDEX_KEY = "swabud-org-index", INDEX_TTL = 5 * 60000;
  function index(fresh) {
    if (!fresh && indexP) return indexP;
    var c = !fresh && ssJSON(INDEX_KEY);
    if (c && c.at > Date.now() - INDEX_TTL && c.data) { indexP = Promise.resolve(c.data); return indexP; }
    indexP = pubRpc("org_public_index").then(function (d) {
      d = d && typeof d === "object" ? d : {};
      d = { orgs: d.orgs || {}, listings: d.listings || {}, featured: d.featured || [] };
      ssPut(INDEX_KEY, { at: Date.now(), data: d });
      return d;
    }).catch(function () { return { orgs: {}, listings: {}, featured: [] }; });
    return indexP;
  }
  function follows(fresh) {
    if (!fresh && followsP) return followsP;
    followsP = A.ready.then(function () { return A.user && live() ? rpc("my_follows") : []; }).catch(function () { return []; });
    return followsP;
  }

  var api = {
    /* the organizer's own accounts */
    myOrgs: function () { return rpc("my_orgs"); },
    myInvites: function () { return rpc("my_org_invites"); },
    acceptInvite: function (orgId) { return rpc("org_accept_invite", { p_org: orgId }); },
    declineInvite: function (orgId) {
      return q(function (c) { return c.from("org_invites").delete().eq("org_id", orgId).eq("email", String((A.user && A.user.email) || "").toLowerCase()); });
    },
    /* inserted without reading it back: the creator becomes a member a moment later, and only members can read it */
    createOrg: function (row) { return q(function (c) { return c.from("organizations").insert(row); }); },
    updateOrg: function (id, row) { return q(function (c) { return c.from("organizations").update(row).eq("id", id).select("id"); }).then(function (r) { return one(r); }); },
    deleteOrg: function (id) { return q(function (c) { return c.from("organizations").delete().eq("id", id).select("id"); }).then(function (r) { return one(r, "Only accounts that aren't live yet can be deleted here. Send a request to SWABUD."); }); },
    team: function (orgId) { return rpc("org_team", { p_org: orgId }); },
    invite: function (orgId, email, role) { return q(function (c) { return c.from("org_invites").insert({ org_id: orgId, email: String(email || "").trim().toLowerCase(), role: role === "owner" ? "owner" : "editor" }); }); },
    cancelInvite: function (id) { return q(function (c) { return c.from("org_invites").delete().eq("id", id).select("id"); }).then(function (r) { return one(r); }); },
    setRole: function (orgId, userId, role) { return q(function (c) { return c.from("org_members").update({ role: role }).eq("org_id", orgId).eq("user_id", userId).select("user_id"); }).then(function (r) { return one(r); }); },
    removeMember: function (orgId, userId) { return q(function (c) { return c.from("org_members").delete().eq("org_id", orgId).eq("user_id", userId).select("user_id"); }).then(function (r) { return one(r); }); },
    events: function (orgId) { return q(function (c) { return c.from("org_events").select("*").eq("org_id", orgId).order("created_at", { ascending: false }).limit(200); }); },
    addEvent: function (row) { return q(function (c) { return c.from("org_events").insert(row).select().single(); }); },
    updateEvent: function (id, row) { return q(function (c) { return c.from("org_events").update(row).eq("id", id).select().single(); }); },
    deleteEvent: function (id) { return q(function (c) { return c.from("org_events").delete().eq("id", id).select("id"); }).then(function (r) { return one(r); }); },
    requests: function (orgId) { return q(function (c) { return c.from("org_requests").select("*").eq("org_id", orgId).order("created_at", { ascending: false }).limit(100); }); },
    addRequest: function (row) { return q(function (c) { return c.from("org_requests").insert(row).select().single(); }); },
    cancelRequest: function (id) { return q(function (c) { return c.from("org_requests").delete().eq("id", id).select("id"); }).then(function (r) { return one(r); }); },
    payments: function (orgId) { return q(function (c) { return c.from("org_payments").select("*").eq("org_id", orgId).order("created_at", { ascending: false }).limit(50); }); },
    stats: function (orgId, days) { return rpc("org_stats", { p_org: orgId, p_days: days || 30 }); },
    feature: function (orgId, slug) { return rpc("org_feature_listing", { p_org: orgId, p_slug: slug }).then(function (r) { ssDel(INDEX_KEY); indexP = null; return r; }); },
    /* students */
    publicOrg: function (slug) { return pubRpc("org_public", { p_slug: slug }); },
    index: index,
    follows: follows,
    follow: function (orgId, on) {
      var p = on ? q(function (c) { return c.from("org_follows").insert({ org_id: orgId }); })
        : q(function (c) { return c.from("org_follows").delete().eq("org_id", orgId); });
      return p.then(function () { followsP = null; return follows(true); });
    },
    /* SWABUD admins (each call is checked again in the database) */
    adminOrgs: function () { return rpc("admin_orgs"); },
    adminDeleteOrg: function (id) { return q(function (c) { return c.from("organizations").delete().eq("id", id).select("id"); }).then(function (r) { return one(r); }); },
    adminUpdateOrg: function (id, row) { return q(function (c) { return c.from("organizations").update(row).eq("id", id).select("id"); }).then(function (r) { return one(r); }); },
    adminSetPlan: function (orgId, plan, months, amount, method, ref) { return rpc("admin_set_plan", { p_org: orgId, p_plan: plan, p_months: months, p_amount: amount || 0, p_method: method || "", p_reference: ref || "" }); },
    adminEvents: function () { return q(function (c) { return c.from("org_events").select("*").order("created_at", { ascending: false }).limit(300); }); },
    adminUpdateEvent: function (id, row) { return q(function (c) { return c.from("org_events").update(row).eq("id", id).select().single(); }); },
    adminPublishEvent: function (eventId, slug) { return rpc("admin_org_publish_event", { p_event: eventId, p_slug: slug }); },
    adminRequests: function () { return q(function (c) { return c.from("org_requests").select("*").order("created_at", { ascending: false }).limit(300); }); },
    adminUpdateRequest: function (id, row) { return q(function (c) { return c.from("org_requests").update(row).eq("id", id).select().single(); }); },
    adminListings: function () { return q(function (c) { return c.from("org_listings").select("*").order("created_at", { ascending: false }); }); },
    adminLink: function (slug, orgId, source) { return q(function (c) { return c.from("org_listings").upsert({ slug: slug, org_id: orgId, source: source || "admin" }, { onConflict: "slug" }); }).then(function () { ssDel(INDEX_KEY); }); },
    adminUnlink: function (slug) { return q(function (c) { return c.from("org_listings").delete().eq("slug", slug); }).then(function () { ssDel(INDEX_KEY); }); },
    adminFeatured: function () { return q(function (c) { return c.from("featured_listings").select("*").order("starts_at", { ascending: false }).limit(200); }); },
    adminFeature: function (slug, orgId, days) {
      var now = Date.now();
      return q(function (c) { return c.from("featured_listings").insert({ slug: slug, org_id: orgId || null, starts_at: new Date(now).toISOString(), ends_at: new Date(now + Math.min(60, Math.max(1, days || 14)) * 864e5).toISOString(), source: "admin" }); })
        .then(function () { ssDel(INDEX_KEY); });
    },
    adminEndFeature: function (id) { return q(function (c) { return c.from("featured_listings").update({ ends_at: new Date().toISOString() }).eq("id", id); }); },
    adminPayments: function () { return q(function (c) { return c.from("org_payments").select("*").order("created_at", { ascending: false }).limit(300); }); }
  };

  /* ---------- follow buttons (listing pages, organizer pages) ---------- */
  function followBtn(id, name, light) {
    return '<button class="org-follow' + (light ? " on-light" : "") + '" type="button" data-org-follow="' + esc(id) + '" data-org-name="' + esc(name) + '" aria-pressed="false">' +
      '<span data-off>' + icon("plus") + "Follow</span><span data-on>" + icon("check") + "Following</span></button>";
  }
  function paintFollows() {
    var btns = document.querySelectorAll("[data-org-follow]");
    if (!btns.length) return;
    follows().then(function (list) {
      var on = {}; (list || []).forEach(function (o) { on[o.id] = 1; });
      Array.prototype.forEach.call(btns, function (b) { b.setAttribute("aria-pressed", on[b.getAttribute("data-org-follow")] ? "true" : "false"); });
    });
  }
  function here() {
    var p = location.pathname.replace(/^.*?((opportunities\/)?[a-z0-9-]+\.html)$/i, "$1");
    var m = /[?&](id|o)=([a-z0-9-]+)/.exec(location.search);
    return (/\.html$/.test(p) ? p : "index.html") + (m ? "?" + m[1] + "=" + m[2] : "");
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-org-follow]");
    if (!b || b.disabled) return;
    var id = b.getAttribute("data-org-follow"), name = b.getAttribute("data-org-name") || "this organizer";
    if (!A || !A.user) {
      if (SW.ssSet) SW.ssSet("swabud-next", here());
      toast("Log in to follow " + name + ".");
      setTimeout(function () { location.href = base() + "login.html"; }, 700);
      return;
    }
    var on = b.getAttribute("aria-pressed") !== "true";
    b.disabled = true;
    api.follow(id, on).then(function () {
      each('[data-org-follow="' + id + '"]', function (x) { x.setAttribute("aria-pressed", on ? "true" : "false"); });
      each('[data-org-followers="' + id + '"]', function (x) { var n = Math.max(0, (parseInt(x.getAttribute("data-n"), 10) || 0) + (on ? 1 : -1)); x.setAttribute("data-n", n); x.textContent = num(n) + (n === 1 ? " follower" : " followers"); });
      toast(on ? "Following " + name + ". Their new listings show on your dashboard." : "You unfollowed " + name + ".");
    }).catch(function (err) { toast(err.message); }).then(function () { b.disabled = false; });
  });

  /* ---------- "Posted by" on listing pages ---------- */
  function paintChips() {
    var slots = document.querySelectorAll("[data-org-chip]:not([data-org-done])");
    if (!slots.length || !live()) return;
    index().then(function (ix) {
      Array.prototype.forEach.call(slots, function (slot) {
        slot.setAttribute("data-org-done", "1");
        var id = ix.listings[slot.getAttribute("data-org-chip")], o = id && ix.orgs[id];
        if (!o) return;
        slot.innerHTML = '<a class="org-chip" href="' + base() + "org.html?o=" + encodeURIComponent(o.slug) + '">' + monogram(o.name) +
          '<span class="org-chip-text"><small>Posted by</small><b>' + esc(o.name) + "</b></span>" + (o.verified ? badge(true) : "") + "</a>" + followBtn(id, o.name);
        slot.hidden = false;
      });
      paintFollows();
    });
  }

  /* ---------- Sponsored pins in the opportunities list ---------- */
  function paintFeatured() {
    var dir = document.getElementById("directory");
    if (!dir || !live()) return;
    index().then(function (ix) {
      var changed = false;
      (ix.featured || []).forEach(function (f) {
        var slug = typeof f === "string" ? f : f.slug;
        var card = dir.querySelector('.opp-card[data-slug="' + String(slug).replace(/["\\]/g, "") + '"]');
        if (!card || card.getAttribute("data-featured") === "1") return;
        card.setAttribute("data-featured", "1");
        var top = card.querySelector(".opp-top");
        if (top) {
          var tag = document.createElement("span");
          tag.className = "tag-sponsored";
          tag.title = f.sponsored === false ? "Picked by the SWABUD team" : "The organizer paid to show this first. SWABUD checked it like every other listing.";
          tag.textContent = f.sponsored === false ? "Featured" : "Sponsored";
          top.insertBefore(tag, top.children[1] || null);
        }
        changed = true;
      });
      if (changed && SW.applyDirectory) SW.applyDirectory();
    });
  }

  /* ---------- org.html: an organizer's public page ---------- */
  function listingCards(slugs) {
    var BY = {};
    (window.SWABUD_DATA || []).forEach(function (o) { BY[o.s] = o; });
    var LAB = SW.LABELS || {};
    var rows = slugs.map(function (s) {
      var o = BY[s];
      if (!o) return { s: s, html: '<a class="org-listing" href="' + base() + "listing.html?id=" + encodeURIComponent(s) + '"><b>' + esc(s.replace(/-/g, " ")) + "</b><span>New listing</span></a>", rank: 2 };
      var st = SW.phase ? SW.phase({ base: o.b, opens: o.op, deadline: o.dl, start: o.st, end: o.en }).s : o.b;
      return { s: s, rank: st === "closed" ? 9 : 1, html: '<a class="org-listing" href="' + base() + "opportunities/" + encodeURIComponent(s) + '.html"><span class="org-listing-top"><span class="opp-cat">' + esc(o.cl) + '</span><span class="pill" data-status="' + esc(st) + '">' + esc(LAB[st] || st) + "</span></span><b>" + esc(o.t) + "</b><span>" + esc(o.w || "") + "</span></a>" };
    });
    rows.sort(function (a, b) { return a.rank - b.rank; });
    return rows.map(function (r) { return r.html; }).join("");
  }
  function orgPage() {
    var host = document.getElementById("org-view");
    if (!host) return;
    var slug = (/[?&]o=([a-z0-9-]{3,40})/.exec(location.search.toLowerCase()) || [])[1];
    var missing = document.getElementById("org-missing"), loading = document.getElementById("org-loading");
    function notFound() { if (loading) loading.hidden = true; if (missing) missing.hidden = false; }
    if (!slug) { notFound(); return; }
    if (!live()) { notFound(); var m = missing && missing.querySelector("[data-org-missing-msg]"); if (m) m.textContent = "Organizer pages work on the live site, swabud.tech."; return; }
    api.publicOrg(slug).then(function (o) {
      if (!o || !o.slug) { notFound(); return; }
      if (loading) loading.hidden = true;
      document.title = o.name + " | SWABUD";
      var place = [o.city, PROV[o.province] ? PROV[o.province] + " Province" : ""].filter(Boolean).join(", ");
      var site = o.website ? '<a class="org-site" href="' + esc(o.website) + '" target="_blank" rel="noopener nofollow ugc">' + icon("external") + esc(o.website.replace(/^https:\/\/(www\.)?/, "").replace(/\/$/, "")) + "</a>" : "";
      var n = Number(o.followers || 0);
      host.innerHTML = '<section class="navy page-head org-head"><div class="navy-pattern"></div><div class="wrap"><div class="frame org-id">' + monogram(o.name, "lg") +
        '<div class="org-who"><p class="eyebrow">' + esc(KINDS[o.kind] || "Organizer") + (place ? " · " + esc(place) : "") + "</p>" +
        "<h1>" + esc(o.name) + (o.verified ? " " + badge(false) : "") + "</h1>" +
        '<p class="org-meta"><span data-org-followers="' + esc(o.id) + '" data-n="' + n + '">' + num(n) + (n === 1 ? " follower" : " followers") + "</span>" +
        (o.since ? "<span>On SWABUD since " + esc(fdate(o.since)) + "</span>" : "") + site + "</p></div>" +
        '<div class="org-actions">' + followBtn(o.id, o.name) + '<button class="btn btn-ghost-light btn-sm" type="button" data-copy="' + esc("https://swabud.tech/org/" + o.slug) + '" data-copy-done="Link copied">' + icon("share") + "Copy link</button></div>" +
        "</div></div></section>" +
        '<section class="section"><div class="wrap org-body">' +
        (o.about ? '<div class="org-about"><h2>About</h2><p>' + esc(o.about) + "</p></div>" : "") +
        '<div><div class="section-head"><div><h2>Opportunities on SWABUD</h2><p>Every listing is checked by the SWABUD team before it goes live.</p></div></div>' +
        (o.listings && o.listings.length ? '<div class="org-listings">' + listingCards(o.listings) + "</div>"
          : '<div class="empty small"><p>No listings yet. Follow ' + esc(o.name) + " to see their next one on your dashboard.</p></div>") +
        "</div>" +
        '<p class="org-foot">' + icon("shield") + "<span>" + (o.verified ? "Verified organizer: the SWABUD team confirmed who runs this account. " : "") +
        'Always apply on the official page, and never pay anyone to "reserve" a place. <a href="' + base() + 'editorial-policy.html">How we check listings</a></span></p>' +
        "</div></section>";
      paintFollows();
    }).catch(notFound);
  }

  /* ---------- profile: organizers you follow, and your organizer account ---------- */
  function profileCards() {
    var row = document.querySelector("[data-org-row]");
    if (!row || !live()) return;
    A.ready.then(function () {
      if (!A.user) return;
      row.hidden = false;
      var BY = {}; (window.SWABUD_DATA || []).forEach(function (o) { BY[o.s] = o; });
      follows(true).then(function (list) {
        var ul = row.querySelector("[data-follow-list]"), empty = row.querySelector("[data-follow-empty]");
        if (!ul) return;
        ul.innerHTML = (list || []).slice(0, 8).map(function (o) {
          var open = (o.listings || []).filter(function (s) { var x = BY[s]; return x && (!SW.phase || SW.phase({ base: x.b, opens: x.op, deadline: x.dl, start: x.st, end: x.en }).s !== "closed"); });
          return '<li><a href="' + base() + "org.html?o=" + encodeURIComponent(o.slug) + '">' + monogram(o.name, "sm") + "<span><b>" + esc(o.name) + "</b>" + (o.verified ? badge(true) : "") +
            "<small>" + (open.length ? open.length + " open now" : "Nothing open right now") + "</small></span></a></li>";
        }).join("");
        if (empty) empty.hidden = (list || []).length > 0;
      });
      Promise.all([api.myOrgs().catch(function () { return null; }), api.myInvites().catch(function () { return []; })]).then(function (r) {
        var box = row.querySelector("[data-org-mine]");
        if (!box || r[0] === null) return;
        var mine = r[0] || [], inv = r[1] || [];
        var html = inv.map(function (i) {
          return '<div class="org-invite"><span>' + icon("users") + "<span><b>" + esc(i.name) + "</b> invited you to their organizer team.</span></span>" +
            '<a class="btn btn-lime btn-sm" href="' + base() + 'organizer.html">See invite</a></div>';
        }).join("");
        if (mine.length) {
          html += '<ul class="mini-list">' + mine.map(function (o) {
            return '<li><a href="' + base() + "organizer.html#org=" + encodeURIComponent(o.id) + '">' + monogram(o.name, "sm") + "<span><b>" + esc(o.name) + "</b><small>" +
              esc({ pending: "Waiting for approval", approved: PLANS[o.plan].name + " plan", rejected: "Changes needed", suspended: "Suspended" }[o.status] || "") + "</small></span></a></li>";
          }).join("") + "</ul>" + '<a class="link-arrow" href="' + base() + 'organizer.html" style="margin-top:.8rem;font-size:.88rem">Organizer dashboard ' + icon("arrow") + "</a>";
        } else {
          html += "<p>Run events, a club or a programme? Get an organizer page, send your events to SWABUD and see how students respond.</p>" +
            '<a class="btn btn-navy btn-sm" href="' + base() + 'organizer.html" style="margin-top:.8rem">' + icon("plus") + "Create an organizer account</a>";
        }
        box.innerHTML = html;
      });
    });
  }

  SW.orgs = {
    api: api, PLANS: PLANS, KINDS: KINDS, PROV: PROV, live: live, nice: nice, esc: esc, icon: icon, fdate: fdate, daysLeft: daysLeft, num: num,
    slugify: slugify, slugProblem: slugProblem, monogram: monogram, badge: badge, paintChips: paintChips, paintFeatured: paintFeatured
  };

  /* ---------- start ---------- */
  paintChips();
  paintFeatured();
  if (PAGE === "org") orgPage();
  if (PAGE === "profile") profileCards();
})();
