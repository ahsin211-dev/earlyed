# Design System — Google Stitch Export

**Source:** `frontend_end_earlyed_2a19.pdf` (HTML export)  
**Date:** 2026-07-13

---

## Brand Personality

- Safe, warm, professional
- Childcare-focused without appearing childish
- Trustworthy for organizations and educators
- Healthcare-grade security messaging

---

## Typography

| Token | Font | Size / Line | Weight | Use |
|-------|------|-------------|--------|-----|
| display | Inter | 48px / 56px | 700 | Hero headlines |
| headline-lg | Inter | 32px / 40px | 600 | Section titles |
| headline-md | Inter | 24px / 32px | 600 | Card headers |
| title-lg | Inter | 20px / 28px | 600 | Subsections |
| title-md | Inter | 16px / 24px | 600 | Labels, buttons |
| body-lg | Inter | 16px / 26px | 400 | Lead paragraphs |
| body-md | Inter | 14px / 22px | 400 | Body text |
| label-md | Inter | 12px / 16px | 500 | Nav, captions |
| label-sm | Inter | 11px / 14px | 600 | Badges, uppercase |

Icons: **Material Symbols Outlined**

---

## Color Palette

| Token | Hex | Use |
|-------|-----|-----|
| primary | `#0058be` | Primary actions, brand |
| primary-container | `#2170e4` | Secondary buttons on dark |
| secondary | `#006b5f` | Teal accents |
| secondary-container | `#6df5e1` | Highlights |
| background | `#F8FAFC` | Page background |
| surface | `#FFFFFF` | Cards |
| surface-container-low | `#f2f3ff` | Subtle panels |
| surface-container-high | `#e2e7ff` | Bento cells |
| on-surface | `#131b2e` | Primary text |
| muted | `#64748B` | Secondary text |
| border | `#E2E8F0` | Dividers |
| success | `#10B981` | Verified, approved |
| warning | `#F59E0B` | Pending, renewal |
| danger | `#EF4444` | Error, rejected |
| error | `#ba1a1a` | Critical errors |

---

## Layout

| Token | Value |
|-------|-------|
| container-max | 1280px |
| margin-desktop | 40px |
| margin-mobile | 20px |
| gutter-desktop | 24px |
| gutter-mobile | 16px |

Grid: **12-column bento grid** with 24px gap on dashboards.

---

## Components (Visual Patterns)

| Pattern | Description |
|---------|-------------|
| Glass panel | `rgba(255,255,255,0.8)` + blur — top bars |
| Premium shadow | `0 4px 12px rgba(15,23,42,0.05)` |
| Hero gradient | Radial `#e2e7ff` → `#F8FAFC` |
| Rounded cards | `rounded-xl` (12px) to `rounded-[40px]` for CTAs |
| Status badge | Pill with icon + label-sm uppercase |
| Metric card | KPI number + trend indicator |
| Dense table | Glass style for admin queues |
| FAB | Contextual floating action (mobile) |
| Bottom nav | Mobile-only 4–5 icon tabs |

---

## Status Colors (Accessible)

Always pair color with icon + text label:

| Status | Color | Icon |
|--------|-------|------|
| Approved / Verified | success | verified |
| Pending / Under review | warning | schedule |
| Rejected / Expired | danger | cancel |
| Draft | muted | edit |

---

## Responsive Behavior

| Breakpoint | Navigation |
|------------|------------|
| Desktop | Sidebar drawer + top app bar |
| Mobile | Bottom nav + hamburger; FAB on dashboard |

Professional: mobile-first onboarding  
Organization: desktop-first administration

---

## WeWeb Implementation Notes

1. Create **global variables** in WeWeb matching color tokens
2. Build **layout components**: `AppShell`, `SidebarNav`, `TopAppBar`, `BottomNav`
3. Import Inter via Google Fonts
4. Use Material Symbols via link or SVG equivalents
5. Map Stitch screens to WeWeb pages per `weweb-page-inventory.md`

---

## Screens in Stitch Export

1. Landing Page (Desktop)
2. Professional Educator Dashboard
3. Organization Executive Portal
4. Admin Enterprise Dashboard
5. Advanced Scheduling & Booking
6. Secure Messaging
7. Document & Credential Management
