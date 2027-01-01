/* SWABUD application planner ("Plan my application").
   On a listing page, builds a step-by-step plan from today to the deadline (or the start date), with steps
   suited to the kind of opportunity: essays and recommendation letters for scholarships, team and idea for
   hackathons, practice and tools for CTFs, and so on. Every step has a date in both calendars (A.D. and B.S.).
   Students can tick steps off (kept in this browser), copy the plan to send to their team, or add every step
   to their calendar in one .ics file with a 7:15 PM Nepal-time reminder.
   The button carries the listing's details in data-plan (the same JSON as the post maker). */
(function () {
  "use strict";
  var SW = window.SWABUD = window.SWABUD || {};
  var DAY = 86400000, NPT = 345 * 60000;
  var MON = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  var WD = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

  /* steps: at = fraction of the time from today to the submit day, or a keyword:
     "submit" (a few days before the deadline), "end" (the deadline), "start", "start-1" (day before it starts),
     "after:N" (N days after the deadline), "day:N" (N days from today, for plans with no deadline) */
  var PLANS = {
    scholarships: [
      ["Read the official page and eligibility in full", "Check age, degree, country rules and the exact list of documents.", 0],
      ["Make your document checklist", "Transcripts, character certificate, citizenship or passport, and test scores (IELTS/TOEFL) if they're asked for.", 0.06],
      ["Ask for recommendation letters", "Ask 2 or 3 teachers now. Send them your CV, the deadline and what the scholarship looks for.", 0.12],
      ["Write the first draft of your essays", "Statement of purpose, personal statement or study plan. Get it down first, polish later.", 0.32],
      ["Get feedback on your essays", "Ask a teacher, a senior or a past scholar to read it honestly.", 0.5],
      ["Get your documents ready", "Clear PDF scans. Get notarised or translated copies if the rules ask for them.", 0.66],
      ["Final edit and fill in the form", "Read every answer once more. Check names and dates match your passport.", 0.82],
      ["Submit your application", "Don't wait for the last day: application sites slow down near deadlines.", "submit"],
      ["Deadline", "Keep the confirmation email and a PDF of everything you sent.", "end"]
    ],
    hackathons: [
      ["Read the rules, themes and judging criteria", "Know the team size, the fee, and what judges score.", 0],
      ["Build your team", "Mix skills: someone to code, someone to design, someone to pitch.", 0.15],
      ["Shortlist 2 or 3 ideas", "Pick a real problem, ideally one in Nepal, that you can demo in a weekend.", 0.35],
      ["Register your team", "Pay any fee only through the organizer's official page.", "submit"],
      ["Registration closes", "Check your email for confirmation and the event schedule.", "end"],
      ["Get ready", "Set up a shared repo, install your tools, pack your charger, ID and a water bottle.", "start-1"],
      ["Hackathon starts", "Build the core first, demo early, and practise the pitch before time runs out.", "start"]
    ],
    ctf: [
      ["Register and read the rules", "Check team size, flag format and what is out of bounds.", 0],
      ["Form or join a team", "Split categories between you: web, crypto, pwn, forensics, reverse.", 0.15],
      ["Warm up on practice challenges", "picoGym, OverTheWire and CryptoHack are all on SWABUD.", 0.35],
      ["Set up your tools", "A Linux VM, Burp Suite, Ghidra, Python and CyberChef.", 0.65],
      ["Confirm your registration", "Make sure every team member can log in.", "submit"],
      ["Registration closes", "", "end"],
      ["Team plan for the day", "Agree who takes which category and where you'll share notes.", "start-1"],
      ["CTF starts", "Read every challenge first, then go for the easy points.", "start"]
    ],
    internships: [
      ["Read the role and eligibility", "Note the skills they ask for: your CV should show them.", 0],
      ["Update your CV", "One page, projects first, with links to GitHub or your portfolio.", 0.12],
      ["Polish your GitHub or portfolio", "Pin your best 2 or 3 projects, each with a clear README.", 0.28],
      ["Write your cover letter and answers", "Say why this programme, and why you, with one real example.", 0.45],
      ["Ask for a reference or referral", "A teacher, a mentor or a past intern can help.", 0.6],
      ["Final review", "Check spelling, links and file names.", 0.8],
      ["Submit your application", "", "submit"],
      ["Deadline", "Keep the confirmation email.", "end"],
      ["Prepare for interviews", "Practise a one-minute intro and walk through a project you built.", "after:3"]
    ],
    jobs: [
      ["Read the notice and eligibility in full", "Check age limits, degree, experience and the exact documents they ask for.", 0],
      ["Gather your documents", "Citizenship, transcripts, character certificate and photos, scanned clearly.", 0.15],
      ["Update your CV", "One page, your degree and projects first, with contact details that work.", 0.3],
      ["Write a short cover letter", "Say why this role and show one real example of your work.", 0.45],
      ["Prepare for the exam or test", "Use the syllabus or past papers if the notice names a written exam.", 0.6],
      ["Final check", "Names, dates, file names and the fee receipt, if there is one.", 0.85],
      ["Submit your application", "Only through the official portal or email in the notice.", "submit"],
      ["Deadline", "Keep the confirmation and any voucher.", "end"],
      ["Prepare for the interview", "Practise a one-minute intro and questions about the organisation.", "after:5"]
    ],
    events: [
      ["Check the agenda and speakers", "Pick the sessions you don't want to miss.", 0],
      ["Register or get your ticket", "Only through the official page.", 0.2],
      ["Plan travel and stay", "If it's in person, book early: prices go up close to the date.", 0.6],
      ["Get ready to meet people", "Update LinkedIn and prepare a short intro about yourself.", "start-1"],
      ["Event day", "Ask questions, take notes, and connect with speakers afterwards.", "start"]
    ],
    volunteering: [
      ["Read the role and what's expected", "Check hours, location and any training.", 0],
      ["Sign up", "", 0.25],
      ["Do the orientation or first task", "", 0.6],
      ["Deadline", "", "end"]
    ],
    programs: [
      ["Check eligibility", "Most perks need a student ID or college email.", 0],
      ["Gather proof that you're a student", "A clear photo of your ID card or an enrolment letter.", 0.25],
      ["Apply", "", "submit"],
      ["Deadline", "", "end"]
    ],
    /* no deadline (always open): a 4-week plan */
    rolling: [
      ["Sign up and look around", "Check the syllabus or what's on offer.", "day:0"],
      ["Block time in your calendar", "One hour a day beats one long session a week.", "day:1"],
      ["Finish week one", "The first module or the first few challenges.", "day:7"],
      ["Halfway check", "Behind? Cut the plan down rather than giving up.", "day:14"],
      ["Build or solve something real", "A small project or write-up you can show.", "day:21"],
      ["Finish and share it", "Add the certificate or project to your CV and LinkedIn.", "day:28"]
    ]
  };
  PLANS.courses = PLANS.rolling;

  function ymdUTC(s) { var p = String(s || "").split("-").map(Number); return p.length === 3 && p[0] ? Date.UTC(p[0], p[1] - 1, p[2]) : null; }
  function iso(t) { return new Date(t).toISOString().slice(0, 10); }
  function today() { var t = new Date(Date.now() + NPT); return Date.UTC(t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate()); }
  function nice(t) { var x = new Date(t); return WD[x.getUTCDay()] + ", " + x.getUTCDate() + " " + MON[x.getUTCMonth()]; }
  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  function icon(n) { return '<svg class="icon" aria-hidden="true"><use href="#i-' + n + '"/></svg>'; }
  function store(slug) { return "swabud-plan-" + slug; }
  function getDone(slug) { try { return JSON.parse(localStorage.getItem(store(slug)) || "{}"); } catch (e) { return {}; } }
  function setDone(slug, v) { try { localStorage.setItem(store(slug), JSON.stringify(v)); } catch (e) { /* ignore */ } }

  /* work out the date of every step */
  function makePlan(o) {
    var now = today(), dl = ymdUTC(o.dl), st = ymdUTC(o.st);
    var ph = SW.phase ? SW.phase({ base: o.b, opens: o.op, deadline: o.dl, start: o.st, end: o.en }) : { s: o.b };
    if (ph.s === "closed") return { closed: true };
    var kind = PLANS[o.c] ? o.c : "programs";
    var end = dl !== null && dl >= now ? dl : (st !== null && st >= now ? st : null);
    if (end === null) kind = "rolling";
    else if (o.c === "courses") kind = "programs";
    var steps = PLANS[kind], days = end !== null ? Math.round((end - now) / DAY) : 28;
    var buffer = days >= 10 ? 2 : days >= 4 ? 1 : 0, submit = end !== null ? end - buffer * DAY : now;
    var out = [], last = now;
    steps.forEach(function (s) {
      var at = s[2], t;
      if (typeof at === "number") t = now + Math.round(at * Math.max(0, (submit - now) / DAY - 1)) * DAY;
      else if (at === "submit") t = submit;
      else if (at === "end") t = end;
      else if (at === "start") t = st;
      else if (at === "start-1") t = st !== null ? st - DAY : null;
      else if (at.indexOf("after:") === 0) t = end !== null ? end + Number(at.slice(6)) * DAY : null;
      else if (at.indexOf("day:") === 0) t = now + Number(at.slice(4)) * DAY;
      /* no deadline: the start date is the end, so skip the "registration closes" step */
      if (at === "end" && (dl === null || dl < now) && st !== null) return;
      if (t === null || t === undefined || t < now) return;
      if (typeof at === "number" && t < last) t = last; /* keep the order */
      if (typeof at === "number") last = t;
      out.push({ title: s[0], detail: s[1], t: t, key: s[0].toLowerCase().replace(/[^a-z]+/g, "-") });
    });
    if (o.op && ymdUTC(o.op) > now) out.unshift({ title: "Applications open", detail: "Come back to this plan once the form is live.", t: ymdUTC(o.op), key: "opens" });
    out.sort(function (a, b) { return a.t - b.t; });
    return { steps: out, days: days, rolling: kind === "rolling" };
  }

  function ics(o, plan) {
    function stamp(t) { return iso(t).replace(/-/g, "") + "T133000Z"; } /* 7:15 PM Nepal time */
    function clean(s) { return String(s || "").replace(/\\/g, "\\\\").replace(/[,;]/g, "\\$&").replace(/\r?\n/g, "\\n"); }
    var now = new Date().toISOString().replace(/[-:]/g, "").slice(0, 15) + "Z";
    var ev = plan.steps.map(function (s, i) {
      return "BEGIN:VEVENT\r\nUID:" + o.s + "-plan-" + i + "@swabud.tech\r\nDTSTAMP:" + now + "\r\nDTSTART:" + stamp(s.t) + "\r\nDURATION:PT30M\r\n" +
        "SUMMARY:" + clean(s.title + " · " + o.t) + "\r\nDESCRIPTION:" + clean((s.detail ? s.detail + "\n\n" : "") + "Your SWABUD plan for " + o.t + ": " + o.u) + "\r\n" +
        "URL:" + o.u + "\r\nBEGIN:VALARM\r\nACTION:DISPLAY\r\nDESCRIPTION:" + clean(s.title) + "\r\nTRIGGER:PT0M\r\nEND:VALARM\r\nEND:VEVENT\r\n";
    }).join("");
    return "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//SWABUD//Application plan//EN\r\nCALSCALE:GREGORIAN\r\n" + ev + "END:VCALENDAR\r\n";
  }
  function planText(o, plan) {
    var lines = ["My plan for " + o.t + " (from SWABUD)", ""];
    plan.steps.forEach(function (s) {
      var bs = SW.bsText ? SW.bsText(iso(s.t)) : "";
      lines.push(nice(s.t) + (bs ? " (" + bs + ")" : "") + ": " + s.title);
    });
    lines.push("", o.u);
    return lines.join("\n");
  }

  function render(box, o) {
    var out = box.querySelector("[data-plan-out]"), plan = makePlan(o);
    if (plan.closed) {
      out.innerHTML = '<p class="ap-empty">Applications for this one are closed. Save it, and check back when it opens again.</p>';
      out.hidden = false;
      return;
    }
    var done = getDone(o.s), now = today();
    var intro = plan.rolling ? "There's no deadline, so here's a 4-week plan to get it done."
      : (plan.days <= 0 ? "The deadline is today. Here's what to do right now."
        : "You have " + plan.days + (plan.days === 1 ? " day" : " days") + ". Here's a plan that leaves time to spare.");
    var items = plan.steps.map(function (s) {
      var id = "plan-" + o.s + "-" + s.key, bs = SW.bsText ? SW.bsText(iso(s.t)) : "";
      var when = s.t === now ? "Today" : s.t === now + DAY ? "Tomorrow" : nice(s.t);
      return '<li class="ap-step' + (done[s.key] ? " is-done" : "") + (s.t === now ? " is-today" : "") + '">' +
        '<div class="ap-date"><strong>' + esc(when) + "</strong>" + (bs ? "<small>" + esc(bs) + "</small>" : "") + "</div>" +
        '<label class="ap-task" for="' + esc(id) + '"><input type="checkbox" id="' + esc(id) + '" data-plan-step="' + esc(s.key) + '"' + (done[s.key] ? " checked" : "") + ">" +
        "<span><strong>" + esc(s.title) + "</strong>" + (s.detail ? "<small>" + esc(s.detail) + "</small>" : "") + "</span></label></li>";
    }).join("");
    out.innerHTML = '<p class="ap-intro">' + esc(intro) + '</p><ol class="ap-list">' + items + "</ol>" +
      '<div class="ap-actions"><a class="btn btn-navy btn-sm" data-plan-ics href="#" download="' + esc(o.s) + '-plan.ics">' + icon("calendar") + "Add all steps to my calendar</a>" +
      '<button class="btn btn-ghost btn-sm" type="button" data-plan-copy>' + icon("share") + "Copy plan for my team</button></div>" +
      '<p class="ap-note">Calendar reminders arrive at 7:15 PM Nepal time on each step\'s day. Your ticks are kept in this browser.</p>';
    out.hidden = false;
    var blob = new Blob([ics(o, plan)], { type: "text/calendar" });
    out.querySelector("[data-plan-ics]").href = URL.createObjectURL(blob);
    out.querySelector("[data-plan-copy]").addEventListener("click", function () {
      var t = planText(o, plan);
      if (SW.copyText) SW.copyText(t, null, "Plan copied");
      else if (navigator.clipboard) navigator.clipboard.writeText(t);
    });
    out.addEventListener("change", function (e) {
      var k = e.target.getAttribute("data-plan-step");
      if (!k) return;
      var d = getDone(o.s);
      if (e.target.checked) d[k] = 1; else delete d[k];
      setDone(o.s, d);
      e.target.closest(".ap-step").classList.toggle("is-done", e.target.checked);
    });
  }

  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-plan]");
    if (!b) return;
    var o;
    try { o = JSON.parse(b.getAttribute("data-plan")); } catch (err) { return; }
    var box = b.closest("[data-plan-box]");
    if (!box) return;
    render(box, o);
    b.hidden = true;
    var out = box.querySelector("[data-plan-out]");
    if (out && out.scrollIntoView) out.scrollIntoView({ behavior: "smooth", block: "nearest" });
  });

  SW.makePlan = makePlan;
})();
