#!/usr/bin/env python3
"""Builds the SWABUD static site from _source/data/*.json.

Usage (from the site folder):  python3 _source/build.py
Edit opportunities in _source/data/opportunities.json, then run this again.
"""
import json, os, datetime, calendar, re, hashlib, base64, html
from html import escape as e
from urllib.parse import quote

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "_source", "data")
# Deadlines are treated as 11:59:59 PM Nepal time (UTC+5:45) on the given day.
NPT = datetime.timezone(datetime.timedelta(hours=5, minutes=45))
NOW = datetime.datetime.now(NPT)
BUILD_DATE = NOW.date()
VER = NOW.strftime("%Y%m%d%H%M")  # added to script and style links so browsers fetch fresh copies after each build

SITE = {
    "url": "https://swabud.tech",
    "name": "SWABUD",
    "email": "info@swabud.tech",
    "tagline": "Discover. Connect. Grow.",
    "social": [
        ("Instagram", "https://www.instagram.com/swabud.tech/", "instagram", "@swabud.tech"),
        ("LinkedIn", "https://www.linkedin.com/company/swabud/", "linkedin", "SWABUD"),
        ("Facebook", "https://www.facebook.com/profile.php?id=61595592681293", "facebook", "SWABUD"),
    ],
}

CATS = [
    ("hackathons", "Hackathons & Competitions", "Hackathons", "Hackathons, coding contests and startup competitions", "trophy"),
    ("ctf", "CTFs & Security Challenges", "CTFs", "Capture-the-flag contests and legal hacking practice", "shield"),
    ("internships", "Internships & Fellowships", "Internships", "Paid internships, fellowships and mentorships", "briefcase"),
    ("jobs", "Jobs & Traineeships", "Jobs", "Entry-level jobs, traineeships and government vacancies", "idcard"),
    ("scholarships", "Scholarships", "Scholarships", "Funded study in Nepal and abroad", "globe"),
    ("events", "Events & Conferences", "Events", "Conferences, meetups and workshops", "mic"),
    ("courses", "Courses & Certifications", "Courses", "Free courses and certificates", "book"),
    ("volunteering", "Volunteering", "Volunteering", "Give your skills to causes and communities", "heart"),
    ("programs", "Student Programs & Perks", "Programs", "Clubs, ambassador programmes and free student tools", "users"),
]
CAT = {c[0]: c for c in CATS}
LABELS = {"open": "Open", "closing": "Closing soon", "live": "Happening now", "upcoming": "Upcoming", "rolling": "Always open", "recurring": "Opens yearly", "closed": "Closed"}
REGIONS = {"nepal": "In Nepal", "online": "Online", "abroad": "Abroad"}
RANK = {"closing": 0, "live": 1, "open": 2, "rolling": 3, "upcoming": 4, "recurring": 5, "closed": 6}

FONTS = "https://fonts.googleapis.com/css2?family=Sora:wght@500;600;700;800&family=Inter:wght@400;500;600;700&display=swap"

# ---------------------------------------------------------------- icons
ICONS = {
    "back": '<path d="M15 5l-7 7 7 7"/>',
    "chev": '<path d="M9.5 5.5 16 12l-6.5 6.5"/>',
    "home": '<path d="M4 10.5 12 4l8 6.5V19a1.5 1.5 0 0 1-1.5 1.5H15v-6H9v6H5.5A1.5 1.5 0 0 1 4 19z"/>',
    "sliders": '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"/><circle cx="16" cy="7" r="2"/><circle cx="10" cy="17" r="2"/>',
    "grid": '<rect x="4" y="4" width="6.5" height="6.5" rx="1.6"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.6"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.6"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.6"/>',
    "search": '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
    "calendar": '<rect x="3.5" y="5" width="17" height="15.5" rx="2.5"/><path d="M3.5 10h17M8 3v4M16 3v4"/>',
    "pin": '<path d="M12 21s-6.5-5.6-6.5-11a6.5 6.5 0 0 1 13 0c0 5.4-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.4"/>',
    "users": '<circle cx="9" cy="8.5" r="3.2"/><path d="M3 19.5c.6-3.2 3.1-5 6-5s5.4 1.8 6 5"/><circle cx="17" cy="9.5" r="2.4"/><path d="M16.5 14.6c2.3.1 4 1.6 4.5 4.4"/>',
    "coin": '<circle cx="12" cy="12" r="8.5"/><path d="M14.8 9.3c-.5-.9-1.6-1.4-2.8-1.4-1.6 0-2.8.8-2.8 2s1.1 1.7 2.8 2.1 2.9.9 2.9 2.1-1.3 2-2.9 2c-1.3 0-2.4-.6-2.9-1.5M12 6v1.9M12 16.1V18"/>',
    "gift": '<rect x="3.5" y="8.5" width="17" height="4" rx="1"/><path d="M5 12.5v7.5h14v-7.5M12 8.5V20M12 8.5c-1.5-3.5-5.5-4-5.5-1.5 0 1.3 1.9 1.5 5.5 1.5zM12 8.5c1.5-3.5 5.5-4 5.5-1.5 0 1.3-1.9 1.5-5.5 1.5z"/>',
    "check": '<circle cx="12" cy="12" r="8.5"/><path d="m8.3 12.3 2.4 2.4 5-5.2"/>',
    "shield": '<path d="M12 3 4.5 6v5.5c0 4.6 3.2 8.2 7.5 9.5 4.3-1.3 7.5-4.9 7.5-9.5V6z"/><path d="m8.8 12 2.2 2.2 4.3-4.5"/>',
    "external": '<path d="M14 4h6v6M20 4l-9 9M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/>',
    "arrow": '<path d="M5 12h14M13 6l6 6-6 6"/>',
    "trophy": '<path d="M8 4h8v5a4 4 0 0 1-8 0zM8 6H4.5c0 3 1.5 4.5 3.7 4.8M16 6h3.5c0 3-1.5 4.5-3.7 4.8M12 13v3.5M8.5 20h7M9.5 20c0-2 1-3.5 2.5-3.5s2.5 1.5 2.5 3.5"/>',
    "idcard": '<rect x="3" y="5" width="18" height="14" rx="2.5"/><circle cx="9" cy="11" r="2.2"/><path d="M5.8 16.3c.6-1.5 1.8-2.3 3.2-2.3s2.6.8 3.2 2.3M14.5 10h3.5M14.5 13.5h3.5"/>',
    "briefcase": '<rect x="3.5" y="7" width="17" height="12.5" rx="2.5"/><path d="M9 7V5.5A1.5 1.5 0 0 1 10.5 4h3A1.5 1.5 0 0 1 15 5.5V7M3.5 12.5h17"/>',
    "globe": '<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.5 2.6 3.6 5.4 3.6 8.5s-1.1 5.9-3.6 8.5c-2.5-2.6-3.6-5.4-3.6-8.5S9.5 6.1 12 3.5z"/>',
    "mic": '<rect x="9" y="3.5" width="6" height="11" rx="3"/><path d="M5.5 11.5a6.5 6.5 0 0 0 13 0M12 18v2.5M9 20.5h6"/>',
    "book": '<path d="M4 5.5A1.5 1.5 0 0 1 5.5 4H11v16H5.5A1.5 1.5 0 0 1 4 18.5zM20 5.5A1.5 1.5 0 0 0 18.5 4H13v16h5.5a1.5 1.5 0 0 0 1.5-1.5z"/>',
    "heart": '<path d="M12 20s-7.5-4.4-7.5-10A4.3 4.3 0 0 1 12 7.3 4.3 4.3 0 0 1 19.5 10c0 5.6-7.5 10-7.5 10z"/>',
    "code": '<path d="m8.5 7-5 5 5 5M15.5 7l5 5-5 5M13.5 4.5l-3 15"/>',
    "chart": '<path d="M4 19.5h16M6.5 16l4-5 3 3 4.5-6.5"/><circle cx="18" cy="7.5" r="1.3"/>',
    "terminal": '<rect x="3" y="4.5" width="18" height="15" rx="2.5"/><path d="m7 9.5 3 2.5-3 2.5M12.5 15h4.5"/>',
    "cloud": '<path d="M7.5 18.5a4.5 4.5 0 0 1-.6-9 5.5 5.5 0 0 1 10.6 1.4 3.8 3.8 0 0 1-.5 7.6z"/>',
    "pen": '<path d="M4 20l1.2-4.6L15.6 5a2 2 0 0 1 2.9 0l.5.5a2 2 0 0 1 0 2.9L8.6 18.8z"/><path d="m13.5 7 3.5 3.5"/>',
    "menu": '<path d="M4 7h16M4 12h16M4 17h16"/>',
    "mail": '<rect x="3" y="5.5" width="18" height="13" rx="2.5"/><path d="m4 7.5 8 6 8-6"/>',
    "clock": '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>',
    "alert": '<path d="M12 4 2.8 19.5h18.4z"/><path d="M12 10v4.5M12 17.2v.3"/>',
    "flag": '<path d="M5 21V4.5M5 4.5h11l-1.8 4 1.8 4H5"/>',
    "bookmark": '<path d="M6.5 4h11v16.5L12 16.8l-5.5 3.7z"/>',
    "share": '<circle cx="17.5" cy="5.5" r="2.5"/><circle cx="6.5" cy="12" r="2.5"/><circle cx="17.5" cy="18.5" r="2.5"/><path d="m8.7 10.8 6.6-4M8.7 13.2l6.6 4"/>',
    "sun": '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M4.6 4.6 6 6M18 18l1.4 1.4M2.5 12h2M19.5 12h2M4.6 19.4 6 18M18 6l1.4-1.4"/>',
    "moon": '<path d="M19.5 14.5A7.5 7.5 0 0 1 9.5 4.5a7.5 7.5 0 1 0 10 10z"/>',
    "rss": '<path d="M5 19a1 1 0 1 0 0 .1M5 11a8 8 0 0 1 8 8M5 5a14 14 0 0 1 14 14"/>',
    "compass": '<circle cx="12" cy="12" r="8.5"/><path d="m15.5 8.5-2 5-5 2 2-5z"/>',
    "send": '<path d="M20.5 3.5 3.5 10.5l7 3 3 7z"/><path d="m10.5 13.5 4-4"/>',
    "instagram": '<rect x="3.5" y="3.5" width="17" height="17" rx="5"/><circle cx="12" cy="12" r="4"/><circle cx="17.3" cy="6.7" r="0.9" class="icon-fill"/>',
    "linkedin": '<rect x="3.5" y="3.5" width="17" height="17" rx="3"/><path d="M8 10.5V16.5M8 7.6v.2M11.5 16.5v-6M11.5 13c0-1.6 1.1-2.6 2.4-2.6s2.1.9 2.1 2.6v3.5"/>',
    "facebook": '<rect x="3.5" y="3.5" width="17" height="17" rx="4"/><path d="M15.5 8h-1.8c-1.2 0-1.9.7-1.9 1.9v10.6M9.6 12.7h5"/>',
    "whatsapp": '<path d="M4.5 19.5 5.6 16A8 8 0 1 1 8.4 18.6z"/><path d="M9.2 8.8c.2-.5.5-.5.8-.5h.5c.2 0 .4.1.5.4l.6 1.4c.1.2 0 .4-.1.6l-.4.5c.6 1.1 1.4 1.9 2.5 2.5l.5-.4c.2-.2.4-.2.6-.1l1.4.6c.3.1.4.3.4.5v.5c0 .3 0 .6-.5.8-1.6.8-6.6-2.6-6.3-6.3z" class="icon-fill"/>',
    "x": '<path d="M5 4.5h3.6l10.4 15H15.4zM18.6 4.5 13.2 10.6M5.4 19.5l5.4-6.1"/>',
    "user": '<circle cx="12" cy="8.5" r="3.8"/><path d="M4.5 20c.9-3.9 3.9-6 7.5-6s6.6 2.1 7.5 6"/>',
    "lock": '<rect x="4.5" y="10.5" width="15" height="10" rx="2.5"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5M12 14.5v2"/>',
    "logout": '<path d="M14.5 4.5h3a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2h-3M10 16.5 5.5 12 10 7.5M5.5 12H15"/>',
    "settings": '<circle cx="12" cy="12" r="3"/><path d="M12 3.5v2.2M12 18.3v2.2M3.5 12h2.2M18.3 12h2.2M6 6l1.6 1.6M16.4 16.4 18 18M6 18l1.6-1.6M16.4 7.6 18 6"/>',
    "eye": '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
    "list": '<path d="M9 6.5h11M9 12h11M9 17.5h11"/><circle cx="4.8" cy="6.5" r="1" class="icon-fill"/><circle cx="4.8" cy="12" r="1" class="icon-fill"/><circle cx="4.8" cy="17.5" r="1" class="icon-fill"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
    "close": '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>',
    "download": '<path d="M12 4v11M7.5 10.5 12 15l4.5-4.5M5 19.5h14"/>',
    "spark": '<path d="M12 3.5 13.8 10.2 20.5 12l-6.7 1.8L12 20.5l-1.8-6.7L3.5 12l6.7-1.8z"/>',
    "handshake": '<path d="m3 11 3.5-3.5 4 1.5 2-1.5 5 0L21 11M3 11l4.5 5 2 .2 1.5 1.8 2 .2 1.5-1.2 1.5.5 2-1.8L21 11M10.5 9l-2.5 3c.8.8 2.2.8 3 0l1.6-1.6"/>',
}

GOOGLE_G = ('<svg class="g-logo" viewBox="0 0 48 48" aria-hidden="true"><path fill="#FFC107" d="M43.6 20.5H42V20H24v8h11.3C33.7 32.7 29.2 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.4-.4-3.5z"/>'
            '<path fill="#FF3D00" d="m6.3 14.7 6.6 4.8C14.7 15.1 19 12 24 12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 16.3 4 9.7 8.3 6.3 14.7z"/>'
            '<path fill="#4CAF50" d="M24 44c5.2 0 9.9-2 13.4-5.2l-6.2-5.2C29.2 35.1 26.7 36 24 36c-5.2 0-9.6-3.3-11.3-8l-6.5 5C9.5 39.6 16.2 44 24 44z"/>'
            '<path fill="#1976D2" d="M43.6 20.5H42V20H24v8h11.3c-.8 2.2-2.2 4.2-4.1 5.6l6.2 5.2C37 39.2 44 34 44 24c0-1.3-.1-2.4-.4-3.5z"/></svg>')

def sprite():
    return '<svg width="0" height="0" style="position:absolute" aria-hidden="true">' + "".join(
        f'<symbol id="i-{k}" viewBox="0 0 24 24">{v}</symbol>' for k, v in ICONS.items()) + "</svg>"

def icon(name, cls="icon"):
    return f'<svg class="{cls}" aria-hidden="true"><use href="#i-{name}"/></svg>'

# ---------------------------------------------------------------- helpers
def d(s):
    return datetime.date.fromisoformat(s) if s else None

def fdate(s, year=True):
    x = d(s)
    if not x: return ""
    return f"{x.day} {x.strftime('%b')}" + (f" {x.year}" if year else "")

def sod(s):
    x = d(s)
    return datetime.datetime(x.year, x.month, x.day, tzinfo=NPT) if x else None

def eod(s):
    x = d(s)
    return datetime.datetime(x.year, x.month, x.day, 23, 59, 59, tzinfo=NPT) if x else None

def phase(o, now=None):
    """Status engine. Mirrored exactly in assets/js/main.js (phase()).
    Returns (status, target datetime or None, verb, text when there is no target)."""
    now = now or NOW
    base = o["base"]
    if base == "closed": return ("closed", None, "", "")
    op = sod(o.get("opens", ""))
    if op and now < op: return ("upcoming", op, "Opens", "")
    if op and base == "upcoming": base = "open"
    dl, st = eod(o["deadline"]), sod(o["start"])
    en = eod(o["end"] or o["start"])
    if dl:
        if now > dl:
            if st and st <= now <= en: return ("live", en, "Ends", "")
            return ("closed", None, "", "Ended" if en and now > en else "Applications closed")
        if (dl - now).total_seconds() <= 7 * 86400: return ("closing", dl, "Closes", "")
        return ("upcoming" if base == "upcoming" else "open", dl, "Closes", "")
    if st:
        if now < st: return (base, st, "Starts", "")
        if now <= en: return ("live", en, "Ends", "")
        return ("closed", None, "", "Ended")
    return (base, None, "", "")

def span_text(secs):
    days = int(secs // 86400)
    if days >= 1: return f"{days} day{'s' if days != 1 else ''}"
    if secs >= 3600:
        h = int(secs // 3600); return f"{h} hour{'s' if h != 1 else ''}"
    return f"{max(1, int(secs // 60))} min"

def status_now(o, now=None):
    return phase(o, now)[0]

def countdown(o, now=None):
    now = now or NOW
    s, target, verb, done = phase(o, now)
    if not target: return done
    return f"{verb} in {span_text((target - now).total_seconds())}"

def mode_key(m):
    m = m.lower()
    if "online" in m and "person" in m: return "both"
    return "online" if "online" in m else "inperson"

def is_internal(url):
    return not url.startswith("http")

def data_attrs(o):
    return f'data-opp data-base="{o["base"]}" data-opens="{o.get("opens", "")}" data-deadline="{o["deadline"]}" data-start="{o["start"]}" data-end="{o["end"]}"'

def pill(o):
    s = status_now(o)
    return f'<span class="pill" data-status="{s}">{LABELS[s]}</span>'

def ext(url, text, cls=""):
    c = f' class="{cls}"' if cls else ""
    return f'<a{c} href="{e(url)}" target="_blank" rel="noopener noreferrer">{text}</a>'

def domain(url):
    return url.split("//", 1)[-1].split("/", 1)[0].replace("www.", "")

def key_date(o):
    s, target, verb, done = phase(o)
    if target: return target.date().isoformat(), verb
    if o["deadline"]: return o["deadline"], "Closed"
    if o["start"]: return o["start"], "Started"
    return "", ""

def short_when(o):
    st, en, dl, op = d(o["start"]), d(o["end"]), d(o["deadline"]), d(o.get("opens", ""))
    if st and en and st != en:
        if st.year == en.year and st.month == en.month:
            return f"{st.day} to {en.day} {en.strftime('%b')} {en.year}"
        return f"{fdate(o['start'], st.year != en.year)} to {fdate(o['end'])}"
    if st: return fdate(o["start"])
    if dl and status_now(o) != "closed": return f"Apply by {fdate(o['deadline'])}"
    if op and op >= BUILD_DATE: return f"Opens {fdate(o['opens'])}"
    return o.get("when") or o["dates"].split(". ")[0].rstrip(".")

def canonical(o):
    return f"{SITE['url']}/opportunities/{o['slug']}.html"

def gcal(o, kind):
    if kind == "deadline":
        s = d(o["deadline"]); en = s + datetime.timedelta(days=1); title = f"Deadline: {o['title']}"
    elif kind == "opens":
        s = d(o["opens"]); en = s + datetime.timedelta(days=1); title = f"Applications open: {o['title']}"
    else:
        s = d(o["start"]); en = d(o["end"] or o["start"]) + datetime.timedelta(days=1); title = o["title"]
    q = (f"action=TEMPLATE&text={quote(title)}&dates={s.strftime('%Y%m%d')}/{en.strftime('%Y%m%d')}"
         f"&details={quote(o['summary'] + ' Official page: ' + (o['link'] if not is_internal(o['link']) else SITE['url'] + '/' + o['link']) + ' Listed on swabud.tech')}"
         f"&location={quote(o['location'])}")
    return "https://calendar.google.com/calendar/render?" + q

def load(name):
    with open(os.path.join(DATA, name), encoding="utf-8") as f:
        return json.load(f)

OPPS = load("opportunities.json")
for _o in OPPS: _o.setdefault("opens", "")
# Partners shown on the home and About pages. Add the partner's official website or page in "url" when you have it.
PARTNERS = [
    {"name": "Nepalgunj IT Students Community", "short": "NISC", "type": "Community partner", "place": "Nepalgunj, Banke",
     "logo": "assets/img/partners/nisc-logo.webp", "url": "",
     "desc": "A community of IT students in Nepalgunj, partnering with SWABUD to bring verified opportunities, events and learning to students in western Nepal."},
]
SOURCES = load("sources.json")
LEARN = load("learn.json")
BY_SLUG = {o["slug"]: o for o in OPPS}
N_SOURCES = sum(len(g["items"]) for g in SOURCES)

# ---------------------------------------------------------------- layout
# who: "all" = everyone, "m" = members (logged in), "v" = visitors only
NAV = [("opportunities.html", "Opportunities", "all"), ("calendar.html", "Calendar", "m"), ("learn.html", "Learn", "m"), ("career.html", "Career", "m"),
       ("tools.html", "Student tools", "all"), ("passport.html", "Passport", "v"), ("about.html", "About", "all"), ("contact.html", "Contact", "v")]
WHO_CLASS = {"all": "", "m": ' class="members-only"', "v": ' class="visitors-only"'}
LOCK_TAG = '<span class="lock-ic visitors-only" title="Members only">' + '<svg class="icon" aria-hidden="true"><use href="#i-lock"/></svg><span class="visually-hidden">(members only)</span></span>'

def head(title, desc, path, pre, jsonld=None, noindex=False, page_id=""):
    full = title if title.startswith("SWABUD") else f"{title} | SWABUD"
    url = SITE["url"] + "/" + (path if path != "index.html" else "")
    ld = "".join(f'<script type="application/ld+json">{json.dumps(j, ensure_ascii=False)}</script>' for j in (jsonld or []))
    robots = '<meta name="robots" content="noindex">' if noindex else ""
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{e(full)}</title>
<script src="{pre}assets/js/config.js?v={VER}"></script>
<script src="{pre}assets/js/theme.js?v={VER}"></script>
<meta name="swabud-build" content="{VER}">
<meta name="swabud-built" content="{NOW.isoformat(timespec='seconds')}">
<meta name="description" content="{e(desc)}">
{robots}<link rel="canonical" href="{e(url)}">
<meta name="theme-color" content="#050816">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="SWABUD">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta property="og:type" content="website">
<meta property="og:site_name" content="SWABUD">
<meta property="og:title" content="{e(full)}">
<meta property="og:description" content="{e(desc)}">
<meta property="og:url" content="{e(url)}">
<meta property="og:image" content="{SITE['url']}/assets/img/og-image.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="{pre}favicon.ico" sizes="48x48">
<link rel="icon" href="{pre}assets/img/icon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="{pre}assets/img/apple-touch-icon.png">
<link rel="manifest" href="{pre}site.webmanifest">
<link rel="alternate" type="application/rss+xml" title="SWABUD opportunities" href="{SITE['url']}/feed.xml">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="{FONTS}">
<link rel="stylesheet" href="{pre}assets/css/style.css?v={VER}">
{ld}
</head>
<body{f' data-page="{page_id}"' if page_id else ''}>
"""

# ---------------------------------------------------------------- phone app shell
# On phones (760px and narrower) every page is an app screen: a top app bar and five tabs at the bottom,
# instead of the website header, menu and footer. Desktop keeps the website.
APP_ROOT = {"index.html": "", "opportunities.html": "Explore", "tools.html": "Tools", "more.html": "Menu", "saved.html": "Saved", "profile.html": "Me"}
APP_TITLE = {"check.html": "Scam checker", "quote.html": "Quote checker", "demand.html": "Opportunity map", "poster.html": "Poster maker",
             "passport.html": "Passport", "calendar.html": "Calendar", "ended.html": "Ended", "sources.html": "Sources", "learn.html": "Learn",
             "career.html": "Career guides", "submit.html": "Submit a listing", "join.html": "Join SWABUD", "about.html": "About",
             "contact.html": "Contact", "editorial-policy.html": "How we verify", "privacy.html": "Privacy", "terms.html": "Terms",
             "login.html": "Sign in", "signup.html": "Create account", "forgot-password.html": "Reset password", "404.html": "Not found", "offline.html": "Offline", "listing.html": "Opportunity"}
TOOL_PAGES = ("check.html", "quote.html", "demand.html", "poster.html", "learn.html", "career.html", "sources.html")
EXPLORE_PAGES = ("ended.html", "calendar.html", "listing.html")
TAB_OF = {"index.html": "home", "opportunities.html": "explore", "saved.html": "saved", "tools.html": "tools", "more.html": "me", "profile.html": "me",
          "passport.html": "me", "login.html": "me", "signup.html": "me", "forgot-password.html": "me", **{p: "tools" for p in TOOL_PAGES}, **{p: "explore" for p in EXPLORE_PAGES}}

def app_parent(path):
    if path.startswith("opportunities/") or path in EXPLORE_PAGES: return "opportunities.html"
    if path in TOOL_PAGES: return "tools.html"
    if path == "forgot-password.html": return "login.html"
    return "more.html"

def tabbar(path, pre):
    """The five app tabs. Saved and Me lead to the dashboard for members, and to sign-in screens for visitors."""
    cur = TAB_OF.get(path, "explore" if path.startswith("opportunities/") else "")
    tabs = [("home", "index.html", "home", "Home", ""), ("explore", "opportunities.html", "compass", "Explore", ""),
            ("saved", "profile.html#saved", "bookmark", "Saved", " data-auth-in"), ("saved", "saved.html", "bookmark", "Saved", " data-auth-out"),
            ("tools", "tools.html", "grid", "Tools", ""),
            ("me", "profile.html#overview", "user", "Me", " data-auth-in"), ("me", "more.html", "user", "Me", " data-auth-out")]
    on = ' aria-current="page"'
    avatar = '<span class="tab-avatar" data-avatar></span>'
    items = "".join(f'<a class="tab" href="{pre}{h}" data-tab-key="{k}"{w}{on if k == cur else ""}>{avatar if k == "me" and w == " data-auth-in" else icon(i)}<span>{t}</span></a>'
                    for k, h, i, t, w in tabs)
    return f'<nav class="tabbar" aria-label="App sections">{items}</nav>'

def appbar(path, pre, title, o=None):
    """The top bar of an app screen: the logo on Home, a large title on the other tabs, a back button and title elsewhere."""
    root = path in APP_ROOT
    if path == "index.html":
        lead = f'<a class="ab-logo" href="{pre}index.html" aria-label="SWABUD home"><img class="logo-on-dark" src="{pre}assets/img/logo-wordmark-white.svg" alt="SWABUD" width="118" height="18"><img class="logo-on-light" src="{pre}assets/img/logo-wordmark.svg" alt="SWABUD" width="118" height="18"></a>'
    elif root:
        lead = f'<span class="ab-large">{e(APP_ROOT[path])}</span>'
    else:
        lead = (f'<a class="ab-back" href="{pre}{app_parent(path)}" data-back aria-label="Back">{icon("back")}</a>'
                f'<span class="ab-title" data-ab-title>{e(CAT[o["category"]][2] if o else APP_TITLE.get(path, title))}</span>')
    if o:
        acts = (f'<button class="ab-act" type="button" data-share data-share-url="{e(canonical(o))}" data-share-title="{e(o["title"])}" aria-label="Share">{icon("share")}</button>'
                + save_btn(o, "ab-act save-btn"))
    else:
        acts = f'<a class="ab-act" href="{pre}opportunities.html?search" aria-label="Search opportunities">{icon("search")}</a>' if path in ("index.html", "tools.html", "more.html") else ""
        if root and path != "profile.html":
            acts += (f'<a class="ab-me" href="{pre}profile.html" data-auth-in aria-label="My dashboard"><span class="avatar" data-avatar></span></a>'
                     f'<a class="ab-signin" href="{pre}login.html" data-auth-out>Sign in</a>')
        if path == "profile.html":
            acts += f'<a class="ab-act" href="{pre}more.html" aria-label="Menu">{icon("menu")}</a>'
    return f'<header class="appbar{" is-root" if root else ""}" data-path="{e(path)}">{lead}<div class="ab-actions">{acts}</div></header>'

def header(active, pre, path="", title="", o=None):
    cur = ' aria-current="page"'
    links = "".join(f'<li{WHO_CLASS[w]}><a href="{pre}{h}"{cur if h == active else ""}>{t}</a></li>' for h, t, w in NAV)
    return f"""{sprite()}
<a class="skip-link" href="#main">Skip to content</a>
<header class="site-header">
  <div class="wrap nav">
    <a class="brand" href="{pre}index.html" aria-label="SWABUD home">
      <img src="{pre}assets/img/logo-wordmark-white.svg" alt="SWABUD" width="148" height="22">
    </a>
    <nav class="nav-menu" id="nav-menu" aria-label="Main">
      <ul class="nav-links">{links}</ul>
      <div class="nav-menu-auth" data-auth-out><a class="btn btn-lime btn-block" href="{pre}login.html">{icon("user")}Sign in or create an account</a></div>
      <div class="nav-menu-auth" data-auth-in><a class="btn btn-navy btn-block" href="{pre}profile.html">{icon("compass")}Open my dashboard</a></div>
      <div class="nav-menu-auth" data-install hidden><button class="btn btn-ghost btn-block" type="button" data-install-btn>{icon("download")}Install the SWABUD app</button></div>
    </nav>
    <div class="nav-tools">
      <a class="icon-btn nav-saved" href="{pre}profile.html#saved" data-auth-in aria-label="Saved opportunities and tracker">{icon("bookmark")}<span class="count" data-saved-count hidden>0</span></a>
      <button class="icon-btn theme-toggle" type="button" aria-label="Switch between light and dark mode" title="Light or dark mode"><span class="i-moon">{icon("moon")}</span><span class="i-sun">{icon("sun")}</span></button>
      <a class="btn btn-lime btn-sm nav-signin" href="{pre}login.html" data-auth-out>Sign in</a>
      <a class="nav-user" href="{pre}profile.html" data-auth-in title="My dashboard"><span class="avatar" data-avatar></span><span class="nav-user-name">Dashboard</span></a>
      <button class="nav-toggle" type="button" aria-expanded="false" aria-controls="nav-menu">{icon("menu")}Menu</button>
    </div>
  </div>
</header>
{appbar(path, pre, title, o)}
{"" if o else tabbar(path, pre)}
"""

def footer(pre):
    soc = "".join(ext(u, icon(i) + f'<span class="visually-hidden">{n}</span>') for n, u, i, _ in SITE["social"])
    return f"""
<footer class="site-footer navy">
  <div class="navy-pattern"></div>
  <div class="wrap">
    <div class="foot-grid">
      <div class="foot-brand">
        <img src="{pre}assets/img/logo-lockup-white.svg" alt="SWABUD: Discover. Connect. Grow." width="220" height="46">
        <p>Verified hackathons, CTFs, internships, jobs, scholarships, events, courses and volunteering for students in Nepal, in one place.</p>
        <div class="foot-mail"><code id="foot-email">{SITE['email']}</code><button class="copy-btn" type="button" data-copy="{SITE['email']}" data-copy-target="#foot-email" data-copy-done="Email address copied">Copy</button></div>
        <div class="socials">{soc}</div>
      </div>
      <div>
        <h2>Explore</h2>
        <ul>
          <li><a href="{pre}opportunities.html">All opportunities</a></li>
          <li><a href="{pre}opportunities.html#hackathons">Hackathons</a></li>
          <li><a href="{pre}opportunities.html#ctf">CTFs</a></li>
          <li><a href="{pre}opportunities.html#scholarships">Scholarships</a></li>
          <li><a href="{pre}tools.html">Student tools</a></li>
          <li><a href="{pre}passport.html">SWABUD Passport</a></li>
          <li><a href="{pre}calendar.html">Deadline calendar</a>{LOCK_TAG}</li>
          <li><a href="{pre}sources.html">Opportunity sources</a>{LOCK_TAG}</li>
          <li><a href="{pre}learn.html">Learning paths</a>{LOCK_TAG}</li>
          <li><a href="{pre}career.html">Career guides</a>{LOCK_TAG}</li>
        </ul>
      </div>
      <div>
        <h2>Your account</h2>
        <ul>
          <li data-auth-out><a href="{pre}signup.html">Create a free account</a></li>
          <li data-auth-out><a href="{pre}login.html">Sign in</a></li>
          <li><a href="{pre}profile.html">My dashboard</a></li>
          <li><a href="{pre}profile.html#saved">Saved and tracker</a></li>
          <li><a href="{pre}submit.html">Submit an opportunity</a></li>
          <li><a href="{pre}index.html#alerts">Weekly alerts</a></li>
        </ul>
      </div>
      <div>
        <h2>Get involved</h2>
        <ul>
          <li><a href="{pre}index.html#partners">Partners</a></li>
          <li><a href="{pre}join.html">Join SWABUD</a></li>
          <li><a href="{pre}contact.html">Contact us</a></li>
        </ul>
      </div>
      <div>
        <h2>SWABUD</h2>
        <ul>
          <li><a href="{pre}about.html">About</a></li>
          <li><a href="{pre}editorial-policy.html">How we verify</a></li>
          <li><a href="{pre}privacy.html">Privacy policy</a></li>
          <li><a href="{pre}terms.html">Terms of use</a></li>
          <li><a href="{pre}feed.xml">RSS feed</a></li>
        </ul>
      </div>
    </div>
    <div class="foot-bottom">
      <span>&copy; <span data-year>{BUILD_DATE.year}</span> SWABUD · swabud.tech · Discover. Connect. Grow. <span class="bs-today" data-bs-today hidden></span></span>
      <span>Opportunities are run by their organizers. Always confirm details on the official site before applying.</span>
    </div>
  </div>
</footer>
<script src="{pre}assets/js/main.js?v={VER}" defer></script>
<script src="{pre}assets/js/nepali-date.js?v={VER}" defer></script>
<script src="{pre}assets/js/auth.js?v={VER}" defer></script>
<script src="{pre}assets/js/member.js?v={VER}" defer></script>
<script src="{pre}assets/js/live.js?v={VER}" defer></script>
{{extra_js}}</body>
</html>
"""

# Security rules. GitHub Pages ignores the _headers file, so each page carries its own Content-Security-Policy.
# Inline data scripts (window.SWABUD_... = {...}) are allowed by their exact SHA-256 fingerprint, nothing else inline runs.
# frame-ancestors can't be set this way; theme.js refuses to show a page inside another site's frame instead.
CSP = ("default-src 'self'; script-src 'self' https://cdn.jsdelivr.net{hashes}; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; "
       "font-src 'self' https://fonts.gstatic.com; img-src 'self' data: blob: https://*.googleusercontent.com; "
       "connect-src 'self' https://formsubmit.co https://*.supabase.co wss://*.supabase.co; base-uri 'self'; "
       "form-action 'self' https://formsubmit.co; object-src 'none'; upgrade-insecure-requests")

def security_meta(html):
    inline = re.findall(r"<script>(.*?)</script>", html, re.S)
    hashes = "".join(" 'sha256-" + base64.b64encode(hashlib.sha256(x.encode("utf-8")).digest()).decode() + "'" for x in inline)
    return (f'<meta http-equiv="Content-Security-Policy" content="{CSP.format(hashes=hashes)}">\n'
            '<meta name="referrer" content="strict-origin-when-cross-origin">\n')

def page(path, title, desc, body, active="", pre="", jsonld=None, noindex=False, page_id="", scripts=(), opp=None):
    extra = "".join(f'<script src="{pre}assets/js/{s}?v={VER}" defer></script>\n' for s in scripts)
    html = (head(title, desc, path, pre, jsonld, noindex, page_id) + header(active, pre, path, title, opp) + f'<main id="main">{body}</main>'
            + footer(pre).replace("{extra_js}", extra))
    html = html.replace('<meta charset="utf-8">\n', '<meta charset="utf-8">\n' + security_meta(html), 1)
    out = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        f.write(html)
    return path

def app_page(path, title, desc, kind, nav, body, page_id, scripts=(), phone=""):
    """Dashboards (profile.html, admin.html): their own app layout with a sidebar and a top bar,
    without the public site's header and footer. Same scripts as every other page."""
    label = {"student": "Dashboard", "admin": "Admin"}[kind]
    extra = "".join(f'<script src="assets/js/{s}?v={VER}" defer></script>\n' for s in scripts)
    html = head(title, desc, path, "", None, True, page_id) + f"""{sprite()}
<a class="skip-link" href="#main">Skip to content</a>
{phone}
<div class="app" data-app="{kind}">
  <aside class="app-side" id="app-side" aria-label="{label} menu">
    <div class="app-brand">
      <a href="index.html" aria-label="SWABUD home"><img src="assets/img/logo-wordmark-white.svg" alt="SWABUD" width="124" height="18"></a>
      <span class="app-badge">{label}</span>
    </div>
    <nav class="app-nav" aria-label="{label} sections">{nav}</nav>
    <div class="app-side-foot">
      <a class="app-link" href="opportunities.html">{icon("search")}Browse opportunities</a>
      <a class="app-link" href="index.html">{icon("globe")}Back to swabud.tech</a>
      <button class="app-link" type="button" data-signout data-auth-in>{icon("logout")}Sign out</button>
    </div>
  </aside>
  <div class="app-scrim" data-app-close hidden></div>
  <div class="app-main">
    <header class="app-top">
      <button class="app-menu" type="button" aria-controls="app-side" aria-expanded="false" data-app-menu>{icon("menu")}<span class="visually-hidden">Open menu</span></button>
      <a class="app-top-brand" href="index.html" aria-label="SWABUD home"><img class="logo-on-light" src="assets/img/logo-wordmark.svg" alt="SWABUD" width="110" height="16"><img class="logo-on-dark" src="assets/img/logo-wordmark-white.svg" alt="SWABUD" width="110" height="16"></a>
      <div class="app-top-title" id="app-top-title">{e(title)}</div>
      <div class="app-top-tools">
        <span class="app-top-extra" id="app-top-extra"></span>
        <button class="icon-btn theme-toggle" type="button" aria-label="Switch between light and dark mode" title="Light or dark mode"><span class="i-moon">{icon("moon")}</span><span class="i-sun">{icon("sun")}</span></button>
        <span class="app-user" data-auth-in><span class="avatar" data-avatar></span><span class="app-user-name" data-user-name></span></span>
      </div>
    </header>
    <main id="main" class="app-content">{body}</main>
  </div>
</div>
{tabbar(path, "") if phone else ""}
<script src="assets/js/main.js?v={VER}" defer></script>
<script src="assets/js/nepali-date.js?v={VER}" defer></script>
<script src="assets/js/auth.js?v={VER}" defer></script>
<script src="assets/js/member.js?v={VER}" defer></script>
<script src="assets/js/live.js?v={VER}" defer></script>
{extra}</body>
</html>
"""
    html = html.replace('<meta charset="utf-8">\n', '<meta charset="utf-8">\n' + security_meta(html), 1)
    with open(os.path.join(ROOT, path), "w", encoding="utf-8") as f:
        f.write(html)
    return path

def page_head(eyebrow, h1, lead, crumbs=None, extra=""):
    cr = ""
    if crumbs:
        parts = [f'<a href="{h}">{e(t)}</a>' if h else f'<span aria-current="page">{e(t)}</span>' for h, t in crumbs]
        cr = '<nav class="crumbs" aria-label="Breadcrumb">' + '<span aria-hidden="true">/</span>'.join(parts) + "</nav>"
    return f"""<section class="page-head navy">
  <div class="wrap">
    {cr}
    <h1>{h1}</h1>
    {f'<p>{lead}</p>' if lead else ''}
    {extra}
  </div>
</section>"""

# ---------------------------------------------------------------- forms
def honeypot():
    return '<div class="hp" aria-hidden="true"><label>Leave this empty<input type="text" name="_honey" tabindex="-1" autocomplete="off"></label></div>'

def consent(fid, pre=""):
    return (f'<label class="check full" for="{fid}"><input type="checkbox" id="{fid}" name="consent" value="yes" required>'
            f'<span>I agree that SWABUD may store these details and contact me about this message, as described in the <a href="{pre}privacy.html">privacy policy</a>. (required)</span></label>')

def form_result():
    return f"""<div class="form-result" role="status" hidden>
  <div class="ok" hidden><strong>{icon("check")}<span data-result-title>Sent</span></strong><p data-result-text></p></div>
  <div class="fallback" hidden>
    <p data-fallback-text></p>
    <pre data-fallback-body></pre>
    <div class="actions"><a class="btn btn-navy btn-sm" data-fallback-mail href="mailto:{SITE['email']}">{icon("mail")}Open in my email app</a><button class="btn btn-ghost btn-sm" type="button" data-copy-from-result>Copy text</button></div>
    <p class="hint">Send to <code>{SITE['email']}</code>.</p>
  </div>
</div>"""

def opts(items, placeholder=None):
    o = f'<option value="">{e(placeholder)}</option>' if placeholder else ""
    return o + "".join(f"<option>{e(x)}</option>" for x in items)

# ---------------------------------------------------------------- components
def save_btn(o, cls="save-btn"):
    return (f'<button class="{cls}" type="button" data-auth-in data-save="{o["slug"]}" aria-pressed="false" aria-label="Save {e(o["title"])}">'
            f'{icon("bookmark")}<span data-save-label>Save</span></button>')

def lock_card(title, text, perks, nxt, pre="", cls=""):
    """Shown to visitors in place of member-only content."""
    li = "".join(f"<li>{icon('check')}<span>{p}</span></li>" for p in perks)
    return f"""<div class="lock-card visitors-only {cls}">
  <span class="lock-badge">{icon("lock")}Members only · free</span>
  <h2>{title}</h2>
  <p>{text}</p>
  {f'<ul class="lock-perks">{li}</ul>' if perks else ''}
  <div class="gate-actions">
    <button class="btn btn-google" type="button" data-google-signin data-next="{nxt}">{GOOGLE_G}Continue with Google</button>
    <a class="btn btn-lime" href="{pre}signup.html" data-set-next="{nxt}">{icon("user")}Create a free account</a>
    <a class="btn btn-ghost" href="{pre}login.html" data-set-next="{nxt}">Sign in</a>
  </div>
</div>"""

# ---------------------------------------------------------------- where in Nepal, and is it paid
PROVINCES = [("koshi", "Koshi"), ("madhesh", "Madhesh"), ("bagmati", "Bagmati"), ("gandaki", "Gandaki"),
             ("lumbini", "Lumbini"), ("karnali", "Karnali"), ("sudurpashchim", "Sudurpashchim")]
# Cities shown on the map. (id, name, province, latitude, longitude, words that place a listing there: the city, its old names, its district)
CITIES = [
    ("kathmandu", "Kathmandu", "bagmati", 27.7172, 85.3240, "kathmandu baneshwor budhanilkantha bagbazar"),
    ("lalitpur", "Lalitpur", "bagmati", 27.6644, 85.3188, "lalitpur patan pulchowk kirtipur"),
    ("bhaktapur", "Bhaktapur", "bagmati", 27.6710, 85.4298, "bhaktapur changunarayan suryabinayak"),
    ("bharatpur", "Bharatpur (Chitwan)", "bagmati", 27.6833, 84.4333, "chitwan bharatpur"),
    ("hetauda", "Hetauda", "bagmati", 27.4284, 85.0322, "hetauda makwanpur"),
    ("dhulikhel", "Dhulikhel", "bagmati", 27.6253, 85.5561, "dhulikhel kavre banepa"),
    ("chautara", "Chautara (Sindhupalchok)", "bagmati", 27.7766, 85.7147, "chautara sindhupalchok sindhupalchowk helambu melamchi"),
    ("bidur", "Bidur (Nuwakot)", "bagmati", 27.9000, 85.1500, "bidur nuwakot"),
    ("biratnagar", "Biratnagar", "koshi", 26.4525, 87.2718, "biratnagar morang"),
    ("itahari", "Itahari", "koshi", 26.6646, 87.2718, "itahari sunsari"),
    ("dharan", "Dharan", "koshi", 26.8065, 87.2846, "dharan"),
    ("damak", "Damak (Jhapa)", "koshi", 26.6600, 87.7000, "damak jhapa birtamod"),
    ("ilam", "Ilam", "koshi", 26.9094, 87.9282, "ilam"),
    ("dhankuta", "Dhankuta", "koshi", 26.9830, 87.3214, "dhankuta"),
    ("diktel", "Diktel (Khotang)", "koshi", 27.2130, 86.7940, "diktel khotang"),
    ("janakpur", "Janakpur", "madhesh", 26.7288, 85.9263, "janakpur dhanusha dhanusa"),
    ("jaleshwar", "Jaleshwar (Mahottari)", "madhesh", 26.6500, 85.8000, "jaleshwar mahottari bardibas"),
    ("birgunj", "Birgunj", "madhesh", 27.0104, 84.8770, "birgunj parsa"),
    ("rajbiraj", "Rajbiraj", "madhesh", 26.5397, 86.7500, "rajbiraj saptari"),
    ("lahan", "Lahan", "madhesh", 26.7200, 86.4800, "lahan siraha"),
    ("kalaiya", "Kalaiya", "madhesh", 27.0333, 85.0000, "kalaiya bara"),
    ("pokhara", "Pokhara", "gandaki", 28.2096, 83.9856, "pokhara kaski"),
    ("gorkha", "Gorkha", "gandaki", 28.0000, 84.6333, "gorkha"),
    ("damauli", "Damauli", "gandaki", 27.9667, 84.2667, "damauli tanahun"),
    ("baglung", "Baglung", "gandaki", 28.2667, 83.6000, "baglung"),
    ("butwal", "Butwal", "lumbini", 27.7006, 83.4483, "butwal rupandehi"),
    ("bhairahawa", "Bhairahawa", "lumbini", 27.5000, 83.4500, "bhairahawa siddharthanagar"),
    ("nepalgunj", "Nepalgunj", "lumbini", 28.0500, 81.6167, "nepalgunj banke"),
    ("ghorahi", "Ghorahi (Dang)", "lumbini", 28.0333, 82.4833, "ghorahi dang"),
    ("tulsipur", "Tulsipur", "lumbini", 28.1300, 82.3000, "tulsipur"),
    ("tansen", "Tansen", "lumbini", 27.8667, 83.5500, "tansen palpa"),
    ("kapilvastu", "Kapilvastu", "lumbini", 27.5667, 83.0500, "kapilvastu taulihawa"),
    ("birendranagar", "Birendranagar (Surkhet)", "karnali", 28.6019, 81.6339, "birendranagar surkhet"),
    ("jumla", "Jumla", "karnali", 29.2747, 82.1838, "jumla"),
    ("dhangadhi", "Dhangadhi", "sudurpashchim", 28.6833, 80.6000, "dhangadhi kailali"),
    ("mahendranagar", "Mahendranagar", "sudurpashchim", 28.9640, 80.1830, "mahendranagar kanchanpur bhimdatta"),
    ("dadeldhura", "Dadeldhura", "sudurpashchim", 29.3000, 80.5833, "dadeldhura"),
    ("dipayal", "Dipayal (Doti)", "sudurpashchim", 29.2600, 80.9400, "dipayal silgadhi doti"),
]
VALLEY = {"kathmandu", "lalitpur", "bhaktapur"}
ACROSS_WORDS = ("across nepal", "anywhere in nepal", "your college", "your campus", "district chapters", "one scheme per province")
NP_GEO = {"k": 0.880477353509162, "minx": 70.48977061966323, "miny": -30.447276505923647, "s": 139.4738908364122}  # same projection as _source/data/nepal-provinces.json

def city_xy(lat, lon):
    g = NP_GEO
    return round((lon * g["k"] - g["minx"]) * g["s"], 1), round((-lat - g["miny"]) * g["s"], 1)

def cities_of(o):
    """Cities named in a listing's location, in the order they appear."""
    import re
    loc = o["location"].lower()
    words = set(re.findall(r"[a-z]+", loc))
    found = []
    for c in CITIES:
        pos = [loc.find(w) for w in c[5].split() if w in words]
        if pos: found.append((min(pos), c))
    return [c for _, c in sorted(found)]

def place(o):
    """Tokens for the "Where can I join from?" filter, and a short label for the card.
    Tokens: anywhere (online, or open across Nepal), valley, outside (Nepal outside the Kathmandu valley), a province id."""
    loc = o["location"].lower()
    toks, label = set(), ""
    if mode_key(o["mode"]) in ("online", "both"): toks.add("anywhere")
    if o["region"] != "nepal": return toks, label
    if any(w in loc for w in ACROSS_WORDS):
        return toks | {"anywhere", "across", "outside"}, "Across Nepal"
    cs = cities_of(o)
    if not cs: return toks, label
    provs = {c[2] for c in cs}
    toks |= provs
    if any(c[0] in VALLEY for c in cs): toks.add("valley")
    if any(c[0] not in VALLEY for c in cs): toks.add("outside")
    if len(cs) > 1 and len(provs) > 1: return toks, f"{len(cs)} cities"
    if all(c[0] in VALLEY for c in cs): return toks, "Kathmandu valley"
    return toks, dict(PROVINCES)[cs[0][2]] + " Province"

def pay(o):
    """'Paid' or 'Unpaid' for internships and fellowships, only when the listing says so."""
    if o["category"] != "internships": return ""
    t = (o["benefits"] + " " + o["cost"]).lower()
    if "unpaid" in t: return "Unpaid"
    if any(w in t for w in ("stipend", "paid", "allowance", "salary")): return "Paid"
    return ""

def cat_ic(cid):
    return f'<span class="cat-ic">{icon(CAT[cid][4])}</span>'

def card(o, pre):
    c = CAT[o["category"]]
    search = " ".join([o["title"], o["organizer"], o["summary"], c[1], o["location"], o["mode"], REGIONS[o["region"]]]).lower()
    verified = (f'<span class="verified">{icon("check")}Verified {fdate(o["verified"])}</span>' if o["verified"]
                else '<span class="verified">General listing</span>')
    where = o["mode"] if o["location"] in (o["mode"], "Online") else f'{o["mode"]} · {o["location"]}'
    cd = countdown(o)
    free = '<span class="tag tag-free">Free</span>' if o["free"] else ""
    toks, where_label = place(o)
    pay_label = pay(o)
    paid = f'<span class="tag tag-free">{pay_label}</span>' if pay_label == "Paid" else (f'<span class="tag">{pay_label}</span>' if pay_label else "")
    return f"""<article class="opp-card" {data_attrs(o)} data-slug="{o['slug']}" data-cat="{o['category']}" data-mode="{mode_key(o['mode'])}" data-region="{o['region']}" data-free="{'1' if o['free'] else '0'}" data-place="{' '.join(sorted(toks))}" data-paid="{'1' if pay_label == 'Paid' else '0'}" data-level="{e(o['level'])}" data-title="{e(o['title'].lower())}" data-verified="{o['verified']}" data-search="{e(search)}">
  <div class="opp-top"><span class="opp-cat">{cat_ic(o['category'])}<span>{e(c[2])}</span></span>{pill(o)}</div>
  <h3><a href="{pre}opportunities/{o['slug']}.html">{e(o['title'])}</a></h3>
  <p class="opp-org">{e(o['organizer'])}</p>
  <ul class="facts">
    <li>{icon("calendar")}<span>{e(short_when(o))}</span></li>
    <li>{icon("pin")}<span>{e(where)}</span></li>
    <li>{icon("coin")}<span>{e(o['cost'])}</span></li>
  </ul>
  <div class="opp-tags"><span class="tag">{e(where_label or REGIONS[o['region']])}</span><span class="tag">{e(o['level'])}</span>{free}{paid}</div>
  <div class="opp-foot">{verified}<span class="countdown" data-countdown{'' if cd else ' hidden'}>{cd}</span>{save_btn(o)}</div>
</article>"""

def source_card(s):
    return f"""<a class="source-card" href="{e(s['url'])}" target="_blank" rel="noopener noreferrer">
  <span class="row"><strong>{e(s['name'])}</strong><span class="tag">{e(s['tag'])}</span></span>
  <p>{e(s['desc'])}</p>
  <span class="domain">{e(domain(s['url']))}{icon("external")}</span>
</a>"""

def counts():
    live = [o for o in OPPS if status_now(o) != "closed"]
    return {
        "open": sum(1 for o in OPPS if status_now(o) in ("open", "closing", "rolling")),
        "nepal": sum(1 for o in live if o["region"] == "nepal"),
        "free": sum(1 for o in live if o["free"]),
        "total": len(live),
    }

# ---------------------------------------------------------------- pages
def partner_cards(pre=""):
    out = ""
    for p in PARTNERS:
        inner = f"""<span class="partner-logo"><img src="{pre}{p['logo']}" alt="{e(p['name'])} logo" width="640" height="358"></span>
  <span class="partner-body"><span class="tag">{e(p['type'])}</span><strong>{e(p['name'])} ({e(p['short'])})</strong><span>{e(p['desc'])}</span>
  <span class="partner-place">{icon("pin")}{e(p['place'])}</span></span>"""
        out += ext(p["url"], inner, "partner-card") if p["url"] else f'<div class="partner-card">{inner}</div>'
    out += f"""<a class="partner-card partner-cta" href="{pre}contact.html#contact-form">
  <span class="partner-logo partner-logo-empty">{icon("users")}</span>
  <span class="partner-body"><span class="tag">Open</span><strong>Your community or company here</strong><span>Student clubs, colleges, companies and event organizers can partner with SWABUD to reach students across Nepal.</span>
  <span class="link-arrow">Become a partner {icon("arrow")}</span></span>
</a>"""
    return out

BOARD_TABS = [("all", "All", ""), ("open", "Open now", "open"), ("closing", "Closing soon", "closing"), ("live", "Happening now", "live"),
              ("upcoming", "Upcoming", "upcoming"), ("rolling", "Always open", "")]
BOARD_GROUPS = {"all": lambda s: s != "closed", "open": lambda s: s in ("open", "closing", "rolling"), "closing": lambda s: s == "closing",
                "live": lambda s: s == "live", "upcoming": lambda s: s in ("upcoming", "recurring"), "rolling": lambda s: s == "rolling"}

def clip(t, n):
    """Shorten text to about n characters at a word boundary."""
    t = t.strip().rstrip(".")
    if len(t) <= n: return t
    return t[:n].rsplit(" ", 1)[0].rstrip(",;:") + "…"

def short_where(o):
    """A place name short enough for one line: Online, a city, Across Nepal or a country."""
    if mode_key(o["mode"]) == "online": return "Online"
    toks, label = place(o)
    cs = cities_of(o)
    if o["region"] == "nepal":
        if label == "Across Nepal": return label
        if len(cs) == 1: return cs[0][1] + (" + online" if mode_key(o["mode"]) == "both" else "")
        return label or "Nepal"
    last = o["location"].split(" (")[0].split(",")[-1].strip()
    return (last or REGIONS[o["region"]])[:32]

def board_row(o):
    """One line on the home page board: date, title, who and where, status and countdown, save."""
    c = CAT[o["category"]]
    s, target, verb, _ = phase(o)
    if target:
        x = target.date()
        when = f'<span class="ob-date"><small>{e(verb)}</small><b>{x.day}</b><small>{x.strftime("%b")}</small></span>'
    else:
        when = f'<span class="ob-date ob-date-any" title="No fixed deadline">{icon("clock")}<small>{ {"rolling": "Any time", "recurring": "Yearly"}.get(s, "Ongoing") }</small></span>'
    where = short_where(o)
    cost = "Free" if o["free"] else (pay(o) or clip(o["cost"].split(". ")[0].split(" (")[0], 34))
    cd = countdown(o)
    return f"""<li class="ob-row" {data_attrs(o)} data-slug="{o['slug']}" data-cat="{o['category']}">
  {when}
  <div class="ob-main">
    <p class="ob-cat">{cat_ic(o['category'])}{e(c[2])}</p>
    <h3><a href="opportunities/{o['slug']}.html">{e(o['title'])}</a></h3>
    <p class="ob-meta"><span>{e(o['organizer'])}</span><span>{icon("pin")}{e(where)}</span><span>{icon("coin")}{e(cost)}</span></p>
  </div>
  <div class="ob-status">{pill(o)}<span class="countdown" data-countdown{'' if cd else ' hidden'}>{cd}</span></div>
  <div class="ob-save">{save_btn(o)}</div>
</li>"""

def hero_card(o):
    """A glass card in the home page hero: one of the next three deadlines, with a live countdown."""
    s_, target, verb, _ = phase(o)
    x = target.date()
    left = target - NOW
    d_, h_ = max(0, left.days), max(0, left.seconds // 3600)
    m_ = max(0, (left.seconds % 3600) // 60)
    units = "".join(f'<span><b data-u="{k}">{v:02d}</b><small>{lbl}</small></span>' for k, v, lbl in (("d", d_, "days"), ("h", h_, "hrs"), ("m", m_, "min")))
    return f"""<li class="hero-card" {data_attrs(o)} data-cat="{o['category']}">
  <span class="hc-tag">{cat_ic(o['category'])}{e(CAT[o['category']][2])}<span>{e(short_where(o))}</span></span>
  <h3><a href="opportunities/{o['slug']}.html">{e(o['title'])}</a></h3>
  <p class="hc-org">{e(o['organizer'])}</p>
  <span class="hc-units" data-hc-units>{units}</span>
  <span class="hc-when"><i aria-hidden="true"></i><span data-hc-when>{LABELS.get(s_, s_)}, {e(verb).lower()} {x.day} {x.strftime('%b')}</span></span>
</li>"""

# ---------------------------------------------------------------- phone app screens
def ac_card(o):
    """A card in a sideways-scrolling row on the app Home screen."""
    cd = countdown(o)
    return f"""<li class="ac-card" {data_attrs(o)} data-cat="{o['category']}">
  <span class="ac-top">{cat_ic(o['category'])}<span class="ac-cat">{e(CAT[o['category']][2])}</span></span>
  <h3><a href="opportunities/{o['slug']}.html">{e(o['title'])}</a></h3>
  <p class="ac-org">{e(o['organizer'])}</p>
  <p class="ac-where">{icon("pin")}<span>{e(short_where(o))}</span></p>
  <p class="ac-when">{pill(o)}<span class="countdown" data-countdown{'' if cd else ' hidden'}>{cd}</span></p>
</li>"""

def ar_row(o):
    """A row in a list on the app Home screen."""
    cd = countdown(o)
    return f"""<li class="ar-row" {data_attrs(o)} data-cat="{o['category']}">
  {cat_ic(o['category'])}
  <span class="ar-main"><a href="opportunities/{o['slug']}.html">{e(o['title'])}</a><small>{e(o['organizer'])} · {e(short_where(o))}</small></span>
  <span class="ar-side">{pill(o)}<span class="countdown" data-countdown{'' if cd else ' hidden'}>{cd}</span></span>
</li>"""

def app_home(live, st):
    dated = [o for o in live if phase(o)[1]]
    deadlines = sorted([o for o in dated if phase(o)[0] in ("closing", "open") and phase(o)[2] == "Closes"], key=lambda o: phase(o)[1])[:10]
    happening = sorted([o for o in dated if phase(o)[0] in ("live", "upcoming")], key=lambda o: phase(o)[1])[:10]
    fresh = sorted([o for o in live if o["verified"]], key=lambda o: (o["verified"], o["title"]), reverse=True)[:6]
    cats = "".join(f'<a href="opportunities.html#{cid}" data-cat="{cid}"><span class="cat-ic">{icon(ic)}</span><span>{e(short)}</span></a>' for cid, label, short, desc, ic in CATS)
    near = [("valley", "Kathmandu valley"), ("outside", "Outside the valley"), ("anywhere", "Online or anywhere")] + [(k, n) for k, n in PROVINCES]
    tok = [place(o)[0] for o in live]
    near_html = "".join(f'<a class="ah-place" href="opportunities.html?place={k}"><span>{e(n)}</span><b>{sum(1 for t in tok if k in t)}</b></a>' for k, n in near)
    tools = [("check.html", "shield", "Is it real?", "Scam checker"), ("quote.html", "coin", "Fair price?", "Quote checker"),
             ("demand.html", "pin", "Nepal map", "By province"), ("passport.html", "trophy", "Passport", "Your record")]
    tools_html = "".join(f'<a class="ah-tool" href="{h}"><span class="tool-ic">{icon(i)}</span><strong>{t}</strong><small>{d_}</small></a>' for h, i, t, d_ in tools)
    def sec(title, more_href, more, inner, cls=""):
        link = f'<a href="{more_href}">{more}</a>' if more_href else ""
        return f'<section class="ah-sec {cls}"><div class="ah-head"><h2>{title}</h2>{link}</div>{inner}</section>'
    return f"""<div class="app-home">
  <div class="ah-hello">
    <p class="ah-greet"><span data-auth-in>Namaste, <span data-user-name>friend</span></span><span data-auth-out>Namaste</span></p>
    <h1 class="ah-title">Find your next opportunity</h1>
    <p class="ah-sub"><b data-board-count="open">{st['open']}</b> open now, <b data-board-count="upcoming">{st['upcoming']}</b> coming up, all checked at the source</p>
  </div>
  <a class="ah-search" href="opportunities.html?search">{icon("search")}<span>Search internships, jobs, CTFs</span></a>
  <nav class="ah-cats" aria-label="Categories">{cats}</nav>
  {sec("Next deadlines", "opportunities.html#open", "See all", f'<ol class="ah-rail">{"".join(ac_card(o) for o in deadlines)}</ol>')}
  {sec("Happening now and coming up", "opportunities.html#upcoming", "See all", f'<ol class="ah-rail">{"".join(ac_card(o) for o in happening)}</ol>') if happening else ""}
  <div class="ah-join" data-auth-out>
    <span class="ah-join-ic">{icon("bookmark")}</span>
    <p><strong>Save, track and get reminders</strong><span>A free account keeps every deadline you care about in one place.</span></p>
    <a class="btn btn-lime btn-sm" href="signup.html">Join free</a>
  </div>
  {sec("Near you", "demand.html", "Map", f'<div class="ah-places">{near_html}</div>')}
  {sec("Recently verified", "opportunities.html", "See all", f'<ol class="ah-list">{"".join(ar_row(o) for o in fresh)}</ol>')}
  {sec("Student tools", "tools.html", "All tools", f'<div class="ah-tools">{tools_html}</div>')}
</div>
"""

def build_more():
    """The Menu screen (the Me tab for visitors): account, every page of the site, settings."""
    lock = LOCK_TAG
    def row(h, ic, t, sub="", extra="", who=""):
        small = f"<small>{sub}</small>" if sub else ""
        return f'<li{who}><a class="menu-row" href="{h}"><span class="menu-ic">{icon(ic)}</span><span class="menu-t"><strong>{t}</strong>{small}</span>{extra}{icon("chev")}</a></li>'
    groups = [
        ("Explore", [row("opportunities.html", "compass", "All opportunities", "Search and filter every listing"),
                     row("calendar.html", "calendar", "Deadline calendar", extra=lock), row("ended.html", "clock", "Ended opportunities"),
                     row("sources.html", "globe", "Opportunity sources", extra=lock), row("learn.html", "book", "Learn for free", extra=lock),
                     row("career.html", "idcard", "Career guides", extra=lock)]),
        ("Student tools", [row("check.html", "shield", "Is it real?", "Check an offer or a message for scam signs"),
                           row("quote.html", "coin", "Am I being overcharged?", "Check a consultancy bill against official fees"),
                           row("demand.html", "pin", "Nepal opportunity map", "What's open in every province"),
                           row("poster.html", "list", "Notice-board poster", "Print open opportunities for your college"),
                           row("passport.html", "trophy", "SWABUD Passport", "One link for everything you've done")]),
        ("Your account", [row("profile.html", "compass", "My dashboard", who=" data-auth-in"), row("profile.html#saved", "bookmark", "Saved and tracker", who=" data-auth-in"),
                          row("submit.html", "send", "Submit an opportunity", "Free for organizers and students"),
                          row("index.html#alerts", "mail", "Weekly email alerts")]),
        ("SWABUD", [row("about.html", "heart", "About SWABUD"), row("editorial-policy.html", "check", "How we verify listings"),
                    row("join.html", "users", "Join the team"), row("contact.html", "mail", "Contact us", SITE["email"])]),
        ("Legal", [row("privacy.html", "lock", "Privacy policy"), row("terms.html", "list", "Terms of use"), row("feed.xml", "rss", "RSS feed")]),
    ]
    lists = "".join(f'<h2 class="menu-h">{g}</h2><ul class="menu-list">{"".join(rows)}</ul>' for g, rows in groups)
    soc = "".join(ext(u, icon(i) + f'<span class="visually-hidden">{n}</span>') for n, u, i, _ in SITE["social"])
    body = page_head("Menu", "Menu", "", [("index.html", "Home"), ("", "Menu")]) + f"""
<section class="section more-sec"><div class="wrap more-wrap">
  <div class="me-card" data-auth-out>
    <img class="me-logo" src="assets/img/icon-192.png" alt="" width="56" height="56">
    <h2>Your free SWABUD account</h2>
    <p>Save listings, track every application and get a heads-up before deadlines close.</p>
    <div class="me-actions"><a class="btn btn-lime" href="signup.html">Create a free account</a><a class="btn btn-ghost" href="login.html">Sign in</a></div>
  </div>
  <a class="me-card me-user" href="profile.html" data-auth-in>
    <span class="avatar" data-avatar></span>
    <span class="me-user-t"><strong data-user-name>Your account</strong><small>Open my dashboard</small></span>{icon("chev")}
  </a>
  {lists}
  <h2 class="menu-h">Settings</h2>
  <ul class="menu-list">
    <li><button class="menu-row" type="button" data-theme-switch><span class="menu-ic"><span class="i-moon">{icon("moon")}</span><span class="i-sun">{icon("sun")}</span></span><span class="menu-t"><strong>Dark mode</strong></span><span class="switch" aria-hidden="true"></span></button></li>
    <li data-install hidden><button class="menu-row" type="button" data-install-btn><span class="menu-ic">{icon("download")}</span><span class="menu-t"><strong>Install the SWABUD app</strong><small>Add it to your home screen</small></span>{icon("chev")}</button></li>
    <li data-auth-in><button class="menu-row menu-out" type="button" data-signout><span class="menu-ic">{icon("logout")}</span><span class="menu-t"><strong>Sign out</strong></span></button></li>
  </ul>
  <div class="more-foot">
    <div class="socials">{soc}</div>
    <p>SWABUD · Discover. Connect. Grow.<br>Listings updated {fdate(BUILD_DATE.isoformat())}. Always confirm details on the organizer's official site.</p>
  </div>
</div></section>"""
    return page("more.html", "Menu", "Everything on SWABUD: opportunities, student tools, your account, about and contact.", body, "", noindex=True, page_id="more")

def build_home():
    n = counts()
    live = [o for o in sorted_opps() if status_now(o) != "closed"]
    st = {k: sum(1 for o in live if f(status_now(o))) for k, f in BOARD_GROUPS.items()}
    tabs = "".join(f'<button class="ob-tab" type="button" role="tab" data-board-tab="{k}" aria-selected="{"true" if k == "all" else "false"}" aria-controls="board-list">{label}<span class="ob-count" data-board-count="{k}">{st[k]}</span></button>'
                   for k, label, _ in BOARD_TABS)
    rows = "".join(board_row(o) for o in live)
    cat_counts = {c[0]: sum(1 for o in live if o["category"] == c[0]) for c in CATS}
    tiles = "".join(f"""<li><a href="opportunities.html#{cid}" data-cat="{cid}">
  <span class="cat-ic">{icon(ic)}</span><span class="ci-name">{e(label)}</span><span class="ci-desc">{e(desc)}</span><span class="ci-count">{cat_counts[cid]}<small> open</small></span>
</a></li>""" for cid, label, short, desc, ic in CATS)
    perks = [("bookmark", "Save and track", "Save any listing and follow it from Saved to Applied to Accepted."),
             ("clock", "Deadline heads-up", "See what closes this week and what's new since your last visit."),
             ("list", "Full details", "Official links, how to apply, costs, benefits and the full calendar."),
             ("trophy", "Your Passport", "One shareable page of everything you've done, verified by SWABUD.")]
    perk_html = "".join(f'<li><span class="acct-ic">{icon(i)}</span><span><strong>{e(t)}</strong><span>{e(d_)}</span></span></li>' for i, t, d_ in perks)
    interest = "".join(f'<label class="chip-check"><input type="checkbox" name="interests" value="{e(c[2])}"><span>{e(c[2])}</span></label>' for c in CATS)
    opts_cat = "".join(f'<option value="{c[0]}">{e(c[2])}</option>' for c in CATS)
    upcoming = sorted([o for o in live if phase(o)[1]], key=lambda o: phase(o)[1])[:6]
    hero_cards = "".join(hero_card(o) for o in upcoming[:3])
    hero_cats = "".join(f'<li><a href="opportunities.html#{c[0]}" data-cat="{c[0]}">{icon(c[4])}{e(c[2])}<span>{cat_counts[c[0]]}</span></a></li>' for c in CATS)
    body = app_home(live, st) + f"""
<section class="navy home-hero">
  <div class="glow-bg" aria-hidden="true"></div>
  <div class="wrap hero-center">
    <p class="hero-badge"><b>Live</b><span><span data-board-count="open">{st['open']}</span> open now, <span data-board-count="upcoming">{st['upcoming']}</span> coming up</span></p>
    <h1 class="hero-title">Every opportunity for students in Nepal. <span class="glow-text">One place.</span></h1>
    <p class="hero-lead">Hackathons, internships, jobs, scholarships and events, checked at the official source and counting down in Nepal time.</p>
    <form class="hero-search" id="hero-search" role="search">
      <label class="visually-hidden" for="hero-q">Search opportunities</label>
      <span class="hero-search-field">{icon("search")}<input id="hero-q" name="q" type="search" placeholder="Try: free CTF, AI hackathon, scholarship" autocomplete="off"></span>
      <label class="visually-hidden" for="hero-cat">Category</label>
      <select id="hero-cat" name="cat"><option value="">All categories</option>{opts_cat}</select>
      <button class="btn btn-lime" type="submit">Search</button>
    </form>
    <ul class="hero-cats" aria-label="Browse by category">{hero_cats}</ul>
  </div>
  <div class="wrap"><ol class="hero-cards" aria-label="Next deadlines">{hero_cards}</ol></div>
</section>

<section class="section board-section" id="board"><div class="wrap">
  <div class="section-head"><div><h2>Opportunities</h2><p>Sorted by what needs your attention first. Statuses and countdowns update by themselves in Nepal time.</p></div>
  <a class="link-arrow" href="opportunities.html">Search and filter all {n['total']} {icon("arrow")}</a></div>
  <div class="ob-tabs" role="tablist" aria-label="Filter by status">{tabs}</div>
  <ol class="ob-list" id="board-list">{rows}</ol>
  <p class="ob-empty" data-board-empty hidden>Nothing here right now. Try another tab, or <a href="#alerts">get alerts</a> when new ones open.</p>
  <div class="ob-foot">
    <button class="btn btn-ghost" type="button" data-board-more hidden>{icon("plus")}<span>Show more</span></button>
    <div class="ob-lock visitors-only" data-board-lock hidden>
      <span class="ob-lock-ic">{icon("lock")}</span>
      <p><strong>See all <span data-board-left></span> listings in this list.</strong> Create a free account, or sign in, to see every listing with its official link.</p>
      <a class="btn btn-lime" href="login.html" data-set-next="index.html#board">Sign in, it's free</a>
    </div>
    <a class="link-arrow" href="opportunities.html" data-board-all>Open the full directory {icon("arrow")}</a>
  </div>
</div></section>

<section class="section cat-index-sec"><div class="wrap">
  <div class="section-head"><div><h2>Nine ways in</h2><p>From your first CTF to a fully funded master's degree. The number is what's open or coming up right now.</p></div></div>
  <ol class="cat-index">{tiles}</ol>
</div></section>

<section class="section acct-band" data-auth-out><div class="wrap acct-grid">
  <div>
    <h2>One free account. Every deadline, tracked.</h2>
    <p>Browse as a visitor, or sign up free with Google or email in under a minute. Your own dashboard keeps your saved listings, applications and deadlines in one place.</p>
    <div class="acct-actions">
      <a class="btn btn-lime btn-lg" href="signup.html">Create a free account</a>
      <a class="btn btn-ghost btn-lg" href="login.html">Sign in</a>
    </div>
  </div>
  <ul class="acct-perks">{perk_html}</ul>
</div></section>

{passport_promo()}

<section class="section tools-home"><div class="wrap">
  <div class="section-head"><div><h2>Free student tools</h2><p>Check if an offer is a scam, check a consultancy's bill against official fees, plan an application and more.</p></div>
  <a class="link-arrow" href="tools.html">All student tools {icon("arrow")}</a></div>
  <div class="tool-grid">{tool_cards()}</div>
</div></section>

<section class="section section-alt home-map" id="map"><div class="wrap">
  <div class="section-head"><div><h2>What's happening near you?</h2><p>Every verified opportunity on SWABUD, by province and city. Tap your province to see what's open there, or tell us what's missing.</p></div>
  <a class="link-arrow" href="demand.html">Open the full map {icon("arrow")}</a></div>
  {nepal_map(compact=True)}
</div></section>

<section class="section" id="alerts"><div class="wrap split">
  <div>
    <h2>New opportunities, straight to your inbox</h2>
    <p style="color:var(--muted);margin-top:1rem;max-width:32rem">Tell us what you care about. We'll send a short weekly roundup of verified opportunities and deadline reminders. No spam, and you can unsubscribe any time.</p>
    <div class="join-grid" style="grid-template-columns:1fr;margin-top:1.5rem">{''.join(ext(u, f'{icon(i)}<span><strong>{nm}</strong><span>{e(h)}</span></span>', "join-card") for nm, u, i, h in SITE["social"])}</div>
  </div>
  <form class="form-card" data-form="alerts" data-subject="Alerts signup" novalidate>
    {honeypot()}
    <div class="form-grid">
      <div class="field full"><label for="a-email">Email (required)</label><input class="input" id="a-email" name="email" type="email" required autocomplete="email" placeholder="you@example.com"></div>
      <div class="field"><label for="a-name">First name</label><input class="input" id="a-name" name="name" maxlength="60" autocomplete="given-name"></div>
      <div class="field"><label for="a-where">City or district</label><input class="input" id="a-where" name="location" maxlength="60" placeholder="e.g. Butwal"></div>
      <fieldset class="field full"><legend class="label">I'm interested in</legend><div class="chips">{interest}</div></fieldset>
      {consent("a-consent")}
    </div>
    <p class="error" data-form-error role="alert" hidden></p>
    <button class="btn btn-lime" type="submit" style="margin-top:1.25rem">{icon("send")}Subscribe to alerts</button>
    {form_result()}
  </form>
</div></section>

<section class="section section-alt" id="partners"><div class="wrap">
  <div class="section-head"><div><h2>Built with student communities</h2><p>SWABUD works with communities that share our goal: every student in Nepal should hear about real opportunities in time.</p></div>
  <a class="link-arrow" href="contact.html#contact-form">Partner with SWABUD {icon("arrow")}</a></div>
  <div class="partner-grid">{partner_cards()}</div>
</div></section>

"""
    org = {"@context": "https://schema.org", "@type": "Organization", "name": "SWABUD", "url": SITE["url"], "logo": SITE["url"] + "/assets/img/icon-512.png",
           "email": SITE["email"], "slogan": SITE["tagline"], "sameAs": [s[1] for s in SITE["social"]]}
    site = {"@context": "https://schema.org", "@type": "WebSite", "name": "SWABUD", "url": SITE["url"]}
    return page("index.html", "SWABUD: Verified tech opportunities for students in Nepal",
                "Find verified hackathons, CTFs, internships, jobs, scholarships, tech events, free courses and volunteering for students in Nepal, checked against official sources.",
                body, "", "", [org, site], page_id="home", scripts=("demand.js",))

def featured_opps(n=6):
    """Home page picks: open listings with a date coming up first, one per category where possible, never closed ones."""
    dated = sorted([o for o in OPPS if status_now(o) in ("closing", "open", "upcoming", "live")], key=lambda o: (RANK[status_now(o)], key_date(o)[0] or "9999"))
    picks, cats = [], set()
    for o in dated:
        if o["category"] not in cats and len(picks) < n:
            picks.append(o); cats.add(o["category"])
    for o in dated + [o for o in sorted_opps() if status_now(o) in ("rolling", "recurring") and o["verified"]]:
        if o not in picks and len(picks) < n:
            picks.append(o)
    return picks

def sorted_opps():
    return sorted(OPPS, key=lambda o: (RANK[status_now(o)], key_date(o)[0] or "9999", o["title"]))

def build_directory():
    chips = f'<button class="chip" type="button" data-cat="" aria-pressed="true">{icon("spark")}<span>All</span></button>' + "".join(
        f'<button class="chip" type="button" data-cat="{c[0]}" aria-pressed="false">{icon(c[4])}<span>{e(c[2])}</span></button>' for c in CATS)
    live = [o for o in sorted_opps() if status_now(o) != "closed"]
    n_ended = len(OPPS) - len(live)
    cards = "".join(card(o, "") for o in live)
    levels = sorted({o["level"] for o in live})
    lock_counts = [(c[1], sum(1 for o in live if o["category"] == c[0])) for c in CATS]
    body = page_head("Opportunities", "Every opportunity, checked at the source", f"{len(live)} listings across {len(CATS)} categories, free and paid. Each one links to the organizer's own page, and statuses and countdowns update by themselves in Nepal time.",
                     [("index.html", "Home"), ("", "Opportunities")]) + f"""
<section class="section" style="padding-top:2rem"><div class="wrap">
  <div class="filters" role="search">
    <div class="filter-bar">
      <div class="field field-search"><label class="visually-hidden" for="f-q">Search</label><span class="search-box">{icon("search")}<input class="input" id="f-q" type="search" placeholder="Try: free online CTF for beginners" autocomplete="off" enterkeyhint="search"></span></div>
      <button class="filter-open" type="button" aria-controls="filter-sheet" aria-expanded="false" data-sheet-open>{icon("sliders")}<span>Filters</span><b class="filter-n" data-filter-n hidden>0</b></button>
    </div>
    <div class="chips chip-row" role="group" aria-label="Category">{chips}</div>
    <div class="filter-sheet" id="filter-sheet" aria-label="Filters">
      <div class="sheet-head"><span class="sheet-grab" aria-hidden="true"></span><h2>Filters</h2><button class="icon-btn" type="button" data-sheet-close aria-label="Close filters">{icon("close")}</button></div>
      <div class="filter-row">
        <div class="field"><label for="f-place">Join from</label><select class="input" id="f-place"><option value="all">Anywhere in Nepal or online</option><option value="anywhere">Online or across Nepal</option><option value="outside">Outside the Kathmandu valley</option><option value="valley">Kathmandu valley</option>{''.join(f'<option value="{k}">{n} Province</option>' for k, n in PROVINCES)}</select></div>
        <div class="field members-only"><label for="f-status">Status</label><select class="input" id="f-status"><option value="all">Any status</option><option value="open">Open now</option><option value="closing">Closing soon (7 days)</option><option value="live">Happening now</option><option value="upcoming">Upcoming</option></select></div>
        <div class="field members-only"><label for="f-region">Where</label><select class="input" id="f-region"><option value="all">Anywhere</option><option value="nepal">In Nepal</option><option value="online">Online</option><option value="abroad">Abroad</option></select></div>
        <div class="field members-only"><label for="f-level">Level</label><select class="input" id="f-level"><option value="all">Any level</option>{''.join(f'<option>{e(l)}</option>' for l in levels)}</select></div>
        <div class="field members-only"><label for="f-sort">Sort by</label><select class="input" id="f-sort"><option value="deadline">Next date</option><option value="verified">Recently verified</option><option value="az">A to Z</option></select></div>
      </div>
      <div class="filter-toggles">
        <label class="toggle members-only" for="f-free"><input type="checkbox" id="f-free"><span>Free only</span></label>
        <label class="toggle" for="f-paid"><input type="checkbox" id="f-paid"><span>Paid internships</span></label>
        <p class="sheet-note visitors-only">{icon("lock")}<span>Sign in for status, level, cost and sort filters.</span></p>
      </div>
      <div class="sheet-foot"><button class="btn btn-ghost" type="button" data-sheet-clear>Clear all</button><button class="btn btn-lime" type="button" data-sheet-close data-sheet-show>Show results</button></div>
    </div>
  </div>
  <div class="sheet-scrim" data-sheet-close hidden></div>
  <p class="understood" id="f-understood" aria-live="polite" hidden></p>
  <div class="result-bar"><span>Showing <strong id="result-count">{len(live)} opportunities</strong></span><span class="result-tools"><button class="btn btn-ghost btn-sm" type="button" data-post-roundup>{icon("instagram")}Make a deadlines post</button><button class="btn btn-ghost btn-sm" id="f-reset" type="button">Clear filters</button></span></div>
  <div class="card-grid" id="directory">{cards}</div>
  <div class="more-row members-only"><button class="btn btn-ghost" id="show-more" type="button" hidden>{icon("plus")}<span>Show more</span></button></div>
  {f'<p class="ended-link"><a class="link-arrow" href="ended.html">See {n_ended} opportunities that have ended {icon("arrow")}</a></p>' if n_ended else ""}
  {lock_card(f"See all {len(live)} opportunities, free", f'<span data-lock-more>You are seeing a preview.</span> Members get every listing with filters by status, place, level and cost, plus official links, how-to-apply steps, the deadline calendar and a personal tracker.',
             [f"{n} {lab}" for lab, n in lock_counts], "opportunities.html", "", "dir-lock")}
  <div class="empty" id="empty" hidden>
    <h3>No opportunities match these filters</h3>
    <p>Try another category or status, or tell us about an opportunity we should list.</p>
    <a class="btn btn-navy" href="submit.html">Submit an opportunity</a>
  </div>
</div></section>"""
    return page("opportunities.html", "Opportunities", "Browse verified hackathons, CTFs, fellowships, scholarships, events, courses, volunteering and student programmes open to students in Nepal.", body, "opportunities.html", scripts=("data.js", "postmaker.js"))

def build_ended():
    """ended.html: listings whose dates have passed. They leave the main list but keep their pages and links."""
    ended = sorted([o for o in OPPS if status_now(o) == "closed"], key=lambda o: o["end"] or o["start"] or o["deadline"] or "0", reverse=True)
    cards = "".join(card(o, "") for o in ended)
    body = page_head("Opportunities", "Opportunities that have ended",
                     f"{len(ended)} listings whose deadline or event date has passed. Many run every year, so they are kept here for reference. For what you can apply to now, see all open opportunities.",
                     [("index.html", "Home"), ("opportunities.html", "Opportunities"), ("", "Ended")]) + f"""
<section class="section" style="padding-top:2rem"><div class="wrap">
  {f'<div class="card-grid">{cards}</div>' if ended else '<div class="empty"><h3>Nothing has ended yet</h3></div>'}
  <p class="ended-link"><a class="link-arrow" href="opportunities.html">Browse open opportunities {icon("arrow")}</a></p>
</div></section>"""
    return page("ended.html", "Ended opportunities", "Hackathons, scholarships, events and programmes for students in Nepal whose dates have passed, kept for reference.", body, "opportunities.html")

# ---------------------------------------------------------------- "Is this real?" checker (check.html, assets/js/check.js)
CHECK_GENERIC = ["google.com", "forms.gle", "goo.gl", "github.com", "github.io", "gitlab.com", "linktr.ee", "facebook.com", "fb.com", "fb.me", "instagram.com",
                 "linkedin.com", "devpost.com", "unstop.com", "eventbrite.com", "lu.ma", "youtube.com", "youtu.be", "t.me", "discord.gg", "discord.com",
                 "notion.site", "notion.so", "typeform.com", "x.com", "twitter.com", "medium.com", "meetup.com", "community.dev", "wordpress.com",
                 "blogspot.com", "wixsite.com", "canva.site", "vercel.app", "netlify.app", "pages.dev", "web.app", "firebaseapp.com", "tiktok.com",
                 "whatsapp.com", "wa.me", "dev.to", "substack.com", "hackerearth.com", "hackerrank.com", "kaggle.com", "ctftime.org", "coursera.org",
                 "edx.org", "udemy.com", "freecodecamp.org", "microsoft.com", "amazon.com", "aws.amazon.com", "cloud.google.com"]
CHECK_SHORT = ["bit.ly", "tinyurl.com", "cutt.ly", "rb.gy", "t.ly", "is.gd", "shorturl.at", "rebrand.ly", "ow.ly", "tiny.cc", "s.id", "rotf.lol"]
CHECK_COMMON = {"google", "microsoft", "nepal", "college", "university", "hackathon", "events", "school", "global", "world", "youth", "online",
                "students", "student", "program", "programs", "international", "community", "github", "facebook", "foundation", "institute",
                "summer", "codes", "network", "official", "edu", "gov", "careers", "embassy", "europa", "jobs"}

def check_data():
    from urllib.parse import urlsplit
    def split(u):
        x = urlsplit(u if "://" in u else "https://" + u)
        return x.netloc.lower().removeprefix("www."), (x.path or "/")
    def base(h):
        p = h.split(".")
        if len(p) >= 3 and len(p[-1]) == 2 and p[-2] in ("com", "edu", "org", "gov", "net", "ac", "co", "mil"): return ".".join(p[-3:])
        return ".".join(p[-2:])
    official, brands, seen = [], {}, set()
    items = [(o["link"], o["title"], f"opportunities/{o['slug']}.html") for o in OPPS if o["link"].startswith("http")]
    items += [(it["url"], it["name"], "") for g in SOURCES for it in g["items"]]
    for url, title, page_url in items:
        h, path = split(url)
        if not h or (h, path) in seen: continue
        seen.add((h, path))
        official.append({"h": h, "p": path if any(h == g or h.endswith("." + g) for g in CHECK_GENERIC) else "/", "t": title, "u": page_url})
        b = base(h); lab = b.split(".")[0]
        if b not in CHECK_GENERIC and len(lab) >= 5 and lab not in CHECK_COMMON: brands[lab] = b
    return {"official": official, "brands": [{"l": l, "b": b} for l, b in sorted(brands.items())], "generic": CHECK_GENERIC, "short": CHECK_SHORT}

def build_check():
    examples = [
        ("A fake 'scholarship fee' message", "Congratulations! You have been selected for the Chevening Scholarship 2027. Pay the processing fee of Rs 25,000 within 24 hours to confirm your seat. Contact our agent on WhatsApp 9812345678. Visit chevening-scholarship-nepal.com"),
        ("A UAE free-zone college offer", "Study in Dubai! Admission open at an Ajman free zone university. 100% visa guarantee, only 5 seats left. Our consultancy processes your file in 7 days."),
        ("A real official link", "https://www.chevening.org/scholarships/"),
    ]
    ex_btns = "".join(f'<button class="btn btn-ghost btn-sm" type="button" data-check-example="{e(t)}">{e(lbl)}</button>' for lbl, t in examples)
    data = json.dumps(check_data(), ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    body = page_head("Stay safe", "Is this opportunity real?",
                     "Got a scholarship message, an internship offer, a poster or a link and not sure about it? Paste it here. We compare it with the official sites SWABUD has verified and look for the warning signs used in student scams in Nepal.",
                     [("index.html", "Home"), ("tools.html", "Student tools"), ("", "Is it real?")]) + f"""
<section class="section" style="padding-top:2rem"><div class="wrap ck-wrap">
  <form class="form-card ck-form" id="check-form" novalidate>
    <label class="label" for="check-text">Paste the link, message or offer</label>
    <textarea class="input" id="check-text" rows="7" maxlength="5000" placeholder="For example: a WhatsApp message, an email, the text on a poster, or a link like https://..."></textarea>
    <div class="ck-row"><button class="btn btn-lime" type="submit">{icon("shield")}Check it</button>
    <span class="ck-private">{icon("lock")}Checked on your device. Nothing you paste is sent or saved.</span></div>
    <div class="ck-examples"><span>Try an example:</span>{ex_btns}</div>
  </form>
  <div class="ck-result" id="check-result" aria-live="polite" hidden></div>
  <div class="ck-signs">
    <h2>Five signs an opportunity is fake</h2>
    <ul class="checklist">
      <li>{icon("check")}<span>You must pay to "reserve a seat", "process" a scholarship or "confirm your selection".</span></li>
      <li>{icon("check")}<span>It guarantees a visa, a job or a selection.</span></li>
      <li>{icon("check")}<span>It asks for citizenship copies, bank details, passwords or OTP codes by chat.</span></li>
      <li>{icon("check")}<span>The only contact is a WhatsApp number or a Gmail address, or the web address only looks like the real one.</span></li>
      <li>{icon("check")}<span>It pushes you to decide today.</span></li>
    </ul>
    <p class="ck-note">This checker is a guide, not proof. It can't see everything, so always confirm on the organizer's official website. Study-abroad consultancies must be licensed by Nepal's Ministry of Education, Science and Technology. <a href="career.html#scams">Read the full scam guide</a>.</p>
  </div>
</div></section>
<script>window.SWABUD_CHECK = {data};</script>"""
    return page("check.html", "Is this opportunity real? Scam checker", "Paste a scholarship message, internship offer or link to check it against verified official sites and the warning signs of student scams in Nepal.",
                body, "tools.html", scripts=("check.js",))

# ---------------------------------------------------------------- student tools: quote checker, demand map, notice-board poster
# Official study-abroad costs, as published on the official pages below. Check them again when they change (usually each April or July).
# Rates: Nepal Rastra Bank selling rates, NPR per unit.
COST_ASOF = "2026-12-11"
NRB = {"USD": 148.73, "GBP": 192.79, "EUR": 160.97, "AUD": 98.87, "CAD": 104.57, "JPY": 0.928, "NPR": 1}
COUNTRIES = [
    {"id": "uk", "name": "United Kingdom", "lines": [
        {"id": "visa", "label": "Student visa application", "amt": 558, "cur": "GBP", "url": "https://www.gov.uk/student-visa", "note": "From 8 April 2026, applying from outside the UK."},
        {"id": "ihs", "label": "Immigration Health Surcharge", "amt": 776, "cur": "GBP", "per": "year", "url": "https://www.gov.uk/healthcare-immigration-application", "note": "£776 for each year of your visa. Paid online on gov.uk, never to an agent."}],
     "extra": "A TB test is required for applicants from Nepal: pay the approved clinic directly. Some universities charge a small CAS fee; it is listed on the university's own website."},
    {"id": "au", "name": "Australia", "lines": [
        {"id": "visa", "label": "Student visa (subclass 500)", "amt": 2500, "cur": "AUD", "url": "https://immi.homeaffairs.gov.au/visas/getting-a-visa/visa-listing/student-500", "note": "From 1 July 2026. Paid in ImmiAccount."}],
     "extra": "Overseas Student Health Cover (OSHC) is required and its price depends on the insurer and course length. Buy it from the insurer or through your university."},
    {"id": "ca", "name": "Canada", "lines": [
        {"id": "visa", "label": "Study permit", "amt": 150, "cur": "CAD", "url": "https://ircc.canada.ca/english/information/fees/fees.asp", "note": "Paid online to IRCC."},
        {"id": "bio", "label": "Biometrics", "amt": 85, "cur": "CAD", "url": "https://ircc.canada.ca/english/information/fees/fees.asp", "note": "Paid online to IRCC with the application."}],
     "extra": "Your college or university may ask for a tuition deposit. Pay it only to the institution's own account named on your letter of acceptance."},
    {"id": "us", "name": "United States", "lines": [
        {"id": "visa", "label": "F-1 visa application (MRV fee)", "amt": 185, "cur": "USD", "url": "https://travel.state.gov/content/travel/en/us-visas/visa-information-resources/fees/fees-visa-services.html", "note": "Paid through the official US visa appointment website."},
        {"id": "sevis", "label": "SEVIS I-901 fee", "amt": 350, "cur": "USD", "url": "https://www.fmjfee.com/", "note": "Paid only on fmjfee.com."}],
     "extra": "A US law sets a new visa integrity fee, but it was not being collected when we checked. If you are asked for it, confirm on travel.state.gov first."},
    {"id": "jp", "name": "Japan", "lines": [
        {"id": "visa", "label": "Student visa (single entry)", "amt": 13890, "cur": "NPR", "url": "https://visa.vfsglobal.com/one-pager/Japan/Nepal/english/", "note": "About NPR 13,890 after the 2026 fee change. Published figures differ slightly, so confirm with VFS."},
        {"id": "vfs", "label": "VFS service charge", "amt": 2430, "cur": "NPR", "url": "https://visa.vfsglobal.com/one-pager/Japan/Nepal/english/", "note": "Charged by VFS Global, the embassy's visa centre."}],
     "extra": "The Certificate of Eligibility (COE) is applied for by your school in Japan. There is no official fee for it."},
    {"id": "de", "name": "Germany", "lines": [
        {"id": "visa", "label": "National (student) visa", "amt": 75, "cur": "EUR", "url": "https://kathmandu.diplo.de/np-en/service/01-VisaEinreise/-/2225320", "note": "Paid in Nepali rupees at the embassy. Free for holders of publicly funded scholarships such as DAAD."}],
     "extra": "The blocked account is your own money, kept for your living costs. It is not a fee, and you open it with an approved provider yourself."},
]
COST_COMMON = [
    {"id": "noc", "label": "No Objection Letter (NOC), Nepal", "amt": 2000, "cur": "NPR", "url": "https://noc.moest.gov.np/", "note": "Applied for online with the Ministry of Education, Science and Technology."},
]
COST_TESTS = {
    "ielts": {"id": "test", "label": "IELTS test fee", "amt": 36000, "cur": "NPR", "url": "https://ielts.org/", "note": "About NPR 36,000 (computer test). Book directly with IDP or the British Council, the official IELTS partners."},
    "pte": {"id": "test", "label": "PTE Academic test fee", "amt": 245, "cur": "USD", "url": "https://www.pearsonpte.com/", "note": "About USD 245. Book directly on pearsonpte.com."},
}
BAD_FEES = [
    ("guarantee", "Visa guarantee fee", "No one can guarantee a visa. Only the embassy decides."),
    ("schol", "Scholarship processing fee", "Real scholarships do not charge you to apply or to be selected."),
    ("seat", "Seat confirmation or reservation fee paid to the consultancy", "Deposits go to the university's own account, named on your offer letter."),
    ("tuition", "Tuition paid into the consultancy's account", "Pay tuition only to the university. Ask the university to confirm its bank details by email."),
    ("interview", "Embassy interview or appointment arrangement fee", "Appointments are booked on the official visa website. Agents can't buy you a better slot."),
    ("cash", "Cash payment with no receipt", "Always ask for a written, itemised receipt with the consultancy's registration details."),
]

def tool_cards(pre=""):
    tools = [
        ("check.html", "shield", "Is it real?", "Paste a scholarship message, offer or link. We check it against verified official sites and common scam signs.", "Check a message"),
        ("quote.html", "coin", "Am I being overcharged?", "Compare what a consultancy is asking you to pay with the official visa, health and test fees.", "Check a quote"),
        ("demand.html", "pin", "Nepal opportunity map", "See what's happening in every province and city, and ask for the opportunities missing near you.", "Open the map"),
        ("poster.html", "list", "Notice-board poster", "Make a printable poster of open opportunities for your college, with a QR code for each one.", "Make a poster"),
    ]
    return "".join(f"""<a class="tool-card" href="{pre}{h}">
  <span class="tool-ic">{icon(ic)}</span>
  <span class="tool-body"><strong>{t}</strong><span>{p}</span></span>
  <span class="link-arrow">{c} {icon("arrow")}</span>
</a>""" for h, ic, t, p, c in tools)

def passport_promo():
    """Home page band for the SWABUD Passport, with a small illustrative card (clearly an example)."""
    pts = [("trophy", "Add hackathons, CTFs, scholarships, courses and volunteering"),
           ("check", "Send proof and get a <strong>Verified by SWABUD</strong> tick"),
           ("spark", "Earn badges, and share a story image with your QR code")]
    li = "".join(f"<li>{icon(i)}<span>{t}</span></li>" for i, t in pts)
    return f"""<section class="navy pp-promo"><div class="navy-pattern"></div><div class="wrap pp-promo-grid">
  <div>
    <p class="eyebrow">Free for every student</p>
    <h2>Your SWABUD Passport</h2>
    <p class="pp-promo-lead">One link that shows everything you've done. Put it on your CV, your LinkedIn and every application.</p>
    <ul class="pp-promo-list">{li}</ul>
    <div class="pp-promo-cta"><a class="btn btn-lime" href="profile.html#passport">{icon("spark")}Create my Passport</a><a class="btn btn-ghost-light" href="passport.html">See how it works</a></div>
  </div>
  <div class="pp-mock" aria-hidden="true">
    <span class="pp-mock-tag">Example</span>
    <div class="pp-mock-head"><span class="pp-avatar">ES</span><div><b>Example Student</b><small>BIT student · Butwal</small></div></div>
    <div class="pp-mock-stats"><span><b>7</b>achievements</span><span><b>3</b>verified</span><span><b>5</b>badges</span></div>
    <ul class="pp-mock-list">
      <li><span>{icon("code")}Inter-college hackathon</span><em>{icon("check")}Verified</em></li>
      <li><span>{icon("terminal")}Beginner CTF · Finalist</span><em>{icon("check")}Verified</em></li>
      <li><span>{icon("book")}Cloud course · Completed</span></li>
    </ul>
    <p class="pp-mock-url mono">swabud.tech/u/your-name</p>
  </div>
</div></section>"""

def build_passport():
    """passport.html: explains the Passport; with ?u=<handle> it shows that student's public Passport (assets/js/passport.js)."""
    steps = [("user", "Create it in your profile", "Pick your link, like swabud.tech/u/your-name. It stays private until you switch it to public."),
             ("plus", "Add what you've done", "Pick hackathons, CTFs and scholarships straight from SWABUD listings, or add your own. Even \"took part\" counts."),
             ("check", "Get verified", "Add a proof link (certificate, result post or acceptance email). Our team checks it and adds the Verified by SWABUD tick."),
             ("share", "Share it everywhere", "Copy your link for your CV and LinkedIn, or download a story image with a QR code for Instagram and WhatsApp.")]
    step_html = "".join(f'<li class="value"><span class="cat-icon">{icon(i)}</span><h3 style="margin-top:.8rem">{e(t)}</h3><p>{e(p)}</p></li>' for i, t, p in steps)
    faq = [("Who can see my Passport?", "Nobody, until you turn on Public. Then anyone with your link can see the details you chose to show. Your email and proof links are never shown, and search engines are asked not to list Passport pages."),
           ("What does \"Verified by SWABUD\" mean?", "Someone on the SWABUD team opened your proof and it matched what you added: the event, the result and your name. Entries without the tick are added by the student and not checked."),
           ("Why can't I edit an entry?", "So a verified tick always belongs to the exact details that were checked. To change something, remove the entry and add it again."),
           ("Does it cost anything?", "No. The Passport is free for every student, like the rest of SWABUD."),
           ("Can I delete it?", "Yes. Remove any entry at any time, switch your Passport back to private, or ask us to delete your account and everything in it.")]
    faq_html = "".join(f'<details><summary>{e(q)}</summary><p>{e(a)}</p></details>' for q, a in faq)
    body = f"""<div id="pp-view" hidden aria-live="polite"></div>
<div id="pp-missing" hidden><section class="section"><div class="wrap"><div class="empty">
  <h3>This Passport isn't public</h3>
  <p data-pp-missing-msg>It may be private, or the link may be wrong. Check the spelling of the link, or ask the student to share it again.</p>
  <a class="btn btn-navy" href="passport.html">What is a SWABUD Passport?</a>
</div></div></section></div>
<div id="pp-landing">
{page_head("New · free for every student", "SWABUD Passport", "One link that shows everything you've done: hackathons, CTFs, scholarships, courses and volunteering, with badges and a <strong>Verified by SWABUD</strong> tick for what our team has checked.",
           [("index.html", "Home"), ("", "Passport")], f'<div class="pp-promo-cta" style="margin-top:1.5rem"><a class="btn btn-lime" href="profile.html#passport">{icon("spark")}Create my Passport</a><a class="btn btn-ghost-light" href="#example">See an example</a></div>')}
<section class="section"><div class="wrap">
  <div class="section-head"><div><p class="eyebrow">How it works</p><h2>Four steps, about five minutes</h2></div></div>
  <ol class="value-grid pp-steps">{step_html}</ol>
</div></section>
<section class="section section-alt"><div class="wrap">
  <div class="section-head"><div><p class="eyebrow">Badges</p><h2>Earned from what you've done, never bought</h2><p>Badges are worked out from your achievements automatically. Nobody can just switch one on.</p></div></div>
  <ul class="pp-badges pp-badges-all" data-pp-allbadges></ul>
</div></section>
<section class="section" id="example" style="scroll-margin-top:80px"><div class="wrap">
  <div class="section-head"><div><p class="eyebrow">Example</p><h2>What a Passport looks like</h2><p>This is a made-up example, not a real student.</p></div></div>
</div>
<div data-pp-example></div>
</section>
<section class="section section-alt"><div class="wrap" style="max-width:820px">
  <div class="section-head"><div><p class="eyebrow">Questions</p><h2>Privacy and verification</h2></div></div>
  <div class="faq">{faq_html}</div>
  <p style="margin-top:1.5rem"><a class="btn btn-lime" href="profile.html#passport">{icon("spark")}Create my Passport</a></p>
</div></section>
</div>"""
    return page("passport.html", "SWABUD Passport", "One free link that shows everything a student in Nepal has done: hackathons, CTFs, scholarships, courses and volunteering, with badges and verified achievements.",
                body, "", page_id="passport", scripts=("data.js", "vendor/qrcode.js", "passport.js"))

def build_tools():
    body = page_head("Free for every student", "Student tools",
                     "Four free tools for problems students in Nepal run into all the time: fake offers, inflated consultancy bills, opportunities that never reach your city, and notices that never reach your college. No account needed.",
                     [("index.html", "Home"), ("", "Student tools")]) + f"""
<section class="section" style="padding-top:2rem"><div class="wrap">
  <div class="tool-grid">{tool_cards()}</div>
  <p class="tool-note">{icon("lock")}What you type into the checkers stays on your device. The demand map only shows totals, never names or messages.</p>
</div></section>"""
    return page("tools.html", "Student tools", "Free tools for students in Nepal: check if an offer is real, check a consultancy quote against official fees, ask for opportunities in your province, and print a notice-board poster for your college.",
                body, "tools.html")

def build_quote():
    data = {"asof": COST_ASOF, "rates": NRB, "countries": COUNTRIES, "common": COST_COMMON, "tests": COST_TESTS,
            "bad": [{"id": i, "label": l, "why": w} for i, l, w in BAD_FEES]}
    js = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    country_opts = "".join(f'<option value="{c["id"]}">{e(c["name"])}</option>' for c in COUNTRIES)
    bad = "".join(f'<label class="chip-check qc-bad"><input type="checkbox" name="bad" value="{i}"><span>{e(l)}</span></label>' for i, l, _ in BAD_FEES)
    body = page_head("Student tools", "Am I being overcharged?",
                     "Going abroad through a consultancy? Enter what they are asking you to pay. We compare it with the official visa, health surcharge, NOC and test fees, line by line, and show you what is extra.",
                     [("index.html", "Home"), ("tools.html", "Student tools"), ("", "Quote checker")]) + f"""
<section class="section" style="padding-top:2rem"><div class="wrap qc-wrap">
  <form class="form-card qc-form" id="qc-form" novalidate>
    <div class="form-grid">
      <div class="field"><label for="qc-country">Country</label><select class="input" id="qc-country">{country_opts}</select></div>
      <div class="field" data-qc-years><label for="qc-years">Visa length (years)</label><select class="input" id="qc-years"><option>1</option><option selected>2</option><option>3</option><option>4</option></select></div>
      <div class="field"><label for="qc-test">English test</label><select class="input" id="qc-test"><option value="ielts">IELTS</option><option value="pte">PTE Academic</option><option value="">Not needed</option></select></div>
    </div>
    <h2 class="qc-h">What are they charging you? <small>(in Nepali rupees)</small></h2>
    <p class="qc-hint">Fill in the lines the consultancy listed. Leave a line empty if it wasn't on their bill. If they gave you only one total, use the total box below.</p>
    <div class="qc-table" id="qc-lines" role="table" aria-label="Official cost compared with your quote"></div>
    <div class="form-grid qc-more">
      <div class="field"><label for="qc-service">Their own service fee (NPR)</label><input class="input" id="qc-service" inputmode="numeric" placeholder="e.g. 50000"><small>A service fee can be fair. It should be written down, agreed before you start, and on a receipt.</small></div>
      <div class="field"><label for="qc-total">Or: one package total they asked for, not counting tuition (NPR)</label><input class="input" id="qc-total" inputmode="numeric" placeholder="e.g. 250000"></div>
    </div>
    <fieldset class="field full qc-badset"><legend class="label">Did they ask for any of these?</legend><div class="chips">{bad}</div></fieldset>
  </form>
  <div class="qc-result" id="qc-result" aria-live="polite"></div>
  <aside class="qc-aside">
    <h2>Before you pay anyone</h2>
    <ul class="checklist">
      <li>{icon("check")}<span>Pay visa, health surcharge and SEVIS fees yourself, on the official sites linked here. It takes minutes.</span></li>
      <li>{icon("check")}<span>Pay tuition and deposits only to the university's own bank account, named on your offer letter.</span></li>
      <li>{icon("check")}<span>Ask for a written, itemised bill and a receipt for every payment.</span></li>
      <li>{icon("check")}<span>Ask for the consultancy's licence from the Ministry of Education, Science and Technology.</span></li>
    </ul>
    <p class="qc-src">Official fees checked on {fdate(COST_ASOF)}. Rupee amounts use Nepal Rastra Bank selling rates from that week, so your bank's rate may differ by a few percent. Fees change, so always confirm on the official page before paying. This tool is a guide, not financial or legal advice.</p>
  </aside>
</div></section>
<script>window.SWABUD_COSTS = {js};</script>"""
    return page("quote.html", "Am I being overcharged? Consultancy quote checker", "Compare a study-abroad consultancy's bill with the official visa, health surcharge, NOC, IELTS and PTE fees for the UK, Australia, Canada, the US, Japan and Germany.",
                body, "tools.html", scripts=("quote.js",))

# Province label positions on the map (moved off the city dots where needed)
PROV_LABEL = {"bagmati": (740, 345), "koshi": (880, 395), "madhesh": (735, 515), "gandaki": (470, 262), "lumbini": (300, 400), "karnali": (275, 150), "sudurpashchim": (112, 160)}
LABEL_LEFT = {"biratnagar", "itahari", "dharan", "damak", "ilam", "bharatpur", "hetauda", "birgunj", "kalaiya"}

def map_model():
    """Everything the Nepal map needs: open listings by city and province, built from the listings' locations."""
    names = dict(PROVINCES)
    city = {}
    for c in CITIES:
        cid = "valley" if c[0] in VALLEY else c[0]
        if cid in city: continue
        x, y = city_xy(*( (27.7000, 85.3300) if cid == "valley" else (c[3], c[4]) ))
        city[cid] = {"id": cid, "name": "Kathmandu valley" if cid == "valley" else c[1], "prov": c[2], "x": x, "y": y, "side": "b" if cid == "bharatpur" else ("l" if cid in LABEL_LEFT else "r"), "items": []}
    prov = {p: {"n": 0, "local": 0} for p in names}
    across, online = [], 0
    def item(o):
        return {"t": o["title"], "u": f"opportunities/{o['slug']}.html", "c": CAT[o["category"]][2], "w": short_when(o), "s": status_now(o)}
    for o in sorted_opps():
        if status_now(o) == "closed": continue
        toks, _ = place(o)
        if "anywhere" in toks and o["region"] != "nepal": online += 1
        if o["region"] != "nepal": continue
        if "across" in toks:
            across.append(item(o)); continue
        cs = cities_of(o)
        seen = set()
        for c in cs:
            cid = "valley" if c[0] in VALLEY else c[0]
            if cid in seen: continue
            seen.add(cid); city[cid]["items"].append(item(o))
        for p in {c[2] for c in cs}:
            prov[p]["local"] += 1
        if not cs and "anywhere" in toks: online += 1
    for p in prov: prov[p]["n"] = prov[p]["local"] + len(across)
    return {"provinces": [{"id": k, "name": n, "lx": PROV_LABEL[k][0], "ly": PROV_LABEL[k][1]} for k, n in PROVINCES],
            "cats": [{"id": c[0], "name": c[2]} for c in CATS], "prov": prov, "cities": list(city.values()), "across": across, "online": online,
            "checked": BUILD_DATE.isoformat()}

def nepal_map(compact=False):
    """The map card, used on the home page (compact) and on demand.html. Drawn by assets/js/demand.js."""
    geo = load("nepal-provinces.json")
    names = dict(PROVINCES)
    paths = "".join(f'<path class="dm-prov" d="{v["d"]}" data-prov="{k}"/>' for k, v in geo["provinces"].items())
    labels = "".join(f'<text class="dm-plabel" x="{PROV_LABEL[k][0]}" y="{PROV_LABEL[k][1]}">{names[k].upper()}</text>' for k in geo["provinces"])
    chips = "".join(f'<button type="button" class="dm-chip" data-pick="{k}"><span>{n}</span><b data-pcount="{k}"></b></button>' for k, n in PROVINCES)
    js = json.dumps(map_model(), ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    return f"""<div class="dm-mapcard{' dm-compact' if compact else ''}" id="dm-card">
    <div class="dm-toolbar">
      <div class="seg" role="group" aria-label="Show on the map">
        <button type="button" class="seg-btn" data-dm-view="supply" aria-pressed="true">What's happening</button>
        <button type="button" class="seg-btn" data-dm-view="demand" aria-pressed="false">What students want</button>
      </div>
      <span class="dm-total" id="dm-total"></span>
    </div>
    <div class="dm-mapwrap">
      <svg class="dm-map" id="dm-map" viewBox="-10 -10 {geo['w'] + 20} {geo['h'] + 30}" role="group" aria-label="Map of Nepal by province and city">{paths}{labels}<g id="dm-dots"></g></svg>
    </div>
    <div class="dm-chips" role="group" aria-label="Provinces">{chips}</div>
    <div class="dm-legend" id="dm-legend"></div>
    <div class="dm-panel" id="dm-panel" aria-live="polite"></div>
  </div>
<script>window.SWABUD_DEMAND = {js};</script>"""

def build_demand():
    prov_opts = "".join(f'<option value="{k}">{n}</option>' for k, n in PROVINCES)
    cat_opts = "".join(f'<option value="{c[0]}">{e(c[2])}</option>' for c in CATS)
    body = page_head("Student tools", "What's happening across Nepal",
                     "Every verified opportunity on SWABUD, city by city and province by province, and what students in each province are asking for. Most opportunities are announced in Kathmandu and never reach the rest of the country. Tell us what you want near you, and we take it to organizers, companies and colleges.",
                     [("index.html", "Home"), ("tools.html", "Student tools"), ("", "Nepal map")]) + f"""
<section class="section" style="padding-top:2rem"><div class="wrap dm-wrap">
  {nepal_map()}
  <div class="dm-side">
    <form class="form-card dm-form" id="dm-form" novalidate>
      <h2 id="ask">Ask for an opportunity near you</h2>
      <p class="dm-lead">Takes 20 seconds. No account needed.</p>
      {honeypot()}
      <div class="form-grid">
        <div class="field"><label for="dm-prov">Your province</label><select class="input" id="dm-prov" name="province" required><option value="">Choose...</option>{prov_opts}</select></div>
        <div class="field"><label for="dm-cat">I want</label><select class="input" id="dm-cat" name="category" required><option value="">Choose...</option>{cat_opts}</select></div>
        <div class="field"><label for="dm-level">I'm studying</label><select class="input" id="dm-level" name="level"><option value="">Rather not say</option><option value="school">School (up to grade 10)</option><option value="plus2">+2 or A levels</option><option value="bachelor">Bachelor's</option><option value="graduate">Master's or graduated</option></select></div>
        <div class="field dm-checks">
          <label class="check"><input type="checkbox" name="paid_only" value="1"><span>Paid only</span></label>
          <label class="check"><input type="checkbox" name="online_ok" value="1" checked><span>Online is fine too</span></label>
        </div>
        <div class="field full"><label for="dm-wants">In a few words (optional)</label><input class="input" id="dm-wants" name="wants" maxlength="160" placeholder="e.g. A web development internship in Butwal"><small>Only the SWABUD team sees this.</small></div>
        <div class="field full"><label for="dm-email">Email me when something matches (optional)</label><input class="input" id="dm-email" name="email" type="email" maxlength="200" autocomplete="email" placeholder="you@example.com"><small>Used only for this. We never show it on the map.</small></div>
      </div>
      <p class="error" data-dm-error role="alert" hidden></p>
      <button class="btn btn-lime" type="submit">{icon("send")}Add my request</button>
      <p class="dm-done" data-dm-done hidden></p>
    </form>
    <div class="dm-top" id="dm-top"></div>
  </div>
</div></section>
<p class="wrap dm-credit">Province boundaries simplified from <a href="https://github.com/mesaugat/geoJSON-Nepal" target="_blank" rel="noopener noreferrer">geoJSON-Nepal</a> by Saugat Acharya (MIT licence). City dots show verified listings with a venue in that city; listings open across Nepal count in every province.</p>"""
    return page("demand.html", "Nepal opportunity map: what's happening in every province", "A map of verified opportunities for students in every province and city of Nepal, and what students in each province are asking for.",
                body, "tools.html", scripts=("demand.js",))

def build_poster():
    items = []
    for o in sorted_opps():
        st = status_now(o)
        if st not in ("open", "closing", "rolling", "upcoming", "live"): continue
        kd, verb = key_date(o)
        toks, label = place(o)
        items.append({"s": o["slug"], "t": o["title"], "o": o["organizer"], "c": o["category"], "cl": CAT[o["category"]][2],
                      "d": kd, "v": verb, "st": st, "p": sorted(toks), "pl": label or REGIONS[o["region"]], "f": o["free"]})
    data = {"site": SITE["url"], "built": BUILD_DATE.isoformat(), "items": items, "cats": [{"id": c[0], "name": c[2]} for c in CATS]}
    js = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    prov_opts = "".join(f'<option value="{k}">{n}</option>' for k, n in PROVINCES)
    cat_chips = "".join(f'<label class="chip-check"><input type="checkbox" name="cats" value="{c[0]}"><span>{e(c[2])}</span></label>' for c in CATS)
    body = page_head("Student tools", "Put SWABUD on your college notice board",
                     "Make a one-page poster of opportunities students at your college can apply for now, with deadlines in A.D. and B.S. and a QR code for each. Print it, pin it up, and see how many students your poster reaches.",
                     [("index.html", "Home"), ("tools.html", "Student tools"), ("", "Notice-board poster")]) + f"""
<section class="section pm-section" style="padding-top:2rem"><div class="wrap pm-wrap">
  <form class="form-card pm-form" id="pm-form" novalidate>
    <div class="field"><label for="pm-campus">College or campus name</label><input class="input" id="pm-campus" maxlength="60" placeholder="e.g. Mahendra Multiple Campus, Nepalgunj"></div>
    <div class="field"><label for="pm-prov">Province</label><select class="input" id="pm-prov"><option value="">Anywhere in Nepal</option>{prov_opts}</select></div>
    <fieldset class="field"><legend class="label">Focus on (optional)</legend><div class="chips">{cat_chips}</div></fieldset>
    <div class="field"><label for="pm-n">How many opportunities</label><select class="input" id="pm-n"><option>6</option><option selected>8</option><option>10</option></select></div>
    <div class="pm-actions">
      <button class="btn btn-lime" type="button" id="pm-print">{icon("download")}Print or save as PDF</button>
    </div>
    <p class="pm-hint">Pick A4 in the print window. In "Save as PDF" you can share the file in your class group too. Each poster has its own tracking tag, so we can count scans from your college (no personal data).</p>
  </form>
  <div class="pm-stage"><div class="pm-sheet" id="pm-sheet" aria-label="Poster preview"></div></div>
</div></section>
<section class="section section-alt pm-board-sec"><div class="wrap">
  <div class="section-head"><div><p class="eyebrow">Last 30 days</p><h2>Most scanned college posters</h2><p>Every poster counts the scans of its QR codes. Put one up and get your college on the board.</p></div></div>
  <ol class="pm-board" id="pm-board"></ol>
</div></section>
<script>window.SWABUD_POSTER = {js};</script>"""
    return page("poster.html", "Notice-board poster maker for your college", "Make a free printable A4 poster of verified opportunities for your college notice board, with QR codes and deadlines in A.D. and B.S.",
                body, "tools.html", page_id="poster", scripts=("vendor/qrcode.js", "poster.js"))

TICK_LABEL = {"Closes": "Applications close in", "Opens": "Applications open in", "Starts": "Starts in", "Ends": "Happening now · ends in"}

def tick_when(verb, target):
    dt = f"{target.day} {target.strftime('%b %Y')}"
    return {"Closes": f"Deadline {dt}, 11:59 PM Nepal time", "Opens": f"Opens {dt}", "Starts": f"Starts {dt}", "Ends": f"Ends {dt}"}[verb]

def ticker_html(o):
    """Big live countdown on detail pages. main.js re-renders it every second."""
    s, target, verb, done = phase(o)
    units = ""
    if target:
        secs = max(0, int((target - NOW).total_seconds()))
        vals = [secs // 86400, secs % 86400 // 3600, secs % 3600 // 60, secs % 60]
        units = "".join(f'<span><b data-u="{k}">{v:02d}</b><i>{lab}</i></span>' for k, v, lab in zip("dhms", vals, ["days", "hrs", "min", "sec"]))
    label = TICK_LABEL.get(verb, "Status")
    if target: when = tick_when(verb, target)
    elif done and o["deadline"] and done != "Ended": when = f"Deadline was {fdate(o['deadline'])}"
    elif done and (o["end"] or o["start"]): when = f"Ended {fdate(o['end'] or o['start'])}"
    else: when = short_when(o)
    static = "" if target or done else f'<strong class="ticker-static">{e(short_when(o))}</strong>'
    return f"""<div class="countdown-big" data-ticker aria-live="off">
      <small data-ticker-label>{e(label if target or done else "When")}</small>
      <div class="ticker" data-ticker-units{'' if target else ' hidden'}>{units or ''.join(f'<span><b data-u="{k}">00</b><i>{lab}</i></span>' for k, lab in zip("dhms", ["days", "hrs", "min", "sec"]))}</div>
      <strong class="ticker-done" data-ticker-done{'' if done and not target else ' hidden'}>{e(done)}</strong>
      {static}
      <p class="ticker-when" data-ticker-when{'' if target or done else ' hidden'}>{e(when)}</p>
    </div>"""

def post_data(o):
    """The listing's details for the post maker (assets/js/postmaker.js), as JSON in data-post."""
    c = CAT[o["category"]]
    p = {"s": o["slug"], "t": o["title"], "c": o["category"], "cl": c[1], "o": o["organizer"], "mode": o["mode"], "loc": o["location"],
         "f": 1 if o["free"] else 0, "lv": o["level"], "b": o["base"], "op": o.get("opens", ""), "dl": o["deadline"], "st": o["start"], "en": o["end"],
         "w": short_when(o), "u": canonical(o)}
    return e(json.dumps(p, ensure_ascii=False, separators=(",", ":")))

def post_button(o):
    return f'<button class="share-link share-post" type="button" data-post="{post_data(o)}">{icon("instagram")}Make a post</button>'

def team_box(o):
    """Team finder (assets/js/teams.js) on hackathon and CTF listings that haven't ended."""
    if o["category"] not in ("hackathons", "ctf") or status_now(o) == "closed": return ""
    return f"""<section class="tf-box" data-team-box data-slug="{o['slug']}" hidden>
      <h2>{icon("users")}Find a team</h2>
      <p>Need teammates, or a team to join? Post here and see who else from Nepal is taking part.</p>
      <div data-team-out></div>
    </section>"""

def build_detail(o):
    c = CAT[o["category"]]
    pre = "../"
    cd = countdown(o)
    kd, verb = key_date(o)
    steps = "".join(f"<li>{e(s)}</li>" for s in o["steps"])
    related = [x for x in sorted_opps() if x["category"] == o["category"] and x["slug"] != o["slug"]][:3]
    if len(related) < 3:
        related += [x for x in sorted_opps() if x["slug"] != o["slug"] and x not in related and status_now(x) != "closed"][: 3 - len(related)]
    rel = "".join(card(x, pre) for x in related)
    share = canonical(o)
    big_label = f"{verb} {fdate(kd)}" if kd else "When"
    verified = fdate(o["verified"]) if o["verified"] else "General listing, not individually dated"
    head_meta = f'<div class="meta">{pill(o)}<span class="countdown" data-countdown{"" if cd else " hidden"}>{cd}</span></div>'
    hero = page_head(c[1], e(o["title"]), "", [(pre + "index.html", "Home"), (pre + "opportunities.html", "Opportunities"), (pre + "opportunities.html#" + c[0], c[2]), ("", o["title"])],
                     head_meta + f'<p class="org">By {e(o["organizer"])}</p>')
    if is_internal(o["link"]):
        go = f'<a class="btn btn-lime" href="{pre}{o["link"]}">{"Apply on SWABUD" if o["link"].startswith("join") else "More on SWABUD"} {icon("arrow")}</a>'
    else:
        go = ext(o["link"], "Go to the official page " + icon("external"), "btn btn-lime")
    go_short = (f'<a class="btn btn-lime" href="{pre}{o["link"]}">{"Apply on SWABUD" if o["link"].startswith("join") else "Open"} {icon("arrow")}</a>'
                if is_internal(o["link"]) else ext(o["link"], "Official page " + icon("external"), "btn btn-lime"))
    cal_links = []
    if o["start"] and d(o["end"] or o["start"]) >= BUILD_DATE:
        cal_links.append(ext(gcal(o, "event"), f'{icon("calendar")}Add event to Google Calendar', "share-link"))
    if o["deadline"] and d(o["deadline"]) >= BUILD_DATE:
        cal_links.append(ext(gcal(o, "deadline"), f'{icon("calendar")}Add deadline to Google Calendar', "share-link"))
    if cal_links:
        cal_links.append(f'<a class="share-link" href="{o["slug"]}.ics" download>{icon("calendar")}Download .ics file</a>')
    cal_html = f'<div class="share-block"><p class="label">Add to your calendar</p><div class="share-row">{"".join(cal_links)}</div></div>' if cal_links else ""
    msg = quote(f"{o['title']}: {share}")
    shares = (ext(f"https://wa.me/?text={msg}", f'{icon("whatsapp")}<span class="visually-hidden">Share on </span>WhatsApp', "share-link") +
              ext(f"https://www.facebook.com/sharer/sharer.php?u={quote(share)}", f'{icon("facebook")}<span class="visually-hidden">Share on </span>Facebook', "share-link") +
              ext(f"https://www.linkedin.com/sharing/share-offsite/?url={quote(share)}", f'{icon("linkedin")}<span class="visually-hidden">Share on </span>LinkedIn', "share-link") +
              ext(f"https://twitter.com/intent/tweet?text={quote(o['title'])}&url={quote(share)}", f'{icon("x")}<span class="visually-hidden">Share on </span>X', "share-link") +
              f'<button class="share-link" type="button" data-copy="{e(share)}" data-copy-done="Link copied">{icon("share")}Copy link</button>')
    note = f'<div class="note"><strong>SWABUD note</strong>{e(o["notes"])}</div>' if o["notes"] else ""
    issues = ["Wrong date or deadline", "Link not working", "Closed or cancelled", "Eligibility is wrong", "Looks like a scam", "Something else"]
    body = f"""<div {data_attrs(o)}>{hero}
<section class="section" style="padding-top:2.25rem"><div class="wrap detail">
  <article class="prose">
    <p style="font-size:1.12rem;color:var(--ink)">{e(o['summary'])}</p>
    <h2>Who can apply</h2>
    <p>{e(o['who'])}</p>
    <h2>Dates</h2>
    <p>{e(o['dates'])}</p>
    <div class="members-only members-content">
      <h2>How to apply</h2>
      <ol>{steps}</ol>
      {note}
      <h2>What it costs and what you get</h2>
      <p><strong>Cost:</strong> {e(o['cost'])}</p>
      <p><strong>Benefits:</strong> {e(o['benefits'])}</p>
    </div>
    {lock_card("Unlock how to apply", "Create a free SWABUD account to see the full listing and keep track of it.",
               ["The official application link", "Step-by-step how to apply" + (" and SWABUD's tips" if o["notes"] else ""), "Cost, benefits and level", "Calendar reminders and your personal tracker"],
               f"opportunities/{o['slug']}.html", pre, "lock-inline")}
    <section class="ap-box" data-plan-box>
      <h2>Plan your application</h2>
      <p>Get a step-by-step plan from today to the deadline, made for this kind of opportunity, with every step in your calendar.</p>
      <button class="btn btn-navy btn-sm" type="button" data-plan="{post_data(o)}">{icon("list")}Make my plan</button>
      <div class="ap-out" data-plan-out hidden></div>
    </section>
    {team_box(o)}
    <h2>Before you apply</h2>
    <p class="check-hint">{icon("shield")}Got a message or link about this? <a href="{pre}check.html">Check if it's real</a></p>
    <ul class="checklist">
      <li>{icon("check")}<span>Open the official page and confirm the dates in Nepal time.</span></li>
      <li>{icon("check")}<span>Read the eligibility rules in full, including age and country.</span></li>
      <li>{icon("check")}<span>Never pay an agent or a third party to apply. Official programmes say clearly if there is a fee.</span></li>
      <li>{icon("check")}<span>Save a copy of your application and any confirmation email.</span></li>
    </ul>
    <h2>Share it with a friend</h2>
    <div class="share-row">{shares}</div>
    <p class="share-post-row">{post_button(o)}<span>Turn this listing into a ready-made image for Instagram, Facebook or WhatsApp Status.</span></p>
    <details class="report">
      <summary>{icon("flag")}Report a problem with this listing</summary>
      <form data-form="report" data-subject="Listing report: {e(o['title'])}" novalidate>
        {honeypot()}
        <input type="hidden" name="listing" value="{e(o['title'])}">
        <input type="hidden" name="listing_url" value="{e(share)}">
        <div class="form-grid">
          <div class="field"><label for="r-issue">What's wrong? (required)</label><select class="input" id="r-issue" name="issue" required>{opts(issues, "Choose one")}</select></div>
          <div class="field"><label for="r-email">Your email (optional)</label><input class="input" id="r-email" name="email" type="email" autocomplete="email"></div>
          <div class="field full"><label for="r-details">Details (required)</label><textarea class="input" id="r-details" name="details" required maxlength="1500" placeholder="What is wrong, and where did you see the correct information?"></textarea></div>
        </div>
        <p class="error" data-form-error role="alert" hidden></p>
        <button class="btn btn-navy btn-sm" type="submit" style="margin-top:1rem">{icon("send")}Send report</button>
        {form_result()}
      </form>
    </details>
  </article>
  <aside class="factsheet" aria-label="Key facts">
    {ticker_html(o)}
    <dl>
      <div><dt>Status</dt><dd>{pill(o)}</dd></div>
      <div><dt>When</dt><dd>{e(short_when(o))}</dd></div>
      <div data-bs-row hidden><dt>In Nepali date (B.S.)</dt><dd class="bs-dates" data-bs-dates="{o['deadline'] if o['deadline'] and d(o['deadline']) >= BUILD_DATE else ''}|{o['start']}|{o['end']}"></dd></div>
      <div><dt>Format and location</dt><dd>{e(o['mode'])} · {e(o['location'])}</dd></div>
      <div class="members-only"><dt>Cost</dt><dd>{e(o['cost'])}</dd></div>
      <div class="members-only"><dt>Benefits</dt><dd>{e(o['benefits'])}</dd></div>
      <div class="members-only"><dt>Level</dt><dd>{e(o['level'])}</dd></div>
      {f'<div><dt>Pay</dt><dd>{"Paid (see benefits)" if pay(o) == "Paid" else "Unpaid"}</dd></div>' if pay(o) else ""}
      <div><dt>Last verified by SWABUD</dt><dd>{e(verified)}</dd></div>
    </dl>
    <div class="actions">
      <div class="members-only members-content">{go}</div>
      <a class="btn btn-lime visitors-only" href="{pre}login.html" data-set-next="opportunities/{o['slug']}.html">{icon("lock")}Sign in to apply</a>
      <a class="btn btn-ghost visitors-only" href="{pre}signup.html" data-set-next="opportunities/{o['slug']}.html">Create a free account</a>
      {save_btn(o, "btn btn-ghost save-btn save-wide")}
      <div class="members-only">{cal_html}</div>
    </div>
  </aside>
</div></section>
<div class="action-bar" {data_attrs(o)} role="group" aria-label="Apply">
  <span class="act-when">{pill(o)}<span class="countdown" data-countdown{'' if countdown(o) else ' hidden'}>{countdown(o)}</span></span>
  <span class="act-main members-only members-content">{go_short}</span>
  <a class="btn btn-lime act-main visitors-only" href="{pre}login.html" data-set-next="opportunities/{o['slug']}.html">{icon("lock")}Sign in to apply</a>
</div>
<section class="section section-alt"><div class="wrap">
  <div class="section-head"><div><p class="eyebrow">Keep exploring</p><h2>Related opportunities</h2></div><a class="link-arrow" href="{pre}opportunities.html">All opportunities {icon("arrow")}</a></div>
  <div class="card-grid">{rel}</div>
</div></section></div>"""
    ld = []
    if o["start"] and o["category"] in ("events", "hackathons", "ctf"):
        online = mode_key(o["mode"]) == "online"
        loc = ({"@type": "VirtualLocation", "url": canonical(o)} if online else
               {"@type": "Place", "name": o["location"], "address": {"@type": "PostalAddress", "addressLocality": o["location"].split(",")[-2].strip() if "," in o["location"] else o["location"], "addressCountry": "NP"}})
        ld.append({"@context": "https://schema.org", "@type": "Event", "name": o["title"], "startDate": o["start"], "endDate": o["end"] or o["start"],
                   "eventStatus": "https://schema.org/EventScheduled",
                   "eventAttendanceMode": "https://schema.org/MixedEventAttendanceMode" if mode_key(o["mode"]) == "both" else ("https://schema.org/OnlineEventAttendanceMode" if online else "https://schema.org/OfflineEventAttendanceMode"),
                   "location": loc, "description": o["summary"], "url": canonical(o), "organizer": {"@type": "Organization", "name": o["organizer"]}})
    # part of the page is for members only: tell search engines (paywalled-content markup)
    ld.append({"@context": "https://schema.org", "@type": "WebPage", "name": o["title"], "url": canonical(o), "isAccessibleForFree": False,
               "hasPart": {"@type": "WebPageElement", "isAccessibleForFree": False, "cssSelector": ".members-content"}})
    return page(f"opportunities/{o['slug']}.html", o["title"], o["summary"][:155], body, "opportunities.html", pre, ld, scripts=("postmaker.js", "planner.js", "teams.js"), opp=o)

def build_ics(o):
    def ev(uid, title, s, en, desc):
        return ("BEGIN:VEVENT\r\n" f"UID:{uid}@swabud.tech\r\n" f"DTSTAMP:{BUILD_DATE.strftime('%Y%m%d')}T000000Z\r\n"
                f"DTSTART;VALUE=DATE:{s.strftime('%Y%m%d')}\r\n" f"DTEND;VALUE=DATE:{en.strftime('%Y%m%d')}\r\n"
                f"SUMMARY:{title}\r\n" f"DESCRIPTION:{desc}\r\n" f"URL:{canonical(o)}\r\n" "END:VEVENT\r\n")
    clean = lambda t: t.replace("\\", "\\\\").replace(",", "\\,").replace(";", "\\;").replace("\n", " ")
    desc = clean(o["summary"] + " Details: " + canonical(o))
    events = ""
    if o["start"]:
        events += ev(o["slug"] + "-event", clean(o["title"]), d(o["start"]), d(o["end"] or o["start"]) + datetime.timedelta(days=1), desc)
    if o["deadline"]:
        events += ev(o["slug"] + "-deadline", clean("Deadline: " + o["title"]), d(o["deadline"]), d(o["deadline"]) + datetime.timedelta(days=1), desc)
    if not events: return
    with open(os.path.join(ROOT, "opportunities", o["slug"] + ".ics"), "w", newline="") as f:
        f.write("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//SWABUD//swabud.tech//EN\r\nCALSCALE:GREGORIAN\r\n" + events + "END:VCALENDAR\r\n")

def build_calendar():
    items = []
    for o in OPPS:
        if status_now(o) == "closed": continue
        if o["opens"] and d(o["opens"]) >= BUILD_DATE:
            items.append((d(o["opens"]), "opens", o))
        if o["deadline"] and d(o["deadline"]) >= BUILD_DATE:
            items.append((d(o["deadline"]), "deadline", o))
        if o["start"]:
            st, en = d(o["start"]), d(o["end"] or o["start"])
            if en >= BUILD_DATE:
                items.append((max(st, BUILD_DATE) if st < BUILD_DATE else st, "event", o))
    items.sort(key=lambda x: (x[0], x[2]["title"]))
    months = {}
    for dt, kind, o in items:
        months.setdefault((dt.year, dt.month), []).append((dt, kind, o))
    cal = calendar.Calendar(firstweekday=6)
    blocks = ""
    for (y, m), its in months.items():
        marked = {}
        for dt, kind, o in its:
            marked.setdefault(dt.day, set()).add(kind)
        cells = "".join(f'<span class="dow">{w}</span>' for w in ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"])
        for day in cal.itermonthdays(y, m):
            if day == 0:
                cells += '<span class="day empty"></span>'; continue
            k = marked.get(day, set())
            cls = "day" + (" has-deadline" if "deadline" in k else "") + (" has-event" if "event" in k else "") + (" has-opens" if "opens" in k else "") + (" today" if datetime.date(y, m, day) == BUILD_DATE else "")
            cells += f'<span class="{cls}" data-date="{datetime.date(y, m, day).isoformat()}">{day}</span>'
        rows = ""
        for dt, kind, o in its:
            ongoing = kind == "event" and d(o["start"]) < BUILD_DATE
            label = {"deadline": "Deadline", "opens": "Applications open"}.get(kind) or ("Happening now" if ongoing else ("Event" if o["category"] == "events" else "Starts"))
            gl = gcal(o, kind if kind in ("deadline", "opens") else "event")
            rows += f"""<li class="cal-item" {data_attrs(o)} data-slug="{o['slug']}" data-date="{dt.isoformat()}" data-kind="{kind}">
  <span class="board-date cal-date"><b>{dt.day}</b><small>{dt.strftime('%a')}</small><small class="bs-day" data-bs="{dt.isoformat()}" data-bs-short hidden></small></span>
  <span class="cal-body"><span class="cal-kind cal-{kind}">{label}</span><a href="opportunities/{o['slug']}.html">{e(o['title'])}</a>
  <span class="cal-meta">{pill(o)}<span>{e(o['location'].split(' (')[0])}</span></span></span>
  {ext(gl, icon("calendar") + '<span class="visually-hidden">Add ' + e(o['title']) + ' to </span>Google Calendar', "share-link cal-add")}
</li>"""
        blocks += f"""<section class="cal-month">
  <h2>{calendar.month_name[m]} {y}</h2>
  <div class="cal-layout">
    <div class="cal-grid" aria-hidden="true">{cells}</div>
    <ol class="cal-list">{rows}</ol>
  </div>
</section>"""
    expected = [o for o in sorted_opps() if status_now(o) in ("upcoming", "recurring") and not o["start"] and not o["deadline"]]
    exp_rows = "".join(f'<li><a href="opportunities/{o["slug"]}.html">{e(o["title"])}</a><span>{e(short_when(o))}</span></li>' for o in expected)
    teaser = ""
    for dt, kind, o in items[:4]:
        label = {"deadline": "Deadline", "opens": "Applications open"}.get(kind) or ("Happening now" if d(o["start"]) < BUILD_DATE else ("Event" if o["category"] == "events" else "Starts"))
        teaser += f"""<li class="cal-item cal-teaser" {data_attrs(o)}>
  <span class="board-date cal-date"><b>{dt.day}</b><small>{dt.strftime('%b')}</small><small class="bs-day" data-bs="{dt.isoformat()}" data-bs-short hidden></small></span>
  <span class="cal-body"><span class="cal-kind cal-{kind}">{label}</span><a href="opportunities/{o['slug']}.html">{e(o['title'])}</a>
  <span class="cal-meta">{pill(o)}</span></span>
</li>"""
    body = page_head("Calendar", "Deadline calendar", "Every confirmed opening date, deadline and event date in one place, in the order they happen. Add any of them to your own calendar.",
                     [("index.html", "Home"), ("", "Calendar")],
                     '<div class="legend"><span><i class="dot dot-deadline"></i>Deadline</span><span><i class="dot dot-event"></i>Event or start date</span><span><i class="dot dot-opens"></i>Applications open</span></div>') + f"""
<section class="section" style="padding-top:2.25rem"><div class="wrap">
  <div class="visitors-only">
    <div class="section-head"><div><p class="eyebrow">Preview</p><h2>The next {min(4, len(items))} dates</h2><p>{len(items)} confirmed dates are on the calendar right now.</p></div></div>
    <ol class="cal-list" style="max-width:46rem">{teaser}</ol>
    <div style="margin-top:2rem">{lock_card("Open the full deadline calendar", f"Members see all {len(items)} dates month by month, can filter to the opportunities they saved, and add any date to Google Calendar in one tap.",
        ["Every opening date, deadline and event date", "A \"My saved dates\" view of just your opportunities", "Google Calendar and .ics reminders", "Dates for listings expected later in the year"], "calendar.html")}</div>
  </div>
  <div class="members-only">
    <div class="cal-toolbar">
      <div class="chips" role="group" aria-label="Show dates">
        <button class="chip" type="button" data-cal-filter="all" aria-pressed="true">All dates</button>
        <button class="chip" type="button" data-cal-filter="mine" aria-pressed="false" data-auth-in>My saved dates</button>
      </div>
      <a class="link-arrow" href="profile.html#saved" data-auth-in>Export my dates {icon("arrow")}</a>
    </div>
    <div class="empty" data-cal-empty hidden><h3>None of your saved opportunities have dates yet</h3><p>Save opportunities with deadlines or event dates and they will appear here.</p><a class="btn btn-navy" href="opportunities.html">Browse opportunities</a></div>
    {blocks}
    <section class="cal-month" data-cal-expected>
      <h2>Coming later, dates not yet announced</h2>
      <p style="color:var(--muted);margin-top:.5rem;max-width:44rem">These run every year. We add exact dates as soon as the organizers publish them.</p>
      <ul class="expected">{exp_rows}</ul>
    </section>
  </div>
</div></section>"""
    return page("calendar.html", "Deadline calendar", "A calendar of upcoming deadlines and event dates for hackathons, CTFs, conferences and programmes for students in Nepal.", body, "calendar.html")

def build_saved():
    body = page_head("Saved", "Saved opportunities", "Saving opportunities and tracking your applications is part of your free SWABUD account.",
                     [("index.html", "Home"), ("", "Saved")]) + f"""
<section class="section" style="padding-top:2.25rem"><div class="wrap" style="max-width:52rem">
  <div class="gate-card" data-auth-in><span class="cat-icon">{icon("list")}</span><h2>Opening your tracker...</h2><p>Your saved opportunities live in your dashboard.</p>
    <div class="gate-actions"><a class="btn btn-lime" href="profile.html#saved">Open my tracker {icon("arrow")}</a></div></div>
  {lock_card("Save opportunities and track every application", "Bookmarks are saved to your account, so they follow you from your phone to your laptop.",
             ["Save any opportunity in one tap", "Move each one from Saved to Applied to Accepted", "Private notes and an application checklist", "Deadline heads-up when something you saved is about to close"], "profile.html#saved")}
</div></section>"""
    return page("saved.html", "Saved opportunities", "Save opportunities and track your applications with a free SWABUD account.", body, "", noindex=True, page_id="saved")

def build_sources():
    toc = '<div class="toc">' + "".join(f'<a href="#{g["id"]}">{e(g["title"])}</a>' for g in SOURCES) + "</div>"
    groups = "".join(f"""<section class="source-group" id="{g['id']}" style="scroll-margin-top:90px">
  <h2>{e(g['title'])}</h2><p>{e(g['intro'])}</p>
  <div class="source-grid">{''.join(source_card(s) for s in g['items'])}</div>
</section>""" for g in SOURCES)
    overview = "".join(f'<div class="value"><h3>{e(g["title"])}</h3><p>{e(g["intro"])}</p><p class="lock-count">{icon("lock")}{len(g["items"])} sources</p></div>' for g in SOURCES)
    body = page_head("Sources", "Go straight to the source", f"{N_SOURCES} official platforms, programmes and portals SWABUD watches. Every link opens the organizer's own site in a new tab.",
                     [("index.html", "Home"), ("", "Sources")], f'<div class="members-only">{toc}</div>') + f"""<section class="section"><div class="wrap">
  <div class="visitors-only">
    <div class="value-grid source-preview">{overview}</div>
    <div style="margin-top:2rem">{lock_card(f"Unlock all {N_SOURCES} official sources", "The places where opportunities are announced first: competition platforms, CTF calendars, open-source programmes, scholarship portals, Nepal tech communities and student perks.",
        ["Direct links to every official platform", "What each one is best for", "Grouped by goal, from first CTF to funded master's"], "sources.html")}</div>
  </div>
  <div class="members-only">{groups}</div>
</div></section>"""
    return page("sources.html", "Opportunity sources", "Official websites for hackathons, CTFs, open-source programmes, internships, scholarships, volunteering and tech communities, curated for students in Nepal.", body, "sources.html")

def build_learn():
    toc = '<div class="toc">' + "".join(f'<a href="#{t["id"]}">{e(t["title"])}</a>' for t in LEARN) + "</div>"
    tracks = ""
    for t in LEARN:
        n = len(t["steps"])
        steps = "".join(f'<li><label class="step-check"><input type="checkbox" data-learn-step="{t["id"]}" value="{i}" disabled><span>{e(x)}</span></label></li>' for i, x in enumerate(t["steps"]))
        res = "".join(source_card({"name": r["name"], "url": r["url"], "desc": r["desc"], "tag": "Free"}) for r in t["resources"])
        tracks += f"""<section class="track" id="{t['id']}">
  <div><h2><span class="cat-icon">{icon(t['icon'])}</span>{e(t['title'])}</h2><p class="pitch">{e(t['pitch'])}</p>
    <div class="learn-progress" data-learn-bar="{t['id']}" data-total="{n}"><span class="bar"><i></i></span><b data-learn-text>0 of {n} steps done</b></div>
    <ol class="path path-check">{steps}</ol>
    <p style="margin-top:.5rem">{ext(t['roadmap'], 'Full roadmap on roadmap.sh ' + icon("external"), "link-arrow")}</p></div>
  <div class="res-list">{res}</div>
</section>"""
    overview = "".join(f"""<div class="track-card">
  <span class="cat-icon">{icon(t['icon'])}</span><h3>{e(t['title'])}</h3><p>{e(t['pitch'])}</p>
  <p class="lock-count">{icon("lock")}{len(t['steps'])} steps · {len(t['resources'])} free resources</p>
</div>""" for t in LEARN)
    body = page_head("Learn", "Learn for free, then apply with confidence", "Six learning paths with the best free resources we know. Follow the steps in order, tick them off as you go, and build something at each one.",
                     [("index.html", "Home"), ("", "Learn")], f'<div class="members-only">{toc}</div>') + f"""
<div class="wrap visitors-only" style="padding-block:2.5rem 4rem">
  <div class="track-grid">{overview}</div>
  <div style="margin-top:2rem">{lock_card("Start a learning path", "Members get every step and resource, and can tick steps off to track their progress on any device.",
      ["Step-by-step paths in web, security, data and AI, CS, cloud and design", "Hand-picked free courses and official docs", "Progress saved to your account and shown on your dashboard"], "learn.html")}</div>
</div>
<div class="wrap members-only"><p class="learn-hint" data-auth-out>Sign in to save your progress.</p><p class="learn-hint" data-auth-in>{icon("check")}Tick steps as you finish them. Your progress is saved to your account.</p>{tracks}</div>"""
    return page("learn.html", "Learn for free", "Free learning paths in web development, cybersecurity, data and AI, computer science, cloud and design, with official resource links.", body, "learn.html")

def build_career():
    sections = [
        ("cv", "Write an internship CV", """<p>Recruiters spend under a minute on a first read, so keep it to one page and put your strongest proof near the top.</p>
<ol><li><strong>Header:</strong> name, city, phone, a professional email, LinkedIn and GitHub or portfolio link.</li>
<li><strong>Summary (2 lines):</strong> what you study, what you build, what role you want. Example: "Third-year BSc CSIT student who builds web apps with React and Node. Looking for a frontend internship."</li>
<li><strong>Skills:</strong> grouped (Languages, Frameworks, Tools). List only what you can use in an interview.</li>
<li><strong>Projects:</strong> 2 to 4, each with one line on the problem, the stack and a result or link.</li>
<li><strong>Education:</strong> degree, college, expected graduation year.</li>
<li><strong>Extras:</strong> hackathons, CTFs, club roles, volunteering, certifications.</li></ol>
<ul class="checklist">
<li>{check}<span>Save as PDF named <code>Firstname-Lastname-CV.pdf</code>.</span></li>
<li>{check}<span>Use action verbs: built, designed, reduced, led.</span></li>
<li>{check}<span>No photo, date of birth or citizenship number unless the employer asks.</span></li>
<li>{check}<span>Tailor the summary and project order to each role.</span></li></ul>"""),
        ("portfolio", "Build a portfolio with no work experience", """<p>Your projects are your experience. Three finished, documented projects beat ten half-done ones.</p>
<ul><li><strong>Solve a local problem:</strong> a bus route finder for your city, a college notice board, a Nepali-English vocabulary app.</li>
<li><strong>Write a README for each project:</strong> what it does, a screenshot, how to run it, what you learned.</li>
<li><strong>Deploy it:</strong> a live link is far more convincing than code alone. GitHub Pages, Cloudflare Pages and Vercel have free tiers.</li>
<li><strong>Show your process:</strong> short write-ups of a bug you fixed or a CTF you solved show how you think.</li></ul>"""),
        ("linkedin", "Set up LinkedIn properly", """<ul class="checklist">
<li>{check}<span>Clear photo, and a headline that says what you do: "BIT student · Web developer · Open to internships".</span></li>
<li>{check}<span>An About section of 3 to 5 lines in plain language.</span></li>
<li>{check}<span>Projects and certifications added with links.</span></li>
<li>{check}<span>Set "Open to work" for internships, visible to recruiters only if you prefer.</span></li>
<li>{check}<span>Post once a week about something you built or learned.</span></li></ul>"""),
        ("applications", "Write applications that get read", """<p>Most applications fail on basics: missed instructions, generic text or a missing link.</p>
<ol><li>Read the whole call twice and list every required item.</li>
<li>Answer the actual question in the first sentence of each response.</li>
<li>Use one specific example per claim: "I led a team of 4 at a 24-hour hackathon" instead of "I am a team player".</li>
<li>Submit 24 hours before the deadline. Portals slow down on the last day.</li>
<li>Email follow-ups: short, polite, with the role name in the subject line.</li></ol>"""),
        ("hackathons", "Prepare for a hackathon or CTF", """<ul><li><strong>Form a balanced team:</strong> someone who builds, someone who designs or presents, someone who knows the problem area.</li>
<li><strong>Set up before the clock starts:</strong> GitHub repo, a starter template, accounts for any APIs you plan to use.</li>
<li><strong>Scope small:</strong> one working feature with a clear demo beats five broken ones.</li>
<li><strong>For CTFs:</strong> split challenges by category, keep shared notes, and write up solutions afterwards.</li>
<li><strong>Practise the demo:</strong> 2 minutes on the problem, 2 on the demo, 1 on what's next.</li></ul>"""),
        ("interviews", "Prepare for interviews", """<ul><li><strong>Know your CV:</strong> be ready to explain every line and every project decision.</li>
<li><strong>Practise out loud:</strong> "Tell me about yourself" in 60 seconds, plus one story each for a challenge, a failure and teamwork.</li>
<li><strong>Technical rounds:</strong> practise problems on paper and explain your thinking as you go.</li>
<li><strong>Ask questions:</strong> about the team, the work you would do and how interns are supported.</li>
<li><strong>Online interviews:</strong> test your internet, camera and microphone 15 minutes early.</li></ul>"""),
        ("scams", "Spot fake opportunities", """<p>Real programmes publish their rules openly and never pressure you to pay quickly. Be careful when you see any of these:</p>
<ul class="checklist">
<li>{alert}<span>A fee to "reserve a seat", "process your selection" or "unlock your offer letter".</span></li>
<li>{alert}<span>No official website, or a website that copies a real organization's name with a slightly different address.</span></li>
<li>{alert}<span>Requests for citizenship copies, bank details, OTP codes or passwords at the application stage.</span></li>
<li>{alert}<span>Guaranteed jobs, guaranteed visas or prizes with no rules.</span></li>
<li>{alert}<span>Contact only through a personal phone number or a free email address.</span></li></ul>
<p>When in doubt, search the organizer's official site yourself instead of using the link you were sent, and ask your college or SWABUD at <code>{email}</code>.</p>"""),
        ("scholarship-docs", "Prepare scholarship documents early", """<p>Government scholarships often need documents that take weeks to collect. Start a folder now:</p>
<ul><li>Academic transcripts and certificates, attested by Nepal's Ministry of Foreign Affairs where required</li>
<li>Passport, valid well beyond your intended study period</li>
<li>English test scores, if required (check each programme's rules)</li>
<li>Two or three referees who know your academic or work record</li>
<li>Drafts of your personal statement, study plan and career plan</li></ul>
<p>Apply only through the official website or embassy. Government scholarships do not need paid agents.</p>"""),
    ]
    public = ("cv", "scams")  # free for everyone; the rest are for members
    toc = '<div class="toc">' + "".join(f'<a href="#{sid}">{e(t)}{"" if sid in public else LOCK_TAG}</a>' for sid, t, _ in sections) + "</div>"
    content = ""
    for i, (sid, t, html) in enumerate(sections):
        content += f"""<section class="track{'' if sid in public else ' members-only'}" id="{sid}" style="grid-template-columns:minmax(0,0.75fr) minmax(0,1.25fr)">
  <div><p class="eyebrow">Guide {i + 1} of {len(sections)}</p><h2 style="margin-top:.6rem">{e(t)}</h2></div>
  <div class="prose">{html.replace('{check}', icon('check')).replace('{alert}', icon('alert')).replace('{email}', SITE['email'])}</div>
</section>"""
        if i == 0:
            content += f'<div style="padding-block:1rem 2.5rem">{lock_card("Read all 8 career guides", "Two guides are open to everyone. Members get the full set, written for students in Nepal.", [e(x[1]) for x in sections if x[0] not in public], "career.html")}</div>'
    body = page_head("Career guides", "Get ready to apply", "Short, practical guides for students in Nepal: CVs, portfolios, LinkedIn, applications, hackathons, interviews and staying safe from fake offers.",
                     [("index.html", "Home"), ("", "Career guides")], toc) + f'<div class="wrap">{content}</div>'
    return page("career.html", "Career guides", "Practical guides for students: internship CVs, portfolios without experience, LinkedIn, applications, hackathon prep, interviews and spotting fake opportunities.", body, "career.html")

def submit_fields(px="s"):
    cats = [c[1] for c in CATS]
    return f"""<fieldset>
        <legend>The opportunity</legend>
        <div class="form-grid">
          <div class="field full"><label for="{px}-title">Title (required)</label><input class="input" id="{px}-title" name="title" required maxlength="140" placeholder="e.g. Butwal Student Hackathon 2027"></div>
          <div class="field"><label for="{px}-category">Category (required)</label><select class="input" id="{px}-category" name="category" required>{opts(cats, "Choose a category")}</select></div>
          <div class="field"><label for="{px}-org">Organizer (required)</label><input class="input" id="{px}-org" name="organizer" required maxlength="120" placeholder="Company, college or community"></div>
          <div class="field full"><label for="{px}-link">Official link (required)</label><input class="input" id="{px}-link" name="official_link" type="url" required pattern="https?://.+" placeholder="https://"><span class="hint">The organizer's own page where students apply or register.</span></div>
          <div class="field"><label for="{px}-opens">Applications open</label><input class="input" id="{px}-opens" name="opens" type="date"></div>
          <div class="field"><label for="{px}-deadline">Application deadline</label><input class="input" id="{px}-deadline" name="deadline" type="date"></div>
          <div class="field"><label for="{px}-date">Event or start date</label><input class="input" id="{px}-date" name="start_date" type="date"></div>
          <div class="field"><label for="{px}-end">End date</label><input class="input" id="{px}-end" name="end_date" type="date"></div>
          <div class="field"><label for="{px}-mode">Format (required)</label><select class="input" id="{px}-mode" name="format" required>{opts(["Online", "In person", "Online or in person"], "Choose")}</select></div>
          <div class="field"><label for="{px}-location">Location</label><input class="input" id="{px}-location" name="location" maxlength="100" placeholder="City, or Remote"></div>
          <div class="field"><label for="{px}-cost">Cost for students</label><input class="input" id="{px}-cost" name="cost" maxlength="100" placeholder="Free, or the exact fee"></div>
          <div class="field"><label for="{px}-level">Level</label><select class="input" id="{px}-level" name="level">{opts(["Beginner-friendly", "Intermediate", "Advanced", "All levels"], "Choose")}</select></div>
          <div class="field full"><label for="{px}-who">Who can apply (required)</label><input class="input" id="{px}-who" name="who_can_apply" required maxlength="200" placeholder="e.g. Bachelor's IT students, any year, teams of 2 to 4"></div>
          <div class="field full"><label for="{px}-desc">Short description (required)</label><textarea class="input" id="{px}-desc" name="description" required maxlength="1500" placeholder="What it is, what participants get, anything students should know"></textarea></div>
        </div>
      </fieldset>"""

def submit_aside():
    return f"""<div class="callout"><h3>{icon("check")}What we list</h3><ul>
      <li>Hackathons, CTFs and competitions</li><li>Internships, fellowships and mentorships</li><li>Scholarships and exchange programmes</li><li>Events, conferences, workshops and meetups</li><li>Courses (free or paid), volunteering and student programmes</li></ul></div>
    <div class="callout callout-warn"><h3>{icon("alert")}What we don't list</h3><ul>
      <li>Anything that charges students to "reserve" a place</li><li>Offers with no official page or named organizer</li><li>Paid courses presented as scholarships</li><li>Recruitment that asks for fees or bank details</li></ul></div>"""

def build_submit():
    body = page_head("Submit", "Submit an opportunity", "Listing on SWABUD is free. Submit from your profile, and follow the review of everything you send in one place.",
                     [("index.html", "Home"), ("", "Submit")]) + f"""
<section class="section" style="padding-top:2.25rem"><div class="wrap detail">
  <div>
    <div class="gate-card" data-auth-out>
      <span class="cat-icon">{icon("lock")}</span>
      <h2>Sign in to submit an opportunity</h2>
      <p>Submissions now come from your SWABUD profile, so we can reply to you, show you the review status of each one, and keep spam off the board. It takes less than a minute with Google.</p>
      <div class="gate-actions">
        <button class="btn btn-google" type="button" data-google-signin data-next="profile.html#submit">{GOOGLE_G}Continue with Google</button>
        <a class="btn btn-navy" href="login.html" data-set-next="profile.html#submit">Sign in with email</a>
        <a class="btn btn-ghost" href="signup.html" data-set-next="profile.html#submit">Create an account</a>
      </div>
      <p class="hint">An organizer without an account? Email the details and the official link to <code>{SITE['email']}</code>.</p>
    </div>
    <div class="gate-card" data-auth-in>
      <span class="cat-icon">{icon("send")}</span>
      <h2>You're logged in</h2>
      <p>The submission form is in your profile, together with the status of everything you've sent.</p>
      <div class="gate-actions"><a class="btn btn-lime" href="profile.html#submit">Open the submission form {icon("arrow")}</a></div>
    </div>
  </div>
  <aside style="display:grid;gap:1rem;align-content:start">
    {submit_aside()}
    <div class="callout"><h3>{icon("clock")}What happens next</h3><ul>
      <li>Your submission is saved to your profile and arrives at {SITE['email']}.</li><li>We check it against the official link and may email you with questions.</li><li>Once confirmed, it goes live with today's check date and your profile shows it as published.</li></ul></div>
  </aside>
</div></section>"""
    return page("submit.html", "Submit an opportunity", "Organizers and students can submit hackathons, CTFs, internships, jobs, scholarships, events and programmes to SWABUD for free from their profile.", body, "", page_id="submit")

# ---------------------------------------------------------------- accounts
def auth_side():
    perks = [("bookmark", "Saved on every device", "Bookmark on your phone, open it on your laptop."),
             ("list", "Track every application", "Saved, Preparing, Applied, Accepted, with your own notes."),
             ("clock", "Never miss a deadline", "Your dates count down in Nepal time, with a heads-up before they close."),
             ("trophy", "Your SWABUD Passport", "One link with everything you've done, verified by SWABUD.")]
    li = "".join(f'<li><span class="auth-perk-ic">{icon(i)}</span><span><strong>{e(t)}</strong><span>{e(p)}</span></span></li>' for i, t, p in perks)
    return f"""<aside class="auth-side navy"><div class="navy-pattern"></div>
    <div class="auth-side-inner">
      <img src="assets/img/logo-lockup-white.svg" alt="SWABUD: Discover. Connect. Grow." width="200" height="42">
      <h2>One free account for every opportunity in Nepal.</h2>
      <ul class="auth-perks">{li}</ul>
      <p class="auth-free">{icon("shield")}Free for students. We never sell or share your data.</p>
    </div>
  </aside>"""

def auth_notes():
    return f"""<div class="mode-note" data-demo-note hidden>{icon("alert")}<span><strong>Preview mode.</strong> Accounts in this preview are stored only in this browser and no emails are sent; codes appear on screen. On swabud.tech, sign-in runs on Supabase with real Google sign-in and emailed codes.</span></div>
      <div class="mode-note" data-setup-note hidden>{icon("clock")}<span><strong>Accounts are being set up.</strong> Sign-in opens soon. Until then you can still browse, save opportunities on this device, and email <code>{SITE['email']}</code>.</span></div>"""

def pw_field(fid, label, auto, minlen=True, meter=False):
    m = '<div class="pw-meter" data-pw-meter aria-hidden="true"><i></i><i></i><i></i><i></i></div><span class="hint" data-pw-hint>At least 8 characters. Mix letters, numbers and a symbol.</span>' if meter else ""
    return f"""<div class="field full"><label for="{fid}">{label}</label>
          <div class="pw-wrap"><input class="input" id="{fid}" name="{fid}" type="password" required {'minlength="8"' if minlen else ''} autocomplete="{auto}" maxlength="72"><button class="pw-toggle" type="button" data-pw-toggle="{fid}" aria-label="Show password" aria-pressed="false">{icon("eye")}</button></div>{m}</div>"""

def code_field(fid):
    return f"""<div class="field full"><label for="{fid}">6-digit code (required)</label>
          <input class="input code-input" id="{fid}" name="code" required inputmode="numeric" autocomplete="one-time-code" pattern="[0-9]{{6,10}}" maxlength="10" placeholder="••••••"></div>"""

def auth_page(path, title, desc, card, page_id):
    body = f"""<section class="auth-wrap"><div class="wrap auth-grid">
  <div class="auth-card">
    {auth_notes()}
    {card}
  </div>
  {auth_side()}
</div></section>"""
    return page(path, title, desc, body, "", noindex=True, page_id=page_id)

def auth_tabs(active):
    t = lambda k, label: f'<button class="auth-tab" type="button" role="tab" data-auth-tab="{k}" aria-selected="{"true" if k == active else "false"}">{label}</button>'
    return f'<div class="auth-tabs" role="tablist" aria-label="Sign in or create an account">{t("login", "Sign in")}{t("signup", "Create account")}</div>'

def auth_card():
    """One card for signing in and creating an account (login.html and signup.html show the same card, on a different tab)."""
    interest = "".join(f'<label class="chip-check"><input type="checkbox" name="interests" value="{c[0]}"><span>{e(c[2])}</span></label>' for c in CATS)
    google = f'<button class="btn btn-google btn-lg" type="button" data-google-signin>{GOOGLE_G}Continue with Google</button>'
    return f"""<div data-step="login">
      <h1>Welcome back</h1>
      <p class="auth-lead">Sign in to see your saved list, tracker and next deadlines.</p>
      {auth_tabs("login")}
      {google}
      <div class="or"><span>or sign in with email</span></div>
      <form class="auth-form" id="login-form" novalidate>
        <div class="form-grid">
          <div class="field full"><label for="l-email">Email</label><input class="input" id="l-email" name="email" type="email" required autocomplete="email" placeholder="you@example.com"></div>
          {pw_field("l-password", "Password", "current-password", minlen=False)}
        </div>
        <div class="auth-row"><span></span><a href="forgot-password.html" data-carry-email="#l-email">Forgot password?</a></div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime btn-lg btn-block" type="submit">Sign in</button>
      </form>
      <p class="auth-switch">New to SWABUD? <button class="link-btn" type="button" data-auth-tab="signup">Create a free account</button></p>
    </div>
    <div data-step="signup" hidden>
      <h1>Create your free account</h1>
      <p class="auth-lead">Save opportunities, track your applications and get recommendations that fit you.</p>
      {auth_tabs("signup")}
      {google}
      <div class="or"><span>or sign up with email</span></div>
      <form class="auth-form" id="signup-form" novalidate>
        <div class="form-grid">
          <div class="field full"><label for="su-name">Full name</label><input class="input" id="su-name" name="name" required maxlength="80" autocomplete="name"></div>
          <div class="field full"><label for="su-email">Email</label><input class="input" id="su-email" name="email" type="email" required autocomplete="email" placeholder="you@example.com"></div>
          {pw_field("su-password", "Password", "new-password", meter=True)}
          {pw_field("su-password2", "Confirm password", "new-password")}
          <fieldset class="field full"><legend class="label">I'm interested in <span class="optional">(optional)</span></legend><div class="chips">{interest}</div></fieldset>
          <label class="check full" for="su-terms"><input type="checkbox" id="su-terms" name="terms" required><span>I agree to the <a href="terms.html">terms of use</a> and <a href="privacy.html">privacy policy</a>.</span></label>
        </div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime btn-lg btn-block" type="submit">Create my account</button>
      </form>
      <p class="auth-switch">Already have an account? <button class="link-btn" type="button" data-auth-tab="login">Sign in</button></p>
    </div>
    <div data-step="code" hidden>
      <p class="eyebrow">Confirm your email</p>
      <h1>Enter your code</h1>
      <p class="auth-lead">Your email isn't confirmed yet. We sent a new code to <strong data-code-email></strong>.</p>
      <div class="demo-code" data-demo-code hidden></div>
      <form class="auth-form" id="login-code-form" novalidate>
        <div class="form-grid">{code_field("lc-code")}</div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime btn-lg btn-block" type="submit">{icon("check")}Confirm and sign in</button>
      </form>
      <div class="auth-row"><button class="link-btn" type="button" data-resend="signup">Resend code</button><button class="link-btn" type="button" data-back="login">Back to sign in</button></div>
    </div>
    <div data-step="signup-code" hidden>
      <p class="eyebrow">Step 2 of 2</p>
      <h1>Check your email</h1>
      <p class="auth-lead">We sent a 6-digit code to <strong data-code-email></strong>. Enter it below to confirm your account. It can take a minute to arrive, so check spam too.</p>
      <div class="demo-code" data-demo-code hidden></div>
      <form class="auth-form" id="signup-code-form" novalidate>
        <div class="form-grid">{code_field("sc-code")}</div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime btn-lg btn-block" type="submit">{icon("check")}Confirm my account</button>
      </form>
      <div class="auth-row"><button class="link-btn" type="button" data-resend="signup">Resend code</button><button class="link-btn" type="button" data-back="signup">Use a different email</button></div>
    </div>"""

def build_login():
    return auth_page("login.html", "Sign in", "Sign in to SWABUD, or create a free account, with Google or email.", auth_card(), "login")

def build_signup():
    card = auth_card().replace('<div data-step="login">', '<div data-step="login" hidden>', 1).replace('<div data-step="signup" hidden>', '<div data-step="signup">', 1)
    return auth_page("signup.html", "Create an account", "Create a free SWABUD account with Google or email to save opportunities, track applications and submit listings.", card, "signup")

def build_forgot():
    card = f"""<div data-step="email">
      <p class="eyebrow">Forgot password</p>
      <h1>Reset your password</h1>
      <p class="auth-lead">Enter the email you signed up with. We'll send you a 6-digit code to set a new password.</p>
      <form class="auth-form" id="forgot-form" novalidate>
        <div class="form-grid"><div class="field full"><label for="fp-email">Email</label><input class="input" id="fp-email" name="email" type="email" required autocomplete="email" placeholder="you@example.com"></div></div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime btn-block" type="submit">{icon("send")}Send reset code</button>
      </form>
      <p class="auth-switch">Remembered it? <a href="login.html">Back to log in</a></p>
      <p class="hint" style="margin-top:.75rem">Signed up with Google? You don't need a password: use Continue with Google on the log in page.</p>
    </div>
    <div data-step="reset" hidden>
      <p class="eyebrow">Step 2 of 2</p>
      <h1>Enter code and new password</h1>
      <p class="auth-lead">If an account exists for <strong data-code-email></strong>, a 6-digit code is on its way. Check spam if you don't see it.</p>
      <div class="demo-code" data-demo-code hidden></div>
      <form class="auth-form" id="reset-form" novalidate>
        <div class="form-grid">
          {code_field("rp-code")}
          {pw_field("rp-password", "New password", "new-password", meter=True)}
          {pw_field("rp-password2", "Confirm new password", "new-password")}
        </div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime btn-block" type="submit">{icon("lock")}Reset password</button>
      </form>
      <div class="auth-row"><button class="link-btn" type="button" data-resend="recovery">Resend code</button><button class="link-btn" type="button" data-back="email">Use a different email</button></div>
    </div>
    <div data-step="newpass" hidden>
      <p class="eyebrow">Almost done</p>
      <h1>Choose a new password</h1>
      <p class="auth-lead">Your reset link worked. Set a new password for your account.</p>
      <form class="auth-form" id="newpass-form" novalidate>
        <div class="form-grid">
          {pw_field("np-password", "New password", "new-password", meter=True)}
          {pw_field("np-password2", "Confirm new password", "new-password")}
        </div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime btn-block" type="submit">{icon("lock")}Save new password</button>
      </form>
    </div>
    <div data-step="done" hidden>
      <span class="done-icon">{icon("check")}</span>
      <h1>Password updated</h1>
      <p class="auth-lead">You're logged in with your new password.</p>
      <a class="btn btn-lime btn-block" href="profile.html">Go to my profile {icon("arrow")}</a>
    </div>"""
    return auth_page("forgot-password.html", "Reset your password", "Reset your SWABUD password with a code sent to your email.", card, "forgot")

def opp_payload():
    """Compact listing data embedded in profile.html for the tracker and recommendations."""
    out = []
    for o in OPPS:
        out.append({"s": o["slug"], "t": o["title"], "c": o["category"], "cl": CAT[o["category"]][2], "o": o["organizer"], "b": o["base"],
                    "op": o["opens"], "dl": o["deadline"], "st": o["start"], "en": o["end"], "r": o["region"], "f": 1 if o["free"] else 0,
                    "w": short_when(o), "lv": o["level"], "v": o["verified"], "l": o["link"]})
    return json.dumps(out, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")

def build_profile():
    interest = "".join(f'<label class="chip-check"><input type="checkbox" name="interests" value="{c[0]}"><span>{e(c[2])}</span></label>' for c in CATS)
    stages = [("saved", "Saved"), ("preparing", "Preparing"), ("applied", "Applied"), ("accepted", "Accepted"), ("rejected", "Not selected")]
    filt = '<button class="chip" type="button" data-track-filter="" aria-pressed="true">All <span data-track-n=""></span></button>' + "".join(
        f'<button class="chip" type="button" data-track-filter="{k}" aria-pressed="false">{v} <span data-track-n="{k}"></span></button>' for k, v in stages)
    stats = [("saved", "Saved", "bookmark"), ("active", "Preparing or applied", "list"), ("closing", "Closing in 7 days", "clock"), ("submitted", "Submissions", "send")]
    stat_html = "".join(f'<div class="stat"><span class="cat-icon">{icon(i)}</span><b class="mono" data-stat="{k}">0</b><span>{e(t)}</span></div>' for k, t, i in stats)
    nav = "".join(f'<button class="app-nav-item" role="tab" type="button" id="tab-{k}" aria-controls="panel-{k}" aria-selected="{"true" if k == "overview" else "false"}" data-tab="{k}">{icon(i)}<span>{t}</span>{x}</button>'
                  for k, t, i, x in [("overview", "Overview", "compass", ""), ("saved", "Saved &amp; tracker", "list", '<span class="tab-count" data-count-saved>0</span>'),
                                     ("passport", "Passport", "trophy", '<span class="tab-new">New</span>'), ("submit", "Submit a listing", "send", ""), ("settings", "Settings", "settings", "")])
    nav = f'<div role="tablist" aria-label="Dashboard sections" aria-orientation="vertical" class="app-tablist">{nav}</div>'
    body = f"""<div class="app-head profile-head">
  <span class="avatar avatar-lg" data-avatar></span>
  <div class="profile-who">
    <h1 data-profile-greet>Your dashboard</h1>
    <p data-profile-sub>Loading your account...</p>
  </div>
  <div class="profile-actions">
    <a class="btn btn-ghost btn-sm" href="#settings" data-tab-link="settings">{icon("settings")}Edit profile</a>
    <a class="btn btn-lime btn-sm" href="opportunities.html">{icon("search")}Find opportunities</a>
  </div>
</div>
<div class="profile-body">
  {auth_notes()}
  <div class="empty" data-profile-off hidden>
    <h3>Sign-in isn't available yet</h3>
    <p>Accounts are being set up. You can still browse and save opportunities on this device.</p>
    <a class="btn btn-navy" href="opportunities.html">Browse opportunities</a>
  </div>
  <p class="profile-loading" data-profile-loading>{icon("clock")}Loading your profile...</p>

  <div class="tab-panel" role="tabpanel" id="panel-overview" aria-labelledby="tab-overview" data-panel="overview" hidden>
    <div class="stat-grid">{stat_html}</div>
    <div class="nudge" data-nudge hidden>{icon("spark")}<span>Pick your interests to get recommendations that fit you.</span><a class="btn btn-navy btn-sm" href="#settings" data-tab-link="settings">Choose interests</a></div>
    <div class="dash-grid">
      <div class="panel-card">
        <div class="panel-head"><div><h2>New since your last visit</h2><p data-new-sub>Listings added or re-checked since you were last here.</p></div></div>
        <ul class="mini-list" data-new-list></ul>
        <a class="link-arrow" href="opportunities.html" data-new-link style="margin-top:.8rem;font-size:.88rem">Browse all {icon("arrow")}</a>
      </div>
      <div class="panel-card">
        <div class="panel-head"><div><h2>Learning progress</h2><p>Steps you've ticked off on the learning paths.</p></div><a class="link-arrow" href="learn.html">Learn {icon("arrow")}</a></div>
        <ul class="mini-list" data-learn-list></ul>
      </div>
      <div class="panel-card">
        <div class="panel-head"><div><h2>Your profile</h2><p data-complete-text>Complete your profile for better recommendations.</p></div></div>
        <div class="meter"><i data-complete-bar style="width:0"></i></div>
        <ul class="mini-list" data-complete-list></ul>
        <a class="link-arrow" href="#settings" data-tab-link="settings" style="margin-top:.8rem;font-size:.88rem">Edit profile {icon("arrow")}</a>
      </div>
    </div>
    <div class="overview-grid">
      <div class="panel-card">
        <div class="panel-head"><div><h2>What's next for you</h2><p>Dates from your saved list, counting down in Nepal time.</p></div><a class="link-arrow" href="#saved" data-tab-link="saved">Tracker {icon("arrow")}</a></div>
        <ol class="next-list" data-next-list></ol>
        <div class="empty small" data-next-empty hidden><p>Save opportunities and their deadlines will appear here.</p><a class="btn btn-navy btn-sm" href="opportunities.html">Browse opportunities</a></div>
      </div>
      <div class="panel-card">
        <div class="panel-head"><div><h2>Coming up on SWABUD</h2><p>The next dates across every listing.</p></div><a class="link-arrow" href="calendar.html">Calendar {icon("arrow")}</a></div>
        <ol class="next-list" data-board-list></ol>
      </div>
    </div>
    <div class="section-head" style="margin-top:2.75rem"><div><p class="eyebrow">Picked for you</p><h2>Recommended for you</h2><p data-reco-why>Open now and closing soon.</p></div><a class="link-arrow" href="#settings" data-tab-link="settings">Change interests {icon("arrow")}</a></div>
    <div class="mini-grid" data-reco-list></div>
  </div>

  <div class="tab-panel" role="tabpanel" id="panel-saved" aria-labelledby="tab-saved" data-panel="saved" hidden>
    <div class="panel-head panel-head-lg"><div><h2>Saved and application tracker</h2><p>Move each opportunity through your own stages and keep private notes. Only you can see this.</p></div>
      <div class="actions"><button class="btn btn-ghost btn-sm" type="button" data-ics-export>{icon("download")}Add my dates to calendar</button><a class="btn btn-navy btn-sm" href="opportunities.html">{icon("plus")}Find more</a></div></div>
    <div class="chips track-filters" role="group" aria-label="Filter by stage">{filt}</div>
    <ul class="track-list" data-track-list></ul>
    <div class="empty" data-track-empty hidden>
      <h3>Nothing here yet</h3>
      <p>Tap the bookmark on any opportunity to add it to your tracker.</p>
      <a class="btn btn-navy" href="opportunities.html">Browse opportunities</a>
    </div>
  </div>

  <div class="tab-panel" role="tabpanel" id="panel-passport" aria-labelledby="tab-passport" data-panel="passport" hidden>
    <div id="pp-app"></div>
  </div>

  <div class="tab-panel" role="tabpanel" id="panel-submit" aria-labelledby="tab-submit" data-panel="submit" hidden>
    <div class="detail">
      <form class="form-card" id="profile-submit" data-form="submit" data-subject="New opportunity submission" data-title-field="title" novalidate>
        {honeypot()}
        {submit_fields("ps")}
        <fieldset>
          <legend>About you</legend>
          <div class="form-grid">
            <div class="field"><label for="ps-name">Your name (required)</label><input class="input" id="ps-name" name="name" required maxlength="80" autocomplete="name"></div>
            <div class="field"><label for="ps-email">Your email (required)</label><input class="input" id="ps-email" name="email" type="email" required autocomplete="email"></div>
            <div class="field full"><label for="ps-role">Your relationship to this opportunity</label><select class="input" id="ps-role" name="relationship">{opts(["I am the organizer", "I am part of the organizing team", "I am a student sharing it", "Other"])}</select></div>
            {consent("ps-consent")}
          </div>
        </fieldset>
        <p class="error" data-form-error role="alert" hidden></p>
        <button class="btn btn-lime" type="submit" style="margin-top:1.5rem">{icon("send")}Send submission</button>
        {form_result()}
      </form>
      <aside style="display:grid;gap:1rem;align-content:start">
        <div class="panel-card">
          <div class="panel-head"><div><h2>My submissions</h2><p>Everything you've sent, with its review status.</p></div></div>
          <ul class="sub-list" data-sub-list></ul>
          <p class="hint" data-sub-empty>You haven't submitted anything yet.</p>
        </div>
        {submit_aside()}
      </aside>
    </div>
  </div>

  <div class="tab-panel" role="tabpanel" id="panel-settings" aria-labelledby="tab-settings" data-panel="settings" hidden>
    <div class="settings-grid">
      <form class="form-card" id="profile-form" novalidate>
        <h2 class="card-title">Edit profile</h2>
        <div class="form-grid">
          <div class="field full"><label for="pf-name">Full name (required)</label><input class="input" id="pf-name" name="full_name" required maxlength="80" autocomplete="name"></div>
          <div class="field full"><label for="pf-email">Email</label><input class="input" id="pf-email" type="email" disabled><span class="hint" data-provider-hint></span></div>
          <div class="field"><label for="pf-college">College</label><input class="input" id="pf-college" name="college" maxlength="120" placeholder="e.g. Mahendra Multiple Campus"></div>
          <div class="field"><label for="pf-programme">Programme and year</label><input class="input" id="pf-programme" name="programme" maxlength="80" placeholder="e.g. BIT, 2nd year"></div>
          <div class="field"><label for="pf-city">City or district</label><input class="input" id="pf-city" name="city" maxlength="60" placeholder="e.g. Nepalgunj"></div>
          <div class="field"><label for="pf-region">Show me first</label><select class="input" id="pf-region" name="region"><option value="">Anywhere</option><option value="nepal">In Nepal</option><option value="online">Online</option><option value="abroad">Abroad</option></select></div>
          <fieldset class="field full"><legend class="label">Interests</legend><div class="chips">{interest}</div></fieldset>
          <label class="check full" for="pf-alerts"><input type="checkbox" id="pf-alerts" name="alerts"><span>Email me the weekly SWABUD roundup of verified opportunities.</span></label>
        </div>
        <p class="error" data-auth-error role="alert" hidden></p>
        <button class="btn btn-lime" type="submit" style="margin-top:1.25rem">{icon("check")}Save changes</button>
      </form>
      <div style="display:grid;gap:1.25rem;align-content:start">
        <form class="form-card" id="password-form" novalidate>
          <h2 class="card-title" data-pw-title>Change password</h2>
          <p class="hint" data-pw-note style="margin-bottom:1rem"></p>
          <div class="form-grid">
            {pw_field("pw-new", "New password", "new-password", meter=True)}
            {pw_field("pw-new2", "Confirm new password", "new-password")}
          </div>
          <p class="error" data-auth-error role="alert" hidden></p>
          <button class="btn btn-navy" type="submit" style="margin-top:1.25rem">{icon("lock")}Update password</button>
        </form>
        <div class="form-card">
          <h2 class="card-title">Account</h2>
          <p class="hint" data-account-meta></p>
          <div class="account-actions">
            <button class="btn btn-ghost" type="button" data-signout>{icon("logout")}Sign out</button>
            <button class="btn btn-ghost btn-danger" type="button" data-delete-account>Request account deletion</button>
          </div>
          <p class="hint" data-delete-msg hidden></p>
        </div>
      </div>
    </div>
  </div>
</div>
"""
    phone = appbar("profile.html", "", "Me") + '<nav class="app-seg" aria-label="Dashboard sections">' + "".join(
        f'<button class="app-seg-btn" type="button" data-tab-link="{k}" data-bar-tab="{k}">{t}</button>'
        for k, t in [("overview", "Overview"), ("saved", "Tracker"), ("passport", "Passport"), ("submit", "Submit"), ("settings", "Settings")]) + "</nav>"
    return app_page("profile.html", "My dashboard", "Your SWABUD dashboard: saved opportunities, application tracker, learning progress, submissions and settings.", "student", nav, body, "profile", scripts=("data.js", "profile.js", "vendor/qrcode.js", "passport.js"), phone=phone)

def build_data_js():
    """Compact listing + learning data for member features (dashboard, heads-up banner)."""
    learn = [{"id": t["id"], "t": t["title"], "n": len(t["steps"])} for t in LEARN]
    with open(os.path.join(ROOT, "assets", "js", "data.js"), "w", encoding="utf-8") as f:
        f.write("/* Generated by _source/build.py from _source/data. Do not edit by hand. */\n"
                f"window.SWABUD_DATA = {opp_payload()};\n"
                f"window.SWABUD_LEARN = {json.dumps(learn, ensure_ascii=False, separators=(',', ':'))};\n"
                "if (window.SWABUD_LIVE) window.SWABUD_LIVE.mergeData();\n")

def build_join():
    roles = [("Campus Ambassador", "Share verified opportunities at your college, send us local events and host short sessions on applying.", "users"),
             ("Opportunity Researcher", "Find opportunities and check them against official sources using our verification steps.", "search"),
             ("Content Creator", "Write captions, carousels and short guides, and make Reels about opportunities and skills.", "pen"),
             ("Designer or Developer", "Improve the website, design social templates, or build new features like alerts.", "code")]
    cards = "".join(f'<div class="value"><span class="cat-icon">{icon(i)}</span><h3 style="margin-top:.8rem">{e(t)}</h3><p>{e(p)}</p></div>' for t, p, i in roles)
    body = page_head("Join", "Join SWABUD", "SWABUD is built by students. Help classmates across Nepal find opportunities they would otherwise miss, and grow your own skills and network on the way.",
                     [("index.html", "Home"), ("", "Join SWABUD")]) + f"""
<section class="section"><div class="wrap">
  <div class="section-head"><div><p class="eyebrow">Volunteer roles</p><h2>Pick how you want to help</h2><p>Roles are flexible, usually 1 to 3 hours a week, and you can do them from anywhere in Nepal.</p></div></div>
  <div class="value-grid" style="grid-template-columns:repeat(auto-fit,minmax(min(100%,240px),1fr))">{cards}</div>
</div></section>
<section class="section section-alt"><div class="wrap split">
  <div>
    <p class="eyebrow">What you get</p>
    <h2 style="margin-top:.6rem;font-size:var(--step-2)">Real experience you can show</h2>
    <ul class="checklist" style="margin-top:1.25rem;display:grid;gap:.6rem">
      <li>{icon("check")}<span>A certificate and public credit on SWABUD</span></li>
      <li>{icon("check")}<span>Work you can put in your portfolio and on LinkedIn</span></li>
      <li>{icon("check")}<span>Early access to opportunities and a network of students across Nepal</span></li>
      <li>{icon("check")}<span>A reference letter after six active months</span></li>
    </ul>
    <p class="hint" style="margin-top:1rem">These are volunteer roles. SWABUD does not promise payment or jobs.</p>
  </div>
  <form class="form-card" data-form="join" data-subject="Join SWABUD application" data-title-field="role" novalidate>
    {honeypot()}
    <div class="form-grid">
      <div class="field full"><label for="j-role">Role (required)</label><select class="input" id="j-role" name="role" required>{opts([r[0] for r in roles], "Choose a role")}</select></div>
      <div class="field"><label for="j-name">Full name (required)</label><input class="input" id="j-name" name="name" required maxlength="80" autocomplete="name"></div>
      <div class="field"><label for="j-email">Email (required)</label><input class="input" id="j-email" name="email" type="email" required autocomplete="email"></div>
      <div class="field"><label for="j-college">College (required)</label><input class="input" id="j-college" name="college" required maxlength="120"></div>
      <div class="field"><label for="j-city">City or district (required)</label><input class="input" id="j-city" name="city" required maxlength="60"></div>
      <div class="field full"><label for="j-program">Programme and year</label><input class="input" id="j-program" name="programme" maxlength="80" placeholder="e.g. BIT, 2nd year"></div>
      <div class="field full"><label for="j-why">Why do you want to join? (required)</label><textarea class="input" id="j-why" name="why" required maxlength="1200" placeholder="A few lines about you and what you'd like to do"></textarea></div>
      <div class="field full"><label for="j-links">Links (LinkedIn, GitHub, portfolio)</label><input class="input" id="j-links" name="links" maxlength="300"></div>
      {consent("j-consent")}
    </div>
    <p class="error" data-form-error role="alert" hidden></p>
    <button class="btn btn-lime" type="submit" style="margin-top:1.25rem">{icon("send")}Send application</button>
    {form_result()}
  </form>
</div></section>"""
    return page("join.html", "Join SWABUD", "Become a SWABUD campus ambassador, opportunity researcher, content creator, designer or developer.", body, "")

def build_about():
    n_nepal = sum(1 for o in OPPS if o["region"] == "nepal")
    n_free = sum(1 for o in OPPS if o["free"])
    values = [("Accessibility", "Free for students, mobile-first, plain language, and built for every province, not only Kathmandu valley."),
              ("Trust", "Every listing is checked against its official source and shows the date we last checked it."),
              ("Learning", "Every listing and guide should leave you knowing something new, even when it isn't the right fit."),
              ("Community", "Students, clubs, colleges and organizers help each other, and credit is always given."),
              ("Growth", "Small steps and honest progress. No promises of jobs, visas or results.")]
    vals = "".join(f'<div class="value"><h3>{e(t)}</h3><p>{e(p)}</p></div>' for t, p in values)
    does = [("search", "Finds opportunities", "We watch official platforms, college notices, community pages and organizer announcements for hackathons, CTFs, internships, jobs, fellowships, scholarships, events, courses, volunteering and student programmes."),
            ("check", "Checks them at the source", "A post is only a lead. A listing goes live after we confirm the organizer, eligibility, dates, format, cost and the real application link on the official page."),
            ("clock", "Keeps them up to date", "Statuses and countdowns switch by themselves in Nepal time: Opens in, Open, Closing soon, Happening now and Closed. We recheck open listings every week."),
            ("list", "Helps you apply", "Members save opportunities, track each application from Saved to Accepted, keep a checklist and notes, and get a heads-up before deadlines."),
            ("book", "Builds your skills", "Free learning paths and practical career guides, from your first CV to hackathon prep and spotting fake offers."),
            ("users", "Connects the community", "Partner communities, campus ambassadors and organizers across Nepal, so opportunities reach students outside the big cities too.")]
    does_html = "".join(f'<div class="value"><span class="cat-icon">{icon(i)}</span><h3 style="margin-top:.8rem">{e(t)}</h3><p>{e(p)}</p></div>' for i, t, p in does)
    student_steps = [("Browse", "See a preview of open opportunities, with statuses and countdowns, without an account."),
                     ("Create a free account", "Sign up with Google or email in under a minute to unlock every listing, the calendar, sources and guides."),
                     ("Save and plan", "Save what fits, tick off the application checklist, and watch your deadlines on your dashboard."),
                     ("Apply at the source", "Every application happens on the organizer's official page. SWABUD never asks you to pay to apply.")]
    steps_html = lambda st: "".join(f"<li><h3>{e(t)}</h3><p>{e(p)}</p></li>" for t, p in st)
    rows = [("Preview of opportunities, with search and categories", True, True), ("Live statuses and countdowns", True, True),
            ("Summaries, eligibility and dates", True, True), ("Official links and how-to-apply steps", False, True),
            ("Every listing, with all filters", False, True), ("Full deadline calendar and My saved dates", False, True),
            (f"All {N_SOURCES} official sources", False, True), ("Learning paths with saved progress", False, True),
            ("All 8 career guides", False, True), ("Save, track and checklist applications", False, True),
            ("Deadline heads-up and what's new", False, True), ("Submit opportunities", False, True)]
    yes, no = f'<span class="yes">{icon("check")}<span class="visually-hidden">Yes</span></span>', '<span class="no">–<span class="visually-hidden">No</span></span>'
    table = "".join(f"<tr><th scope=\"row\">{e(r)}</th><td>{yes if v else no}</td><td>{yes if m else no}</td></tr>" for r, v, m in rows)
    faqs = [("Is SWABUD free?", "Yes. Browsing, the account and every member feature are free for students. Some listed opportunities, such as certification exams, charge their own fees, and each listing says so."),
            ("Why do I need an account to see everything?", "An account lets us keep your saved list, tracker and progress in one place, and helps us keep the platform useful and free of spam. It's free and takes under a minute."),
            ("Does SWABUD run these opportunities?", "No. Organizers run them. We check the details and send you to the official page to apply."),
            ("Who is SWABUD for?", "Students in Nepal who are interested in technology, from first-year BCA, BIT, BSc CSIT and BE students to fresh graduates, plus the clubs, colleges and companies that run genuine opportunities."),
            ("How can my club or company work with SWABUD?", "List an opportunity for free from the Submit page, or write to us on the Contact page about events, sessions and outreach.")]
    faq = "".join(f"<details><summary>{e(q)}</summary><p>{e(a)}</p></details>" for q, a in faqs)
    live_n = sum(1 for o in OPPS if status_now(o) != "closed")
    facts = [("What it is", "A free platform that lists checked opportunities for students in Nepal"), ("Who it's for", "IT and tech-interested students, from first year to fresh graduates, in every province"),
             ("What it costs", "Free for students: browsing, the account and every member feature"), ("Tagline", SITE["tagline"]),
             ("Website", "swabud.tech"), ("Contact", SITE["email"])]
    facts_html = "".join(f"<div><dt>{e(k)}</dt><dd>{e(v)}</dd></div>" for k, v in facts)
    never = ["Charge students to see listings or to use their account", "Sell or share student data", "Promise jobs, visas or selection",
             "Present a paid listing as an independent recommendation", "Ask for your password, OTP or bank details"]
    never_html = "".join(f"<li>{icon('close')}<span>{e(x)}</span></li>" for x in never)
    num_steps = "".join(f'<li><span class="ab-step-n">{i}</span><h3>{e(t)}</h3><p>{e(p_)}</p></li>' for i, (t, p_) in enumerate(student_steps, 1))
    val_html = "".join(f'<li><strong>{e(t)}</strong><span>{e(p_)}</span></li>' for t, p_ in values)
    does_html = "".join(f'<div class="ab-does"><span class="acct-ic">{icon(i)}</span><h3>{e(t)}</h3><p>{e(p_)}</p></div>' for i, t, p_ in does)
    body = page_head("About", "About SWABUD", "SWABUD is a student tech opportunity platform for Nepal. We bring scattered opportunities into one organized, checked place, and help students act on them.",
                     [("index.html", "Home"), ("", "About")]) + f"""
<section class="section"><div class="wrap ab-intro">
  <div class="prose ab-story">
    <h2>Opportunities shouldn't depend on which group chat you're in</h2>
    <p>Hackathons, CTFs, fellowships, scholarships and events for students are announced across Facebook posts, college notice boards, Discord servers and dozens of websites. Students miss deadlines, can't tell real calls from scams, and often don't know where to start, especially outside Kathmandu valley.</p>
    <p>SWABUD collects these opportunities, checks each one against its official source, writes it up in one clear format, and keeps it updated until it closes. Then it helps you act on it: save it, plan your application, and get reminded before the deadline.</p>
    <p>Our name carries our promise: <strong>Discover</strong> what's out there, <strong>Connect</strong> with the people and communities behind it, and <strong>Grow</strong> the skills to be chosen.</p>
  </div>
  <aside class="ab-facts">
    <img src="assets/img/brand/swabud-badge.webp" alt="SWABUD badge logo with the tagline Discover. Connect. Grow." width="680" height="680" loading="lazy">
    <dl>{facts_html}</dl>
  </aside>
</div></section>

<section class="ab-stats"><div class="wrap"><ul>
  <li><b>{len(OPPS)}</b><span>opportunities listed so far</span></li>
  <li><b>{live_n}</b><span>open or coming up now</span></li>
  <li><b>{n_nepal}</b><span>happening in Nepal</span></li>
  <li><b>{N_SOURCES}</b><span>official sources watched</span></li>
</ul></div></section>

<section class="section section-alt"><div class="wrap">
  <div class="section-head"><div><h2>What SWABUD does</h2><p>{len(OPPS)} listings across {len(CATS)} categories, {n_free} of them confirmed free, plus learning paths, career guides and a personal dashboard.</p></div></div>
  <div class="ab-does-grid">{does_html}</div>
</div></section>

<section class="section"><div class="wrap">
  <div class="section-head"><div><h2>How it works for students</h2><p>Four steps from finding an opportunity to applying for it.</p></div></div>
  <ol class="ab-steps">{num_steps}</ol>
</div></section>

<section class="section section-alt" id="verify"><div class="wrap ab-two">
  <div>
    <h2>How we verify</h2>
    <p class="ab-lead">Reposts and forwarded images are only leads. A listing goes live after we confirm the organizer, eligibility, dates, format, cost and the real application link on the official page. We publish it with the date we checked it, recheck open listings every week, correct mistakes quickly and note every correction.</p>
    <p style="margin-top:1.25rem"><a class="link-arrow" href="editorial-policy.html">Read our editorial policy {icon("arrow")}</a></p>
  </div>
  <div class="ab-never"><h3>{icon("shield")}What SWABUD will never do</h3><ul>{never_html}</ul></div>
</div></section>

<section class="section"><div class="wrap">
  <div class="ab-mv">
    <div><p class="ab-label">Mission</p><p class="ab-big">Make meaningful learning and career opportunities easy for students in Nepal to discover, trust and access.</p></div>
    <div><p class="ab-label">Vision</p><p class="ab-big">Become the most trusted student opportunity platform in Nepal.</p></div>
  </div>
  <h2 class="ab-values-title">What we hold ourselves to</h2>
  <ul class="ab-values">{val_html}</ul>
</div></section>

<section class="section section-alt" id="access"><div class="wrap ab-two">
  <div>
    <h2>With and without an account</h2>
    <p class="ab-lead">Anyone can browse a preview. A free account unlocks the full platform, so we can keep your saved list, tracker and progress for you.</p>
    <div class="plan-actions" data-auth-out style="margin-top:1.5rem">
      <a class="btn btn-lime" href="signup.html">{icon("user")}Create a free account</a>
      <a class="btn btn-ghost" href="login.html">Sign in</a>
    </div>
    <div class="plan-actions" data-auth-in style="margin-top:1.5rem"><a class="btn btn-lime" href="profile.html">Open my dashboard {icon("arrow")}</a></div>
  </div>
  <div class="table-wrap"><table class="access-table">
    <thead><tr><th scope="col">Feature</th><th scope="col">Visitor</th><th scope="col">Member (free)</th></tr></thead>
    <tbody>{table}</tbody>
  </table></div>
</div></section>

<section class="section"><div class="wrap ab-two">
  <div><h2>Students first</h2>
  <p class="ab-lead">We start with IT and tech-interested students in Nepal: from first-year BCA, BIT, BSc CSIT and BE students to fresh graduates, in every province, plus the clubs, colleges and companies that run genuine opportunities.</p></div>
  <div><h2>Built with students</h2>
  <p class="ab-lead">Campus ambassadors, opportunity researchers, content creators, designers and developers help classmates across Nepal find opportunities they would otherwise miss.</p>
  <p style="margin-top:1.25rem"><a class="btn btn-navy" href="join.html">Join SWABUD {icon("arrow")}</a></p></div>
</div></section>

<section class="section section-alt" id="partners"><div class="wrap">
  <div class="section-head"><div><h2>Our partners</h2><p>Student communities, colleges and organizations that help SWABUD reach students across Nepal.</p></div>
  <a class="link-arrow" href="contact.html#contact-form">Become a partner {icon("arrow")}</a></div>
  <div class="partner-grid">{partner_cards()}</div>
</div></section>

<section class="section"><div class="wrap ab-two">
  <div><h2>Questions, answered</h2>
  <p class="ab-lead">Still curious? Write to <a href="mailto:{SITE['email']}">{SITE['email']}</a> or use the <a href="contact.html">contact form</a>.</p></div>
  <div class="faq">{faq}</div>
</div></section>"""
    return page("about.html", "About", "About SWABUD: a student tech opportunity platform for Nepal with verified hackathons, CTFs, internships, jobs, scholarships, events, courses and volunteering, and free member tools to apply.", body, "about.html")

def build_contact():
    soc = "".join(ext(u, f'{icon(i)}<span><strong>{n}</strong><span>{e(h)}</span></span>', "join-card") for n, u, i, h in SITE["social"])
    faqs = [("Is SWABUD free?", "Yes. Browsing, accounts, saving, alerts and submitting an opportunity are free. Some listed opportunities, like certification exams, charge their own fees, and each listing says so."),
            ("Does SWABUD run these opportunities?", "No. Each opportunity is run by its organizer. We check the details and link to the official page, where you apply."),
            ("Can you guarantee I will be selected?", "No one honest can. We help you find genuine opportunities and prepare well; selection is always the organizer's decision."),
            ("How do I report a wrong or expired listing?", "Use the Report a problem form on the listing, or this contact form with the topic set to Correction. We note every correction on the listing."),
            ("Do I need an account?", "You can browse a preview of opportunities, read summaries and use this contact form without one. A free account unlocks every listing with official links and how-to-apply steps, the deadline calendar, all sources, learning paths, career guides, saving and the application tracker."),
            ("Where do my saved opportunities go?", "They are saved to your account, so you can see them on any device after you log in."),
            ("I forgot my password. What do I do?", "Use Forgot password on the log in page. We email you a 6-digit code to set a new password. If you signed up with Google, just use Continue with Google."),
            ("Can organizations pay to feature a listing?", "Not at the moment. If we ever offer featured listings, they will always carry a clear Sponsored label, and normal listings will stay free."),
            ("What data do you collect?", "Only what you send us through a form or email. We never sell it. See the privacy policy for details.")]
    faq = "".join(f"<details><summary>{e(q)}</summary><p>{e(a)}</p></details>" for q, a in faqs)
    topics = ["General question", "Help with my account", "Correction to a listing", "Partnership or media", "Join the team", "Something else"]
    body = page_head("Contact", "Contact SWABUD", "Questions, corrections, partnerships or a listing to share. Messages from this form arrive at info@swabud.tech.",
                     [("index.html", "Home"), ("", "Contact")]) + f"""
<section class="section"><div class="wrap split">
  <div style="display:grid;gap:1.25rem;align-content:start">
    <form class="form-card" id="contact-form" data-form="contact" data-subject="Contact form" data-title-field="topic" novalidate>
      {honeypot()}
      <div class="form-grid">
        <div class="field"><label for="c-name">Name (required)</label><input class="input" id="c-name" name="name" required maxlength="80" autocomplete="name"></div>
        <div class="field"><label for="c-email">Email (required)</label><input class="input" id="c-email" name="email" type="email" required autocomplete="email"></div>
        <div class="field full"><label for="c-topic">Topic (required)</label><select class="input" id="c-topic" name="topic" required>{opts(topics, "Choose a topic")}</select></div>
        <div class="field full"><label for="c-msg">Message (required)</label><textarea class="input" id="c-msg" name="message" required maxlength="2000"></textarea></div>
        {consent("c-consent")}
      </div>
      <p class="error" data-form-error role="alert" hidden></p>
      <button class="btn btn-lime" type="submit" style="margin-top:1.25rem">{icon("send")}Send message</button>
      {form_result()}
    </form>
    <div class="email-box">{icon("mail")}<code id="contact-email">{SITE['email']}</code><button class="btn btn-ghost btn-sm" type="button" data-copy="{SITE['email']}" data-copy-target="#contact-email" data-copy-done="Email address copied">Copy address</button></div>
    <div class="callout" id="report" style="scroll-margin-top:90px"><h3>{icon("flag")}Reporting a problem with a listing?</h3>
      <p style="margin-top:.6rem;color:var(--muted)">The quickest way is the Report a problem form at the bottom of that listing. Otherwise, choose "Correction to a listing" above and include the listing link and the official source.</p></div>
  </div>
  <div style="display:grid;gap:1.25rem;align-content:start">
    <div><p class="eyebrow">Follow</p><div class="join-grid" style="grid-template-columns:1fr;margin-top:.85rem">{soc}</div></div>
    <img src="assets/img/brand/swabud-social.jpg" alt="SWABUD logo on navy with the tagline Discover. Connect. Grow." width="800" height="800" loading="lazy" style="border-radius:var(--radius);width:100%">
    <div><p class="eyebrow">FAQ</p><div class="faq" style="margin-top:.85rem">{faq}</div></div>
  </div>
</div></section>"""
    return page("contact.html", "Contact", "Contact SWABUD at info@swabud.tech for questions, corrections, partnerships or to share an opportunity.", body, "")

# Google sign-in inside the Android app uses the phone's account picker. It needs an "Android"
# OAuth client (package tech.swabud.app + the signing SHA-1) in the same Google Cloud project as
# this web client. Set APP_GOOGLE_READY = True once that client exists; the app shows the button then.
APP_GOOGLE_WEB_CLIENT = "472418309909-6nic2hb0q79dis0hgtg1a651dbe6eh37.apps.googleusercontent.com"
APP_GOOGLE_READY = False

LEGAL_PAGES = {}  # filled by legal(); the app shows these pages natively (api/app.json "pages")

def html_blocks(h):
    """Legal-page HTML to plain blocks for the app: paragraphs and list items, tags removed."""
    out = []
    for kind, inner in re.findall(r"<(p|li)[^>]*>(.*?)</\1>", h, flags=re.S):
        text = re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", "", inner))).strip()
        if text:
            out.append({"t": kind, "x": text})
    return out

def legal(path, eyebrow, h1, lead, sections, desc):
    LEGAL_PAGES[path.replace(".html", "")] = {"title": h1, "lead": lead, "url": f"https://www.swabud.tech/{path}",
                                              "sections": [{"h": t, "blocks": html_blocks(h)} for t, h in sections]}
    content = "".join(f'<h2 id="{re.sub("[^a-z0-9]+", "-", t.lower()).strip("-")}">{e(t)}</h2>{h}' for t, h in sections)
    body = page_head(eyebrow, h1, lead, [("index.html", "Home"), ("", h1)]) + f'<section class="section"><div class="wrap"><article class="prose" style="max-width:46rem">{content}</article></div></section>'
    return page(path, h1, desc, body, "")

def build_legal():
    upd = fdate(BUILD_DATE.isoformat())
    em = SITE["email"]
    out = []
    out.append(legal("editorial-policy.html", "Editorial policy", "How we verify listings", f"Last updated {upd}. Trust is the reason SWABUD exists, so this is how every listing is checked, updated and corrected.", [
        ("What counts as a source", "<p>Only the organizer's own website, verified social account or official email. Reposts, forwarded images and screenshots are treated as leads, never as sources. When an official site cannot be read, we say which other public listing we used and ask you to confirm on the official site.</p>"),
        ("What we check", "<ul><li>Who runs it, and that the organizer is real</li><li>Who can apply, including age and country rules</li><li>Dates and deadlines, and the time zone</li><li>Format and location</li><li>Cost to students and any benefits</li><li>The real application link</li></ul>"),
        ("Check dates and statuses", "<p>Every dated listing shows the day we last checked it. Statuses change to Closing soon seven days before a deadline and to Closed after it, automatically. We recheck open listings every week. General listings for always-open platforms are marked as such.</p>"),
        ("What we reject", "<p>Anything that asks students to pay to reserve a place, has no verifiable organizer, asks for sensitive personal or financial details at the application stage, or promises guaranteed results.</p>"),
        ("Corrections", f"<p>Use the Report a problem form on any listing, or email <code>{em}</code>. We check reports the same day where we can, fix the listing, and add a dated note describing the correction.</p>"),
        ("Independence and sponsorship", "<p>Listings are free and chosen on merit. If SWABUD ever accepts payment to feature a listing, it will be clearly labelled Sponsored and still go through the same checks. Paid placement never changes a status or a fact.</p>"),
    ], "How SWABUD verifies, updates and corrects opportunity listings."))
    out.append(legal("privacy.html", "Privacy", "Privacy policy", f"Last updated {upd}. SWABUD collects as little as possible and never sells your data.", [
        ("What we collect", "<p>Browsing SWABUD does not require an account. When you use a form (contact, alerts, submit, report, join or partner) or email us, we receive the details you choose to send, such as your name, email address and message.</p>"),
        ("Accounts", "<p>If you create an account, we store your name, email address, the profile details you add (college, programme, city, interests and alert choice), your saved opportunities with the stages, checklist and notes you set, your learning-path progress, and the opportunities you submit. To show what's new since your last visit, your browser also remembers when you last visited (on your device only). If you sign in with Google, Google shares your name, email address and profile photo with us; we never see your Google password. Account data is stored with Supabase, our authentication and database provider, and protected so that other students cannot see your profile, tracker or notes. The small SWABUD team that runs the site can see account details and activity (when you joined and last logged in, what you saved, applied to, submitted or added to your Passport, and the pages you visited while logged in) to run the service, check proofs, prevent abuse and understand which features help students. We never share this outside the team. Passwords are stored by Supabase as secure hashes, never in plain text.</p>"),
        ("How forms are delivered", f"<p>Our forms are delivered to <code>{em}</code> by FormSubmit, an email forwarding service. Your form contents pass through that service only to reach our inbox. If it is unavailable, the site prepares an email you can send yourself.</p>"),
        ("How we use it", "<p>Only to reply to you, review and publish submissions, send the alerts you asked for, and fix errors you report. We do not use it for advertising.</p>"),
        ("Sharing", "<p>We never sell or rent personal information. We share it only if the law requires it. Opportunity details you submit, such as the title, organizer and official link, may be published on the site.</p>"),
        ("Storage and deletion", f"<p>We keep form emails for up to 12 months after they are no longer needed, then delete them. To unsubscribe from alerts, or to see or delete what we hold about you, email <code>{em}</code>.</p>"),
        ("Saved opportunities and theme", "<p>Without an account, bookmarks and your light or dark mode choice are stored only in your own browser (local storage) and never reach us. When you log in, your bookmarks are copied to your account so they appear on your other devices. Logging out removes them from that browser.</p>"),
        ("Deleting your account", f"<p>Use Request account deletion in your profile settings, or email <code>{em}</code> from the address on your account. We delete your account, profile, tracker and notes within 30 days. Opportunities you submitted that were published may stay on the site without your name.</p>"),
        ("Cookies and analytics", "<p>The site uses no advertising cookies and no outside analytics company. To count visits, SWABUD records each page view in its own database: the page address, the website that sent you (if any), whether you use a phone, tablet or computer, the time, and a random visitor code kept in your browser. We do not record your IP address or location. If you are logged in, the visit is linked to your account. If your browser sends a Do Not Track or Global Privacy Control signal, no visits are recorded. Visit records are deleted after 13 months.</p>"),
        ("The SWABUD Android app", "<p>The app uses the same account, profile and saved list as the website. It keeps the latest listings, your saved list, your settings and the interests you pick on your phone, so it works without internet. Deadline reminders are scheduled on your phone and are not sent through a server. The app does not count visits and has no advertising or analytics tools. Reports, messages and account deletion requests you send from the app are delivered to our inbox in the same way as the website's forms.</p>"),
        ("Third-party sites", "<p>Opportunity links open the organizer's own website, which has its own privacy policy. Read it before you apply.</p>"),
        ("Law", "<p>We handle personal information in line with Nepal's Individual Privacy Act, 2018 (2075): collected with consent, for a stated purpose, and not used or shared beyond it.</p>"),
    ], "How SWABUD collects, uses and protects personal information."))
    out.append(legal("terms.html", "Terms", "Terms of use", f"Last updated {upd}. By using swabud.tech you agree to these terms.", [
        ("What SWABUD is", "<p>SWABUD is an information platform. We list opportunities run by other organizations and link to their official pages. We do not run, sponsor or select candidates for those opportunities unless we say so clearly.</p>"),
        ("Accuracy", "<p>We check every listing against its official source, but organizers can change details at any time. Always confirm dates, eligibility and costs on the official page before you apply or pay anything.</p>"),
        ("No guarantees", "<p>SWABUD does not guarantee selection, employment, scholarships, visas or any other outcome.</p>"),
        ("Accounts", "<p>You need an account to submit opportunities and to sync your saved list and tracker. Keep your password private and use a real email address you can access. One person, one account. We may suspend accounts used for spam, fake listings or abuse.</p>"),
        ("Submissions", "<p>When you submit an opportunity, you confirm the information is accurate and that you may share it. We may edit it for clarity, decline it, or remove it at any time.</p>"),
        ("Volunteer roles", "<p>SWABUD ambassador and contributor roles are voluntary and unpaid unless agreed in writing.</p>"),
        ("Acceptable use", "<p>Do not use the site or its forms to post false, misleading or harmful opportunities, to send spam, to collect other people's data, or to disrupt the service.</p>"),
        ("Brand", "<p>The SWABUD name and logos belong to SWABUD. Organizer names and logos belong to their owners and appear only to identify who runs each opportunity.</p>"),
        ("Contact", f"<p>Questions about these terms: <code>{em}</code>.</p>"),
    ], "Terms of use for swabud.tech."))
    return out

def build_404():
    body = f"""<section class="navy"><div class="navy-pattern"></div><div class="wrap notfound"><div class="frame" style="display:inline-block">
  <p class="code">4<span>0</span>4</p>
  <h1 style="color:#fff;font-size:var(--step-2);margin-top:1rem">This page has moved or closed</h1>
  <p style="margin-top:.75rem">Like some deadlines, this link has passed. The opportunities are still a click away.</p>
  <div style="display:flex;gap:.75rem;justify-content:center;flex-wrap:wrap;margin-top:1.5rem"><a class="btn btn-lime" href="/opportunities.html">Browse opportunities</a><a class="btn btn-ghost-light" href="/index.html">Go home</a></div>
</div></div></section>"""
    return page("404.html", "Page not found", "This page could not be found.", body, "", "/", noindex=True)

# ---------------------------------------------------------------- extras
SW_JS = """/* SWABUD app service worker (made by _source/build.py, do not edit by hand) */
var VER = "__VER__", CACHE = "swabud-" + VER, PAGES = "swabud-pages", CORE = __CORE__;
self.addEventListener("install", function (e) {
  e.waitUntil(caches.open(CACHE).then(function (c) { return Promise.all(CORE.map(function (u) { return c.add(u).catch(function () {}); })); }).then(function () { return self.skipWaiting(); }));
});
self.addEventListener("activate", function (e) {
  e.waitUntil(caches.keys().then(function (keys) {
    return Promise.all(keys.filter(function (k) { return k !== CACHE && k !== PAGES; }).map(function (k) { return caches.delete(k); }));
  }).then(function () { return self.clients.claim(); }));
});
function trim(cache, max) {
  cache.keys().then(function (keys) { if (keys.length > max) cache.delete(keys[0]).then(function () { trim(cache, max); }); });
}
self.addEventListener("fetch", function (e) {
  var r = e.request, u = new URL(r.url);
  if (r.method !== "GET" || u.origin !== location.origin) return;
  if (r.mode === "navigate") {
    e.respondWith(fetch(r).then(function (res) {
      if (res.ok) { var copy = res.clone(); caches.open(PAGES).then(function (c) { c.put(r, copy); trim(c, 40); }); }
      return res;
    }).catch(function () {
      return caches.match(r, { ignoreSearch: true }).then(function (hit) { return hit || caches.match("/offline.html"); });
    }));
    return;
  }
  if (u.pathname.indexOf("/assets/") === 0 && !/\\.json$/.test(u.pathname)) {
    e.respondWith(caches.open(CACHE).then(function (c) {
      return c.match(r).then(function (hit) {
        var net = fetch(r).then(function (res) { if (res.ok) c.put(r, res.clone()); return res; }).catch(function () { return hit; });
        return hit || net;
      });
    }));
  }
});
"""

def build_offline():
    body = f"""<section class="section offline-sec"><div class="wrap" style="max-width:34rem;text-align:center">
  <span class="offline-ic">{icon("globe")}</span>
  <h1>You're offline</h1>
  <p>Pages you opened recently still work. Connect to the internet to see the latest listings and countdowns.</p>
  <div style="display:flex;gap:.75rem;justify-content:center;flex-wrap:wrap;margin-top:1.5rem"><button class="btn btn-lime" type="button" data-reload>Try again</button><a class="btn btn-ghost" href="/index.html">Go home</a></div>
</div></section>"""
    return page("offline.html", "You're offline", "You're offline. SWABUD will load again when you're back online.", body, "", "/", noindex=True)
# The Play Store app (a Trusted Web Activity of www.swabud.tech). See _source/android/README.md.
ANDROID_APP = {
    "package": "tech.swabud.app",
    "sha256": [
        "33:5E:F7:27:2A:A6:71:D7:6A:37:27:23:B5:47:DF:8A:7A:4F:A6:59:61:8A:5D:07:8C:10:CC:98:5C:CB:00:44",  # upload key
    ],
}


def build_extras(paths):
    with open(os.path.join(ROOT, "sitemap.xml"), "w") as f:
        f.write('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n')
        for p in paths:
            if p in ("404.html", "offline.html", "saved.html", "more.html", "login.html", "signup.html", "forgot-password.html", "profile.html", "listing.html", "admin.html"): continue
            loc = SITE["url"] + "/" + ("" if p == "index.html" else p)
            f.write(f"  <url><loc>{loc}</loc><lastmod>{BUILD_DATE.isoformat()}</lastmod></url>\n")
        f.write("</urlset>\n")
    with open(os.path.join(ROOT, "robots.txt"), "w") as f:
        f.write(f"User-agent: *\nAllow: /\nDisallow: /_source/\nDisallow: /supabase/\nDisallow: /admin.html\n\nSitemap: {SITE['url']}/sitemap.xml\n")
    # the app's service worker: pages load from the network first and fall back to the last copy (or the offline screen);
    # styles, scripts and images come from the cache and refresh in the background. A new build gets a new cache.
    core = ["/offline.html", f"/assets/css/style.css?v={VER}", f"/assets/js/main.js?v={VER}", f"/assets/js/config.js?v={VER}", f"/assets/js/theme.js?v={VER}",
            f"/assets/js/auth.js?v={VER}", f"/assets/js/member.js?v={VER}", f"/assets/js/live.js?v={VER}", f"/assets/js/nepali-date.js?v={VER}",
            "/assets/img/logo-wordmark-white.svg", "/assets/img/logo-wordmark.svg", "/assets/img/icon-192.png"]
    with open(os.path.join(ROOT, "sw.js"), "w") as f:
        f.write(SW_JS.replace("__VER__", VER).replace("__CORE__", json.dumps(core)))
    with open(os.path.join(ROOT, "site.webmanifest"), "w") as f:
        json.dump({"name": "SWABUD", "short_name": "SWABUD", "description": "Verified opportunities, internships and jobs for students in Nepal",
                   "id": "/", "start_url": "/?source=app", "scope": "/", "display": "standalone", "orientation": "portrait",
                   "background_color": "#050816", "theme_color": "#050816", "categories": ["education", "productivity"],
                   "shortcuts": [{"name": "Explore opportunities", "short_name": "Explore", "url": "/opportunities.html"},
                                 {"name": "Closing soon", "short_name": "Closing soon", "url": "/opportunities.html#closing"},
                                 {"name": "My saved list", "short_name": "Saved", "url": "/profile.html#saved"},
                                 {"name": "Student tools", "short_name": "Tools", "url": "/tools.html"}],
                   "icons": [{"src": "/assets/img/icon-192.png", "sizes": "192x192", "type": "image/png"},
                             {"src": "/assets/img/icon-512.png", "sizes": "512x512", "type": "image/png"},
                             {"src": "/assets/img/icon-maskable-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"}]}, f, indent=2)
    os.makedirs(os.path.join(ROOT, ".well-known"), exist_ok=True)
    exp = (BUILD_DATE + datetime.timedelta(days=365)).isoformat()
    with open(os.path.join(ROOT, ".well-known", "security.txt"), "w") as f:
        f.write(f"Contact: mailto:{SITE['email']}\nExpires: {exp}T00:00:00.000Z\nPreferred-Languages: en, ne\nCanonical: {SITE['url']}/.well-known/security.txt\n")
    # Android app (Google Play): Android opens the app full screen only when this file lists the app's
    # signing fingerprints. Add the "App signing key" SHA-256 from Play Console > Test and release >
    # App integrity once the app is created there. Fingerprints are public, not secrets.
    with open(os.path.join(ROOT, ".well-known", "assetlinks.json"), "w") as f:
        json.dump([{"relation": ["delegate_permission/common.handle_all_urls"],
                    "target": {"namespace": "android_app", "package_name": ANDROID_APP["package"],
                               "sha256_cert_fingerprints": ANDROID_APP["sha256"]}}], f, indent=2)
    # RSS feed
    rfc = lambda dt: datetime.datetime.combine(dt, datetime.time(6, 0)).strftime("%a, %d %b %Y %H:%M:%S +0000")
    items = ""
    for o in sorted(OPPS, key=lambda x: x["verified"] or "0", reverse=True):
        pub = d(o["verified"]) or BUILD_DATE
        items += (f"<item><title>{e(o['title'])}</title><link>{canonical(o)}</link><guid>{canonical(o)}</guid>"
                  f"<category>{e(CAT[o['category']][1])}</category><pubDate>{rfc(pub)}</pubDate>"
                  f"<description>{e(o['summary'] + ' When: ' + short_when(o) + '.')}</description></item>\n")
    with open(os.path.join(ROOT, "feed.xml"), "w", encoding="utf-8") as f:
        f.write(f'<?xml version="1.0" encoding="UTF-8"?>\n<rss version="2.0"><channel><title>SWABUD opportunities</title><link>{SITE["url"]}</link>'
                f'<description>Verified tech opportunities for students in Nepal</description><language>en</language><lastBuildDate>{rfc(BUILD_DATE)}</lastBuildDate>\n{items}</channel></rss>\n')
    # public JSON for apps and partners
    os.makedirs(os.path.join(ROOT, "api"), exist_ok=True)
    # public feed for partners and apps: summary fields only (official links and how-to-apply stay member-only)
    pub = [{k: o[k] for k in ("slug", "title", "category", "organizer", "summary", "mode", "region", "opens", "start", "end", "deadline", "free", "verified")}
           | {"status": status_now(o), "url": canonical(o)} for o in OPPS]
    with open(os.path.join(ROOT, "api", "opportunities.json"), "w", encoding="utf-8") as f:
        json.dump({"generated": BUILD_DATE.isoformat(), "count": len(pub), "opportunities": pub}, f, indent=1, ensure_ascii=False)
    # feed for the native SWABUD app (_app/): every listing with the labels and place tokens the site computes,
    # so the app filters and labels exactly like the website. The app shows official links to signed-in members only.
    def app_item(o):
        toks, plabel = place(o)
        return o | {"mode_key": mode_key(o["mode"]), "place": sorted(toks), "place_label": plabel, "pay": pay(o)}
    app = {"v": 1, "built": NOW.isoformat(timespec="seconds"),
           "site": {"url": "https://www.swabud.tech", "email": SITE["email"], "social": [{"name": n, "url": u} for n, u, _, _ in SITE["social"]]},
           "categories": [{"id": c[0], "label": c[1], "short": c[2], "desc": c[3], "icon": c[4]} for c in CATS],
           "provinces": [{"id": k, "name": n} for k, n in PROVINCES],
           "levels": sorted({o["level"] for o in OPPS if o["level"]}),
           "listings": [app_item(o) for o in OPPS],
           "check": check_data(),
           "pages": LEGAL_PAGES,
           "app": {"google_client_id": APP_GOOGLE_WEB_CLIENT if APP_GOOGLE_READY else ""}}
    with open(os.path.join(ROOT, "api", "app.json"), "w", encoding="utf-8") as f:
        json.dump(app, f, ensure_ascii=False, separators=(",", ":"))

# ---------------------------------------------------------------- admin panel and live listings
def build_listing_shell():
    """listing.html?id=<slug>: shows a listing published from the admin panel before the next rebuild (assets/js/live.js)."""
    body = f"""<div id="live-listing"><section class="page-head navy"><div class="wrap">
  <h1>Loading this listing...</h1><p>One moment while we fetch the latest details.</p>
</div></section></div>
<template id="tpl-google">{GOOGLE_G}</template>"""
    return page("listing.html", "Opportunity", "An opportunity listed on SWABUD.", body, "opportunities.html", noindex=True, page_id="listing", scripts=("postmaker.js", "planner.js"))

def build_admin():
    """admin.html: add, edit and publish opportunities without touching code (assets/js/admin.js, supabase/admin.sql)."""
    nav = '<div id="adm-side-nav"></div>'
    body = f"""<div class="admin-section"><div id="admin-app" aria-live="polite"><p class="admin-loading">Loading the admin panel...</p></div></div>
<template id="tpl-google">{GOOGLE_G}</template>"""
    return app_page("admin.html", "Admin panel", "SWABUD admin panel.", "admin", nav, body, "admin", scripts=("admin.js", "admin-insights.js"))

def build_admin_data():
    """Full listing data for the admin panel, so existing listings can be edited there."""
    os.makedirs(os.path.join(ROOT, "assets", "data"), exist_ok=True)
    with open(os.path.join(ROOT, "assets", "data", "listings.json"), "w", encoding="utf-8") as f:
        json.dump({"built": NOW.isoformat(timespec="seconds"), "levels": sorted({o["level"] for o in OPPS}), "listings": OPPS}, f, ensure_ascii=False, separators=(",", ":"))

if __name__ == "__main__":
    paths = [build_home(), build_directory(), build_tools(), build_check(), build_quote(), build_demand(), build_poster(), build_passport(), build_ended(), build_calendar(), build_saved(), build_sources(), build_learn(), build_career(),
             build_submit(), build_join(), build_about(), build_contact(),
             build_login(), build_signup(), build_forgot(), build_profile(), build_more(), build_offline()]
    paths += build_legal()
    for o in OPPS:
        paths.append(build_detail(o)); build_ics(o)
    # pages of listings that were removed (for example in the admin panel) are deleted, so their links show the 404 page
    keep = {o["slug"] for o in OPPS}
    for fn in os.listdir(os.path.join(ROOT, "opportunities")):
        stem, ext_ = os.path.splitext(fn)
        if ext_ in (".html", ".ics") and stem not in keep:
            os.remove(os.path.join(ROOT, "opportunities", fn))
    paths.append(build_404())
    paths += [build_listing_shell(), build_admin()]
    build_admin_data()
    build_extras(paths)
    build_data_js()
    print(f"Built {len(paths)} pages and {len(OPPS)} listings on {BUILD_DATE}")
