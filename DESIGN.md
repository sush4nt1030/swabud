# SWABUD design system

SWABUD's job is to get students in Nepal to an opportunity before it closes. The look borrows from a
departures board: a deep night-indigo top with big type, live countdowns on split-flap tiles, and clean
light pages underneath for reading. Navy and lime come from the logo; Nepal-flag crimson marks urgency.
Every value below is a CSS variable in `assets/css/style.css` (`:root`), with a dark-mode value where it changes.

## Color

| Token | Value | Role |
|---|---|---|
| `--night` | `#0A1633` | Header, page tops, hero, footer, dashboard sidebar (same in both themes) |
| `--night-2` / `--night-line` | `#12214B` / `#24376B` | Panels and lines on night |
| `--on-night` / `--on-night-muted` | `#EEF2FB` / `#9DAACB` | Text on night |
| `--lime` | `#C6F36A` | The one primary action per view (navy text on lime), live and open marks |
| `--crimson` | `#D7193A` (light) `#FF5A6E` (on night) | Closing soon, last hours, errors. Never decoration |
| `--bg` / `--surface` / `--surface-2` | `#FFFFFF` / `#FFFFFF` / `#F2F4FA` | Light reading areas (dark: `#0A1633` / `#101E44` / `#0D1A3B`) |
| `--ink` / `--ink-2` / `--muted` | `#0A1633` / `#2C3859` / `#5C6886` | Text on light (dark: `#EEF2FB` / `#C9D2EA` / `#94A2C6`) |
| `--line` / `--line-strong` | `#E2E6F1` / `#C8CFE3` | Borders |
| Status | ok green, crimson, info blue, closed grey | Open, Closing soon, Upcoming, Closed |

## Typography

- Display: **Bricolage Grotesque**, 700 to 800, slightly condensed (`font-stretch: 86%`), tight tracking
  (-0.04em at hero size). Used for headings, card titles and big numbers. Headlines are the visual.
- Text and UI: **Geist** 400 to 700, body 17px with 1.6 line height, lines under 75 characters.
- Numbers (dates, countdowns) use tabular figures. No monospace UI labels, no all-caps labels.
- Scale: hero 52 to 116px, h1 36 to 64px, h2 30 to 52px, h3 19px, body 17px, small 14px.

## Layout

- Left-aligned everywhere. Content width 1240px, gutter 16 to 40px.
- Rhythm: night top (header + page head or hero), light content, one lime band on the home page, night footer.
- Sections 64 to 112px apart. Cards 20px radius, inputs 12px, buttons and chips are pills.

## Components

- **Split-flap tiles**: dates and countdowns in the hero board and the listing rows sit on small night
  tiles with a hairline across the middle. This is the signature element; it appears nowhere else.
- **Buttons**: lime pill (primary), night pill (strong secondary), outline pill (quiet). 46px tall.
- **Header**: night, white logo, up to eight links, theme switch, one lime **Sign in**. Signed in: avatar and "Dashboard".
- **Page head**: night band with breadcrumbs, a large display title and one line of lead text.
- **Category index**: the eight categories as large type rows with live counts, not identical cards.
- **Dashboards**: night sidebar, light top bar and work area, no public header or footer.

## Motion

- One moment: on the home page the departures board flips its tiles into place once, then the
  seconds tick. Everything else only moves in answer to a click. `prefers-reduced-motion` turns the flip off.

## Imagery and icons

- One line-icon set (the SVG sprite in `build.py`). A single Himalaya ridge line under the hero.
- Real partner logos only. No stock photos, no gradients on text, no glass effects.
