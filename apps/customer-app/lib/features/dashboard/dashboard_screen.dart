import 'package:flutter/material.dart';
import 'package:onehub_shared/onehub_shared.dart';
import '../../core/api.dart';
import '../addresses/addresses_screen.dart';
import '../categories/category_grid_screen.dart';
import '../categories/sub_service_list_screen.dart';
import '../home/home_shell.dart';
import '../profile/profile_state.dart';
import '../providers/nearby_providers_screen.dart';
import '../requirements/my_requests_screen.dart';
import '../search/search_screen.dart';

// docx 4.1 — Customer Dashboard (Home Screen). Structure follows an
// explicit HTML/CSS reference the user supplied ("OneHub home screen.html"),
// matched for layout/alignment only, plus a second, pixel-exact screenshot
// round for the header/search/hero/Services section specifically. Colors,
// fonts, and icons stay the current OneHub design system
// (OneHubColors/OneHubTheme/OneHubIcons) per explicit instruction. The
// Services grid shows real categories and provider counts from
// GET /categories; "See all" opens the full CategoryGridScreen. Active
// Requests stays wired to the real
// /requirements/mine endpoint (unaffected by that screenshot, which didn't
// show this section). Nearby providers is one card that, like See all, opens
// the Nearby providers list (nearby_providers_screen.dart).
//
// The bottom bar lives in HomeShell, which shows this screen as its Home tab
// and passes [onOpenTab] so the shortcuts to My requests and categories
// switch tabs. Without it (e.g. in a test), they push the screen instead.
class DashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onOpenTab;

  /// Asks where the customer is; tests pass one to skip the sheet and GPS.
  final LocationPicker? pickLocation;
  const DashboardScreen({super.key, this.onOpenTab, this.pickLocation});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Requirement> _requirements = [];
  bool _loading = true;
  List<ServiceCategory> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
    _loadCategories();
    // The greeting uses the name; if this fails it just leaves the name out.
    loadCustomerProfile().catchError((_) {});
  }

  Future<void> _load() async {
    try {
      final json = await api.get('/requirements/mine') as List;
      if (!mounted) return;
      setState(() {
        _requirements = json
            .map((r) => Requirement.fromJson(r as Map<String, dynamic>))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  // The Expert services grid; on failure it keeps what it had (or nothing).
  Future<void> _loadCategories() async {
    try {
      final json = await api.get('/categories') as List;
      if (!mounted) return;
      setState(() => _categories = json
          .map((c) => ServiceCategory.fromJson(c as Map<String, dynamic>))
          .toList());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // The requests list is loaded once, so anything done on a pushed screen
    // (posting, confirming, rating) would leave this page stale. Reload when
    // the user comes back.
    Future<void> openThenRefresh(Widget screen) async {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => screen));
      if (mounted) _load();
    }

    final openTab = widget.onOpenTab;
    void openCategories() => openTab != null
        ? openTab(HomeTab.category)
        : openThenRefresh(const CategoryGridScreen());
    void openMyRequests() => openTab != null
        ? openTab(HomeTab.requests)
        : openThenRefresh(const MyRequestsScreen());
    void openNearbyProviders() =>
        openThenRefresh(const NearbyProvidersScreen());

    return Scaffold(
      body: PageGlow(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () => Future.wait([_load(), _loadCategories()]),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  OneHubTheme.pageMargin, 20, OneHubTheme.pageMargin, 100),
              children: [
                _TopRow(pickLocation: widget.pickLocation),
                const SizedBox(height: 20),
                _Headline(),
                const SizedBox(height: OneHubTheme.sectionGap),
                _SearchBar(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const SearchScreen()))),
                const SizedBox(height: OneHubTheme.sectionGap),
                _HeroCard(onTap: openCategories),
                const SizedBox(height: 26),
                _SectionHeader(
                    title: 'Expert services',
                    actionLabel: 'See all',
                    onAction: openCategories),
                const SizedBox(height: 12),
                _ServicesGrid(
                    categories: _categories,
                    onTap: (category) => openThenRefresh(
                        SubServiceListScreen(category: category))),
                const SizedBox(height: 26),
                _SectionHeader(
                    title: 'Active requests',
                    actionLabel: 'View all',
                    onAction: openMyRequests),
                const SizedBox(height: 12),
                if (!_loading)
                  _ActiveRequestsSection(
                      requirements: _requirements,
                      onOpen: (r) async {
                        await openRequestDetail(context, r);
                        if (mounted) _load();
                      }),
                const SizedBox(height: 26),
                _SectionHeader(
                    title: 'Nearby providers',
                    actionLabel: 'See all',
                    onAction: openNearbyProviders),
                const SizedBox(height: 12),
                _NearbyProvidersCard(onTap: openNearbyProviders),
                const SizedBox(height: 22),
                const _PromoBanner(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- Header row: location chip + notification bell -------------------------

// The chip shows the area of the address Home is set to (customerLocation,
// from GET /users/me), or "Set your location". Tapping it lists the saved
// addresses and Add new address; the chosen one is saved as the account's
// location, which the request form and search measure providers from.
class _TopRow extends StatefulWidget {
  final LocationPicker? pickLocation;
  const _TopRow({this.pickLocation});

  @override
  State<_TopRow> createState() => _TopRowState();
}

class _TopRowState extends State<_TopRow> {
  bool _saving = false;

  Future<void> _pickLocation() async {
    final pick = widget.pickLocation ??
        (BuildContext context, SavedLocation? current) =>
            chooseHomeAddress(context, current);
    final picked = await pick(context, customerLocation.value);
    if (picked == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await saveCustomerLocation(picked);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Could not save your location. ${userMessage(e)}')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;
    final textMuted =
        dark ? OneHubColors.textMutedDark : OneHubColors.textMutedLight;
    final cardFill =
        dark ? OneHubColors.cardFillDark : OneHubColors.cardFillLight;
    final cardBorder =
        dark ? OneHubColors.cardBorderDark : OneHubColors.cardBorderLight;

    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(OneHubTheme.radiusPillBadge),
          onTap: _saving ? null : _pickLocation,
          child: Container(
            key: const Key('location-chip'),
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
            decoration: BoxDecoration(
              color: cardFill,
              borderRadius: BorderRadius.circular(OneHubTheme.radiusPillBadge),
              border: Border.all(color: cardBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(OneHubIcons.location,
                    size: 16, color: OneHubColors.primary),
                const SizedBox(width: 6),
                ValueListenableBuilder<SavedLocation?>(
                  valueListenable: customerLocation,
                  builder: (_, location, __) => Text(
                      location?.city ?? 'Set your location',
                      style: OneHubTextStyles.linkText(textPrimary)),
                ),
                const SizedBox(width: 2),
                Icon(OneHubIcons.chevronDown, size: 14, color: textMuted),
              ],
            ),
          ),
        ),
        const Spacer(),
        NotificationBell(api: api, onOpenRequest: openRequestById),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;
    // The first name from GET /users/me; left out until it loads.
    return ValueListenableBuilder<ProfileDetails?>(
      valueListenable: customerProfile,
      builder: (context, profile, _) {
        final first = profile?.name.trim().split(RegExp(r'\s+')).first ?? '';
        return Text(
            first.isEmpty
                ? 'What needs fixing today?'
                : 'What needs fixing today, $first?',
            style: OneHubTextStyles.pageHeading(textPrimary)
                .copyWith(fontSize: 28));
      },
    );
  }
}

// --- Search bar with a trailing filter button -------------------------------

class _SearchBar extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchBar({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textMuted =
        dark ? OneHubColors.textMutedDark : OneHubColors.textMutedLight;
    final inputFill =
        dark ? OneHubColors.inputFillDark : OneHubColors.inputFillLight;
    final inputBorder =
        dark ? OneHubColors.inputBorderDark : OneHubColors.inputBorderLight;

    final filterFill =
        dark ? OneHubColors.cardFillDark : OneHubColors.cardFillLight;
    final filterBorder =
        dark ? OneHubColors.cardBorderDark : OneHubColors.cardBorderLight;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: inputFill,
        borderRadius: BorderRadius.circular(OneHubTheme.radiusFormCard),
        border: Border.all(color: inputBorder),
      ),
      child: Row(
        children: [
          Icon(OneHubIcons.search, color: textMuted, size: 20),
          const SizedBox(width: OneHubTheme.gapIconLabel + 4),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Text('Search electrician, plumber...',
                  style: OneHubTextStyles.bodyText(textMuted)),
            ),
          ),
          IconButton(
            onPressed: onTap,
            style: IconButton.styleFrom(
              backgroundColor: filterFill,
              foregroundColor: textPrimary,
              side: BorderSide(color: filterBorder),
              shape: const CircleBorder(),
            ),
            icon: const Icon(OneHubIcons.filter, size: 18),
          ),
        ],
      ),
    );
  }
}

// --- Hero CTA card -----------------------------------------------------------

class _HeroCard extends StatelessWidget {
  final VoidCallback onTap;
  const _HeroCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;
    final textSecondary =
        dark ? OneHubColors.textSecondaryDark : OneHubColors.textSecondaryLight;
    // Lighter than the card behind it (per the reference) rather than the
    // solid, darker navBarFillDark/Light tone used elsewhere.
    final arrow = dark ? OneHubColors.surfaceDark : Colors.white;
    final ctaFill = dark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.06);
    final ctaBorder =
        dark ? OneHubColors.cardBorderDark : OneHubColors.cardBorderLight;

    return GlowCard(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: OneHubColors.warning.withValues(alpha: 0.14),
                borderRadius:
                    BorderRadius.circular(OneHubTheme.radiusPillBadge),
                border: Border.all(
                    color: OneHubColors.warning.withValues(alpha: 0.22)),
              ),
              child: Text(
                'FREE TO POST',
                style: OneHubTextStyles.badgeLabel(OneHubColors.warning)
                    .copyWith(letterSpacing: 0, fontSize: 12),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              "Tell us what's broken",
              style: OneHubTextStyles.pageHeading(textPrimary)
                  .copyWith(fontSize: 22),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 230,
              child: Text(
                'Describe the job once and nearby pros send you bids.',
                style: OneHubTextStyles.bodyText(textSecondary),
              ),
            ),
            const SizedBox(height: 18),
            InkWell(
              borderRadius: BorderRadius.circular(OneHubTheme.radiusPillBadge),
              onTap: onTap,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(
                  color: ctaFill,
                  borderRadius:
                      BorderRadius.circular(OneHubTheme.radiusPillBadge),
                  border: Border.all(color: ctaBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      // White on the dark card, near-black on the light
                      // one, with the arrows the other way round.
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              dark ? Colors.white : OneHubColors.surfaceDark),
                      // A slide-button affordance ("»") — Iconly has no
                      // double-chevron glyph, so this is two overlapped
                      // chevronRight icons in a Stack (not Row +
                      // Transform.translate: the translated icon keeps its
                      // original layout width, so the Row's bounding box was
                      // wider than what actually got painted, throwing off
                      // Center's alignment).
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 14,
                          child: Stack(
                            children: [
                              Positioned(
                                left: 0,
                                child: Icon(OneHubIcons.chevronRight,
                                    size: 14, color: arrow),
                              ),
                              Positioned(
                                left: 6,
                                child: Icon(OneHubIcons.chevronRight,
                                    size: 14, color: arrow),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text('Post requirement',
                            style: OneHubTextStyles.buttonLabel(textPrimary)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Shared "section header + action link" row -------------------------------

class _SectionHeader extends StatelessWidget {
  final String title;
  final String actionLabel;
  final VoidCallback onAction;
  const _SectionHeader(
      {required this.title, required this.actionLabel, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: OneHubTextStyles.pageHeading(textPrimary)
                .copyWith(fontSize: 18)),
        GestureDetector(
          onTap: onAction,
          child: Text(actionLabel,
              style: OneHubTextStyles.linkText(OneHubColors.primary)),
        ),
      ],
    );
  }
}

// --- Services quick-access grid -----------------------------------------------
//
// The categories with the most providers, up to four, from GET /categories
// (each carries `providerCount`). A category without an iconUrl gets a
// matching icon by name, or the generic category icon. Tapping one opens its
// services; nothing shows if the list cannot load.

const _categoryTintPalette = [
  OneHubColors.primary,
  OneHubColors.accentPurple,
  OneHubColors.success,
  OneHubColors.warning,
  OneHubColors.danger,
];

const _iconsByName = {
  'electrician': OneHubIcons.danger,
  'plumber': OneHubIcons.category,
  'painter': OneHubIcons.edit,
  'carpenter': OneHubIcons.work,
};

/// The four categories with the most providers, ties by name.
List<ServiceCategory> topCategories(List<ServiceCategory> all) {
  final sorted = [...all]..sort((a, b) {
      final byCount = b.providerCount.compareTo(a.providerCount);
      return byCount != 0 ? byCount : a.name.compareTo(b.name);
    });
  return sorted.take(4).toList();
}

/// "No pros yet", "1 pro", "12 pros".
String proCountLabel(int count) => switch (count) {
      0 => 'No pros yet',
      1 => '1 pro',
      _ => '$count pros',
    };

class _ServicesGrid extends StatelessWidget {
  final List<ServiceCategory> categories;
  final ValueChanged<ServiceCategory> onTap;
  const _ServicesGrid({required this.categories, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final shown = topCategories(categories);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 130,
      ),
      itemCount: shown.length,
      itemBuilder: (context, index) => _ServiceCard(
          category: shown[index], onTap: () => onTap(shown[index])),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final ServiceCategory category;
  final VoidCallback onTap;
  const _ServiceCard({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;
    final textMuted =
        dark ? OneHubColors.textMutedDark : OneHubColors.textMutedLight;
    final iconFill =
        dark ? OneHubColors.cardFillDark : OneHubColors.cardFillLight;
    final iconBorder =
        dark ? OneHubColors.cardBorderDark : OneHubColors.cardBorderLight;
    final iconUrl = category.iconUrl;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(OneHubTheme.radiusFormCard),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconFill,
                    border: Border.all(color: iconBorder),
                    image: iconUrl == null
                        ? null
                        : DecorationImage(
                            image: NetworkImage(iconUrl),
                            fit: BoxFit.cover,
                            onError: (_, __) {})),
                child: iconUrl == null
                    ? Icon(
                        _iconsByName[category.name.toLowerCase()] ??
                            OneHubIcons.category,
                        color: textPrimary,
                        size: 18)
                    : null,
              ),
              const SizedBox(height: 12),
              Text(category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OneHubTextStyles.bodyText(textPrimary)
                      .copyWith(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text(proCountLabel(category.providerCount),
                  style: OneHubTextStyles.fieldLabel(textMuted)
                      .copyWith(letterSpacing: 0, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Active requests: status stepper cards ------------------------------------

class _ActiveRequestsSection extends StatelessWidget {
  final List<Requirement> requirements;

  /// Opens that request's detail.
  final ValueChanged<Requirement> onOpen;
  const _ActiveRequestsSection(
      {required this.requirements, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textMuted =
        dark ? OneHubColors.textMutedDark : OneHubColors.textMutedLight;

    final active = requirements
        .where((r) => r.status != RequestStatus.completed)
        .take(2)
        .toList();
    if (active.isEmpty) {
      return Text("You don't have any active requests.",
          style: OneHubTextStyles.bodyText(textMuted));
    }
    return Column(children: [
      for (var i = 0; i < active.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _ActiveRequestCard(
            requirement: active[i], onTap: () => onOpen(active[i])),
      ],
    ]);
  }
}

class _ActiveRequestCard extends StatelessWidget {
  final Requirement requirement;
  final VoidCallback onTap;
  const _ActiveRequestCard({required this.requirement, required this.onTap});

  // No Accepted step: providers accept by sending a price. An old ACCEPTED
  // request is still waiting for prices, so it sits at Sent.
  static const _steps = ['Sent', 'Bids', 'Confirmed'];

  int? _stepIndex(RequestStatus status) => switch (status) {
        RequestStatus.sent || RequestStatus.accepted => 0,
        RequestStatus.bidReceived => 1,
        RequestStatus.confirmed => 2,
        _ => null, // terminal/negative statuses don't map onto this stepper
      };

  String _tagLabel(RequestStatus status) => switch (status) {
        RequestStatus.sent => 'Sent',
        RequestStatus.accepted => 'Sent',
        RequestStatus.bidReceived => requirement.bids.length == 1
            ? '1 bid'
            : '${requirement.bids.length} bids',
        RequestStatus.confirmed => 'Confirmed',
        RequestStatus.rejected => 'Rejected',
        RequestStatus.cancelled => 'Cancelled',
        RequestStatus.expired => 'Expired',
        RequestStatus.completed => 'Completed',
      };

  Color _tagColor(BuildContext context, RequestStatus status) =>
      switch (status) {
        RequestStatus.confirmed ||
        RequestStatus.completed =>
          context.statusSuccess,
        RequestStatus.bidReceived => context.statusWarning,
        RequestStatus.rejected ||
        RequestStatus.cancelled ||
        RequestStatus.expired =>
          context.statusDanger,
        _ => OneHubColors.primary,
      };

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;
    final textSecondary =
        dark ? OneHubColors.textSecondaryDark : OneHubColors.textSecondaryLight;
    final textMuted =
        dark ? OneHubColors.textMutedDark : OneHubColors.textMutedLight;
    final lineColor =
        dark ? OneHubColors.cardBorderDark : OneHubColors.cardBorderLight;
    final tagColor = _tagColor(context, requirement.status);
    final step = _stepIndex(requirement.status);

    return GlowCard(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(OneHubTheme.radiusFormCard),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      requirement.heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OneHubTextStyles.bodyText(textPrimary)
                          .copyWith(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: tagColor.withValues(alpha: 0.16),
                        borderRadius:
                            BorderRadius.circular(OneHubTheme.radiusPillBadge)),
                    child: Text(
                      _tagLabel(requirement.status),
                      style: OneHubTextStyles.badgeLabel(tagColor)
                          .copyWith(letterSpacing: 0),
                    ),
                  ),
                ],
              ),
              if (requirement.title.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  requirement.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OneHubTextStyles.bodyText(textSecondary)
                      .copyWith(fontSize: 13),
                ),
              ],
              if (step != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (var i = 0; i < _steps.length; i++)
                      Expanded(
                        child: Container(
                          height: 5,
                          margin: EdgeInsets.only(
                              right: i == _steps.length - 1 ? 0 : 5),
                          decoration: BoxDecoration(
                            color: i <= step ? OneHubColors.primary : lineColor,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final label in _steps)
                      Expanded(
                          child: Text(label,
                              style: OneHubTextStyles.fieldLabel(textMuted)
                                  .copyWith(letterSpacing: 0, fontSize: 10))),
                  ],
                ),
              ],
              if (requirement.status == RequestStatus.bidReceived &&
                  requirement.bids.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: lineColor))),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 20.0 +
                            (requirement.bids.length.clamp(0, 3) - 1) * 14,
                        height: 26,
                        child: Stack(
                          children: [
                            for (var i = 0;
                                i < requirement.bids.length.clamp(0, 3);
                                i++)
                              Positioned(
                                left: i * 14.0,
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _categoryTintPalette[
                                        i % _categoryTintPalette.length],
                                    border: Border.all(
                                      color: dark
                                          ? OneHubColors.cardFillDark
                                          : OneHubColors.cardFillLight,
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(OneHubIcons.user,
                                      size: 12, color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: OneHubTextStyles.fieldLabel(textMuted)
                                .copyWith(letterSpacing: 0, fontSize: 12),
                            children: [
                              const TextSpan(text: 'Lowest bid '),
                              TextSpan(
                                text:
                                    '₹${_lowestBid(requirement).toStringAsFixed(0)}',
                                style: OneHubTextStyles.fieldLabel(textPrimary)
                                    .copyWith(
                                        letterSpacing: 0,
                                        fontWeight: FontWeight.w700),
                              ),
                              const TextSpan(text: ' · Compare and pick'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  double _lowestBid(Requirement r) {
    var lowest = double.infinity;
    for (final bid in r.bids) {
      final min = bid.refinedMinPrice ?? bid.initialMinPrice;
      if (min < lowest) lowest = min;
    }
    return lowest == double.infinity ? 0 : lowest;
  }
}

// --- Nearby providers: one card into the list ------------------------------

// The subtitle names the area of the address Home is set to, and follows the
// location chip.
class _NearbyProvidersCard extends StatelessWidget {
  final VoidCallback onTap;
  const _NearbyProvidersCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;
    final textMuted =
        dark ? OneHubColors.textMutedDark : OneHubColors.textMutedLight;

    return Card(
      child: InkWell(
        key: const Key('nearby-providers-card'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(OneHubTheme.radiusFormCard),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: OneHubColors.primary.withValues(alpha: 0.14)),
                child: const Icon(OneHubIcons.work,
                    color: OneHubColors.primary, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Find providers near you',
                        style: OneHubTextStyles.bodyText(textPrimary)
                            .copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    ValueListenableBuilder<SavedLocation?>(
                      valueListenable: customerLocation,
                      builder: (_, near, __) => Text(
                          near == null
                              ? 'Rated providers for every service'
                              : 'Rated providers around ${near.city}',
                          style: OneHubTextStyles.fieldLabel(textMuted)
                              .copyWith(letterSpacing: 0)),
                    ),
                  ],
                ),
              ),
              Icon(OneHubIcons.chevronRight, color: textMuted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Promo banner --------------------------------------------------------------

class _PromoBanner extends StatelessWidget {
  const _PromoBanner();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        dark ? OneHubColors.textPrimaryDark : OneHubColors.textPrimaryLight;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: OneHubColors.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('₹100 off your first job',
                    style: OneHubTextStyles.pageHeading(textPrimary)
                        .copyWith(fontSize: 17)),
                const SizedBox(height: 2),
                Text('Applies to any service',
                    style: OneHubTextStyles.fieldLabel(textPrimary)
                        .copyWith(letterSpacing: 0)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              border: Border.all(color: OneHubColors.primary),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('ONEHUB100',
                style: OneHubTextStyles.badgeLabel(OneHubColors.primary)
                    .copyWith(letterSpacing: 0)),
          ),
        ],
      ),
    );
  }
}
