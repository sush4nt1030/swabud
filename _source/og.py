"""Share images (Open Graph) for SWABUD listings: one 1200x630 PNG per listing in assets/og/<slug>.png.
WhatsApp, Facebook, Messenger, LinkedIn, X and Discord show this picture when someone shares a listing link.

Used by build.py. Needs Pillow (pip install pillow). Images are only redrawn when what they show changes
(tracked in assets/og/manifest.json), so the nightly rebuild does not touch all of them every day.
If Pillow is missing, build.py keeps any images that already exist and uses the site-wide image for the rest.
Fonts (SIL Open Font License, see OFL-*.txt) and the wordmark live in _source/og/.
"""
import hashlib, json, os, re, datetime

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "og")
DESIGN = "4"  # change this to redraw every image after a design change

NAVY, NAVY2, LINE = (16, 28, 48), (24, 42, 72), (42, 61, 94)
WHITE, MUTED, LIME = (255, 255, 255), (159, 176, 200), (198, 243, 106)
W, H = 1200, 630

# Bikram Sambat month lengths, 2082 to 2090 B.S. (same table as assets/js/nepali-date.js)
BS_FIRST_YEAR, BS_FIRST_DAY = 2082, datetime.date(2025, 4, 14)
BS_DAYS = [
    [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30], [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
    [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 30, 30], [31, 32, 31, 32, 30, 31, 30, 30, 29, 30, 30, 30],
    [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30], [31, 31, 32, 31, 31, 31, 30, 30, 29, 30, 30, 30],
    [30, 31, 32, 32, 30, 31, 30, 30, 29, 30, 30, 30], [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30],
    [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30],
]
BS_MONTHS = ["बैशाख", "जेठ", "असार", "साउन", "भदौ", "असोज", "कात्तिक", "मंसिर", "पुस", "माघ", "फागुन", "चैत"]
NE_DIGITS = str.maketrans("0123456789", "०१२३४५६७८९")


def bs_text(iso):
    """'2026-12-19' -> 'पुस ४, २०८३' (blank outside the table's range)."""
    try:
        left = (datetime.date.fromisoformat(iso) - BS_FIRST_DAY).days
    except (TypeError, ValueError):
        return ""
    if left < 0:
        return ""
    for yi, months in enumerate(BS_DAYS):
        for mi, n in enumerate(months):
            if left < n:
                return f"{BS_MONTHS[mi]} {left + 1}, {BS_FIRST_YEAR + yi}".translate(NE_DIGITS)
            left -= n
    return ""


def _font(name, size, weight=None):
    from PIL import ImageFont
    f = ImageFont.truetype(os.path.join(HERE, name), size)
    if weight:
        try:
            f.set_variation_by_axes([weight] if "Devanagari" not in name else [weight, 100])
        except Exception:
            pass
    return f


def _wrap(draw, text, font, width):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=font) <= width or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def _fit_line(draw, text, font, width):
    if draw.textlength(text, font=font) <= width:
        return text
    while text and draw.textlength(text + "…", font=font) > width:
        text = text[:-1]
    return text.rstrip(" ,·-") + "…"


def facts(o, cat_label, label, date_iso, date_text):
    """Everything the picture shows, so the manifest can tell when it needs redrawing."""
    m = o["mode"].lower()
    place = [p.strip() for p in o.get("location", "").split(",") if p.strip()]
    city = place[-1] if place else ""
    if city.lower() in ("nepal", "online", "worldwide") and len(place) > 1:
        city = place[-2]
    if "online" in m and "person" in m:
        where = f"Online + {city}" if city and city.lower() != "online" else "Online + in person"
    elif "online" in m:
        where = "Online"
    else:
        where = city or "In person"
    money = (o.get("benefits", "") + " " + o["cost"]).lower()
    funded = any(k in money for k in ("full cost", "fully funded", "full funding", "stipend", "tuition", "funded", "paid internship", "salary"))
    free = o["free"] or o["cost"].lower().startswith("free")
    if o["category"] in ("scholarships", "internships") and funded:
        cost = "Funded"
    elif free:
        cost = "Free"
    else:
        npr = re.search(r"(NPR|Rs\.?|USD|\$)\s?[\d,]+", o["cost"])
        cost = npr.group(0).replace("Rs.", "NPR").replace("Rs", "NPR") if npr else ""
    return {"d": DESIGN, "t": o["title"], "org": o["organizer"], "cat": cat_label, "label": label,
            "date": date_text, "bs": bs_text(date_iso) if date_iso else "", "where": where[:28], "cost": cost}


def draw(f, out):
    from PIL import Image, ImageDraw
    img = Image.new("RGB", (W, H), NAVY)
    dr = ImageDraw.Draw(img)
    # brand corner marks
    dr.line([(48, 150), (48, 48), (150, 48)], fill=LIME, width=8, joint="curve")
    dr.line([(1152, 480), (1152, 582), (1050, 582)], fill=WHITE, width=8, joint="curve")

    # wordmark + category tag
    wm = Image.open(os.path.join(HERE, "wordmark-white.png")).convert("RGBA")
    wh = 30
    wm = wm.resize((round(wm.width * wh / wm.height), wh), Image.LANCZOS)
    img.paste(wm, (88, 84), wm)
    tag_f = _font("Manrope.ttf", 21, 800)
    tag = f["cat"].upper()
    tw = dr.textlength(tag, font=tag_f) + 2 * len(tag)
    x1, y0 = 1112, 78
    x0 = x1 - tw - 40
    dr.rounded_rectangle([x0, y0, x1, y0 + 42], radius=21, outline=LIME, width=2)
    x = x0 + 20
    for ch in tag:  # small letter spacing
        dr.text((x, y0 + 21), ch, font=tag_f, fill=LIME, anchor="lm")
        x += dr.textlength(ch, font=tag_f) + 2

    # title: largest size that fits in 3 lines
    maxw = 1024
    for size in (66, 60, 54, 48, 44, 40):
        tf = _font("Unbounded.ttf", size, 600)
        lines = _wrap(dr, f["t"], tf, maxw)
        if len(lines) <= 3 and len(lines) * size * 1.18 <= 250:
            break
    if len(lines) > 3:
        lines = lines[:2] + [_fit_line(dr, " ".join(lines[2:]), tf, maxw)]
    y = 158
    for ln in lines:
        dr.text((88, y), ln, font=tf, fill=WHITE)
        y += round(size * 1.2)
    of = _font("Manrope.ttf", 27, 600)
    dr.text((88, y + 10), _fit_line(dr, "By " + f["org"], of, maxw), font=of, fill=MUTED)

    # bottom panel: key date (A.D. + B.S.) on the left, cost and place on the right
    py0, py1 = 430, 552
    dr.rounded_rectangle([88, py0, 1112, py1], radius=22, fill=NAVY2, outline=LINE, width=2)
    lf = _font("Manrope.ttf", 19, 800)
    x = 120
    for ch in (f["label"] if f["date"] else "Status").upper():
        dr.text((x, py0 + 22), ch, font=lf, fill=LIME)
        x += dr.textlength(ch, font=lf) + 2.2
    df = _font("Unbounded.ttf", 40 if f["date"] else 34, 600)
    dr.text((120, py0 + 52), f["date"] or f["label"], font=df, fill=WHITE)
    if f["bs"]:
        dx = 120 + dr.textlength(f["date"], font=df) + 26
        bf = _font("NotoSansDevanagari.ttf", 32, 700)
        dr.text((dx, py0 + 52 + 21), f["bs"], font=bf, fill=LIME, anchor="lm")

    # chips, right-aligned
    cf = _font("Manrope.ttf", 25, 800)
    x1 = 1080
    cy = (py0 + py1) // 2
    hot = f["cost"] in ("Free", "Funded")
    for text, fill, ink in ((f["where"], None, WHITE), (f["cost"], LIME if hot else None, NAVY if hot else WHITE)):
        if not text:
            continue
        w = dr.textlength(text, font=cf) + 44
        box = [x1 - w, cy - 25, x1, cy + 25]
        if fill:
            dr.rounded_rectangle(box, radius=25, fill=fill)
        else:
            dr.rounded_rectangle(box, radius=25, outline=(90, 110, 140), width=2)
        dr.text(((box[0] + box[2]) / 2, cy), text, font=cf, fill=ink, anchor="mm")
        x1 = box[0] - 14

    ff = _font("Manrope.ttf", 22, 700)
    dr.text((88, 594), "Checked against the official source", font=ff, fill=MUTED, anchor="lm")
    dr.text((1020, 594), "swabud.tech", font=ff, fill=LIME, anchor="rm")
    img.save(out, "PNG", optimize=True)


def build(items, root):
    """items: list of (slug, facts dict). Writes assets/og/<slug>.png when needed.
    Returns {slug: version string} for the images that exist, for the og:image URL."""
    out_dir = os.path.join(root, "assets", "og")
    os.makedirs(out_dir, exist_ok=True)
    man_path = os.path.join(out_dir, "manifest.json")
    try:
        with open(man_path, encoding="utf-8") as fh:
            manifest = json.load(fh)
    except (OSError, ValueError):
        manifest = {}
    try:
        import PIL  # noqa: F401
        can_draw = True
    except ImportError:
        can_draw = False
        print("Share images: Pillow is not installed, so new or changed images were not drawn (pip install pillow).")
    done, drawn = {}, 0
    for slug, f in items:
        h = hashlib.sha1(json.dumps(f, sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:10]
        png = os.path.join(out_dir, slug + ".png")
        if manifest.get(slug) == h and os.path.exists(png):
            done[slug] = h
        elif can_draw:
            draw(f, png)
            done[slug] = h
            drawn += 1
        elif os.path.exists(png) and slug in manifest:
            done[slug] = manifest[slug]  # out of date, but better than nothing
    keep = {s for s, _ in items}
    for fn in os.listdir(out_dir):
        stem, ext = os.path.splitext(fn)
        if ext == ".png" and stem not in keep:
            os.remove(os.path.join(out_dir, fn))
    with open(man_path, "w", encoding="utf-8") as fh:
        json.dump(dict(sorted(done.items())), fh, indent=1)
    if drawn:
        print(f"Share images: drew {drawn} new or changed")
    return done
