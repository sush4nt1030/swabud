# SWABUD design system: Dark glow

SWABUD's job is to get students in Nepal to an opportunity before it closes. The look is dark glow,
chosen by the owner from three mockups: a deep night background, soft lime and blue light behind the
important things, glass panels with live countdowns, and big Sora headlines. Dark is the default;
visitors can switch to the light theme with the sun/moon button (`data-theme="light"`).
Every value below is a CSS variable in `assets/css/style.css` (`:root`), with the light value under
`:root[data-theme="light"]`.

## Color

| Token | Dark (default) | Light | Role |
|---|---|---|---|
| `--bg` | `#050816` | `#FFFFFF` | Page background |
| `--surface` / `--surface-2` | `#0B1129` / `#080D21` | `#FFFFFF` / `#F3F5FB` | Cards, inputs / alternate sections |
| `--ink` / `--ink-2` / `--muted` | `#F5F7FF` / `#C9D0E6` / `#8F9ABD` | `#0A1633` / `#2C3859` / `#5C6886` | Headings / body / secondary text |
| `--line` / `--line-strong` | white at 9% / 18% | `#E2E6F1` / `#C8CFE3` | Borders |
| `--night` | `#050816` | same | Header, page tops, hero, sidebar, footer (dark in both themes) |
| `--lime` | `#C6F36A` | same | The one main action per view, live marks, counts. Navy text on lime |
| `--blue` / `--violet` | `#4F6BFF` / `#8B5CF6` | same | Glow light only, never text or buttons |
| `--crimson` | `#FF5A6E` | `#D7193A` | Closing soon and errors only |
| Status | ok green, crimson, info blue, pink for happening now, grey for closed | | Pills |

## Typography

- Headlines: **Sora** 600 to 800, tight tracking (-0.035em, -0.045em at hero size).
- Text and UI: **Inter** 400 to 700, body 17px with 1.6 line height, lines under 75 characters.
- Numbers (dates, countdowns) use tabular figures. No all-caps labels.
- The hero's last phrase ("One place.") is the only gradient text on the site (lime to aqua to sky).
- Scale: hero 42 to 86px, h1 35 to 60px, h2 30 to 48px, h3 19px, body 17px, small 14px.

## Glow and glass

- `.glow-bg` (home hero) and `.page-head` add soft radial light (lime top, blue right, violet left)
  and a faint 64px grid that fades out. Glows stay behind content and never sit under body text.
- Glass panels: white at 8% to 2.5% gradient, 1px white-12% border, 18px blur, deep shadow.
  Used for the hero countdown cards, the search bar, the header bar and the account panel.
- The header is a glass bar with the menu in one pill in the middle.

## Layout

- Home hero is centred; everything else is left-aligned. Content width 1240px, gutter 16 to 40px.
- Sections 64 to 112px apart. Cards 22px radius, inputs 12px, buttons and chips are pills.

## Components

- **Buttons**: lime pill with a soft lime glow (primary), white pill (strong secondary), outline pill (quiet). 46px tall.
- **Hero cards**: the next three deadlines as glass cards with days / hours / minutes boxes that
  tick every second; the middle card has a lime edge. They swipe sideways on phones.
- **Board rows**: glass date tile, category, title, organizer, place and cost, status pill and countdown.
- **Category index**: the nine categories as icon tiles with live counts.
- **Category colours**: each category has one tint (`--cat`) used only for its icon badge, label and a faint card wash,
  never for buttons. Hackathons violet, CTFs teal, internships sky, jobs amber, scholarships green, events pink,
  courses periwinkle, volunteering rose, programmes lime. Light mode uses darker versions of the same tints.
- **Dashboards**: night sidebar, glass top bar, dark work area, no public header or footer.

## The phone app (760px and narrower)

On phones, and in the installed app, every page is an app screen, not a website:

- **Top app bar** (56px): the logo on Home, a large title on the other tabs (Explore, Tools, Saved, Me, Menu),
  a back button and small title on every other screen. The small title fades in once the page title scrolls away.
- **Bottom tabs**: Home, Explore, Saved, Tools, Me. Saved and Me open the dashboard for members and sign-in
  screens for visitors. The current tab has a lime pill behind its icon.
- **No website chrome**: no header menu, hero, breadcrumbs, marketing sections or footer. Every link from the
  footer lives on the Menu screen (`more.html`), with the Dark mode switch and Install.
- **Home**: greeting, search bar, category icon row, Next deadlines and Happening now rails, Near you places,
  Recently verified list, tools.
- **Explore**: sticky search with a Filters button that opens a bottom sheet; category chips scroll sideways.
- **Opportunity**: share and save in the top bar; a bottom bar with the status, countdown and the one Apply button.
- **Me**: the dashboard with section buttons under the top bar instead of the sidebar.
- **Installable**: `site.webmanifest` (standalone) and `sw.js` (network first for pages, cached styles and scripts,
  `offline.html` when there's no connection). Desktop keeps the website layout.

## Motion

- Countdowns tick; nothing else moves on its own. Buttons and links change colour on hover.

## Imagery and icons

- One line-icon set (the SVG sprite in `build.py`). Real partner logos only. No stock photos.
