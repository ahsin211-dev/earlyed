# Design System — EarlyEd

Derived from the approved Google Stitch mockups. Material Design 3 influenced, Inter
typeface. Feel: safe, warm, professional, trustworthy, childcare-focused without being
childish. Tokens below are the source of truth for the WeWeb theme.

## Brand & palette

| Token | Hex | Use |
|-------|-----|-----|
| `primary` | `#0058be` | Primary actions, links, active nav (calm trustworthy blue) |
| `primary-container` | `#2170e4` | Emphasis surfaces |
| `on-primary` | `#ffffff` | Text on primary |
| `secondary` | `#006b5f` | Teal accent, verification/trust cues |
| `secondary-container` | `#6df5e1` | Soft teal highlights |
| `tertiary` | `#924700` | Warm amber accent, sparing |
| `background` | `#F8FAFC` | Soft neutral app background |
| `surface` | `#FFFFFF` | Cards |
| `surface-container-low` | `#f2f3ff` | Inputs, subtle fills |
| `on-surface` | `#131b2e` | Primary text (strong contrast) |
| `on-surface-variant` | `#424754` | Secondary text |
| `outline` / `border` | `#727785` / `#E2E8F0` | Dividers, input borders |
| `muted` | `#64748B` | Tertiary text |

### Status colors (never rely on color alone — pair with icon + label)
| Token | Hex | Meaning |
|-------|-----|---------|
| `success` | `#10B981` | Approved / verified / confirmed |
| `warning` | `#F59E0B` | Expiring / renewal required / paused |
| `danger` / `error` | `#EF4444` / `#ba1a1a` | Rejected / cancelled / failed |
| `primary` | `#0058be` | Submitted / under review / info |

## Typography (Inter)
| Style | Size / line-height / weight |
|-------|------------------------------|
| display | 48 / 56 / 700 |
| headline-lg | 32 / 40 / 600 |
| headline-md | 24 / 32 / 600 |
| title-lg | 20 / 28 / 600 |
| title-md | 16 / 24 / 600 |
| body-lg | 16 / 26 / 400 |
| body-md | 14 / 22 / 400 |
| label-md | 12 / 16 / 500 |
| label-sm | 11 / 14 / 600 (uppercase, tracked) |

## Shape, spacing, elevation
- Radius: default `0.25rem`, `lg` `0.5rem`, `xl` `0.75rem`, `full` pills.
- Spacing base unit 4px; desktop margin 40px / gutter 24px; mobile margin 20px / gutter
  16px; max content width 1280px.
- Elevation: `premium-shadow` = `0 4px 12px rgba(15,23,42,0.05)`; glass panels use
  `backdrop-blur` for sticky headers.
- Icons: Material Symbols Outlined.

## Responsive breakpoints
- Mobile-first for professional onboarding; desktop-first for organization/admin.
- Tailwind `md` (768px) and `lg` (1024px) breakpoints; 12-column bento grid on desktop.

## Accessibility
- WCAG AA contrast for text and status.
- Every input has a visible label; error summaries at form top; visible focus rings
  (`focus:ring-2 ring-primary/20`).
- Status conveyed by icon + text, not color alone (see status color table).
- Large touch targets (≥44px) on mobile; keyboard navigable menus/dialogs; ARIA labels on
  icon-only controls.
