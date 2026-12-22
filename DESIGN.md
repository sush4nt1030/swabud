# SWABUD design system

The look of swabud.tech: calm, readable and trustworthy, like a well-run notice board.
The brand stays navy and lime (from the logo). Navy carries text and structure, lime marks
the one thing to do next. Every value below lives as a CSS variable in `assets/css/style.css`
(`:root`), with a dark-mode value. Pages use the variable names, never raw values.

## Color

| Token | Light | Dark | Role |
|---|---|---|---|
| `--bg` | `#FFFFFF` | `#0B1220` | Page background |
| `--surface` | `#FFFFFF` | `#111A2B` | Cards, panels, inputs |
| `--surface-2` | `#F5F7FA` | `#0E1727` | Alternate sections, page heads, table heads |
| `--ink` | `#0F1B2D` | `#E9EEF5` | Headings and strong text |
| `--ink-2` | `#334155` | `#C7D1DE` | Body text |
| `--muted` | `#5B6779` | `#97A4B7` | Secondary text, labels (5.6:1 on white) |
| `--line` / `--line-strong` | `#E4E9F0` / `#CBD5E1` | `#1E2A3F` / `#2C3B55` | Borders and dividers |
| `--navy` | `#0F1B2D` | `#0A1322` | Footer, dark promo bands, app sidebar |
| `--lime` | `#C6F36A` | same | Primary buttons (navy text on lime), active marks |
| `--lime-ink` | `#3F6B0C` | `#C6F36A` | Lime-coloured text and icons on light backgrounds |
| `--ok`, `--warn`, `--info`, `--closed` | green, amber, blue, grey | lighter tints | Listing status: Open, Closing soon, Upcoming, Closed |
| `--focus` | `#2563EB` | `#8CB0FF` | Keyboard focus ring |

Rules: one primary action per view, in lime. Secondary actions are outlined. Status colours
are used only for status. No gradients on text, no glass effects.

## Typography

- Headings: **Plus Jakarta Sans** 700 and 800, letter-spacing -0.02em, line-height 1.15.
- Body and UI: **Inter** 400, 500, 600, 700. Body 16px, line-height 1.65, lines up to about 70 characters.
- Numbers (dates, counts, countdowns) use tabular figures, not a monospace font.
- Scale: 14px (`--step--1`), 16px (`--step-0`), 18px (`--step-1`), 22 to 28px (`--step-2`),
  28 to 40px (`--step-3`), 36 to 56px (`--step-4`).
- Labels and small headings are sentence case. Uppercase only for tiny badges like "New".

## Spacing and layout

- 4px base: 4, 8, 12, 16, 24, 32, 48, 64, 96.
- Content width 1200px (`--wrap`), side gutter 16 to 32px. Prose up to 42rem.
- Sections: 56 to 88px top and bottom. Cards: 20 to 24px padding.

## Shape and depth

- Radius: 8px (`--radius-sm`) for inputs and small buttons, 14px (`--radius`) for cards, pill for chips and status.
- Shadows: one soft shadow (`--shadow`) for raised cards on hover and menus. Borders do most of the work.

## Components

- **Buttons**: `btn-lime` (primary), `btn-navy` (strong secondary), `btn-ghost` (outlined), all 44px tall,
  10px radius, with hover, focus ring and disabled states. `btn-sm` is 36px.
- **Header**: logo, up to six links, theme switch and one **Sign in** button. Signed in, it becomes
  the person's avatar and "Dashboard".
- **Page head**: light band (`--surface-2`) with breadcrumbs, title and one line of lead text.
- **Opportunity row**: date block, title, organizer, status pill, place, cost and countdown, in one line on
  desktop and stacked on phones. Cards are used where there is more to show.
- **Dashboards** (student and admin): their own app layout with a navy sidebar, a top bar and a light work
  area. No public header or footer inside a dashboard.
- **Forms**: labels above inputs, 44px inputs, errors in the warn colour under the field.

## Imagery and icons

- One line-icon set (the SVG sprite in `build.py`, 1.8px stroke). No emoji as icons.
- Real partner logos only. No stock photos or illustrations of people.
