import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_controller.dart';
import '../../builds_mock/builds_mock_derived_name.dart';
import '../../builds_mock/builds_mock_models.dart';
import '../theme/new_ui_tokens.dart';
import 'new_ui_build_card.dart';
import 'new_ui_builds_filters.dart';
import 'new_ui_subclass_chip.dart';

const List<String> kNewUiSubclassFilterOrder = [
  'Solar',
  'Arc',
  'Void',
  'Stasis',
  'Strand',
  'Prismatic',
];

/// New-UI builds library rail: dense search, subclass chips, filters, sidebar.
class NewUiBuildsRail extends StatelessWidget {
  const NewUiBuildsRail({
    super.key,
    required this.controller,
    required this.searchController,
    required this.sidebarItems,
  });

  final BuildsMockController controller;
  final TextEditingController searchController;
  final List<NewUiSidebarBuildItem> sidebarItems;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final visible = controller.visibleBuildCount;
    final total = controller.totalBuildCount;
    return Column(
      key: const Key('new_ui_builds_rail'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            NewUiTokens.spaceMd,
            NewUiTokens.spaceMd,
            NewUiTokens.spaceMd,
            NewUiTokens.spaceXs,
          ),
          child: Row(
            children: [
              Text(
                'BUILDS',
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 10,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                // Class label (e.g. Warlock) is not on BuildsMockController —
                // mockup shows it; we omit rather than invent.
                '$visible of $total',
                key: const Key('new_ui_builds_count'),
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 10.5,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: NewUiTokens.spaceMd),
          child: SizedBox(
            height: 32,
            child: TextField(
              key: const Key('builds_mock_search'),
              controller: searchController,
              style: TextStyle(color: tokens.foreground, fontSize: 12),
              decoration: InputDecoration(
                hintText: 'Search name, exotic, set, creator.',
                hintStyle: TextStyle(color: tokens.muted, fontSize: 11),
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 16, color: tokens.muted),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
                filled: true,
                fillColor: tokens.panelRaised,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: NewUiTokens.spaceSm,
                  vertical: NewUiTokens.spaceXs,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: tokens.hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: tokens.hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: tokens.signal),
                ),
              ),
              onChanged: controller.setQuery,
            ),
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceSm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: NewUiTokens.spaceMd),
          child: GridView.count(
            key: const Key('new_ui_subclass_filter_row'),
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: NewUiTokens.spaceXs,
            crossAxisSpacing: NewUiTokens.spaceXs,
            childAspectRatio: 3.4,
            children: [
              for (final label in kNewUiSubclassFilterOrder)
                NewUiSubclassFilterChip(
                  label: label,
                  selected: controller.filterSubclass == label,
                  onPressed: () {
                    if (controller.filterSubclass == label) {
                      controller.setFilterSubclass(null);
                    } else {
                      controller.setFilterSubclass(label);
                    }
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceSm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: NewUiTokens.spaceMd),
          child: Column(
            children: [
              newUiFilterRow(
                left: newUiStringFilterDropdown(
                  key: const Key('builds_mock_filter_exotic_armor'),
                  label: 'Exotic armor',
                  value: controller.filterExoticArmor,
                  options: controller.exoticArmorOptions,
                  onChanged: controller.setFilterExoticArmor,
                  tokens: tokens,
                ),
                right: newUiStringFilterDropdown(
                  key: const Key('builds_mock_filter_exotic_weapon'),
                  label: 'Exotic weapon',
                  value: controller.filterExoticWeapon,
                  options: controller.exoticWeaponOptions,
                  onChanged: controller.setFilterExoticWeapon,
                  tokens: tokens,
                ),
              ),
              const SizedBox(height: NewUiTokens.spaceXs),
              newUiFilterRow(
                left: newUiSetFilterDropdown(
                  controller: controller,
                  tokens: tokens,
                ),
                right: newUiReadinessFilterDropdown(
                  controller: controller,
                  tokens: tokens,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceSm),
        Expanded(child: _sidebarList(tokens)),
      ],
    );
  }

  Widget _sidebarList(NewUiTokens tokens) {
    return ListView.builder(
      key: const Key('builds_mock_sidebar_list'),
      padding: EdgeInsets.zero,
      itemExtent: NewUiTokens.sidebarRowHeight,
      itemCount: sidebarItems.length,
      itemBuilder: (context, i) {
        final item = sidebarItems[i];
        final selected = item.selected;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('builds_mock_sidebar_${item.buildId}'),
            onTap: item.onSelect,
            child: Container(
              height: NewUiTokens.sidebarRowHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: NewUiTokens.spaceSm,
              ),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: selected ? tokens.signal : Colors.transparent,
                    width: 2,
                  ),
                  bottom: BorderSide(color: tokens.hairline),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(right: NewUiTokens.spaceXs),
                    color: item.elementVisual?.color ?? tokens.hairlineStrong,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.foreground,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                          ),
                        ),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 10,
                            fontFamily: 'monospace',
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class NewUiSidebarBuildItem {
  const NewUiSidebarBuildItem({
    required this.buildId,
    required this.title,
    required this.subtitle,
    required this.subclass,
    required this.selected,
    required this.onSelect,
    this.elementVisual,
  });

  final String buildId;
  final String title;
  final String subtitle;
  final String subclass;
  final bool selected;
  final VoidCallback onSelect;
  final DestinyOfficialVisual? elementVisual;
}

NewUiSidebarBuildItem newUiSidebarItemFor({
  required MockBuild build,
  required BuildsMockDerivedName derived,
  required bool selected,
  required VoidCallback onSelect,
}) {
  return NewUiSidebarBuildItem(
    buildId: build.id,
    title: newUiBuildCardTitle(build, derived),
    subtitle: derived.sourceName,
    subclass: build.subclass,
    selected: selected,
    onSelect: onSelect,
    elementVisual: officialElementVisual(build.subclass),
  );
}
