import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/responsive_snackbar.dart';
import '../../../settings/data/settings_api.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../data/jsplugin_api.dart';
import '../providers/jsplugin_provider.dart';
import 'plugin_icon.dart';

Future<void> _saveNavigationConfig(
  BuildContext context,
  WidgetRef ref,
  TabConfig config,
) async {
  try {
    await ref.read(tabConfigProvider.notifier).updateConfig(config);
  } catch (e) {
    if (!context.mounted) return;
    ResponsiveSnackBar.showError(
      context,
      message: AppLocalizations.of(context).settingsSaveFailed(e.toString()),
    );
  }
}

/// 导航偏好独立于插件运行状态；停用时保留选择，启用后恢复。
class _PluginNavigationToggle extends ConsumerWidget {
  final JSPlugin plugin;
  final bool busy;

  const _PluginNavigationToggle({required this.plugin, this.busy = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = plugin.entryPath;
    if (path == null || path.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final configAsync = ref.watch(tabConfigProvider);
    final pluginsAsync = ref.watch(jsPluginsProvider);
    final config = configAsync.value;
    final visible = config?.pluginTabs.any((e) => e.entryPath == path) ?? false;
    final atLimit =
        config != null &&
        config.visibleTabCount(pluginsAsync.value ?? []) >=
            config.maxVisibleTabs;
    final ready =
        !busy &&
        !ref.watch(tabConfigSavingProvider) &&
        plugin.isActive &&
        configAsync.hasValue &&
        !configAsync.hasError &&
        !configAsync.isLoading &&
        pluginsAsync.hasValue &&
        !pluginsAsync.hasError &&
        !pluginsAsync.isLoading;

    return SwitchListTile(
      key: ValueKey('plugin-navigation-${plugin.id}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(plugin.displayName),
      secondary: PluginNavIcon(
        iconUrl: plugin.iconUrl,
        size: 24,
        fallbackIcon: const Icon(Icons.extension_outlined),
      ),
      subtitle: Text(
        !plugin.isActive
            ? l10n.jspluginNavigationDisabledHint
            : atLimit && !visible
            ? l10n.settingsMaxTabsLimit(config.maxVisibleTabs)
            : l10n.jspluginShowInNavigationHint,
      ),
      value: visible,
      onChanged:
          !ready || (atLimit && !visible)
              ? null
              : (value) {
                // 只修改当前插件，保留其他插件（含停用插件）的选择与排序。
                final tabs = List<PluginTabEntry>.from(config!.pluginTabs);
                if (value) {
                  tabs.add(
                    PluginTabEntry(
                      pluginId: plugin.id,
                      entryPath: path,
                      name: plugin.displayName,
                    ),
                  );
                } else {
                  tabs.removeWhere((e) => e.entryPath == path);
                }
                _saveNavigationConfig(
                  context,
                  ref,
                  config.copyWith(pluginTabs: tabs),
                );
              },
    );
  }
}

class NavigationSummary extends ConsumerWidget {
  const NavigationSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configAsync = ref.watch(tabConfigProvider);
    final pluginsAsync = ref.watch(jsPluginsProvider);
    if (!configAsync.hasValue ||
        configAsync.hasError ||
        !pluginsAsync.hasValue ||
        pluginsAsync.hasError) {
      return const SizedBox.shrink();
    }
    final config = configAsync.requireValue;
    final count = config.visibleTabCount(pluginsAsync.requireValue);
    final max = config.maxVisibleTabs;
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: const ValueKey('navigation-summary'),
      padding: const EdgeInsets.all(16),
      child: Text(
        '${l10n.settingsTabsEnabledCount(count)}\n${l10n.settingsTabsCollapseHint}'
        '${count >= max ? '\n${l10n.settingsMaxTabsLimit(max)}' : ''}',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class NavigationOrder extends ConsumerWidget {
  const NavigationOrder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final configAsync = ref.watch(tabConfigProvider);
    final pluginsAsync = ref.watch(jsPluginsProvider);
    final config = configAsync.value;
    final plugins = pluginsAsync.value ?? <JSPlugin>[];
    final byKey = {
      for (final plugin in plugins)
        if (plugin.entryPath case final path? when path.isNotEmpty)
          TabConfig.pluginKey(path): plugin,
    };
    final keys = config?.orderedNavigationKeys ?? const <String>[];
    final configured = keys.toSet();
    final sortable = [
      for (final key in keys)
        if (key == TabConfig.homeKey ||
            key == TabConfig.libraryKey ||
            byKey[key]?.isActive == true)
          key,
    ];
    final busy =
        ref.watch(tabConfigSavingProvider) ||
        configAsync.isLoading ||
        configAsync.hasError ||
        !pluginsAsync.hasValue ||
        pluginsAsync.isLoading ||
        pluginsAsync.hasError;
    final atLimit =
        config != null &&
        config.visibleTabCount(plugins) >= config.maxVisibleTabs;

    Widget control(String key) {
      final plugin = byKey[key];
      if (plugin != null) {
        return _PluginNavigationToggle(plugin: plugin, busy: busy);
      }
      final home = key == TabConfig.homeKey;
      final shown = home ? config!.showHome : config!.showLibrary;
      return SwitchListTile(
        key: ValueKey(home ? 'tab-toggle-home' : 'tab-toggle-library'),
        contentPadding: EdgeInsets.zero,
        secondary: Icon(
          home ? Icons.home_outlined : Icons.library_music_outlined,
        ),
        title: Text(home ? l10n.navHome : l10n.navLibrary),
        value: shown,
        onChanged:
            busy || (!home && !shown && atLimit)
                ? null
                : (visible) => _saveNavigationConfig(
                  context,
                  ref,
                  home
                      ? config.copyWith(showHome: visible)
                      : config.copyWith(showLibrary: visible),
                ),
      );
    }

    return Column(
      key: const ValueKey('navigation-order'),
      children: [
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.reorder),
          title: Text(l10n.jspluginNavigationOrder),
          subtitle: Text(l10n.jspluginNavigationStartHint),
        ),
        if (configAsync.hasError)
          ListTile(
            title: Text(l10n.commonLoadFailed),
            trailing: TextButton(
              onPressed: () => ref.invalidate(tabConfigProvider),
              child: Text(l10n.commonRetry),
            ),
          ),
        if (config != null && !configAsync.hasError)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: sortable.length,
            onReorderItem: (oldIndex, newIndex) {
              if (busy) return;
              final reordered = List<String>.of(sortable);
              reordered.insert(newIndex, reordered.removeAt(oldIndex));
              final moving = sortable.toSet();
              var index = 0;
              final order = [
                for (final key in keys)
                  moving.contains(key) ? reordered[index++] : key,
              ];
              final tabs = {
                for (final tab in config.pluginTabs)
                  TabConfig.pluginKey(tab.entryPath): tab,
              };
              _saveNavigationConfig(
                context,
                ref,
                config.copyWith(
                  navigationOrder: order,
                  pluginTabs: [
                    for (final key in order)
                      if (tabs[key] case final tab?) tab,
                  ],
                ),
              );
            },
            proxyDecorator:
                (child, index, animation) => Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: child,
                ),
            itemBuilder: (context, index) {
              final key = sortable[index];
              return Row(
                key: ValueKey(key),
                children: [
                  Expanded(child: control(key)),
                  ReorderableDragStartListener(
                    key: ValueKey(
                      'tab-order-handle-${byKey[key]?.entryPath ?? key}',
                    ),
                    index: index,
                    enabled: !busy,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        Icons.drag_handle,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              );
            },
          )
        else
          for (final key in sortable) control(key),
        for (final entry in byKey.entries)
          if (!configured.contains(entry.key) || !entry.value.isActive)
            _PluginNavigationToggle(plugin: entry.value, busy: busy),
      ],
    );
  }
}
