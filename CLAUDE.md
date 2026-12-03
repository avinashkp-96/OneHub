# **CLAUDE.md — OneHub**

Project-level config. Overrides `Engineering/CLAUDE.md` and the workspace root
`CLAUDE.md` where they conflict; otherwise inherits both.

## **What this is**

A two-sided marketplace connecting customers with local service providers (MVP: electricians and plumbers), covering signup, requirement posting, provider bidding, contact-unlock payments, subscriptions, ratings, and certification.

## **Stack**

- Backend: Node.js/TypeScript, NestJS, Prisma, PostgreSQL — shared by all three clients, one API contract to maintain.
- Customer app, Provider app: Flutter/Dart, separate apps sharing a `shared-flutter` package. The requirements doc left "separate apps vs. one role-based app" open (section 9); separate apps was chosen for cleaner store listings and role-specific UX, with the shared package absorbing the duplication cost.
- Admin panel: React + TypeScript + Vite.

## **Repo layout**

Monorepo. See `README.md` for the directory map.

## **Data**

PostgreSQL via Prisma. Schema at `services/api/prisma/schema.prisma`: User, Provider, Category, SubService, Requirement, Bid, Payment, Subscription, RatingFeedback, Notification.

## **Auth**

JWT access token (1 hour) renewed with a rotating 30-day refresh token (see the 2026-11-25 entry), mobile OTP for signup and password reset. Role stored on the JWT payload (CUSTOMER / PROVIDER / ADMIN) and checked with a `RolesGuard`.
Role checks alone are not enough: every route that acts on a record alsochecks the caller owns it (2026-10-12 fix). A provider may only unlock, refineor complete their own bids and jobs; a customer may only confirm bids on,list bids for and rate their own requests; notifications and subscriptionsare scoped to the signed-in user. `PATCH /users/me` takes a whitelisted`UpdateProfileDto` (name, email, photo), so `role` and `passwordHash` cannotbe set. Bid lists and the public provider search select provider fieldsexplicitly and never return the ID proof URL or bank/UPI details. GET and
PATCH `/users/me` also select fields explicitly (2026-10-29 fix): both used to
return the whole user row, password hash included, and now leave out the
hash, ID proof and bank/UPI details. The APIrefuses to start without `JWT_SECRET`, and in production with the `change-me`placeholder. New routes must keep this pattern, with a test that a seconduser is refused.

## **Integrations**

| Integration | Status | Notes |
|---|---|---|
| SMS/OTP delivery | open | `OtpService` currently holds OTPs in memory and returns them in the response for local testing. Needs a real SMS provider and Redis (or similar) before this leaves dev. |
| Payment gateway (₹50 contact-unlock, subscriptions) | open | `BidsService.unlockContact` records a `Payment` row as `SUCCESS` unconditionally. Needs a real gateway integration before this is trustworthy. |
| Push notifications | open | `NotificationsService` persists in-app records only; no push delivery yet. |

## **Design**

**Authoritative source: `docs/onehub-signup-style-guide.pdf`** (copied into
the repo 2026-09-25, "Component library and visual tokens extracted from
the signup screen"). Where this PDF and any Figma link/screenshot disagree,
the PDF wins — it's the exact hex/rgba/px tokens, not an eyeballed reading.
Every value in `OneHubColors`, `OneHubTheme`'s named spacing/radius
constants, and `OneHubTextStyles`' 7-entry type scale traces back to a
specific line in that PDF; see each file's doc comments for the mapping.

**Mobile (customer-app, provider-app)**: dark-first, Tailwind blue-500/700
(`#3B82F6`→`#1D4ED8`) gradient CTAs, translucent white-on-dark cards/inputs
with a visible border, 20px card / 14px button / 12px input / 6px small-badge
/ 99px pill-badge radii, named spacing tokens (`OneHubTheme.gapIconLabel`
through `.pagePaddingY`), a two-font type system (Bricolage Grotesque for
headings, DM Sans for body/UI text — see the Typography note below), Iconly
icons (thin "Light" stroke, two deliberate Bold exceptions — rating stars
and the signup success check). This is the **fourth** design iteration in
four days (2026-09-22 through -25), each superseding the last as a newer,
more specific reference arrived: teal → indigo-on-lavender ("PetCare"
mockup) → light-purple (`#6C63FF`, a Figma snapshot read from a screenshot)
→ Tailwind blue (the same Figma file's "Version 5", read via live computed
CSS) → this one (the style guide PDF, more precise still — e.g. the CSS
reading had the card radius at 16px and the background at `#121714`; the
PDF says 20px and `#111318`). If a fifth reference shows up, same rule
applies: check it, don't assume the current read is final. The PDF also
revealed one real layout correction: the earlier CSS-based reading rendered
"NEW ACCOUNT"/"FREE SIGNUP" badges above the signup heading (they appeared
on that live page); the actual reference screenshot that came with this PDF
doesn't have them — the style guide's "Badges" section is a component
showcase, not a spec for this screen's layout, so they were removed.
Figma source (superseded, kept for history): https://www.figma.com/make/EaytjRnHfHfvqaMMKUdeDD/App-Signup-Screen-UI

A **fifth** round (2026-09-24) corrected the implementation directly against
verbal instructions, superseding the PDF/screenshot reading on five points:
`PrimaryCta`'s gradient/label color now use the literal `OneHubColors.primary`
→ `.primaryGradientEnd` and `Colors.white` rather than
`Theme.of(context).colorScheme.primary`/`.onPrimary` — `ColorScheme.fromSeed`
derives a tonal-palette color from a seed and doesn't guarantee the result
equals the seed's own hex, so the button was silently off the exact spec.
Signup's City/Location field (with its GPS badge) was removed entirely —
it's coming back later, not deleted for good; the signup API call now sends
`'city': ''` since the backend DTO requires a string with no `@IsOptional()`.
Signup's Password/Confirm moved from a side-by-side `Row` back to two full-
width stacked fields. And the glow effect moved from a page-level
`GlowBackground` (three blobs behind the whole screen, now deleted) to a new
`GlowCard` (`packages/shared-flutter/lib/src/theme/glow_card.dart`) — clipped
*inside* a form card, replacing bare `Card` usage on the auth screens. This
is a general principle now, not a one-off: any future ambient-glow effect
belongs to its own component, clipped to that component's bounds, never
bled onto the page background.

A same-day follow-up (still 2026-09-24) extended `GlowCard` with a second
glow: it now renders both a bottom-left blue glow (`OneHubColors.glowBlue1`,
`#2563EB`) and a subtle top-right light glow (`OneHubColors.glowLight`),
confirmed explicitly to apply "across all screens" but *only for form-card*-
style content (the single primary card on a screen, e.g. login/signup) —
not repeated list-item cards (dashboard sections, category tiles, request/
bid list rows), which would turn a subtle effect into a distracting,
repeated one. Since `GlowCard` is the shared component, any screen that
adopts the form-card pattern gets both glows automatically; existing
list-tile `Card` usage elsewhere in the app was deliberately left alone.

A second same-day follow-up moved the top-right glow back out of the card:
per explicit instruction, it now lives on the page background, behind the
card, not inside it — a deliberate, explicit exception to "glows stay
inside their component." `GlowCard` (`glow_card.dart`) keeps only the
bottom-left blue glow; a new `PageGlow` widget in the same file renders the
top-right light glow on the page background and wraps each auth screen's
`Scaffold.body` (outside `SafeArea`, so it isn't clipped by safe-area
insets). Both widgets are dark-mode-only, matching the reference.

Login's content is also now vertically centered on the page (was top-
aligned) via a `LayoutBuilder` + `ConstrainedBox(minHeight: ...)` wrapping
the `SingleChildScrollView`'s child, so it still scrolls if content
overflows a short viewport.
`admin-web` was deliberately left on the original teal palette throughout
all four design rounds; it is not "the one shared brand across all three
surfaces" and that's intentional, not drift — don't "fix" it back without asking.

Screen rebuilds to match this reference are scoped to the **customer app
only** (explicitly confirmed, twice) — provider screens inherit the shared
colors/fonts/shapes/icons automatically, but their layouts (login, signup,
dashboard, etc.) haven't been individually rebuilt against this reference.
Customer login and signup are done as of 2026-09-25, including the full
3-step signup flow (form → 6-box OTP → success) and the icon-next-to-label
field pattern (icons sit beside the field's label, not inside the field
itself). The customer Dashboard (home screen) went through two redesign
passes on 2026-09-24. First: a greeting header + real search field replaced
the old plain `AppBar`, placeholder sections gained icon badges, and the
old 5-item Material `NavigationBar` (Home, Search, My Requests,
Notifications, Profile) was replaced by `CurvedNavBar`
(`packages/shared-flutter/lib/src/theme/curved_nav_bar.dart`): a floating,
icon-only, 3-item bar (Home, Requests, Profile — Profile still unwired)
with a wavy top edge painted via a `CustomPainter` (`_WaveNavPainter`), per
a reference screenshot. `OneHubColors.navBarFillDark`/`.navBarFillLight`
are solid (not translucent) fills specifically for this bar, since it
floats over arbitrary scrolling content rather than a fixed backdrop.

Second: the user supplied a full HTML/CSS mockup ("OneHub home screen.html")
with its own distinct palette, fonts (Bricolage Grotesque/DM Sans), and
custom SVG icons. Explicitly scoped down before implementing: match its
**structure and alignment only** — location chip + bell header, headline,
search bar with a trailing filter button, a hero gradient CTA card, a
Services quick-access grid, an Active Requests list with a 4-step status
tracker, a Nearby Providers teaser, and a promo banner — while keeping the
current `OneHubColors`/`OneHubTheme`/`OneHubIcons` design system entirely
unchanged (not the mockup's own palette/fonts/icons). `CurvedNavBar` from
the first pass was kept as-is (not swapped for the mockup's flat 5-item
nav). At that point Services and Active Requests were wired to the real
`/categories` and `/requirements/mine` endpoints this app already calls
elsewhere, rather than the mockup's example content.

Third (same day): a pixel-exact screenshot of just the header/search/hero/
Services portion, explicitly authorizing dummy data ("use dummy data for
now") — the first explicit exception to not fabricating content. Applied
narrowly to what the screenshot actually specified: the location chip now
shows a fixed example ("Edappally, Kochi") instead of a generic "Set your
location" prompt, the headline includes a dummy name ("...Meera?"), and
the Services grid became 4 hardcoded `_DummyCategory` entries (name, icon,
"N available pros") in a 2-column card layout — `ServiceCategory` (the real
model) has no pro-count field at all, so this exact stat can't be real
regardless of data source. The Services grid's live `/categories` fetch was
removed since the section no longer displays fetched data; "See all" still
opens the real, API-backed `CategoryGridScreen`. Active Requests, Nearby
Providers, and the promo banner are unchanged — that screenshot didn't
show them, so they keep the second pass's real-data/honest-prompt
treatment. The hero card changed from a solid blue gradient to `GlowCard`
(dark, per that screenshot), with a "FREE TO POST" tinted pill badge and a
pill CTA (white icon-circle + label) replacing the earlier white-on-blue
button. Two new `OneHubIcons` entries support this: `filter` (search bar)
and `chevronDown` (location chip dropdown); `danger` and `edit` are
approximate stand-ins for "electrician"/"painter" since Iconly has no
trade-specific glyphs.

A fourth, same-day polish round against a follow-up screenshot: the hero
card's faint watermark icon was removed entirely; the "FREE TO POST" badge
was rebuilt inline (not `TintedBadge`) to drop its letter-spacing and bump
its size slightly, matching the reference's styling more closely; the
search bar's radius went from a full pill (`radiusPillBadge`) down to
`radiusFormCard`, a softer rounded rectangle instead of a stadium shape.
`PageGlow` gained a second glow — a soft blue one (`OneHubColors.glowBlue1`)
anchored bottom-right, alongside the existing top-right light glow —
applied consistently everywhere `PageGlow` already wraps a screen (all
auth screens and the dashboard), not just this one.

A fifth round matched the hero card's CTA icon exactly: it's a "»"
slide-button affordance, not a single chevron — Iconly has no
double-chevron glyph, so it's built from two `OneHubIcons.chevronRight`
icons overlapped via `Transform.translate`, recolored from
`OneHubColors.primary` (blue) to `OneHubColors.surfaceDark` (near-black)
to match the reference's dark icon on the white circle.

A sixth round matched that same CTA's overall styling: it's now full
width (was content-hugging) with the label centered in the space next to
the icon circle (`Expanded(child: Center(...))`) rather than sitting
immediately beside it; gained a visible border
(`OneHubColors.cardBorderDark`/`.cardBorderLight`); and its fill is now a
translucent white/black overlay (12%/6% alpha) instead of the solid,
darker `navBarFillDark`/`.navBarFillLight` — lighter than the card behind
it, matching the reference, rather than similarly dark.

`CurvedNavBar` later dropped its solid fill for a frosted-glass look:
`BackdropFilter(ImageFilter.blur(...))` clipped to the same wavy-top path
(`_wavePath`, now shared by the clip, the shadow, and the border painters
instead of duplicated), with a translucent tint
(`OneHubColors.navBarFillDark`/`.navBarFillLight` at 45% alpha) over the
blur rather than a semi-transparent app color — the blur is what keeps
scrolled content legible through the bar, not just dimming it.

That blur only had real content to blur once `DashboardScreen`'s `Scaffold`
also got `extendBody: true` — without it, `Scaffold` reduces the body's
layout height so it stops short of the `bottomNavigationBar` slot, and the
area behind the bar's translucent/wavy gaps was just the flat
`scaffoldBackgroundColor` (a solid dark box) instead of actual scrolled
content for the `BackdropFilter` to blur.

`CurvedNavBar`'s selected tab now gets a pill-shaped selection background
plus its label next to the icon (`Icon` + `SizedBox` + `Text` in a
rounded, tinted `Container`); unselected tabs stay icon-only, per a
reference screenshot. Items switched from equal-width `Expanded` cells to
naturally-sized children in a `spaceBetween` `Row`, so the wider selected
pill doesn't have to fight fixed-width columns designed for icon-only
content; the whole row is now wrapped in `Positioned.fill(child: Center(...))`
instead of a fixed top padding, so it stays vertically centered regardless
of the pill/icon height difference.

All three of the above (frosted blur, `extendBody`, pill+label selection)
were superseded the same day by an explicit "redesign the entire navbar"
request against a specific external reference
(dribbble.com/shots/26136769, "Navigation bar liquid-style"). Per the
user's explicit choices when the conflict was flagged: solid opaque fill
instead of blur (`BackdropFilter`/`ClipPath`/the wave painters and
`_wavePath` all removed, `extendBody: true` reverted), icon-only tabs
instead of label-on-select (no tab ever paints its label; `label` is kept
only for `Semantics`), and a static gradient "liquid" blob (not the
reference's actual shape-morphing animation, which was explicitly
descoped as more involved than warranted) that `AnimatedPositioned`-slides
to whichever tab is selected — `_LiquidBlob`, a circle with a radial
`OneHubColors.accentPurple` → `.primary` gradient, a soft glow, and a
glossy top-left highlight, reusing the app's existing palette rather than
introducing new colors. The bar itself is now a plain `Container` with
`BorderRadius.circular(radiusPillBadge)`, not a custom-painted wave shape.
Also grew from 3 items to 4 (Home/Requests/Category/Profile) per explicit
instruction — "Category" opens `CategoryGridScreen` (`openCategories`,
already used elsewhere on this screen); Profile stays unwired, matching
the standing convention for not-yet-built destinations.

All customer-app and provider-app screens now follow this style; see the
2026-10-06 entries below for the provider side.

2026-09-28: `post_requirement_screen.dart` and `rating_screen.dart`
restyled to the current design system per explicit request, with no
external reference supplied ("use your judgment") — applied the existing
tokens/components and general UX principles rather than inventing new
ones. Both screens now get a back-only `AppBar` plus an in-body heading
(matching the pattern already set by `SignupScreen`'s OTP step) instead of
an `AppBar` title, wrapped in `PageGlow`. Each screen's form fields sit in
a single `GlowCard` — the one primary "form card" per screen, per the
standing rule that the glow doesn't repeat onto list items — with
`FieldLabel` above each field instead of `InputDecoration(labelText:)`.
`PostRequirementScreen`'s provider list moved off raw `CheckboxListTile`
onto bordered `Card`/`InkWell` tiles that highlight with
`OneHubColors.primary` when selected and show rating/certification via
`TintedBadge`; its date-picker trigger is now a themed pill matching the
input-field visual language instead of an `OutlinedButton.icon`. Loading
was also un-nested from a single full-screen gate: the description/date
fields render on the first frame regardless of the provider fetch, with
loading/empty states scoped to just the provider section — better UX
(nothing waits on a network call it doesn't need), and it also sidesteps a
real flaky-test trap: a full-screen `_loading` gate made every assertion
depend on a real (non-fake-clock) network round trip resolving before the
test's `pump()`, which is exactly the kind of timing dependency that
produces intermittent failures. `RatingScreen`'s star row keeps its
`GlowCard` too, with a plain-language rating label ("Great", "Excellent"
etc.) shown under the stars once one is picked. Both screens kept their
already-correct `PrimaryCta`/`OneHubIcons`/`context.status*` usages
unchanged. New test files (`post_requirement_screen_test.dart`,
`rating_screen_test.dart`) needed the same tall `tester.view.physicalSize`
override as `dashboard_screen_test.dart`, for the same reason: `ListView`'s
lazy sliver won't build a below-the-fold `PrimaryCta` under the default
600px test viewport.

2026-09-28: `bid_list_screen.dart` (docx 4.4, "Confirm Provider" — the
"confirm" step of the home → request → confirm flow) restyled the same
way, after a live preview of that flow surfaced it as the one screen still
on raw Material next to two already-restyled ones. Same `PageGlow` +
back-only `AppBar` + in-body heading shell as the other two requirement
screens. Bid tiles are plain bordered `Card`s, not `GlowCard` — this
screen has no single "form" to hold the glow, just a repeated list, same
reasoning as `PostRequirementScreen`'s provider tiles. Each tile shows the
price range, a `TintedBadge` for contact status (success tint if
contacted, warning tint if not), and either an outlined "Confirm" button
or a success-tinted "CONFIRMED" pill badge with the card's border tinted
to match. Also added the same `if (!mounted) return;` guards `_load()` and
`_confirm()` were missing (present already in the sibling screens' fetch
methods). `bid_list_screen_test.dart` only asserts the first-frame state
(heading renders immediately, list is behind its own loading spinner) —
unlike `PostRequirementScreen`, nothing here has offline-available content
to pull out from under the loading gate, so there's no way to make the
list itself render synchronously in tests without a fake API client, which
wasn't worth building for this pass.

2026-09-30: `category_grid_screen.dart` and `sub_service_list_screen.dart`
(docx 4.1 — Service Categories) restyled the same way, closing out the
"Category browsing" gap this file had been tracking since the first
restyle round. Same `PageGlow` + back-only `AppBar` + in-body heading
shell as the other requirement screens. `CategoryGridScreen`'s category
tiles reuse the exact card layout `DashboardScreen`'s "Expert services"
section already established (40px icon-circle badge, bold name, muted
caption) rather than the plain `CircleAvatar` + `bodySmall` text this
screen had — the category's optional `description` field stands in for
the caption that section uses for a "pros available" count, since
`ServiceCategory` has no such count. `SubServiceListScreen`'s rows became
bordered `Card`/`InkWell` tiles with a `TintedBadge` price range (omitted
entirely when a sub-service has no suggested price, rather than showing a
blank badge) and a trailing chevron, matching the tile pattern already
used for provider/bid rows. Both screens' `_load()` gained the same
`if (!mounted) return;` guards added to the sibling screens' fetch methods
in the last two rounds. Tests follow the same first-frame-only pattern as
`bid_list_screen_test.dart`, for the same reason (no fake API client in
this codebase yet to make the network-gated content render
synchronously).

2026-09-30: `my_requests_screen.dart` (docx 4.4 "My Requests — Status
View" + 4.5 "Booking / Request History") restyled the same way. Same
`PageGlow` + back-only `AppBar` + in-body heading shell, and request rows
as bordered cards (not `GlowCard`, same repeated-list reasoning as the
other tile screens) with a `TintedBadge` status pill and a trailing
chevron. The status label/color mapping is lifted directly from
`DashboardScreen`'s `_ActiveRequestCard` — both read the same
`RequestStatus` enum off the same `/requirements/mine` data — but this
screen shows a single badge instead of that card's 4-step tracker, since
this list also covers terminal statuses (Completed, Expired, Cancelled,
Rejected) that don't have a sensible position on a 4-step "Sent → Accepted
→ Bids → Confirmed" progress bar. Added the same `if (!mounted) return;`
guard to `_load()` that the other requirement screens picked up in earlier
rounds. Test follows the established first-frame-only pattern (heading
renders immediately; the list itself is behind its own loading spinner and
there's no fake API client yet to make it render synchronously).

2026-09-30: `packages/shared-flutter/lib/src/screens/reset_password_screen.dart`
(docx 2.5, "Forgot / Reset Password") restyled the same way — the last
screen in the customer app still on raw Material. This one lives in the
shared package (used by both apps), which changes two things from the
usual pattern: it can't import `FieldLabel` from the customer app's
`core/widgets/` (wrong dependency direction — apps depend on this
package, not the reverse), so it gets its own private `_FieldLabel`
duplicating that widget's visuals, flagged in a comment as a promotion
candidate rather than auto-promoted, per the reusability framework; and
its three-step flow (enter contact → enter OTP + new password → done)
mirrors `SignupScreen`'s shape closely enough that the done step reuses
that screen's exact success-step layout (icon-in-circle, heading,
subtitle, CTA) verbatim. Each of the first two steps gets its own
`GlowCard` rather than one persisting across the step change, since
they're really two different forms shown in sequence, not one form that
grows. `reset_password_screen_test.dart` already injected a fake
`ApiClient` (`http.testing.MockClient`) rather than hitting a real
network — the one screen in this codebase set up that way already, and
worth following elsewhere before adding more network-gated widget tests
— so unlike every other restyled screen this pass, its existing
`pumpAndSettle()`-based tests needed no timing workarounds, just updated
finders (hint text instead of label text) and updated success-step
assertions for the new heading/subtitle text.

2026-10-06: provider-app `login_screen.dart` and `signup_screen.dart`
(docx 2.4 / 2.3) restyled to match the customer app's login and signup,
starting the provider side of the redesign. Login is a near copy of the
customer one (`PageGlow`, centered heading, one `GlowCard`, `FieldLabel`
above each field, password toggle); the "pending verification" message
keeps its warning color. Signup is one `GlowCard` holding the whole form,
split into account details, "Your services" and "Business details" groups.
Sub-services became selectable bordered rows instead of
`CheckboxListTile`s, the old "Account created" `AlertDialog` became a
success step matching the customer signup's, and the category list loads
inside its own field rather than gating the whole form behind a spinner.
The provider app has no `FieldLabel`, so `core/widgets/field_label.dart`
is a third copy of the customer one (the shared-package reset screen has a
private variant); logged in `REUSABILITY_LOG.md` as a promotion candidate
instead of being promoted here. Added the missing `if (!mounted)` guards
to the screens' async handlers. New `login_screen_test.dart` and
`signup_screen_test.dart` cover structure, validation errors, password
toggles and navigation; they lifted provider-app line coverage from about
15% to 43%, still well under the 85% CI floor. Only the top half of
Signup was checked visually; the browser pane stopped redrawing when
scrolling.

2026-10-06 (follow-up): provider `signup_screen.dart` split into three
steps because one card holding every field was too long. Step 1 is basic
details plus password, with the OTP field always visible (disabled until
Send OTP succeeds, where before it only appeared afterwards). Step 2 is
service selection as 2-column grids of icon tiles: categories first
(single choice, the category icon or a fallback), then that category's
services (multiple choice) once one is picked. Step 3 is business
details, ID proof and terms, with Create Account, then the success step.
A segmented progress bar and "STEP n OF 3" sit above each heading, the
app bar back button and the system back gesture step back through the
form without losing what was typed, and each step validates before
Continue. The screen now takes an optional `ApiClient` (as
`ResetPasswordScreen` does), defaulting to the app's global one; that
lets `signup_screen_test.dart` walk all three steps against a fake API,
and it took provider-app line coverage from 43% to 66%. Added `http` as a
dev dependency of provider-app for that test. Password now has the same
6-character minimum as the customer signup, and the OTP must be 6 digits.
Step 2 was checked in the browser with seeded data; step 3 only through
tests.

2026-10-06 (provider requests): provider `incoming_requests_screen.dart`
(docx 5.3) and `price_range_screen.dart` (docx 5.4) restyled with the same
`PageGlow` + back-only `AppBar` + in-body heading shell. Incoming requests
are bordered cards, not `GlowCard`, since it is a repeated list; each shows
the description, a photo-count badge when there are photos, and a Reject
outline button beside a full-size Accept `PrimaryCta` (the old small text
and filled buttons were hard to hit with gloves). Accepting now reloads
the list when the user comes back from the price screen. Price Range is one
`GlowCard` with labelled min/max fields and whichever action fits the
stage: Submit Bid, then Pay Rs 50 to unlock contact (replaced by a
"CONTACT UNLOCKED" badge once paid), then Update Bid. A refine with
missing prices now shows an error instead of silently doing nothing. Both
screens take an optional `ApiClient` like `SignupScreen`, plus `if
(!mounted)` guards on every async handler. New tests cover list, empty,
error, accept, reject and the whole bid / unlock / refine sequence against
a fake API. Provider-app line coverage is now about 83% (was 66%), just
under the 85% CI floor; the dashboard and active jobs screens are what is
left uncovered. Seen in the browser: incoming requests, and the first
stage of price range.

2026-10-06 (provider home): provider `dashboard_screen.dart` (docx 5.1)
and `active_jobs_screen.dart` (docx 5.6) restyled, which finishes the
provider app. The dashboard was text placeholders in plain cards; it now
mirrors the customer dashboard: an Online badge and notification bell,
"Hello, Asha", one `GlowCard` summary (new requests, active jobs, earned
today), tiles for incoming requests and active jobs, a wallet and
subscription card, a certification progress bar, and the shared
`CurvedNavBar` with Home / Requests / Jobs / Profile (Profile unwired, as in
the customer app). Every number and name on it is explicit dummy data,
agreed when the redesign was scoped, kept in `_dummy*` constants at the top
of the file so each can be replaced when its endpoint exists; only the two
job tiles lead to real screens. The Online control is a display-only badge:
the old switch was permanently disabled and nothing sets availability yet.
Earnings and Notifications left the bottom nav (four items fit the floating
bar; notifications moved to the bell). Active jobs got the same shell as
the other list screens, with a status badge per job and a full-size Mark as
Completed button on selected ones; it takes an optional `ApiClient` and has
`if (!mounted)` guards. New dashboard and active-jobs tests bring provider-app
line coverage to about 94%, over the 85% CI floor.
Dashboard seen in the browser; active jobs by tests only.

2026-10-09: customer `profile_screen.dart` added, behind the Profile item in
the dashboard nav bar, which was unwired until now. Same shell as the other
screens (`PageGlow`, back-only `AppBar`, in-body heading), a single
`GlowCard` with an initial avatar, name, phone and email, a bordered
"My requests" tile, and a danger-outlined Log out button. The name, phone
and email are explicit dummy data in `_dummy*` constants (no profile
endpoint exists; they mirror the dashboard's dummy "Meera"). Log out asks
for confirmation, then calls the new `ApiClient.logout()` (shared package;
deletes the stored `access_token`) and goes to `/login` with the whole route
stack cleared, so Back cannot return to a signed-in screen. Tests in
`profile_screen_test.dart` and `api_client_test.dart` cover the details,
the My requests link, cancelling, and confirming, including checking the
storage plugin is asked to delete the token. The provider app's Profile
screen is the next entry below.

2026-10-09 (provider profile): provider `profile_screen.dart` added behind the
Profile item in the provider nav bar, the last unwired nav destination.
Same shell and log-out flow as the customer profile (confirm dialog, then
`ApiClient.logout()` and back to `/login` with the stack cleared), with a
"VERIFIED" badge on the account card and a Business card listing service
category, coverage radius and experience, plus an Active jobs link. All
details are explicit dummy data in `_dummy*` constants until a profile
endpoint exists. It takes an optional `ApiClient` like the other provider
screens, which is what lets the tests assert the token is really deleted.
Provider-app line coverage is about 94%.

2026-10-09 (provider certification): provider `certification_screen.dart`
added, opened from the "Get certified" card on the dashboard, which is now
tappable (it had no screen behind it). Same shell as the other provider
screens: a `GlowCard` progress summary with a segmented bar, then a
checklist of five bordered step tiles (a check for done, the step number
otherwise, and a DONE / IN PROGRESS / TO DO badge; the current step gets a
primary-coloured border). The "Apply for certification" button is shown
disabled with a "Finish all 5 steps" note, and stays disabled because there
is no backend to apply to. The steps and their states are explicit dummy
data in `certificationSteps`, which the dashboard card also reads, so the
card's "3 of 5 steps" and this screen cannot drift apart. Replace the list
when a certification endpoint exists. Provider-app line coverage is about
95%.

2026-10-09 (notifications): the bell on both dashboards, which only showed a
"Notifications aren't set up yet." snackbar, now opens a notifications
list. The screen is `NotificationsScreen` in the shared package, because it
is identical for both apps: each app passes its own list of
`OneHubNotification` items (title, body, time label, icon, unread). Same
shell as the other screens (`PageGlow`, back-only `AppBar`, in-body
heading) with bordered tiles; unread ones get a primary-coloured border and
dot, tapping one marks it read, and "Mark all as read" clears the rest,
with an "You're all caught up." state and a "No notifications yet." empty
state. The lists are explicit dummy data in each app's
`features/notifications/dummy_notifications.dart` (no notifications
endpoint exists). Read state lives on the screen only, so it resets when you
leave it, and the red dot on the bell does not change; both need a real
backend to mean anything. The two dashboard tests that expected the old
snackbar now check that the bell opens the list.

2026-10-09 (provider earnings): provider `earnings_screen.dart` added, opened
from the wallet card on the dashboard, which is now tappable with a chevron.
Same shell as the other provider screens: a `GlowCard` with the wallet
balance, plan badge and renewal date, a bordered card of earned-today /
this-week / this-month rows, and a list of recent activity tiles with signed
amounts (credits in the success colour, fees and subscription in danger). A
muted note says payouts and card payments are not set up. Everything is
explicit dummy data until wallet and billing endpoints exist. The four values
the dashboard also shows (`dummyEarnedToday`, `dummyWalletBalance`,
`dummyPlan`, `dummyRenewal`) moved out of the dashboard into this file, so the
summary, wallet card and this screen cannot disagree. Provider-app tests: 62.

2026-10-09 (dashboard leftovers): two dashboard controls that only showed a
snackbar or did nothing now respond. The customer location chip opens a
bottom sheet of service areas (`dummyServiceAreas`, a fixed list because
there is no geolocation or areas endpoint) and the chosen area replaces the
chip text; dismissing keeps the current one. The provider status badge is
now tappable and toggles between ONLINE and OFFLINE. That state is local to
the dashboard, so it resets on rebuild and tells the backend nothing; it
needs an availability endpoint to mean anything. The Nearby Providers
prompt and promo banner stay as they were. Tests: customer 98, provider 63.

2026-10-09 (request and job detail): rows in both apps now open a detail
view instead of acting straight away. The screen is `RequestDetailScreen` in
the shared package, since it is the same for both: each app passes a
heading, the request text, a status badge, a progress timeline
(`TimelineStep` with done / current / to do), optional label-and-value facts
and an optional action button. One `GlowCard` holds the text and status; the
timeline and facts are plain bordered cards. Customer My requests: tapping a
row opens the detail, and the old tap behaviour is now its button ("View
bids" for accepted, bid-received and confirmed requests; "Rate provider" for
a completed job with a confirmed bid; no button otherwise). The timeline is
Sent, Accepted, Bids received, Confirmed, Completed; a request that was
rejected, cancelled or expired shows Sent and how it ended. Provider Active
jobs: tapping a card opens a read-only detail with the provider's own bid
range and a timeline (Bid submitted, Customer chooses, Job in progress,
Completed, or Not selected). Mark as Completed stays on the card so there is
one place to do it. The timeline is derived from the status alone; there are
no timestamps because the API returns none. Tests: customer 101, provider
67, shared 49; coverage about 99% and 95%.

2026-10-09 (provider availability): provider `availability_screen.dart` added,
reached from a new "Availability" tile on the provider Profile screen (the
"Active jobs" tile there now shares the same private `_LinkTile`). Same shell
as the other provider screens: a `GlowCard` with opens/closes time buttons
(the system time picker), then selectable chips for working days (Mon to Sun)
and for the service radius (2, 5, 10, 15 or 25 km). Save changes rejects an
empty set of days and a closing time that is not after opening, then pops
with an "Availability saved." snackbar. There is no availability endpoint, so
saving only updates an in-memory `providerAvailability` notifier, which the
Profile coverage row listens to (it replaces the old `_dummyCoverage` string).
It resets on app restart and tells the backend nothing; the screen says so.
The dashboard Online badge is still its own local toggle and is not linked to
this screen. Provider-app tests: 74, line coverage about 96%.

2026-10-09 (edit profile and settings): both Profile screens gained an
Account section with "Edit profile" and "Settings" tiles. Both screens live
in the shared package because they are identical for the two apps:
`EditProfileScreen` (name, locked phone number, email; a name is required and
an email, if given, must look valid; the provider labels the name field
BUSINESS NAME) and `SettingsScreen` (a GlowCard of switches plus an About
card with the app name and version). The phone number is locked because
changing it would need a new OTP, which has no flow. The Profile tiles now use
a shared `OneHubLinkTile`, replacing the provider's private copy and the
customer's inline card. Each app keeps its account details and toggles in
`features/profile/profile_state.dart` as in-memory notifiers seeded with the
old dummy values; saving or flipping a switch updates them, the Profile
screen listens, and they reset on app restart (no profile or settings
endpoint). The customer dashboard greeting still says "Meera" regardless of
the edited name. Shared package tests: 56; customer 103, provider 76.

2026-10-12 (help and terms): both Profile screens gained "Help & support" and
"Terms & privacy" tiles in the Account section. `HelpScreen` (shared) shows
the contact details in its one `GlowCard` and each question as a plain
bordered card that expands in place; each app passes its own `FaqItem` list
from `features/help/help_content.dart`. `InfoScreen` (shared) is a read-only
text page that shows its sections in a `GlowCard`, with an optional warning
notice above. Terms and privacy are one page, built from
`onehubTermsSections` and `onehubPrivacySections`. All of this is placeholder:
the support email and phone are made up, the FAQ answers describe the app as
built, and the terms text is unreviewed draft wording, flagged on screen with
`legalPlaceholderNotice`. None of it can ship as is; replace the contacts,
answers and legal text first. The signup "Terms & Conditions" checkbox is not
linked to the Terms page yet. Tests: shared 62, customer 105, provider 78.

2026-10-12 (API client bodies): `ApiClient` no longer assumes every response
is JSON. Nest sends an empty body when a handler returns `null`, which is
what `GET /ratings/requirement/:id` does for a job that has not been rated;
`jsonDecode('')` threw a FormatException and would have crashed the customer
app when a completed job was tapped. An empty or non-JSON body now decodes to
null on `get` and to an empty map on `post` and `patch`, and an error status
with such a body (a proxy's HTML page, say) raises an `ApiException` carrying
the status instead. This was found by reading the backend against the client,
not by the app tests, because the test fakes always sent a JSON body; keep
that in mind when writing fakes. Shared package tests: 69.

2026-10-12 (success confirmations): actions that finish now say so. A shared
`successSnackBar` and `showSuccessMessage` (green, check icon, floating, three
seconds) replace the earlier mix of plain snackbars and silence. Customer:
"Request sent...", "Provider confirmed...", "Thanks. Your rating was
submitted." Provider: "Request accepted...", "Request rejected.", "Bid sent to
the customer.", "Contact unlocked...", "Bid updated.", "Job marked as
completed." Where the screen pops straight after the action (send, rate,
update bid) the message is built before the pop and shown on the messenger of
the screen underneath, so it is not lost with the route. A new message
replaces the one on screen rather than queueing behind it; without that the
"Bid sent" message hid "Contact unlocked" for three seconds. Errors keep their
inline red text. Profile and availability saves already had a message and keep
the plain snackbar style. Tests: shared 72, customer 105, provider 78.

2026-10-12 (provider plans): provider `plans_screen.dart` added (docx 5.5, Plan
Management), reached from a "Plans" tile on Profile and a "Manage plan" tile on
Earnings. A `GlowCard` shows the current plan with usage against the included
unlocks, below it the three plans as selectable bordered cards (Pay per
service at 50 rupees an unlock; Monthly 99 with 5 unlocks; Monthly 299 with
10), and a Switch plan button that is disabled until another plan is picked,
asks for confirmation, then saves and confirms. Unlike most of the recent
screens this one uses real endpoints: `GET /users/me` for the provider's own
id, then `GET` and `PUT /providers/:id/subscription`; an empty body (no
subscription yet) is treated as pay per service. There is no payment gateway,
so switching changes the record and charges nothing, and the screen says so.
The plan names, prices and limits are constants in the screen that mirror
`PLAN_LIMITS` in `SubscriptionsService`; keep the two in step. `ApiClient`
gained `put`, because that route accepts only PUT. The wallet card and the
Earnings figures remain dummy data. Tests: provider 87 (coverage about 96%),
shared 73, customer 105.

2026-10-14 (dashboard refresh): a request posted from the customer app did not
appear under Active requests on the home page, although View all listed it.
The dashboard fetched `/requirements/mine` once in `initState`, and posting,
confirming and rating all happen on pushed screens, so the home page stayed
stale until a pull to refresh. The home page now reloads whenever the user
returns from a screen it opened (categories, My requests). The Profile and
notification bell pushes are left alone because nothing they do changes the
list. A regression test posts a request on a pushed screen and checks the
card appears on return. Customer tests: 106.

2026-10-29 (business details): providers can now edit their services,
experience and coverage radius after signup (docx 5.2). New API routes
`GET` and `PATCH /providers/me`, provider role only, always acting on the
provider on the token (no id in the path). PATCH takes `yearsExperience`
(0 to 60, null clears it), `coverageRadiusKm` (1 to 100) and `subServiceIds`
(replaces the whole set in one nested write; every id must exist and all must
belong to one category). Responses select fields explicitly, so the ID proof
and bank/UPI details never come back, even to the owner. In the provider app
the Profile Business card now loads real data (category, service count,
coverage, experience) instead of dummy constants, and its Edit button opens
`BusinessDetailsScreen`: experience and coverage fields in one `GlowCard`,
then the same category and service tiles as signup step 2 (moved to
`core/widgets/service_tile.dart` and shared by both). Switching category clears
the services; switching back restores the saved ones. Coverage was also on the
Availability screen as an in-memory value; that copy is removed so there is one
editor, and it saves to the API. Tests: API 148 (100% lines), provider 100
(about 96%).

2026-10-29 (page titles in the top bar): every back-arrow screen now shows
its page name in the `AppBar` title instead of a 26px heading at the top of
the body; the one-line description stays as the first line of the body. The
style is set once in `OneHubTheme`'s `appBarTheme`: left-aligned right after
the back arrow (`centerTitle: false`, `titleSpacing: 0`), using the new
`OneHubTextStyles.topBarTitle` (Bricolage Grotesque, 20px, w700). 22 screens
across both apps and the shared package. Login, signup, reset password and the
two dashboards keep their large hero headings and have no page-name bar.
Tests: shared 75, customer 106, provider 100.

2026-10-29 (bottom bar on tab pages): the bottom bar now stays on screen for
the first page of each tab, with that tab highlighted, instead of only on
Home. `/dashboard` is a new `HomeShell` in each app
(`features/home/home_shell.dart`) holding the `CurvedNavBar` and swapping its
body between the four tab pages (customer: Home, My requests, categories,
Profile; provider: Home, Incoming requests, Active jobs, Profile). Those
screens take `asTab: true` there, which drops the back arrow and gives the
title the page margin. Anything opened from a tab is still pushed on the root
navigator, so deeper pages cover the shell: back arrow, no bottom bar. Each
tab is rebuilt when selected, so its data reloads (this replaces the old
reload-on-return for the Home requests list). System back on a non-Home tab
goes to Home. The dashboards' shortcuts to those same pages ("View all",
"See all", the hero CTA, the provider's job tiles) now switch tabs through a
new `onOpenTab` callback instead of pushing a second copy; without it (tests)
they still push. Tests: customer 112, provider 104.

2026-10-29 (API CORS): the API had no CORS, so every browser client (the
Flutter web builds, admin-web) was blocked from calling it. `main.ts` now calls
`app.enableCors(corsOptions())` from `src/common/cors.ts`. Requests with no
Origin (installed apps, curl) always pass. `CORS_ORIGINS` (comma-separated,
exact) lists origins allowed in every environment and is the only list used
in production; outside production, localhost and private-network origins
(10.x, 172.16-31.x, 192.168.x) on any port are allowed too, which covers the
web previews on the dev machine and on a phone over the same Wi-Fi.
`CORS_ORIGINS` is documented in `.env.example`; set it before any deployed
web client. Tests: API 173 (100% lines).

2026-10-29 (dev database and seed): the repo had a Prisma schema but no
migrations, so a database could only be built with `db push`. It now has the
first migration (`prisma/migrations/20261029000000_init`, generated from the
schema with `migrate diff`); `npx prisma migrate deploy` builds every table on
an empty database. Demo data is a seed: `npm run db:seed` (wired as Prisma's
seed command) runs `src/dev/seed.ts`, a thin runner kept out of coverage like
`main.ts`, which calls the unit-tested `seedDemoData` in
`src/dev/demo-data.ts`. It adds two categories with four sub-services each,
the demo customer and two ACTIVE demo providers (skipping verification), and
one request sent to the electrician; it is idempotent, resets only the demo
accounts' passwords on re-run, and refuses `NODE_ENV=production`. The seed
lives under `src/` on purpose: the API has one tsconfig with no include list,
so a `.ts` file outside `src/` would move the build output to `dist/src/` and
break `npm start`. README "Getting started" now covers the database, `.env`,
migrations, seeding, demo logins and pointing the apps at a local API.
Verified on a fresh database: migrate, seed twice, no duplicates, all three
demo logins match. Tests: API 180 (100% lines).

2026-10-29 (real notifications): the Notification Matrix (docx section 6) is
now live. `NotificationsService` has one method per event, called by the
service where it happens: new request (each targeted provider), request
accepted (customer; rejections are not sent, per docx 5.3), bid received and
bid updated (customer), contact unlocked (the provider who paid), selected /
not selected (the winning provider and every other bidder), job completed
(customer) and new rating plus certified badge when that rating earns it
(provider). Each method looks up recipients and names itself, so callers pass
only ids. Records are stored as IN_APP; push/SMS delivery is still open (see
Integrations), and the "subscription expiring/renewed" row has no event until a
renewal job exists. Sending is best-effort: a failure is logged and never fails
the action that triggered it. New route `PATCH /notifications/read-all`. In the
apps, the shared `NotificationsScreen` now loads `GET /notifications`, derives
title and icon from the event, shows relative times, and saves read state
(tap one, or Mark all as read); a new shared `NotificationBell` replaces both
dashboards' hand-built bell and shows the red dot only while something is
unread, rechecking on return. The dummy notification lists are deleted. The
provider `DashboardScreen` now takes an optional `client` like the other
provider screens. Gotcha found on the way: a WIN1252 database cannot store `₹`
or `★`, so those notifications were dropped (logged, not thrown); the dev
database must be UTF-8 (README). Verified end to end through every event.
Tests: API 207 (100% lines), shared 80, customer 113, provider 104.

2026-10-29 (ratings received): provider `RatingsScreen` (docx 5.9), reached
from a "Ratings" tile in Profile's Activity section. New route
`GET /ratings/mine` (provider role, own ratings only) returns the average
(one decimal), count, 5★-1★ distribution and the reviews newest first, all
worked out from the rating rows so they always agree; reviewers are shown by
first name and last initial (`shortName`), and customer ids are never
returned. The older `GET /ratings/provider/:id` is unchanged. The screen has a
`GlowCard` summary (big average, stars, count, a bar per star level scaled to
the most common one) and bordered review cards with stars, name, relative time
and feedback ("No written feedback." when empty), plus empty and error states.
Tests: API 218 (100% lines), provider 110.

2026-10-29 (per-provider status): a customer's request detail now has a
"Providers" section listing each provider it was sent to and their own answer
(docx 4.4). `GET /requirements/mine` adds `providerName` to each
`targetedProviders` entry; `RequirementProvider` has no relation to `Provider`
in the schema, so the names come from one extra lookup across all the
customer's requests (business name, else the person's name). The shared
`Requirement` model parses `targetedProviders` (entries without a name, as on
the provider side, are skipped), and `RequestDetailScreen` gained an optional
titled list of `DetailBadgeRow`s. The badge per provider
(`providerStatusBadge` in `my_requests_screen.dart`): CONFIRMED (their bid was
chosen), REJECTED, NOT CHOSEN (someone else was confirmed), BID ₹min–₹max
(latest range, refined if updated), ACCEPTED, or PENDING. Tests: API 220
(100% lines), shared 83, customer 116.

2026-10-29 (search): customer `SearchScreen` (docx 4.2), opened from the
dashboard's search bar (which used to open the category grid). New public
module `src/search`: `GET /search?q=&categoryId=&minRating=&maxPrice=&sort=`
matches every typed word, case-insensitively, against provider, service and
category names and returns `{ services, providers }`; inactive categories and
non-ACTIVE providers never appear, and provider fields are selected
explicitly. A provider's `startingPrice` is the lowest suggested min price of
their matching services (providers set no prices up front); a name match keeps
all their services. Sort is rating (ties by rating count) or price (unpriced
last). `GET /search/suggest?q=` returns up to eight category, then service,
names that start a word with what was typed (two letters minimum). Filtering is
in memory over active providers, fine at MVP size. The screen: debounced
suggestions, results as Services and Providers cards (tapping either opens Post
a Requirement for that service; a provider opens their first matching one),
a filter sheet (category, minimum rating, starting price, sort) with active
filters shown as chips, recent searches (in memory for the session, five
newest), and empty/error states. Not built: nearest-first, radius and
"available now", because provider location and online status are not stored;
the sheet says so. The clear button is `OneHubIcons.plus` turned 45 degrees,
since the vendored Iconly set has no close glyph. Tests: API 238 (100% lines),
customer 127.

2026-10-30 (provider profile details): the rest of the provider profile (docx
5.2) is real. `GET /providers/me` now also returns business name (falling back
to the person's name), mobile, email, photo link, status, `idProofOnFile`,
`idProofNeedsReview` and `bankOrUpiMasked`; it still never returns the ID link
or raw payout details (`maskPayout`: `ra••••@okhdfc`, `•••• 4321`).
`PATCH /providers/me` also takes `businessName`, `idProofUrl` and
`bankOrUpiDetails` (empty string clears it). A new ID link differing from the
stored one sets the new `Provider.idProofNeedsReview` (migration
`20261029114448_provider_id_proof_review`); per the agreed "flag, don't block",
status stays ACTIVE and nothing clears the flag until provider verification
(#4) exists. Photo and ID proof are links, since there is no file storage. In
the provider app, Profile loads `/providers/me` once for both cards: the
account card shows the real name, phone, email, photo (else the initial) and a
VERIFIED / ID UNDER REVIEW / PENDING badge, with pull to refresh. Edit profile
saves through the API (business name to `/providers/me`, email to
`/users/me`); the shared `EditProfileScreen` now awaits an async `onSave`,
shows "Saving…", stays open on error, and takes a `note` (empty hides it). New
`PayoutDocumentsScreen` ("Payout & documents" tile): photo link, ID proof link
with its status, and bank or UPI with the masked value as the hint; empty
fields keep what is on file, and a checkbox removes payout details. The dummy
`providerProfile` notifier is gone. Payouts are still not sent anywhere.
Tests: API 250 (100% lines), shared 86, provider 128 (about 97%), customer
127.

2026-10-30 (incoming request details): each incoming request card in the
provider app now shows the customer's name and "<city> · <n> km away" under
the description, so the provider can decide before accepting (docx 5.3).
`GET /requirements/incoming` adds `customerName`, `customerPlace` (the
customer's `User.city`; requests carry no address of their own) and
`distanceKm`, a straight-line haversine distance to one decimal from the
provider's saved coordinates (`distanceKm` in `requirements.service.ts`), null
when either side lacks them. The customer's coordinates and contact details
are not sent. The shared `Requirement` model gains the three nullable fields;
each card line hides when its data is missing. Customer rating was asked for
and dropped: only customers rate providers today. Demo users now have Kochi
coordinates (customer Edappally, Rajesh Kadavanthra, Kochi Plumbing
Kakkanad), set again on every reseed. Tests: API 255 (100% lines), shared 88,
provider 132 (96.7%), customer 127.

2026-10-30 (provider summary card): the provider home page's summary card
repeated the new-request and active-job counts that the Your work tiles show
right below it. Per the user's choice it is now "YOUR PERFORMANCE": earned
this month (still dummy, `dummyEarnedMonth`, shared with the Earnings screen),
jobs done (real: requests from `GET /requirements/incoming` that are completed
with this provider's bid confirmed, the rule Active jobs uses) and the average
rating with a star (real, `GET /ratings/mine`; "New" with no ratings). A
first version showed contact unlocks left; the user found "₹50 per unlock" not
useful, so it was dropped. Each real figure loads on its own and shows "–"
until it arrives or if its call fails. Nothing else on the home page changed.
Tests: provider 132.

2026-10-30 (provider overview card): Home restyled on request. A header row
on the page background holds the avatar initial, "Welcome back" and the name
on the left, and an Online/Offline pill (still local only) and the bell on the
right. Below it, the performance card is now a blue `_OverviewCard` (the
PrimaryCta gradient) with two lighter, narrower layers stacked behind it for a
3D look: earned this month as the headline (dummy), a wallet button that opens
Earnings, and a strip with jobs done and rating (real, same rules as
before; the star fills once rated). A first pass with a full-bleed gradient
header was dropped on request. Your work is now a two-card grid: Incoming
requests and Active jobs side by side, icon and count badge on top. Wallet and
Certification are unchanged. The card also paints a faint pattern
(`_CardPattern`: white rings from the top-right corner, fading from 0.24
opacity on the innermost ring to 0.02 on the outermost via `ringOpacity`, and
a soft glow bottom-left) so its middle is not plain. The jobs done and rating
strip is a solid light blue (#528EF8, picked by the user), so the rings do
not show through it; its icons, the rating star included, are white. Tests:
provider 139 (96.8%).

2026-10-30 (provider header contrast): the Online pill and bell in the provider
header looked dim on the dark theme. The pill now matches the bell and the
cards (neutral card fill and border, primary text; secondary text when
Offline), and only its dot carries the status color, a brighter green in dark
mode (`onlineGreenDark`, #4ADE80; the theme success green #2E7D32 is too dark
there). A green-tinted pill was tried first and dropped as off-style. The shared `NotificationBell` gains an optional `iconColor`; the
provider passes the primary text color, and the customer app keeps the muted
default. Tests: shared 89, provider 144, customer 127.

2026-10-30 (request title): service requests now have a title as well as a
description. `Requirement.title` is required (migration
`20261030120000_requirement_title` backfills existing rows with their
sub-service name). `POST /requirements` takes `title` (non-blank, at most
`REQUIREMENT_TITLE_MAX` = 60; the shared `requestTitleMaxLength` mirrors it),
and the provider's new-request notification now names the title instead of
the sub-service. The customer form has a TITLE field above the description.
Both apps show the title in bold with the description below: customer
dashboard cards, My requests, provider Incoming requests and Active jobs, and
the shared `RequestDetailScreen` (new optional `title`). `Requirement.heading`
falls back to the description if a response has no title. Removing the
sub-service picker page was raised and then withdrawn; it stays. Tests: API
256 (100% lines), shared 92, customer 131 (99.3%), provider 146 (96.8%).

2026-10-30 (request card style): requests now show as a brand-gradient card
after a reference the user gave: a glassy status pill with a dot in the status
colour and "Posted 2 days ago", the title large and bold, the description,
then label/value facts two to a row under a divider. It is the shared
`RequestCard` (`postedLabel` builds the posted text from `relativeTimeLabel`)
used by provider Incoming requests (CUSTOMER, LOCATION, PHOTOS; status
NEW/ACCEPTED/BID SENT…), customer My requests (LOWEST BID once there are bids;
tap opens the detail) and the top of `RequestDetailScreen` (new optional
`postedAt`). A typical price on the provider card and SERVICE / SENT TO on
the customer card were tried and removed on request. `Requirement` gains
`createdAt` and `subService` (the provider list already includes it). The customer dashboard
cards are unchanged. A first pass filled the whole card with the gradient;
per a second reference it is now a dark surface (`navBarFillDark`) with the
brand blue fading in from the top-left (22% blend, gone by 70% of the way)
and a faint blue border, with theme text colours, a `TintedBadge` status
pill, and the normal danger-outline Reject and PrimaryCta Accept. Incoming
requests now follow this provider's own position, not the request's overall
status: `GET /requirements/incoming` adds `myResponse` (this provider's
RequirementProvider status) and `incomingStageOf` maps it plus their bid to
NEW (Reject / Accept), ACCEPTED (Send price range), BID SENT, SELECTED, NOT
SELECTED, COMPLETED or CLOSED, with no buttons after a price is sent;
requests they rejected are hidden. A provider accepting set the request to
ACCEPTED, and a bid set BID_RECEIVED, unconditionally, so on a multi-provider
request a later answer could pull a newer status back (one rated, completed
request showed ACCEPTED). Both are now forward-only `updateMany` writes (accept
only from SENT; a bid only from SENT or ACCEPTED), and migration
`20261102090000_repair_requirement_status` moves damaged rows forward: rated →
COMPLETED, confirmed bid → CONFIRMED, any bid → BID_RECEIVED. Customer labels
read "1 BID" / "1 bid" for a single bid.

2026-11-02 (no separate accept): per the user, a provider accepts a request by
sending a price, and the customer then chooses among the prices. `PATCH
/requirements/:id/accept` and `NotificationsService.requestAccepted` are gone
(REQUEST_ACCEPTED stays in the enum so stored notifications still display);
`respond` became `reject`. `submitInitialBid` refuses a provider who rejected
and a second price from the same provider (refine instead), and records the
provider's answer as ACCEPTED. Provider Incoming: a new request offers Reject
and Send price (straight to the price screen); an old accept with no price
counts as new. Customer: no Accepted step (timeline Sent → Bids received →
Provider confirmed → Job completed; dashboard stepper Sent / Bids /
Confirmed); an old ACCEPTED request shows as Sent, and a provider who accepted
without a price shows PENDING. Provider jobs now show the provider's own
price and open a detail page: new `job_detail.dart` holds the stage logic
(`IncomingStage`, `incomingStageOf`, labels/colours), `bidRangeLabel` (refined
range when there is one), `jobTimeline` (Send your price → Customer chooses →
Job in progress → Completed; Not selected / Closed end early) and
`openJobDetail` (customer, location, your bid, preferred date, photo count).
Incoming cards show YOUR BID once a price is sent and open the detail on tap;
a new request's detail keeps Reject / Send price (closing the detail first).
Active jobs cards now use the same `RequestCard` (CUSTOMER, LOCATION, YOUR
BID; Mark as Completed in the footer when selected) and the same detail.
`Requirement` gains `preferredAt`. Active jobs then narrowed, per the user, to
jobs whose price the customer accepted (SELECTED, with Mark as Completed) and
finished ones (COMPLETED); price-sent and not-selected requests stay in
Incoming requests only. Tests: API 258 (100% lines), shared 99, customer 135,
provider 160 (96.8%).

2026-11-02 (dashboard request cards): on the customer dashboard the two
Active requests cards touched, and tapping one opened My requests instead of
that request. The cards now have a 12px gap, and each opens its own detail
through `openRequestDetail` (moved out of `MyRequestsScreen` so both screens
share it, along with its View bids / Rate provider action). View all still
opens My requests. The list behind a detail now reloads when the detail
closes. Tests: customer 137 (99.4%).

2026-11-02 (nav bar background): both apps' HomeShell Scaffold now sets
`extendBody: true`. Before, the body stopped above the floating CurvedNavBar,
so a plain black strip showed behind the bar and the page glow ended above
it. Each tab's own SafeArea keeps its content clear of the bar. Tests:
customer 138, provider 161.

2026-11-03 (Android APKs from CI): both apps can now be installed on an Android
phone from a CI build. The main manifests gain the INTERNET permission (only
the debug and profile manifests had it, so a release build could not reach the
API), and the debug manifests allow plain http (`usesCleartextTraffic`) for a
dev API on the local network; release builds keep Android's block. Mobile CI's
build job uploads each debug APK as an artifact (`onehub-<app>-debug-apk`, kept
14 days) and bakes in `API_BASE_URL` from a manual run's `api_base_url` input
or the `DEV_API_BASE_URL` repository variable, else the emulator default
`10.0.2.2`. The manual run only shows in the Actions tab once the workflow is on
main. `android_manifest_test.dart` in each app guards the three manifest
settings. There is still no Android SDK on the dev machine, and nothing is
signed for release.

2026-11-03 (provider home: next job): the provider home page gains a Next
job section under the overview card, hidden until a customer has chosen this
provider for a job. It shows the selected job due soonest by preferred date
(undated jobs after dated ones) as a `RequestCard` with WHEN
(`preferredDateLabel`: Today, Tomorrow, else "5 Nov"; "No date set" without
one), customer, location and the provider's price; tapping it opens the
read-only job detail, and Mark as Completed stays on Active jobs. A New
requests preview with Send price was built alongside it and removed on
request. The dashboard now loads `GET /requirements/incoming` once and counts
jobs done from it (the overview card used to fetch it separately). The
placeholder name, Your work counts and plan are unchanged. Tests: provider 170
(96.8%).

2026-11-03 (provider home: real name, counts and plan): three placeholders on
the provider home page now show real data. The header name and avatar initial
come from `GET /providers/me` (business name, else the person's name;
"Provider" if the call fails, blank while loading). The Your work badges count
the provider's requests from the `GET /requirements/incoming` the page already
loads: NEW is requests still waiting for this provider's price, rejected ones
left out; ACTIVE is jobs the customer chose them for (the Active jobs SELECTED
rule). A badge hides while loading and at zero. Pushing Incoming requests or
Active jobs (no tab handler) reloads the counts on return. The wallet card's
plan pill and renewal line use the provider's subscription (new `CurrentPlan`
and `loadCurrentPlan` in `plans_screen.dart`: "MONTHLY 99" and "Renews 12 Nov";
pay per service, also when there is no subscription, reads "No monthly fee"),
and hide if it cannot load. Earnings shows the same real plan, so the two
cannot disagree; `dummyPlan` and `dummyRenewal` are gone, and Earnings now
takes an optional `ApiClient`. The shared package gains `dayMonthLabel`
("12 Oct"), which `relativeTimeLabel` now uses too. Still dummy: earnings, the
wallet balance and certification. Tests: provider 182 (96.8%), shared 100.

2026-11-06 (provider home: add more services ad): the provider home page gains
a banner between Your work and Wallet: "Get found in more searches", "Add every
service you offer." Search matches on service names, so the message is true of
the app today. A first pass used the overview card's gradient and rings and
competed with it, so per the user it is now a plain bordered card with a small
tinted icon. The whole card opens Business details. The copy is fixed in the screen and
shows to every provider; there is no ads endpoint. A similar ad on the customer
home page was built and removed on request. Tests: provider 185 (96.9%).

2026-11-10 (customer profile: real account): the customer app's dummy "Meera
Nair" is gone. `customerProfile` is now null until GET /users/me loads it;
the Profile screen reloads it on open and on pull to refresh, with a spinner
or "Could not load your profile" in the card. Edit profile saves through PATCH
/users/me (an emptied email is sent as null and clears it) and shows the API's
message if refused. The dashboard greets by first name ("What needs fixing
today, Meera?") and leaves the name out if the profile cannot load. Logging
out clears the profile so the next account never sees the last one's details.
API: PATCH /users/me trims the name and refuses a blank one (400), and refuses
an email another account uses (409 "email already in use") instead of a 500
from the unique index. Settings toggles are still in memory only. Tests: API
262, customer 146 (99.4%).

2026-11-10 (customer home: real services grid): the Expert services grid no
longer shows four hardcoded categories with made-up "available pros" counts.
GET /categories now lists active categories by name, each with
`providerCount`: ACTIVE providers offering at least one of its sub-services,
counted once per category (the providers search can return). The shared
`ServiceCategory` gains `providerCount` (0 when absent). The grid shows the
four categories with the most providers, ties by name, labelled "No pros
yet", "1 pro" or "N pros"; a category without an iconUrl gets an icon by
name (Electrician, Plumber, Painter, Carpenter) or the generic one. Tapping a
card opens that category's services instead of the full category list; See
all still opens the list. If the list cannot load, the grid shows nothing.
The demo database has two categories, so the grid shows two cards. Tests:
API 264, customer 150 (99.2%), shared 100, provider 185.

2026-11-10 (post request: back to Home): after Send Request the customer
landed back on the service list they picked from. The form now replaces the
whole stack with `/dashboard`, a fresh Home tab whose Active requests list
loads with the new request on top, and the "Request sent" message shows
there. Back from Home cannot reopen the sent form. Tests: customer 150.

2026-11-10 (expired session goes to login): the provider app showed no new
requests, although the API returned them. Its saved token no longer worked,
every call got 401, and the app stayed on a blank Home ("Provider", dashes,
no counts) with no hint why. `ApiClient` now treats a 401 on a signed-in call
(every GET; POST, PUT and PATCH with `auth: true`) as an ended session: it
deletes the token and calls `onSessionExpired` once, until the next login
saves a new token. A 401 from login itself is a wrong password and is left
alone. Both apps wire it in `main.dart` through the shared
`sendToLoginOnSessionExpiry` (global navigator and messenger keys): the stack
is cleared to `/login` with "Your session expired. Please log in again." The
provider app now takes an optional `client` for tests. Tokens last
`JWT_EXPIRES_IN` (7 days); there is still no refresh token. Tests: shared
105, customer 151, provider 186.

2026-11-10 (notification opens its request): tapping a notification about a
request only marked it read. Notifications now record the request they are
about: new column `Notification.requirementId` (nullable, migration
`20261110120000_notification_requirement`), set by every request event (new
request, bid received and updated, contact unlocked, selected and not
selected, job completed); rating and certified notifications have none.
Older rows stay null, since nothing reliable links them, and open nothing.
The shared `NotificationsScreen` and `NotificationBell` take an optional
`onOpenRequest(context, requirementId)`; a tile that can open shows a
chevron, and tapping it marks it read, opens the request and reloads the list
on return. Customer: `openRequestById` finds the request in
`/requirements/mine` and opens the same detail as My requests (View bids /
Rate provider). Provider: `openIncomingById` finds it in
`/requirements/incoming` and opens the same detail as Incoming requests, now
the shared `openIncomingDetail`, so a new request keeps Reject and Send price.
A request that is gone (or this provider rejected) says "This request is no
longer available." Tests: API 266 (100% lines), shared 110, customer 155,
provider 192 (96.8%).

2026-11-10 (compact request card): the shared `RequestCard` was too big per
the user (about 285px per request in Incoming requests). Title 24 to 18px,
description 14 to 13px, fact values 16 to 14px, posted time 12 to 11px,
padding 18 to 14px, and every gap tightened; a card with buttons is now about
230px. It applies everywhere the card is used: provider Incoming requests,
Active jobs and Next job, customer My requests, and the top of both detail
pages. The Reject and Send price buttons keep the 48px height of the
outdoor/gloved-use rule. Tests: shared 111, customer 155, provider 192.

2026-11-25 (stay signed in): users had to log in again whenever the access
token expired (7 days). Login now also returns a refresh token: 32 random
bytes, stored only as a SHA-256 hash in the new `RefreshToken` table
(migration `20261125090000_refresh_tokens`), valid 30 days
(`REFRESH_TOKEN_DAYS`). `POST /auth/refresh` uses the token up and returns a
new access and refresh pair, so a user who opens the app at least monthly stays
signed in. A used-up token presented again means it was copied, so every
sign-in of that user is revoked. `POST /auth/logout` revokes one token, a
password reset revokes all of them, and a provider back in pending
verification cannot renew. Access tokens now last 1 hour (`JWT_EXPIRES_IN`,
.env and .env.example). `ApiClient` stores both tokens; on a 401 from a
signed-in call it renews once (parallel calls share one renewal) and sends the
call again. Only a refused renewal ends the sign-in (`onSessionExpired`, the
login screen); an unreachable API or a 5xx keeps it. `logout()` revokes the
refresh token on the API (best effort, so offline logout still works here).
Customer signup returns both tokens like login. Checked live with 30-second
access tokens: 401, refresh, retry, no login screen. Tests: API 276 (100% lines), shared 121, customer 155,
provider 192.

2026-11-25 (saved settings): the Settings switches were in memory only and
reset on restart. They are now saved on the account and the API honours them.
New column `User.settings` (JSON, default empty, migration
`20261125120000_user_settings`); keys, defaults and the event mapping live in
`src/users/settings.ts`, so adding a switch needs no migration. Customer:
requestUpdates (new and updated bids), reminders (job completed, rate your
provider), offers. Provider: newRequests (new requests), jobUpdates (contact
unlocked, selected, not selected, new rating, certified), offers. Defaults are
on, offers off. `GET` and `PATCH /users/me/settings`; a switch of the other
role is refused (400). `NotificationsService.send` drops a note whose
recipient turned its switch off. Offers is stored but nothing sends offers yet.
The shared `SettingsScreen` now takes the `ApiClient`, loads the switches
(disabled until they arrive, so another account's values never show), saves
each flip, and puts a switch back with a message if saving fails;
`SettingsToggle` gained `key`. Checked live: with Request updates off, a
provider's price left the customer's notifications unchanged. Tests: API 287
(100% lines), shared 124, customer 156, provider 193.

2026-11-25 (photo uploads): photos were link fields or a count with nothing
behind it. New `src/uploads` module, files on the API server's disk under
`UPLOAD_DIR` (default `services/api/uploads`, git-ignored) until hosting is
decided. `POST /uploads/photo` (signed in) stores a public photo and returns
`/api/v1/uploads/photos/<32 hex>.<ext>`; `GET /uploads/photos/:name` serves
it with a year-long immutable cache and nosniff. `POST /uploads/id-proof` is
open, because provider signup needs it before the account exists, and stores
the file under `private/id-proofs`, returning only a reference
(`upload:id-proofs/...`) that no route serves; it needs rate limiting before the
API is public. Only JPEG, PNG and WebP up to 5 MB are kept, judged by the file's
first bytes, not its name or header (an oversized upload is cut off, 413).
`POST /requirements` accepts at most 5 `photoUrls`, and only ones this API
issued. `ApiClient` gained `upload` (multipart, renews an expired token like
other calls) and `resolve` (puts a stored path on the API host for installed
apps; the web build uses it as is). Shared `photos.dart`: `choosePhoto` (camera
or gallery sheet, then `image_picker` at 1600px and 80% quality), `PhotoThumb`,
`PhotoStrip`, a full-screen `PhotoViewer` (swipe, pinch zoom, "1 of 2") and
`ProfileAvatar`; screens take a `PhotoPicker` so tests skip the platform
picker. New Iconly glyphs: camera, image, delete. `RequestDetailScreen` shows
`photos` under the timeline (the Photos count fact is gone). Customer: the
request form has a PHOTOS (OPTIONAL) field, each photo uploaded on pick, with
remove buttons and Send disabled while uploading; tapping the Profile avatar
changes the account photo (`ProfileDetails.photoUrl`). Provider: the same avatar
tap on Profile; Payout & documents swaps both link fields for Add/Change photo,
Remove, and Upload a new ID proof (nothing saves until Save changes); signup
step 3 uploads the ID proof instead of asking for a link. Checked live through
the gateway: uploads, serving, an HTML file named .png refused, a request with
two photos shown on its detail page and in the viewer, the account photo on
Profile, the camera/gallery sheet. Picking a real file was not driven in the
browser pane; tests cover it. iOS would need camera and photo library usage
strings in Info.plist; iOS is not set up. Tests: API 298 (100% lines), shared
137, customer 163 (99.2%), provider 195 (96.5%).

2026-11-25 (location): GPS plus a fixed list of service areas
(`src/locations/areas.ts`, 11 Kochi areas; no geocoding service). Public
`GET /locations/areas` and `GET /locations/place` (names a position after the
nearest area within 8 km, else "Your location"). `PUT /users/me/location`
saves latitude, longitude and city for either role. Provider signup now stores
the location it was sent (it was dropped before) and refuses 0, 0.
`GET /providers` takes the customer's position: distanceKm, nearest first,
providers whose coverage does not reach the customer left out, coordinates
never returned. `GET /search` adds distanceKm and `sort=distance`. The
haversine helper moved to `src/locations/geo.ts`. Shared `location.dart`:
`SavedLocation`, the `chooseLocation` sheet (Use my current location via
geolocator, or pick an area), `saveMyLocation` and `distanceLabel`. Customer:
the Home chip shows and saves the area (dummy list gone), the request form
lists nearest first with distances, search shows distances and a Nearest sort.
Provider: signup step 3 and Business details have a required BUSINESS
LOCATION; Profile shows "10 km around Kadavanthra". Android manifests ask for
location. Customer signup still has no location field; the Home chip prompts
instead. Checked live through the gateway (distances, sort, save, Home chip);
the GPS sheet in the browser was not driven. Tests: API 318 (100% lines),
shared 148, customer 171 (99.2%), provider 198 (96.4%).

2026-11-25 (addresses and bid rules): customers now give a full address, so
providers can find the job. The unused `Address` model became saved
addresses: label, house, street, landmark (optional), 6-digit PIN code, area
and map position (migration `20261126090000_job_addresses`, which also adds
`Requirement.address`). `GET`, `POST` and `DELETE /users/me/addresses` (own
only; the last one cannot be deleted). Customer signup now requires an
`address` (saved as Home; it also sets the account's location) in place of the
unused city. `POST /requirements` requires `addressId`, one of the customer's
own, and keeps a copy in `Requirement.address`, so later edits never change a
sent job. `GET /requirements/incoming` measures distance and names the place
from the job address, and sends the full address only to the provider the
customer confirmed (per the user, not on unlock). Bid rules, decided by the
user: price first (unlocking acts on a bid; a second unlock of the same bid is
refused, so it is never paid twice); bids sealed (unchanged); a request expires
`REQUEST_OPEN_DAYS` = 3 days after posting, or the day after a later preferred
date (`src/requirements/expiry.ts`). With no scheduler, open requests past that
are marked EXPIRED when either side's list loads or someone acts on them; a
price, unlock or confirmation on one is refused. Apps: shared `JobAddress`,
`Requirement.address`, `ApiClient.delete`, and `TermsAgreementText` /
`openTermsAndPrivacy` (the signup Terms and Privacy names now open the Terms &
privacy page, in both apps). Customer: a YOUR ADDRESS group on signup
(`AddressFields`), Profile > Saved addresses (list, add, delete), a Job address
choice on the request form (first saved one by default, Add address inline;
providers re-list from the chosen address), and the address on the request
detail. Provider: the job detail shows ADDRESS once chosen. `RequestDetailScreen`
facts now wrap a long value instead of overflowing. Checked live through the
gateway: address hidden before and after unlock, shown after confirmation;
second unlock refused; a backdated request refused a price and showed EXPIRED;
the signup address group, area sheet and Terms link in the browser. The
placeholder privacy text does not mention addresses yet. Tests: API 344 (100%
lines), shared 155, customer 180 (99.1%), provider 200 (96.4%).
Follow-up, per the user: the Home location chip no longer offers GPS or the
area list. Its sheet (`chooseHomeAddress`) lists the saved addresses, with the
one Home is set to checked, plus Add new address, which opens the Add address
form; the chosen address is saved as the account location. GPS and the area
list remain only for an address's map position. Customer tests: 183.

2026-11-25 (nearby providers): the customer Home page's Nearby providers
card ("Browse a category") and its See all opened the category grid. Per the
user, Home keeps a single card of the same style, now "Find providers near
you" with "Rated providers around <area>" (the area of the address Home is set
to, following the location chip), and both the card and See all open a new
`NearbyProvidersScreen` (`features/providers/nearby_providers_screen.dart`).
A first pass listed the three nearest providers on Home; the user preferred
the card. The list uses `GET /search` with no keyword, which already returns
every active provider with distanceKm and a `sort=distance`, so there is no
API change; without a Home address it is best rated first and says so. Its
cards are search's provider card, now public as `ProviderHitCard`. Tapping a
provider (here or in search) opens Post a Requirement for their first
matching service with that provider already ticked (`preselectedProviderId`).
Checked in the browser: the card, the list (Kochi Plumbing 3.4 km, Rajesh
6.7 km) and a pre-ticked provider. Customer tests: 188 (99.2%).

2026-11-25 (inline field errors): forms showed raw errors in a banner, such as
"Could not send an OTP: ApiException(404): request failed" (that 404 came from
opening the provider app on the Flutter dev server, localhost:18082, which
cannot answer API calls; use the gateway, localhost:8082 and :8081). Per the
user, errors now sit under the field they belong to, in plain words.
Shared `errors.dart`: `userMessage(e)` gives the API's own reason as a
sentence (common ones reworded, e.g. "This mobile number is already
registered. Log in instead."), `serverTroubleMessage` for a 5xx or a reply with
no reason, `offlineMessage` when the request never arrived, and never a status
code or class name; `errorField(e, {...})` picks the field an API reason is
about by its words; `FieldError` is the red line under a control that is not a
text field (pickers, choice grids, checkboxes). `ApiException.toString` is now
just the reason, and the client takes the first reason from Nest's
validation list instead of printing "[...]". The theme lets field errors wrap
(`errorMaxLines: 3`). Every form checks all its fields at once and shows each
problem at its field, and puts an API refusal under the field it names (going
back to that step in the provider signup, or to the form from the customer's
code step); only problems that belong to no field (no connection, a server
fault) show above the form or above its button. Forms covered: both logins,
both signups (customer address fields included), reset password, edit
profile, add address, post a request, rating, business details, price range,
payout and documents, availability. Every other screen's load or action
error uses `userMessage`. Checked in the browser: provider signup step 1 shows
name, mobile and password errors under their fields. Found while checking: the
provider app has no `/signup` route, so opening localhost:8082/#/signup
directly shows a blank page (the Sign up link works); not fixed here. Tests:
shared 168 (97.4%), customer 189 (98.7%), provider 202 (95.9%).

2026-11-25 (OTP test code): sign-up could not be finished in preview. No SMS
is sent, and the API made 4-digit codes while both apps (and reset password)
ask for 6. `OtpService` now makes 6-digit codes with `crypto.randomInt`
(leading zeros kept). `POST /auth/otp/request` returns the code as
`devOnlyOtp` only outside production; with `NODE_ENV=production` it returns
just `{ sent: true }`, so nobody can verify a number they do not hold, and
sign-ups there wait for an SMS provider. Shared `test_code.dart`:
`testCodeFrom(reply)` and `TestCodeHint`, "Test code: 482913 (no SMS is sent
in this test version)" under the code field in customer signup, provider
signup and reset password; it never shows in production because the API sends
nothing. The user asked whether the OTP is needed alongside the password and
chose to keep it: it proves the person holds the number, which providers pay
to unlock and password reset relies on. Checked: the provider code field shows
"Test code: 019310" after Send OTP; through the gateway a wrong code is refused
and the test code creates a customer account. Tests: API 347 (100% lines),
shared 171, customer 190, provider 203.

2026-11-25 (several categories): a provider may now work in more than one
category (an electrician who also does plumbing). The one-category rule is
gone from `PATCH /providers/me` (each service must still exist) and provider
signup no longer needs `categoryId` (older builds may still send it; it is
ignored), but must send at least one service. `GET /providers/me` adds
`categories` (each once, in the order of the provider's services) and each
service's `categoryId`; `category` stays as the first one for older builds.
Provider app: new `core/widgets/service_picker.dart` (`ServicePicker`) is used
by signup step 2 and Business details: category tiles are multi-select, each
picked category gets its own "<Category> services" grid, loaded once, and
unpicking a category drops its services. `BusinessDetails` has `categories`
and `categoriesLabel` ("Electrician, Plumber"), which the Profile Business card
shows; it still reads an older reply with only `category`. Checked in the
browser: signup step 1 passed with the on-screen test code, and step 2 shows
both categories ticked with a services grid for each. Tests: API 347 (100%
lines), provider 206 (96.2%).

2026-11-26 (pending providers can log in): a new provider was created as
PENDING_VERIFICATION and refused at login and token renewal, with no approval
flow to release them. Per the user, approval comes later and login must not be
blocked; they chose to treat new providers as active meanwhile. Provider signup
now creates the provider ACTIVE with `idProofNeedsReview` true (Profile shows
ID UNDER REVIEW), login and refresh no longer refuse a pending provider, and
migration `20261126120000_activate_pending_providers` makes existing pending
providers active with their ID flagged. The provider signup success text now
says the account is ready; the login screen's pending branch is gone. When the
approval flow is built, decide whether new providers start hidden again.
Checked live through the gateway: a new provider with services in two
categories signed up ACTIVE, logged in at once, shows the ID under review, and
appears in customer search. Tests: API 347 (100% lines), provider 206.

2026-11-26 (login checks the app): the provider Profile showed "Could not load
your profile" and "Could not load your business details", and every provider
route answered 403. The provider app had been logged in with a customer
account: `/auth/provider/login` and `/auth/customer/login` shared one `login`
that never checked the role. `AuthService.login(dto, role)` now refuses an
account of the other kind with the same "invalid credentials" as a wrong
password (per the user: no message naming the account type), so a login never
reveals that a number is registered, or as what; the app shows "The mobile
number, email or password is wrong." under the password. On the provider Profile, Edit profile and Payout & documents
used to do nothing when the details had not loaded; they now say "Your profile
has not loaded yet. Pull down to try again." Checked in the browser: a customer
number in the provider app gets the wrong-password message, and the demo
provider's Home and Profile load fully. Tests: API 349 (100% lines), shared 171,
customer 190, provider 206.

2026-11-26 (Upcoming job): the provider home page heading "Next job" now reads
"Upcoming job", per the user; nothing else on the card changed. Tests: provider
206.

2026-11-27 (provider signup address): opening localhost:8082/#/signup showed a
blank page, because the provider app had no `/signup` route (the Sign up link
pushes the screen directly). `main.dart` now names it, passing the app's
`client`. Opened by address, signup was then the only page, so its back arrow
left a blank screen; `initialRoutes` (the app's `onGenerateInitialRoutes`)
puts login under signup, opens any other known address on its own as before,
and opens login for an unknown one, which `onUnknownRoute` also does for an
unknown pushed name (a release web build used to fail there with a null check).
Checked in the browser: /#/signup shows step 1, its back arrow returns to
login, and /#/no-such-page opens login. The customer app names `/signup` but
has neither guard, so its direct signup address likely has the same blank back
arrow; not checked or changed here. Tests: provider 210 (96.6%).

2026-12-03 (theme switch): both apps can now be switched between light and
dark. Settings (Profile > Settings) opens with an Appearance section: System,
Light and Dark as three chips in the Availability chip style, under a heading
like About's; a Notifications heading now sits above the switches. A choice
applies at once and is saved on the device, not the account, so it holds
before login (shared `ThemeModeSetting` / `appThemeMode`, kept in
flutter_secure_storage under `theme_mode`). Per the user's go-ahead it starts
on Dark, so nothing changes until someone picks another; before this the apps
followed the device setting. Each app's `main` reads the choice before
`runApp` and its MaterialApp listens to it. The light theme already existed
but had no glows; `PageGlow` and `GlowCard` now draw fainter blue ones in
light (`OneHubColors.glowBlue1Light`, `glowLightOnLight`), and the customer
Home's Post requirement button swaps its white circle and dark arrows the
other way round on the light card. Checked in light in the browser: provider
login, signup, Home, Incoming requests, Active jobs, job detail, Profile,
Business details, Payout & documents, Plans, Earnings, Notifications,
Settings; customer signup, Home, My requests, request detail, categories,
services, the request form, search, Settings. Not opened in light: Ratings,
Availability, Certification, Help, Terms, Saved addresses, bids list, rating,
price range, reset password; they use the same theme-aware pieces. Tests: shared 177 (97.5%), customer 191 (98.6%), provider 211 (96.5%).

2026-12-03 (settings row label): the Settings row on Profile read
"Notifications and about" in both apps, which hid the new theme switch. It now
reads "Appearance, notifications and about". The Settings tests in both apps'
profile_screen_test.dart check the new label. Tests: customer 191, provider 211, all passing; analyze clean.

Semantic success/warning/danger colors stay separate from the Material
color slots (there's no built-in success/warning concept). Full-width
48px-tall primary CTAs for outdoor/gloved-hand use are kept from the
original design.

- Mobile: `packages/shared-flutter/lib/src/theme/` (`OneHubColors`, `OneHubTheme`, `OneHubTextStyles`, `OneHubIcons`, `GlowCard`, `PageGlow`, `CurvedNavBar`, `TintedBadge`). Both apps must use `OneHubTheme.light()`/`.dark()` rather than building their own `ThemeData`, `OneHubTextStyles.*` rather than generic `Theme.of(context).textTheme` slots on screens this style guide documents, and `OneHubIcons.*` rather than `Icons.*` or a raw Iconly reference. `PrimaryCta` is a custom gradient rounded-rect (not a themed `FilledButton`) — widget tests that find it by button type need to find it by ancestor/type instead (see `packages/shared-flutter/test/screens/reset_password_screen_test.dart` for the pattern). **Named spacing/radius constants exist specifically so a value can't silently drift out of sync the way it already did once** — two retheme rounds' worth of hardcoded `24`s survived a card-radius change from 24→16→20 in four call sites and two tests before this pass caught it; every remaining radius reference now points at `OneHubTheme.radiusFormCard` etc. instead of a bare number.
- Admin web: `apps/admin-web/src/theme.css` (CSS custom properties, teal palette, unchanged), loaded once in `main.tsx`.
- **Icons**: Iconly, vendored directly rather than via the `iconly` or `flutter_iconly` pub packages — both subclass `IconData`, which became a `final class` in this Flutter version, so neither compiles. `OneHubIcons` defines plain `IconData` constants against `packages/shared-flutter/assets/fonts/IconlyLight.ttf`/`IconlyBold.ttf` (MIT-licensed, see `IconlyFont-LICENSE.txt` next to them), with codepoints read directly out of the `iconly` package's source rather than guessed. If a future Flutter/Dart release fixes the subclassing issue and a maintained package appears, this vendoring could be dropped, but there's no urgency — it works and has no runtime dependency risk.
- **Typography**: originally one font (Plus Jakarta Sans) throughout; switched 2026-09-24 to a two-font system per explicit instruction to match a separate HTML/CSS mockup's fonts exactly — `OneHubTheme.fontFamilyDisplay` (Bricolage Grotesque) for headings (`OneHubTextStyles.pageHeading` and the `TextTheme`'s display/headline slots), `OneHubTheme.fontFamily` (DM Sans, kept this name since most of the codebase already calls it that) for everything else. Both referenced by family name (`TextTheme` per-slot, not `ThemeData.fontFamily`), not through the `google_fonts` package — that package's runtime API fetches fonts over the network with no offline fallback, which broke every test touching this theme and would be a real production risk on a bad connection. Web loads both via one `<link>` in `web/index.html`, requesting only the weights actually used (Bricolage Grotesque 800; DM Sans 400/500/600/700) rather than the mockup's own narrower weight list, which didn't cover this app's full type scale. Mobile falls back to the platform default until the actual `.ttf`s are bundled as assets (not done yet). This also means no Devanagari/regional-script coverage (Noto Sans, used before Plus Jakarta Sans, had it) — a real regression to revisit before any localization work starts, not re-litigated when each reference was adopted since the user handed over an explicit spec each time.

## **Deployment**

Not decided yet. Flag when a target (cloud provider, hosting) is chosen.

## **Quality floor**

Unit test line coverage: 85%, raised from the Engineering 80% default. Enforced
in CI (`.github/workflows/*.yml`) on every PR. Actual coverage is well under
that right now — only a handful of `*.spec.ts`/`*.test.ts` files exist so far;
treat the CI gate as real and write tests to clear it, not as aspirational.

Every commit must touch a test file alongside any source change (enforced by
the local `pre-commit` hook installed from `Engineering/hooks-templates/`) —
it checks for *a* test file in the commit, not that it's the right one or
that coverage moved in the right direction, so review test quality yourself.

Mobile status as of 2026-10-07: customer-app line coverage is about 99% (97
tests), provider-app about 94% (43), and `flutter analyze` exits 0 in both
apps and the shared package. `flutter analyze` fails the whole run on
*info*-level lints, not just errors, and Mobile CI runs it before the
tests, so a single missing-braces lint (`curly_braces_in_flow_control_structures`)
was enough to turn the job red before coverage was even measured. Keep
analyze at zero issues, not just zero errors. Customer screens read the
global `api` from `lib/core/api.dart`, which has a `@visibleForTesting`
setter; `test/support/fake_api.dart` installs a fake HTTP backend through it
(routes keyed `'METHOD /path'`, requests recorded in `calls` and `bodies`).
Provider screens take an optional `ApiClient` instead. The mobile `build`
job (`flutter build apk --debug`) had nothing to build until 2026-10-12: both
apps only had a `web/` platform folder, so it could not have passed. Each app
now has an `android/` project (`com.codelynks.onehub_customer` and
`com.codelynks.onehub_provider`, generated with `flutter create
--platforms=android`; iOS is not set up). There is no Android SDK on the dev
machine, so the build is still unrun locally; the first CI run after pushing
is the real check. Changing an application ID after a store release is not
possible, so treat those two as fixed.

## **Constraints**

- No AI attribution in commits, comments, or file headers (Engineering default).
- No reference to Claude/Anthropic anywhere in source code or commit messages — enforced by the local `pre-commit`/`commit-msg` hooks, not just a convention.
- Client data (customer/provider PII, ID proof uploads, bank/UPI details) stays out of logs and URLs.

## **Open items**

Carried over from the requirements doc, section 9:
- Settled 2026-11-25: a price comes before the contact unlock; bids are sealed (a provider sees only their own); a request expires 3 days after posting (or the day after a later preferred date). See the 2026-11-25 (addresses and bid rules) entry.
- Provider verification workflow: manual admin review vs. automated document checks (current scaffold assumes manual — status starts `PENDING_VERIFICATION` and there's no approval endpoint yet).
- Certification thresholds (`CERTIFICATION_MIN_SERVICES`, `CERTIFICATION_MIN_RATING` in `ratings.service.ts`) are placeholders pending a business decision.

## **Known gaps at kickoff**

- No git remote created yet (Bitbucket `codelynks1` or GitHub `OrgMelethil` — not decided; project currently lives only at `Engineering/Projects/OneHub`, outside the `Personal/`/`Codelynks/` split).
- No commons libraries installed — `jm-ts-commons` / `jm-flutter-commons` aren't checked out locally. Revisit once they're available; several hand-rolled pieces here (JWT guard, OTP service, API client) are candidates to replace.
- No Node.js or Postgres on the dev machine this was scaffolded on — the backend and admin-web have still never been installed, built, or run. Flutter *is* now installed (shallow clone of `flutter/flutter` stable, not via an official package manager — none exists for this OS) and the mobile apps have been built, tested, and manually verified running (`flutter run -d web-server`) as of 2026-09-23.
- Local git hooks and CI were copied from `Engineering/hooks-templates/` and `Engineering/ci-templates/`, which were created as part of this project's kickoff (they didn't exist before). Review them once a second project needs them.
