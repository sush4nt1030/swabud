/* SWABUD team finder: on hackathon and CTF listings, students post "I need a team" or "We need members".
   Markup: <section class="tf-box" data-team-box data-slug="..." data-title="..."> (built by _source/build.py).
   Posts are stored in Supabase (supabase/teams.sql), readable only by signed-in students, one post per student per listing.
   In preview mode (no Supabase) posts are kept in this browser, so the flow can be tried locally. */
(function () {
  "use strict";
  var SW = window.SWABUD = window.SWABUD || {};
  var box = document.querySelector("[data-team-box]");
  if (!box || !SW.auth) return;
  var slug = box.getAttribute("data-slug");
  var out = box.querySelector("[data-team-out]");
  var KIND = { need_team: "Looking for a team", need_members: "Team looking for members" };

  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function toast(m) { if (SW.toast) SW.toast(m); }
  function ago(iso) {
    var d = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 86400000));
    return d === 0 ? "today" : d === 1 ? "yesterday" : d + " days ago";
  }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }

  function loggedOut() {
    var next = location.pathname.replace(/^.*\/(opportunities\/[a-z0-9-]+\.html)$/i, "$1");
    out.innerHTML = '<p class="tf-lead">Sign in to see who is looking for a team and to post your own. It is free.</p>' +
      '<div class="tf-actions"><a class="btn btn-lime btn-sm" href="../login.html" data-set-next="' + esc(next) + '">' + icon("user") + "Sign in to find a team</a>" +
      '<a class="btn btn-ghost btn-sm" href="../signup.html" data-set-next="' + esc(next) + '">Create a free account</a></div>';
  }
  function notReady() {
    out.innerHTML = '<p class="tf-lead">The team finder for this listing opens soon. Check back in a little while.</p>';
  }

  function render(b, me, rows) {
    var mine = rows.filter(function (r) { return r.user_id === me; })[0];
    var list = rows.length ? rows.map(function (r) {
      var own = r.user_id === me;
      return '<li class="tf-post' + (own ? " tf-own" : "") + '">' +
        '<div class="tf-top"><strong>' + esc(r.name) + '</strong><span class="tf-kind" data-kind="' + esc(r.kind) + '">' + esc(KIND[r.kind] || "") + "</span></div>" +
        '<p class="tf-skills">' + esc(r.skills) + (r.city ? ' <span class="tf-city">· ' + esc(r.city) + "</span>" : "") + "</p>" +
        (r.note ? '<p class="tf-note">' + esc(r.note) + "</p>" : "") +
        '<div class="tf-foot"><span class="tf-contact">' + icon("send") + "<code>" + esc(r.contact) + "</code></span>" +
        '<span class="tf-when">' + ago(r.created_at) + "</span>" +
        (own ? '<button class="btn btn-ghost btn-sm" type="button" data-tf-del="' + esc(r.id) + '">Delete my post</button>'
             : '<button class="btn btn-ghost btn-sm" type="button" data-copy="' + esc(r.contact) + '" data-copy-done="Contact copied">Copy contact</button>') +
        "</div></li>";
    }).join("") : '<li class="tf-empty">Nobody has posted yet. Be the first, and share this page with your friends.</li>';

    var u = SW.auth.user || {};
    var form = mine ? "" :
      '<form class="tf-form" novalidate>' +
      '<fieldset class="tf-kinds"><legend class="label">I am</legend>' +
      '<label class="chip-check"><input type="radio" name="kind" value="need_team" checked><span>Looking for a team</span></label>' +
      '<label class="chip-check"><input type="radio" name="kind" value="need_members"><span>A team looking for members</span></label></fieldset>' +
      '<div class="form-grid">' +
      '<div class="field"><label for="tf-name">Your name (required)</label><input class="input" id="tf-name" name="name" maxlength="60" required value="' + esc((u.name || "").slice(0, 60)) + '"></div>' +
      '<div class="field"><label for="tf-city">City</label><input class="input" id="tf-city" name="city" maxlength="60" placeholder="e.g. Butwal or Online"></div>' +
      '<div class="field full"><label for="tf-skills">Skills, or the skills you need (required)</label><input class="input" id="tf-skills" name="skills" maxlength="160" required placeholder="e.g. React frontend, a bit of Python"></div>' +
      '<div class="field full"><label for="tf-note">A short note</label><textarea class="input" id="tf-note" name="note" maxlength="400" placeholder="Your idea, your college, how many people you need..."></textarea></div>' +
      '<div class="field full"><label for="tf-contact">How should people reach you? (required)</label><input class="input" id="tf-contact" name="contact" maxlength="120" required placeholder="Instagram @handle, Discord name or email"></div>' +
      "</div>" +
      '<p class="tf-small">Only signed-in SWABUD students can see posts. Share a contact you are happy for other students to see, and never share passwords or ID documents.</p>' +
      '<p class="error" data-tf-error role="alert" hidden></p>' +
      '<button class="btn btn-lime btn-sm" type="submit">' + icon("users") + "Post</button></form>";

    out.innerHTML = '<p class="tf-count"><strong>' + rows.length + "</strong> " + (rows.length === 1 ? "post" : "posts") + " for this listing</p>" +
      '<ul class="tf-list">' + list + "</ul>" + (mine ? '<p class="tf-small">You have posted here. Delete your post to post again.</p>' : form);

    var f = out.querySelector(".tf-form");
    if (f) f.addEventListener("submit", function (ev) {
      ev.preventDefault();
      var fd = new FormData(f), errEl = f.querySelector("[data-tf-error]");
      var row = { slug: slug, kind: fd.get("kind"), name: String(fd.get("name") || "").trim(), skills: String(fd.get("skills") || "").trim(),
        city: String(fd.get("city") || "").trim(), note: String(fd.get("note") || "").trim(), contact: String(fd.get("contact") || "").trim() };
      var bad = !row.name ? "Add your name." : row.skills.length < 2 ? "Add your skills, or the skills you need." : row.contact.length < 3 ? "Add a way for people to reach you." : "";
      if (bad) { errEl.textContent = bad; errEl.hidden = false; return; }
      var btn = f.querySelector("button[type=submit]"); btn.disabled = true;
      b.addTeam(row).then(function () { toast("Posted. Good luck!"); load(); })
        .catch(function (e) { btn.disabled = false; errEl.textContent = (e && e.message) || "Couldn't post. Try again."; errEl.hidden = false; });
    });
    Array.prototype.forEach.call(out.querySelectorAll("[data-tf-del]"), function (btn) {
      btn.addEventListener("click", function () {
        if (!window.confirm("Delete your post?")) return;
        btn.disabled = true;
        b.deleteTeam(Number(btn.getAttribute("data-tf-del"))).then(function () { toast("Post deleted"); load(); })
          .catch(function () { btn.disabled = false; toast("Couldn't delete. Try again."); });
      });
    });
  }

  var B = null, ME = null;
  function load() {
    out.innerHTML = '<p class="tf-lead">Loading...</p>';
    Promise.all([B.listTeams(slug), B.myId()]).then(function (r) { ME = r[1]; render(B, ME, r[0]); })
      .catch(function (e) { if (e && e.code === "no_table") notReady(); else out.innerHTML = '<p class="tf-lead">We couldn\'t load the team finder. Refresh to try again.</p>'; });
  }

  SW.auth.ready.then(function (st) {
    if (!st || st.mode === "off") { box.hidden = true; return; }
    box.hidden = false;
    if (!st.user || !st.backend || !st.backend.listTeams) { loggedOut(); return; }
    B = st.backend; load();
  });
})();
