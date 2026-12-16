/* SWABUD admin panel: "Members & activity" (admin.html#members and admin.html#member=<id>).
   Who signed up and when they were last active, what each member saved, applied to and added to their Passport,
   a live feed of activity across the site, page visits, and what's popular. CSV download of the member list.
   Data: the admin-only report functions in supabase/insights.sql (each checks public.is_admin() in the database).
   In preview mode the same reports are worked out from this browser's preview data. */
(function () {
  "use strict";
  var SW = window.SWABUD || {}, A = SW.auth;
  if (!A || !document.getElementById("admin-app")) return;
  var K = function () { return SW.adminKit; };
  var CAT = { hackathons: "Hackathons", ctf: "CTFs", internships: "Fellowships", scholarships: "Scholarships", events: "Events", courses: "Courses", volunteering: "Volunteering", programs: "Programs" };
  var PROV = { koshi: "Koshi", madhesh: "Madhesh", bagmati: "Bagmati", gandaki: "Gandaki", lumbini: "Lumbini", karnali: "Karnali", sudurpashchim: "Sudurpashchim" };
  var STAGE = { saved: "Saved", preparing: "Preparing", applied: "Applied", accepted: "Accepted", rejected: "Not selected" };
  var RESULT = { participated: "Took part", finalist: "Finalist", winner: "Winner", selected: "Selected", completed: "Completed", volunteered: "Volunteered", organized: "Organized" };
  var V = { search: "", sort: "recent", limit: 50, members: null, overview: null, activity: null, popular: null, actLimit: 30, error: "", loading: false, loadedAt: 0 };

  function esc(s) { return K().esc(s); }
  function icon(n) { return K().icon(n); }
  function num(n) { return Number(n || 0).toLocaleString("en-IN"); }
  function lsGet(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }
  function obj(k, d) { try { return JSON.parse(lsGet(k)) || d; } catch (e) { return d; } }
  function ago(iso) { return iso ? K().when(iso) : "never"; }
  function pageName(p) {
    p = String(p || "/").replace(/^\//, "");
    if (!p || p === "index.html") return "Home";
    var m = /^opportunities\/(.+)\.html$/.exec(p) || /^listing\.html\?id=(.+)$/.exec(p);
    if (m) return K().title(m[1]);
    var names = { "opportunities.html": "All opportunities", "profile.html": "My dashboard", "passport.html": "Passport", "tools.html": "Student tools", "demand.html": "Nepal map", "quote.html": "Quote checker", "check.html": "Is it real?", "poster.html": "Poster maker", "calendar.html": "Calendar", "learn.html": "Learn", "career.html": "Career", "about.html": "About", "login.html": "Log in", "signup.html": "Sign up", "submit.html": "Submit", "listing.html": "Listing (new)", "sources.html": "Sources", "contact.html": "Contact", "join.html": "Join", "organizers.html": "Organizers", "organizer.html": "Organizer dashboard", "org.html": "Organizer page" };
    return names[p] || p;
  }

  /* ---------------------------------------------------------------- data: Supabase reports */
  function SupaReports() {
    function rpc(fn, args) {
      return A.backend().then(function (b) { return b.client(); }).then(function (c) { return c.rpc(fn, args || {}); })
        .then(function (r) { if (r.error) throw r.error; return r.data; });
    }
    return {
      overview: function () { return rpc("admin_overview"); },
      members: function (q, limit, offset, sort) { return rpc("admin_members", { p_search: q || "", p_limit: limit, p_offset: offset || 0, p_sort: sort || "recent" }); },
      member: function (id) { return rpc("admin_member", { p_id: id }); },
      activity: function (n) { return rpc("admin_activity", { p_limit: n }); },
      popular: function () { return rpc("admin_popular"); }
    };
  }

  /* ---------------------------------------------------------------- data: preview mode (this browser) */
  function DemoReports() {
    function users() {
      var all = obj("swabud-demo-users", {});
      return Object.keys(all).map(function (k) { return all[k]; });
    }
    function dataOf(id) { return obj("swabud-demo-data-" + id, { saved: {}, submissions: [] }); }
    function within(iso, days) { return iso && Date.parse(iso) > Date.now() - days * 864e5; }
    var passports = function () { return obj("swabud-demo-passports", {}); };
    var entries = function () { return obj("swabud-demo-pentries", []); };
    var teams = function () { return obj("swabud-demo-teams", []); };
    var demand = function () { return obj("swabud-demo-demand", []); };
    var scans = function () { return obj("swabud-demo-scans", []); };
    var views = function () { return obj("swabud-demo-views", []); };
    function savedRows(u) { var d = dataOf(u.id).saved || {}; return Object.keys(d).map(function (s) { return Object.assign({ slug: s }, d[s]); }); }
    function row(u) {
      var sv = savedRows(u), pp = passports()[u.id], p = u.profile || {};
      var mv = views().filter(function (v) { return v.user_id === u.id; });
      return {
        id: u.id, email: u.email, created_at: u.createdAt, last_sign_in_at: mv.length ? mv[mv.length - 1].created_at : u.createdAt, provider: u.provider || "email",
        name: p.full_name || u.name || "", college: p.college || "", city: p.city || "", programme: p.programme || "", interests: p.interests || [], alerts: !!p.alerts,
        saved: sv.length, applied: sv.filter(function (r) { return /applied|accepted|rejected/.test(r.status); }).length, accepted: sv.filter(function (r) { return r.status === "accepted"; }).length,
        submissions: (dataOf(u.id).submissions || []).length, handle: pp ? pp.handle : null, is_public: pp ? !!pp.is_public : null,
        entries: entries().filter(function (e) { return e.user_id === u.id; }).length, team_posts: teams().filter(function (t) { return t.user_id === u.id; }).length,
        views_30d: mv.filter(function (v) { return within(v.created_at, 30); }).length, last_seen: mv.length ? mv[mv.length - 1].created_at : null
      };
    }
    function count(list, key) {
      var m = {}; list.forEach(function (x) { var k = typeof key === "function" ? key(x) : x[key]; if (k) m[k] = (m[k] || 0) + 1; });
      return Object.keys(m).map(function (k) { return { k: k, n: m[k] }; }).sort(function (a, b) { return b.n - a.n; });
    }
    function day(iso) { return new Date(Date.parse(iso) + 345 * 60000).toISOString().slice(0, 10); }
    return {
      overview: function () {
        var us = users(), rows = us.map(row), v = views(), en = entries(), pps = passports();
        var days = [];
        for (var i = 29; i >= 0; i--) {
          var d = new Date(Date.now() + 345 * 60000 - i * 864e5).toISOString().slice(0, 10);
          var dv = v.filter(function (x) { return day(x.created_at) === d; });
          days.push({ d: d, signups: us.filter(function (u) { return u.createdAt && day(u.createdAt) === d; }).length, views: dv.length, visitors: count(dv, "visitor").length });
        }
        var sum = function (k) { return rows.reduce(function (a, r) { return a + (r[k] || 0); }, 0); };
        return Promise.resolve({
          members: us.length, members_new_7d: us.filter(function (u) { return within(u.createdAt, 7); }).length, members_new_30d: us.filter(function (u) { return within(u.createdAt, 30); }).length,
          active_7d: rows.filter(function (r) { return within(r.last_sign_in_at, 7); }).length, active_30d: rows.filter(function (r) { return within(r.last_sign_in_at, 30); }).length,
          weekly_email: rows.filter(function (r) { return r.alerts; }).length, saved: sum("saved"), applied: sum("applied"), accepted: sum("accepted"),
          submissions_pending: us.reduce(function (a, u) { return a + (dataOf(u.id).submissions || []).filter(function (s) { return s.status === "pending"; }).length; }, 0),
          passports: Object.keys(pps).length, passports_public: Object.keys(pps).filter(function (k) { return pps[k].is_public; }).length,
          entries: en.length, proofs_pending: en.filter(function (e) { return e.status === "pending"; }).length, verified: en.filter(function (e) { return e.status === "verified"; }).length,
          team_posts: teams().length, demand_30d: demand().filter(function (x) { return within(x.created_at, 30); }).length, scans_30d: scans().filter(function (x) { return within(x.created_at, 30); }).length,
          views_7d: v.filter(function (x) { return within(x.created_at, 7); }).length, visitors_7d: count(v.filter(function (x) { return within(x.created_at, 7); }), "visitor").length,
          views_30d: v.filter(function (x) { return within(x.created_at, 30); }).length, visitors_30d: count(v.filter(function (x) { return within(x.created_at, 30); }), "visitor").length,
          days: days
        });
      },
      members: function (q, limit, offset, sort) {
        q = String(q || "").toLowerCase();
        var rows = users().map(row).filter(function (r) { return !q || [r.email, r.name, r.college, r.city, r.handle].join(" ").toLowerCase().indexOf(q) !== -1; });
        var eng = function (r) { return r.saved + r.applied * 3 + r.entries * 3 + r.team_posts * 2; };
        rows.sort(function (a, b) {
          if (sort === "active") return String(b.last_seen || b.last_sign_in_at || "").localeCompare(String(a.last_seen || a.last_sign_in_at || ""));
          if (sort === "engaged") return eng(b) - eng(a);
          if (sort === "name") return a.name.localeCompare(b.name);
          return String(b.created_at).localeCompare(String(a.created_at));
        });
        return Promise.resolve({ total: rows.length, rows: rows.slice(offset || 0, (offset || 0) + limit) });
      },
      member: function (id) {
        var u = users().filter(function (x) { return x.id === id; })[0];
        if (!u) return Promise.resolve({});
        var d = dataOf(id), mv = views().filter(function (v) { return v.user_id === id; });
        return Promise.resolve({
          account: { id: u.id, email: u.email, created_at: u.createdAt, last_sign_in_at: row(u).last_sign_in_at, confirmed: !!u.confirmed, provider: u.provider || "email" },
          profile: Object.assign({ full_name: u.name }, u.profile || {}),
          saved: savedRows(u).map(function (r) { return { slug: r.slug, status: r.status, note: r.note, created_at: r.updated_at, updated_at: r.updated_at }; }),
          submissions: d.submissions || [], passport: passports()[id] || null,
          entries: entries().filter(function (e) { return e.user_id === id; }), team_posts: teams().filter(function (t) { return t.user_id === id; }),
          demand: demand().filter(function (x) { return x.user_id === id; }),
          pages: count(mv, "path").slice(0, 15).map(function (x) { return { path: x.k, n: x.n }; }),
          recent_views: mv.slice(-25).reverse().map(function (v) { return { path: v.path, device: v.device, at: v.created_at }; })
        });
      },
      activity: function (n) {
        var ev = [], us = users(), name = {};
        us.forEach(function (u) {
          name[u.id] = (u.profile && u.profile.full_name) || u.name || u.email.split("@")[0];
          ev.push({ at: u.createdAt, kind: "signup", user_id: u.id, detail: u.provider || "email" });
          savedRows(u).forEach(function (r) { ev.push({ at: r.updated_at, kind: r.status && r.status !== "saved" ? "stage" : "saved", user_id: u.id, detail: r.status === "saved" ? "" : r.status, slug: r.slug }); });
          (dataOf(u.id).submissions || []).forEach(function (s) { ev.push({ at: s.created_at, kind: "submission", user_id: u.id, detail: s.title }); });
        });
        var pps = passports();
        Object.keys(pps).forEach(function (k) { ev.push({ at: pps[k].created_at, kind: "passport", user_id: k, detail: pps[k].handle }); });
        entries().forEach(function (e) {
          ev.push({ at: e.created_at, kind: e.proof_url ? "proof" : "entry", user_id: e.user_id, detail: e.title, slug: e.slug });
          if (e.reviewed_at) ev.push({ at: e.reviewed_at, kind: "reviewed", user_id: e.user_id, detail: e.status + ": " + e.title, slug: e.slug });
        });
        teams().forEach(function (t) { ev.push({ at: t.created_at, kind: "team_post", user_id: t.user_id, detail: t.kind, slug: t.slug }); });
        demand().forEach(function (x) { ev.push({ at: x.created_at, kind: "demand", user_id: x.user_id || null, detail: x.province + " · " + x.category + (x.wants ? " · " + x.wants : "") }); });
        return Promise.resolve(ev.filter(function (e) { return e.at; }).map(function (e) { e.name = e.user_id ? name[e.user_id] : null; e.slug = e.slug || ""; return e; })
          .sort(function (a, b) { return String(b.at).localeCompare(String(a.at)); }).slice(0, n));
      },
      popular: function () {
        var v30 = views().filter(function (x) { return within(x.created_at, 30); }), all = [];
        users().forEach(function (u) { savedRows(u).forEach(function (r) { all.push(r); }); });
        var profiles = users().map(function (u) { return u.profile || {}; });
        var ints = []; profiles.forEach(function (p) { (p.interests || []).forEach(function (i) { ints.push({ i: i }); }); });
        return Promise.resolve({
          saved: count(all, "slug").slice(0, 15).map(function (x) { return { slug: x.k, n: x.n, applied: all.filter(function (r) { return r.slug === x.k && /applied|accepted/.test(r.status); }).length }; }),
          pages: count(v30, "path").slice(0, 20).map(function (x) { return { path: x.k, n: x.n, visitors: count(v30.filter(function (v) { return v.path === x.k; }), "visitor").length }; }),
          referrers: count(v30, function (v) { return v.ref_host || "(direct or app)"; }).slice(0, 12).map(function (x) { return { host: x.k, n: x.n }; }),
          devices: count(v30, "device").map(function (x) { return { device: x.k, n: x.n }; }),
          colleges: count(profiles, "college").slice(0, 12).map(function (x) { return { college: x.k, n: x.n }; }),
          cities: count(profiles, function (p) { return p.city ? p.city.trim().replace(/\b\w/g, function (c) { return c.toUpperCase(); }) : ""; }).slice(0, 12).map(function (x) { return { city: x.k, n: x.n }; }),
          interests: count(ints, "i").map(function (x) { return { interest: x.k, n: x.n }; }),
          demand: count(demand(), function (x) { return x.province + "|" + x.category; }).slice(0, 12).map(function (x) { var p = x.k.split("|"); return { province: p[0], category: p[1], n: x.n }; }),
          posters: count(scans(), "src").slice(0, 12).map(function (x) { return { src: x.k, n: x.n }; })
        });
      }
    };
  }
  var R = null;
  function reports() { if (!R) R = A.mode === "demo" ? DemoReports() : SupaReports(); return R; }

  /* ---------------------------------------------------------------- loading */
  function setupMessage(e) {
    if (K().isSetupError(e)) return "Members & activity isn't switched on yet. Run <code>supabase/insights.sql</code> in the Supabase SQL Editor (after <code>run-all-new.sql</code>), then click Refresh.";
    if (/Only SWABUD admins|42501|permission denied/i.test((e && (e.message || e.code)) || "")) return "Your account isn't on the admin list (public.admins), so the database won't show member data.";
    return "Couldn't load: " + esc(K().errText(e));
  }
  function loadAll() {
    V.loading = true; V.error = "";
    var rp = reports();
    return Promise.all([rp.overview(), rp.members(V.search, V.limit, 0, V.sort), rp.activity(120), rp.popular()]).then(function (r) {
      V.overview = r[0] || {}; V.members = r[1] || { total: 0, rows: [] }; V.activity = r[2] || []; V.popular = r[3] || {}; V.loadedAt = Date.now();
    }).catch(function (e) { V.error = setupMessage(e); }).then(function () { V.loading = false; });
  }
  function reloadMembers() {
    return reports().members(V.search, V.limit, 0, V.sort).then(function (m) { V.members = m || { total: 0, rows: [] }; }).catch(function (e) { V.error = setupMessage(e); });
  }

  /* ---------------------------------------------------------------- pieces */
  function stat(n, label, sub, hot) {
    return '<div class="adm-stat' + (hot ? " ins-hot" : "") + '"><b>' + num(n) + "</b><span>" + esc(label) + "</span>" + (sub ? '<small class="ins-sub">' + sub + "</small>" : "") + "</div>";
  }
  function bars(days, key, label) {
    var max = Math.max.apply(null, days.map(function (d) { return d[key] || 0; }).concat([1]));
    var total = days.reduce(function (a, d) { return a + (d[key] || 0); }, 0);
    var w = 100 / days.length;
    var rects = days.map(function (d, i) {
      var h = Math.round(((d[key] || 0) / max) * 100);
      return '<rect x="' + (i * w + w * 0.15).toFixed(2) + '" y="' + (100 - h) + '" width="' + (w * 0.7).toFixed(2) + '" height="' + Math.max(h, d[key] ? 2 : 0) + '" rx="0.6"><title>' + esc(K().fdate(d.d)) + ": " + num(d[key]) + "</title></rect>";
    }).join("");
    var first = days[0] ? K().fdate(days[0].d, false) : "", last = days.length ? K().fdate(days[days.length - 1].d, false) : "";
    return '<div class="ins-chart"><div class="ins-chart-head"><strong>' + esc(label) + "</strong><span>" + (key === "visitors" ? "" : num(total) + " in 30 days · ") + "busiest day " + num(total ? max : 0) + "</span></div>" +
      '<svg viewBox="0 0 100 100" preserveAspectRatio="none" role="img" aria-label="' + esc(label) + ' per day, last 30 days">' + rects + "</svg>" +
      '<div class="ins-axis"><span>' + esc(first) + "</span><span>today</span></div></div>";
  }
  function ranked(title, list, labelFn, valueFn, sub) {
    var max = Math.max.apply(null, (list || []).map(valueFn).concat([1]));
    var body = (list || []).length ? '<ol class="ins-rank">' + list.map(function (x) {
      var v = valueFn(x);
      return '<li><span class="ins-rank-label">' + labelFn(x) + '</span><span class="ins-rank-n">' + num(v) + '</span><i style="width:' + Math.round(v / max * 100) + '%"></i></li>';
    }).join("") + "</ol>" : '<p class="ins-none">Nothing yet.</p>';
    return '<section class="ins-card"><h3>' + esc(title) + "</h3>" + (sub ? '<p class="ins-note">' + esc(sub) + "</p>" : "") + body + "</section>";
  }
  var KIND = {
    signup: ["user", function (e) { return "joined SWABUD" + (e.detail === "google" ? " with Google" : " with email"); }],
    saved: ["bookmark", function (e) { return "saved " + lst(e.slug); }],
    stage: ["list", function (e) { return "moved " + lst(e.slug) + " to <b>" + esc(STAGE[e.detail] || e.detail) + "</b>"; }],
    submission: ["send", function (e) { return "submitted an opportunity: " + esc(e.detail); }],
    passport: ["trophy", function (e) { return "created a Passport (@" + esc(e.detail) + ")"; }],
    entry: ["plus", function (e) { return "added to their Passport: " + esc(e.detail); }],
    proof: ["check", function (e) { return "sent proof for: " + esc(e.detail); }],
    reviewed: ["shield", function (e) { return "proof reviewed: " + esc(e.detail); }],
    team_post: ["users", function (e) { return (e.detail === "need_members" ? "is looking for teammates for " : "is looking for a team for ") + lst(e.slug); }],
    demand: ["pin", function (e) { var p = String(e.detail).split(" · "); return "asked for more " + esc(CAT[p[1]] || p[1]) + " in " + esc(PROV[p[0]] || p[0]) + (p[2] ? ': "' + esc(p.slice(2).join(" · ")) + '"' : ""); }],
    scans: ["list", function (e) { return "poster QR scans from " + esc(e.detail); }]
  };
  function lst(slug) { return slug ? '<a href="' + esc(K().listingURL(slug)) + '" target="_blank" rel="noopener">' + esc(K().title(slug)) + "</a>" : "a listing"; }
  function who(e) {
    if (!e.user_id) return '<span class="ins-anon">' + (e.kind === "scans" ? "Visitors" : "A visitor") + "</span>";
    return '<a href="#member=' + esc(e.user_id) + '" class="ins-who">' + esc(e.name || "A member") + "</a>";
  }
  function feed(list) {
    if (!list.length) return '<p class="ins-none">No activity yet. It appears here as soon as students sign up, save listings or use the tools.</p>';
    return '<ol class="ins-feed">' + list.map(function (e) {
      var k = KIND[e.kind] || ["spark", function () { return esc(e.kind); }];
      return '<li><span class="ins-feed-ic">' + icon(k[0]) + '</span><span class="ins-feed-text">' + who(e) + " " + k[1](e) + '</span><time datetime="' + esc(e.at) + '" title="' + esc(K().stamp(e.at)) + '">' + esc(ago(e.at)) + "</time></li>";
    }).join("") + "</ol>";
  }
  function memberRows(rows) {
    if (!rows.length) return '<div class="adm-empty">' + (V.search ? "No member matches “" + esc(V.search) + "”." : "No members yet.") + "</div>";
    return rows.map(function (m) {
      var last = m.last_seen && (!m.last_sign_in_at || m.last_seen > m.last_sign_in_at) ? m.last_seen : m.last_sign_in_at;
      return '<a class="ins-mrow" href="#member=' + esc(m.id) + '">' +
        '<span class="ins-m-who"><span class="ins-av">' + esc((m.name || m.email || "?").trim().charAt(0).toUpperCase()) + "</span><span><b>" + esc(m.name || "(no name)") + "</b><small>" + esc(m.email || "") + (m.provider === "google" ? " · Google" : "") + "</small></span></span>" +
        '<span class="ins-m-where">' + esc([m.college, m.city].filter(Boolean).join(" · ") || "—") + "</span>" +
        '<span class="ins-m-date" data-l="Joined " title="' + esc(K().stamp(m.created_at)) + '">' + esc(K().fdate(String(m.created_at || "").slice(0, 10))) + "</span>" +
        '<span class="ins-m-date" data-l="Active " title="' + esc(K().stamp(last)) + '">' + esc(ago(last)) + "</span>" +
        '<span class="ins-m-nums"><span title="Saved">' + icon("bookmark") + num(m.saved) + '</span><span title="Applied">' + icon("send") + num(m.applied) + '</span><span title="Passport entries">' + icon("trophy") + num(m.entries) + "</span>" +
        (m.team_posts ? '<span title="Team posts">' + icon("users") + num(m.team_posts) + "</span>" : "") + "</span>" +
        '<span class="ins-m-tags">' + (m.handle ? '<span class="adm-badge' + (m.is_public ? " b-new" : "") + '">Passport</span>' : "") + (m.alerts ? '<span class="adm-badge">Weekly email</span>' : "") + "</span></a>";
    }).join("");
  }

  /* ---------------------------------------------------------------- main view */
  function view() {
    var o = V.overview || {}, p = V.popular || {}, m = V.members || { total: 0, rows: [] };
    if (V.error) {
      K().shell("members", '<div class="adm-warn">' + V.error + '</div><p style="margin-top:1rem"><button class="btn btn-ghost btn-sm" type="button" data-ins-refresh>' + icon("clock") + "Refresh</button></p>");
      return;
    }
    var stats = '<div class="adm-stats ins-stats">' +
      stat(o.members, "members", "+" + num(o.members_new_7d) + " this week · +" + num(o.members_new_30d) + " in 30 days") +
      stat(o.active_7d, "active this week", num(o.active_30d) + " in the last 30 days") +
      stat(o.visitors_7d, "visitors this week", num(o.views_7d) + " page views · " + num(o.visitors_30d) + " visitors in 30 days") +
      stat(o.saved, "listings saved", num(o.applied) + " applied · " + num(o.accepted) + " accepted") +
      stat(o.passports, "Passports", num(o.passports_public) + " public · " + num(o.entries) + " achievements · " + num(o.verified) + " verified") +
      stat(o.proofs_pending, "proofs to check", '<a href="#proofs">Open Passport proofs</a>', o.proofs_pending > 0) +
      stat(o.submissions_pending, "submissions to review", '<a href="#subs">Open submissions</a>', o.submissions_pending > 0) +
      stat(o.team_posts, "team finder posts", num(o.demand_30d) + " map requests · " + num(o.scans_30d) + " poster scans (30 days)") +
      stat(o.weekly_email, "want the weekly email", "members who ticked weekly alerts") + "</div>";
    var charts = '<div class="ins-charts">' + bars(o.days || [], "visitors", "Visitors per day") + bars(o.days || [], "signups", "New members per day") + "</div>";
    var act = (V.activity || []).slice(0, V.actLimit);
    var activity = '<section class="ins-card ins-activity"><div class="ins-card-head"><h3>Latest activity</h3><span class="ins-note">Newest first, across every feature</span></div>' + feed(act) +
      ((V.activity || []).length > V.actLimit ? '<button class="adm-btn" type="button" data-ins-more-act>Show more</button>' : "") + "</section>";
    var popTop = ranked("Most visited pages (30 days)", p.pages, function (x) { return esc(pageName(x.path)) + ' <small class="ins-path">' + esc(x.path) + "</small>"; }, function (x) { return x.n; }, "Page views. Logged-in and logged-out visitors.") +
      ranked("Most saved listings", p.saved, function (x) { return lst(x.slug) + (x.applied ? ' <small class="ins-path">' + num(x.applied) + " applied</small>" : ""); }, function (x) { return x.n; });
    var pop = '<div class="ins-pop">' +
      ranked("Where visitors come from (30 days)", p.referrers, function (x) { return esc(x.host); }, function (x) { return x.n; }) +
      ranked("Devices (30 days)", p.devices, function (x) { return esc(x.device.charAt(0).toUpperCase() + x.device.slice(1)); }, function (x) { return x.n; }) +
      ranked("Members' colleges", p.colleges, function (x) { return esc(x.college); }, function (x) { return x.n; }) +
      ranked("Members' cities", p.cities, function (x) { return esc(x.city); }, function (x) { return x.n; }) +
      ranked("Interests members picked", p.interests, function (x) { return esc(CAT[x.interest] || x.interest); }, function (x) { return x.n; }) +
      ranked("Most wanted on the Nepal map (6 months)", p.demand, function (x) { return esc((CAT[x.category] || x.category) + " in " + (PROV[x.province] || x.province)); }, function (x) { return x.n; }) +
      ranked("Poster QR scans by college (30 days)", p.posters, function (x) { return esc(x.src); }, function (x) { return x.n; }) +
      "</div>";
    var members = '<section class="ins-card ins-members" id="ins-members"><div class="ins-card-head"><h3>Members <span class="adm-count">' + num(m.total) + "</span></h3>" +
      '<div class="ins-tools"><input class="input input-sm" type="search" placeholder="Search name, email, college, city or Passport" value="' + esc(V.search) + '" data-ins-search aria-label="Search members">' +
      '<select class="input input-sm" data-ins-sort aria-label="Sort members">' + [["recent", "Newest first"], ["active", "Recently active"], ["engaged", "Most engaged"], ["name", "Name A to Z"]].map(function (s) { return '<option value="' + s[0] + '"' + (V.sort === s[0] ? " selected" : "") + ">" + s[1] + "</option>"; }).join("") + "</select>" +
      '<button class="adm-btn" type="button" data-ins-csv>' + icon("download") + "Download CSV</button></div></div>" +
      '<div class="ins-mhead"><span>Member</span><span>College · city</span><span>Joined</span><span>Last active</span><span>Activity</span><span></span></div>' +
      '<div class="ins-mlist" data-ins-mlist>' + memberRows(m.rows || []) + "</div>" +
      ((m.rows || []).length < m.total ? '<div class="ins-more"><button class="adm-btn" type="button" data-ins-more>Show more (' + num(m.total - m.rows.length) + " more)</button></div>" : "") + "</section>";
    K().shell("members",
      '<div class="ins-top"><p class="ins-lead">Who uses SWABUD and what they do. Visits are counted without IP addresses or locations; browsers with "Do Not Track" are skipped. Times are Nepal time.</p>' +
      '<div class="ins-top-r"><span class="ins-note">Updated ' + esc(ago(new Date(V.loadedAt).toISOString())) + '</span><button class="btn btn-ghost btn-sm" type="button" data-ins-refresh>' + icon("clock") + "Refresh</button></div></div>" +
      stats + charts + '<div class="ins-two">' + activity + '<div class="ins-side">' + popTop + "</div></div>" + pop + members);
  }

  /* ---------------------------------------------------------------- one member */
  function memberView(id) {
    K().shell("members", '<p class="admin-loading">Loading member...</p>');
    reports().member(id).then(function (d) {
      d = d || {};
      var a = d.account || {}, p = d.profile || {}, pp = d.passport;
      if (!a.id) { K().shell("members", '<p><a href="#members">' + icon("arrow") + " Back to members</a></p><div class=\"adm-empty\">This member wasn't found. Their account may have been deleted.</div>"); return; }
      var dl = function (k, v) { return v ? "<div><dt>" + k + "</dt><dd>" + v + "</dd></div>" : ""; };
      var list = function (title, items, fn, empty) { return '<section class="ins-card"><h3>' + esc(title) + ' <span class="adm-count">' + items.length + "</span></h3>" + (items.length ? '<ul class="ins-list">' + items.map(fn).join("") + "</ul>" : '<p class="ins-none">' + esc(empty) + "</p>") + "</section>"; };
      var name = p.full_name || a.email;
      var head = '<p style="margin-bottom:1rem"><a class="ins-back" href="#members">← All members</a></p>' +
        '<section class="adm-sub ins-person"><header><div style="display:flex;gap:.9rem;align-items:center"><span class="ins-av ins-av-lg">' + esc(String(name || "?").charAt(0).toUpperCase()) + "</span><div><h3>" + esc(name) + '</h3><p style="color:var(--muted);font-size:.9rem">' + esc(a.email) + " · " + (a.provider === "google" ? "Google account" : "Email account") + (a.confirmed ? "" : " · email not confirmed") + "</p></div></div>" +
        (pp ? '<span class="adm-badge' + (pp.is_public ? " b-new" : "") + '">Passport ' + (pp.is_public ? "public" : "private") + "</span>" : "") + "</header><dl>" +
        dl("Joined", esc(K().stamp(a.created_at))) + dl("Last login", esc(a.last_sign_in_at ? K().stamp(a.last_sign_in_at) : "never")) +
        dl("College", esc(p.college)) + dl("Programme", esc(p.programme)) + dl("City", esc(p.city)) + dl("Shows first", esc({ nepal: "In Nepal", online: "Online", abroad: "Abroad" }[p.region] || "")) +
        dl("Interests", esc((p.interests || []).map(function (i) { return CAT[i] || i; }).join(", "))) + dl("Weekly email", p.alerts ? "Yes" : "No") +
        dl("Learning steps done", p.learn_steps ? esc(p.learn_steps) : "") +
        (pp ? dl("Passport", pp.is_public ? '<a href="' + esc(K().base + "passport.html?u=" + encodeURIComponent(pp.handle)) + '" target="_blank" rel="noopener">@' + esc(pp.handle) + "</a>" : "@" + esc(pp.handle) + " (private)") : "") +
        "</dl></section>";
      var grid = '<div class="ins-detail">' +
        list("Saved and tracker", d.saved || [], function (s) { return "<li><span>" + lst(s.slug) + (s.note ? '<small class="ins-path">' + esc(s.note) + "</small>" : "") + '</span><span class="adm-badge' + (s.status === "accepted" ? " b-new" : "") + '">' + esc(STAGE[s.status] || s.status) + "</span><time>" + esc(ago(s.updated_at)) + "</time></li>"; }, "Nothing saved yet.") +
        list("Passport achievements", d.entries || [], function (e) { return "<li><span>" + esc(e.title) + ' <small class="ins-path">' + esc((RESULT[e.result] || e.result) + " · " + K().fdate(e.happened_on)) + "</small></span><span class=\"adm-badge" + (e.status === "verified" ? " b-new" : e.status === "pending" ? " b-draft" : "") + '">' + esc({ self: "Self-added", pending: "Proof to check", verified: "Verified", rejected: "Not verified" }[e.status] || e.status) + "</span><time>" + esc(ago(e.created_at)) + "</time></li>"; }, "No achievements yet.") +
        list("Pages visited most (90 days)", d.pages || [], function (x) { return "<li><span>" + esc(pageName(x.path)) + ' <small class="ins-path">' + esc(x.path) + "</small></span><span class=\"ins-rank-n\">" + num(x.n) + "</span><time>" + esc(x.last ? ago(x.last) : "") + "</time></li>"; }, "No visits recorded while logged in.") +
        list("Latest page visits", d.recent_views || [], function (x) { return "<li><span>" + esc(pageName(x.path)) + "</span><span class=\"ins-path\">" + esc(x.device) + "</span><time>" + esc(ago(x.at)) + "</time></li>"; }, "No visits recorded while logged in.") +
        list("Submissions", d.submissions || [], function (s) { return "<li><span>" + esc(s.title) + '</span><span class="adm-badge">' + esc(s.status) + "</span><time>" + esc(ago(s.created_at)) + "</time></li>"; }, "No submissions.") +
        list("Team finder posts", d.team_posts || [], function (t) { return "<li><span>" + lst(t.slug) + ' <small class="ins-path">' + esc((t.kind === "need_members" ? "Looking for teammates" : "Looking for a team") + " · " + t.skills) + "</small></span><time>" + esc(ago(t.created_at)) + "</time></li>"; }, "No team posts.") +
        list("Nepal map requests", d.demand || [], function (x) { return "<li><span>" + esc((CAT[x.category] || x.category) + " in " + (PROV[x.province] || x.province)) + (x.wants ? ' <small class="ins-path">' + esc(x.wants) + "</small>" : "") + "</span><time>" + esc(ago(x.created_at)) + "</time></li>"; }, "No map requests while logged in.") +
        "</div>";
      K().shell("members", head + grid);
      window.scrollTo(0, 0);
    }).catch(function (e) { K().shell("members", '<p><a href="#members">← All members</a></p><div class="adm-warn" style="margin-top:1rem">' + setupMessage(e) + "</div>"); });
  }

  /* ---------------------------------------------------------------- CSV */
  function csv() {
    var all = [], step = 500;
    function page(off) {
      return reports().members(V.search, step, off, V.sort).then(function (r) {
        all = all.concat(r.rows || []);
        return all.length < (r.total || 0) && (r.rows || []).length ? page(off + step) : all;
      });
    }
    K().toast("Preparing the CSV...");
    page(0).then(function (rows) {
      var cols = [["name", "Name"], ["email", "Email"], ["provider", "Login"], ["college", "College"], ["programme", "Programme"], ["city", "City"], ["interests", "Interests"], ["alerts", "Weekly email"],
        ["created_at", "Joined"], ["last_sign_in_at", "Last login"], ["last_seen", "Last page visit"], ["saved", "Saved"], ["applied", "Applied"], ["accepted", "Accepted"], ["submissions", "Submissions"],
        ["handle", "Passport"], ["is_public", "Passport public"], ["entries", "Passport entries"], ["team_posts", "Team posts"], ["views_30d", "Page views (30 days)"]];
      var cell = function (v) { if (Array.isArray(v)) v = v.join("; "); if (v === null || v === undefined) v = ""; v = String(v); if (/^[=+\-@]/.test(v)) v = "'" + v; return /[",\n]/.test(v) ? '"' + v.replace(/"/g, '""') + '"' : v; };
      var text = "﻿" + cols.map(function (c) { return c[1]; }).join(",") + "\n" + rows.map(function (r) { return cols.map(function (c) { return cell(r[c[0]]); }).join(","); }).join("\n");
      var a = document.createElement("a");
      a.href = URL.createObjectURL(new Blob([text], { type: "text/csv;charset=utf-8" }));
      a.download = "swabud-members-" + new Date().toISOString().slice(0, 10) + ".csv";
      document.body.appendChild(a); a.click(); a.remove();
      setTimeout(function () { URL.revokeObjectURL(a.href); }, 4000);
      K().toast(rows.length + " members exported");
    }).catch(function (e) { K().toast(K().errText(e)); });
  }

  /* ---------------------------------------------------------------- events */
  var app = document.getElementById("admin-app"), searchTimer = null;
  function redrawMembers() {
    var box = app.querySelector("[data-ins-mlist]");
    if (!box) { view(); return; }
    var m = V.members || { total: 0, rows: [] };
    box.innerHTML = memberRows(m.rows || []);
    app.querySelector(".ins-members .adm-count").textContent = num(m.total);
    var more = app.querySelector(".ins-more");
    if (more) more.remove();
    if ((m.rows || []).length < m.total) box.insertAdjacentHTML("afterend", '<div class="ins-more"><button class="adm-btn" type="button" data-ins-more>Show more (' + num(m.total - m.rows.length) + " more)</button></div>");
  }
  app.addEventListener("click", function (e) {
    var b = e.target.closest("[data-ins-refresh],[data-ins-more],[data-ins-more-act],[data-ins-csv]");
    if (!b) return;
    if (b.hasAttribute("data-ins-refresh")) { b.disabled = true; loadAll().then(view); return; }
    if (b.hasAttribute("data-ins-more")) { V.limit += 50; b.disabled = true; reloadMembers().then(redrawMembers); return; }
    if (b.hasAttribute("data-ins-more-act")) { V.actLimit += 40; view(); return; }
    if (b.hasAttribute("data-ins-csv")) csv();
  });
  app.addEventListener("input", function (e) {
    if (!e.target.matches("[data-ins-search]")) return;
    clearTimeout(searchTimer);
    searchTimer = setTimeout(function () { V.search = e.target.value.trim(); V.limit = 50; reloadMembers().then(redrawMembers); }, 300);
  });
  app.addEventListener("change", function (e) {
    if (!e.target.matches("[data-ins-sort]")) return;
    V.sort = e.target.value; V.limit = 50; reloadMembers().then(redrawMembers);
  });

  SW.adminViews = SW.adminViews || {};
  SW.adminViews.members = function () {
    if (V.overview && Date.now() - V.loadedAt < 60000) { view(); return; }
    K().shell("members", '<p class="admin-loading">Loading members and activity...</p>');
    loadAll().then(view);
  };
  SW.adminViews.member = function (id) { memberView(decodeURIComponent(id)); };
})();
