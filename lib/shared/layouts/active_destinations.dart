import 'package:flutter/material.dart';

import '../../core/router/app_router.dart';
import '../../features/jsplugin/data/jsplugin_api.dart';
import '../../features/jsplugin/presentation/widgets/plugin_icon.dart';
import '../../features/settings/data/settings_api.dart';
import '../../l10n/app_localizations.dart';
import 'adaptive_scaffold.dart';

class ActiveDestinations {
  final List<NavDestination> destinations;
  final Map<String, int> routeToIndex;
  final List<String> indexToRoute;

  ActiveDestinations._({
    required this.destinations,
    required this.routeToIndex,
    required this.indexToRoute,
  });

  factory ActiveDestinations.compute(
    TabConfig config,
    List<JSPlugin> plugins,
    AppLocalizations l10n,
  ) {
    final destinations = <NavDestination>[];
    final indexToRoute = <String>[];
    final navigation = <String, ({NavDestination tile, String route})>{};

    if (config.showHome) {
      navigation[TabConfig.homeKey] = (
        tile: NavDestination(
          label: l10n.navHome,
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
        ),
        route: AppRoutes.home,
      );
    }

    if (config.showLibrary) {
      navigation[TabConfig.libraryKey] = (
        tile: NavDestination(
          label: l10n.navLibrary,
          icon: const Icon(Icons.library_music_outlined),
          selectedIcon: const Icon(Icons.library_music),
        ),
        route: AppRoutes.library,
      );
    }

    // 歌单已并入曲库（作为「全部歌单 / 普通歌单 / 电台歌单」视图），
    // 不再作为独立底部 tab。config.showPlaylists 保留以兼容旧配置但不再生成 tab。

    for (final pt in config.pluginTabs) {
      final plugin =
          plugins
              .where(
                (p) =>
                    p.entryPath == pt.entryPath &&
                    p.isActive &&
                    p.entryPath != null &&
                    p.entryPath!.isNotEmpty,
              )
              .firstOrNull;
      if (plugin != null) {
        navigation[TabConfig.pluginKey(pt.entryPath)] = (
          tile: NavDestination(
            label: plugin.displayName,
            icon: PluginNavIcon(
              iconUrl: plugin.iconUrl,
              fallbackIcon: const Icon(Icons.extension_outlined),
            ),
            selectedIcon: PluginNavIcon(
              iconUrl: plugin.iconUrl,
              fallbackIcon: const Icon(Icons.extension),
            ),
          ),
          route: '/plugin-tab/${pt.entryPath}',
        );
      }
    }

    for (final key in config.orderedNavigationKeys) {
      final entry = navigation[key];
      if (entry == null) continue;
      destinations.add(entry.tile);
      indexToRoute.add(entry.route);
    }

    destinations.add(
      NavDestination(
        label: l10n.navSettings,
        icon: const Icon(Icons.settings_outlined),
        selectedIcon: const Icon(Icons.settings),
      ),
    );
    indexToRoute.add(AppRoutes.settings);

    final routeToIndex = <String, int>{};
    for (var i = 0; i < indexToRoute.length; i++) {
      routeToIndex[indexToRoute[i]] = i;
    }

    return ActiveDestinations._(
      destinations: destinations,
      routeToIndex: routeToIndex,
      indexToRoute: indexToRoute,
    );
  }
}
