import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/responsive_snackbar.dart';
import '../providers/player_provider.dart';

Future<void> showAbLoopSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => const _AbLoopSheet(),
);

class _AbLoopSheet extends ConsumerWidget {
  const _AbLoopSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loop = ref.watch(playerStateProvider.select((s) => s.abLoop));
    final canSeek = ref.watch(playerStateProvider.select((s) => s.canSeek));
    final player = ref.read(playerStateProvider.notifier);
    final l10n = AppLocalizations.of(context);
    final start = loop?.start;
    final end = loop?.end;

    String format(Duration time) =>
        Formatters.formatDuration(time.inMilliseconds / 1000);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.playerAbLoop,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: canSeek ? player.markAbLoopStart : null,
                child: Text(
                  start == null ? l10n.playerAbSetA : 'A · ${format(start)}',
                ),
              ),
              if (start != null)
                OutlinedButton(
                  onPressed:
                      canSeek
                          ? () {
                            if (!player.markAbLoopEnd()) {
                              ResponsiveSnackBar.showError(
                                context,
                                message: l10n.playerAbInvalidEnd,
                              );
                            }
                          }
                          : null,
                  child: Text(
                    end == null ? l10n.playerAbSetB : 'B · ${format(end)}',
                  ),
                ),
              if (loop != null)
                TextButton(
                  onPressed: player.clearAbLoop,
                  child: Text(l10n.playerAbClear),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
