# EarlyEd Design System

Extracted from Google Stitch export (`frontend_end_earlyed_12bc.pdf`).  
Apply these tokens consistently across all WeWeb components.

## Brand Personality

- Safe, warm, professional
- Childcare-focused without looking childish
- Trustworthy for organizations and professionals
- Healthcare-grade security messaging (per Stitch copy)

## Color Palette

### Primary

| Token | Hex | Usage |
|-------|-----|-------|
| `primary` | `#0058be` | Primary buttons, brand, links, active nav |
| `primary-container` | `#2170e4` | Secondary CTA on dark backgrounds |
| `primary-fixed` | `#d8e2ff` | Light primary backgrounds |
| `on-primary` | `#ffffff` | Text on primary buttons |

### Secondary (Teal)

| Token | Hex | Usage |
|-------|-----|-------|
| `secondary` | `#006b5f` | Success accents, educator portal highlights |
| `secondary-container` | `#6df5e1` | Teal highlight backgrounds |
| `secondary-fixed` | `#71f8e4` | Light teal surfaces |

### Surfaces

| Token | Hex | Usage |
|-------|-----|-------|
| `background` | `#F8FAFC` | Page background |
| `surface` | `#FFFFFF` | Cards, modals |
| `surface-container-low` | `#f2f3ff` | Subtle section backgrounds |
| `surface-container` | `#eaedff` | Bento card backgrounds |
| `surface-container-high` | `#e2e7ff` | Hero gradient accents |
| `inverse-surface` | `#283044` | Dark feature cards |

### Text

| Token | Hex | Usage |
|-------|-----|-------|
| `on-surface` | `#131b2e` | Primary text |
| `on-surface-variant` | `#424754` | Secondary headings |
| `muted` | `#64748B` | Body secondary text |
| `outline` | `#727785` | Borders, dividers |

### Semantic

| Token | Hex | Usage |
|-------|-----|-------|
| `success` | `#10B981` | Verified, approved, active |
| `warning` | `#F59E0B` | Pending, expiring soon |
| `danger` / `error` | `#EF4444` / `#ba1a1a` | Rejected, errors, destructive |
| `tertiary` | `#924700` | Admin accents |

### Status Badge Colors

| Status | Background | Text | Icon |
|--------|------------|------|------|
| Verified / Approved | `success/10` | `success` | `verified` |
| Pending / Under Review | `warning/10` | `warning` | `hourglass_empty` |
| Rejected / Expired | `danger/10` | `danger` | `cancel` |
| Draft | `muted/10` | `muted` | `edit` |
| Renewal Required | `warning/10` | `warning` | `event_busy` |

**Accessibility:** Never convey status by color alone — always include text label and icon.

## Typography

**Font family:** Inter (Google Fonts)

| Style | Size | Line Height | Weight | Usage |
|-------|------|-------------|--------|-------|
| Display | 48px | 56px | 700 | Landing hero |
| Headline LG | 32px | 40px | 600 | Page titles |
| Headline MD | 24px | 32px | 600 | Section headers |
| Title LG | 20px | 28px | 600 | Card titles |
| Title MD | 16px | 24px | 600 | Subsection titles |
| Body LG | 16px | 26px | 400 | Lead paragraphs |
| Body MD | 14px | 22px | 400 | Default body |
| Label MD | 12px | 16px | 500 | Form labels, nav |
| Label SM | 11px | 14px | 600 | Badges, uppercase labels |

## Spacing

| Token | Value |
|-------|-------|
| `unit` | 4px |
| `gutter-mobile` | 16px |
| `gutter-desktop` | 24px |
| `margin-mobile` | 20px |
| `margin-desktop` | 40px |
| `container-max` | 1280px |

## Border Radius

| Context | Radius |
|---------|--------|
| Buttons (default) | 8px (`rounded-lg`) |
| Buttons (primary CTA) | 12px (`rounded-xl`) |
| Cards | 16–32px (`rounded-2xl` to `rounded-[32px]`) |
| Badges / pills | 9999px (`rounded-full`) |
| Inputs | 8px |

## Shadows

```css
.premium-shadow {
  box-shadow: 0px 4px 12px rgba(15, 23, 42, 0.05);
}
```

Primary CTA hover: `shadow-lg shadow-primary/20`

## Icons

**Library:** Material Symbols Outlined

Common icons from Stitch:
- `verified` — verification status
- `security` — trust/security features
- `admin_panel_settings` — admin console
- `menu` — mobile nav
- `search` — global search
- `play_circle` — demo video
- `arrow_forward` — link CTAs
- `event` / `calendar_month` — scheduling
- `chat` — messaging
- `notifications` — alerts

## Layout Patterns

### Bento Grid

12-column grid, 24px gap. Used for dashboards.

```
┌────────────┬────────────┬────────────┐
│  KPI (3)   │  KPI (3)   │  KPI (3)   │
├────────────┴────────────┼────────────┤
│  Main Chart (8)         │ Side (4)   │
├─────────────────────────┴────────────┤
│  Full-width table (12)               │
└──────────────────────────────────────┘
```

### Shared Shell Components

| Component | Desktop | Mobile |
|-----------|---------|--------|
| TopAppBar | Fixed, glass blur, 64px height | Compact with search |
| NavigationDrawer | Left sidebar, 240px | Hidden; hamburger menu |
| BottomNavBar | Hidden | 5 items: Home, Search, Schedule, Messages, Profile |

### Glass Panel

```css
.glass-panel {
  background: rgba(255, 255, 255, 0.8);
  backdrop-filter: blur(12px);
}
```

## Component Specifications

### Primary Button

- Background: `primary`
- Text: `on-primary`, Title MD, bold
- Padding: 16px 32px (large), 8px 20px (default)
- Radius: 12px
- States: hover shadow lift, active scale 0.95

### Card

- Background: `surface`
- Border: 1px `border` (#E2E8F0)
- Radius: 16–32px
- Shadow: `premium-shadow`
- Hover: `border-primary/30` transition

### Form Inputs

- Min height: 44px (touch target)
- Clear labels above inputs
- Error state: red border + error text below + summary at form top
- Focus: primary ring

## Responsive Breakpoints

| Breakpoint | Width | Layout |
|------------|-------|--------|
| Mobile | < 768px | Single column, bottom nav |
| Tablet | 768–1024px | 2-column bento, collapsible sidebar |
| Desktop | > 1024px | Full sidebar + bento dashboard |

## Accessibility Checklist

- [ ] WCAG 2.1 AA contrast ratios (4.5:1 body, 3:1 large text)
- [ ] Focus visible on all interactive elements
- [ ] Form labels associated with inputs
- [ ] Error summaries at top of forms
- [ ] Status badges include text + icon
- [ ] Touch targets minimum 44×44px
- [ ] Keyboard navigation for modals and drawers
- [ ] `aria-live` regions for notifications and chat

## WeWeb Implementation Notes

1. Create global CSS variables matching tokens above
2. Build shared components before page-specific layouts
3. Use WeWeb breakpoints matching Tailwind defaults
4. Material Symbols via Google Fonts link in custom code header
5. Dark mode: Stitch includes dark tokens — implement in Phase 2+ if required
