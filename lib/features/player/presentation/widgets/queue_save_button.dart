import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../config/constants.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/responsive_snackbar.dart';
import '../providers/player_provider.dart';
import '../providers/queue_playlist_save_provider.dart';

class QueueSaveButton extends ConsumerWidget {
  const QueueSaveButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final save = ref.watch(queuePlaylistSaveProvider);
    final queue = ref.watch(
      playerStateProvider.select(
        (s) => (
          empty: s.playlist.isEmpty,
          loading: s.queueLoading || s.queueHydrating,
          incomplete: s.queueLoadIncomplete,
        ),
      ),
    );
    final l10n = AppLocalizations.of(context);
    if (save.saving) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (save.canRetry) {
      return PopupMenuButton<bool>(
        tooltip: l10n.playerQueueRetrySave,
        icon: const Icon(Icons.playlist_add_check_rounded),
        onSelected: (retry) {
          if (retry) {
            _save(context, ref, retry: true);
          } else {
            ref.read(queuePlaylistSaveProvider.notifier).cancelRetry();
          }
        },
        itemBuilder:
            (context) => [
              PopupMenuItem(
                value: true,
                child: Text(l10n.playerQueueRetrySave),
              ),
              PopupMenuItem(
                value: false,
                child: Text(l10n.playerQueueCancelRetry),
              ),
            ],
      );
    }
    if (queue.empty) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.playlist_add_rounded),
      tooltip:
          queue.loading
              ? l10n.playerQueueStillLoading
              : queue.incomplete
              ? l10n.playerQueueSaveLoaded
              : l10n.playerQueueSave,
      onPressed: queue.loading ? null : () => _save(context, ref),
    );
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref, {
    bool retry = false,
  }) async {
    final saver = ref.read(queuePlaylistSaveProvider.notifier);
    final l10n = AppLocalizations.of(context);
    QueueSaveResult? result;
    if (retry) {
      result = await saver.save();
    } else {
      final state = ref.read(playerStateProvider);
      if (state.queueLoading || state.queueHydrating) return;
      final songs = state.playlist;
      if (songs.any((s) => s.type == AppConstants.songTypeRadio) &&
          songs.any((s) => s.type != AppConstants.songTypeRadio)) {
        ResponsiveSnackBar.showError(
          context,
          message: l10n.playerQueueSaveMixed,
        );
        return;
      }
      if (!songs.any((s) => s.id > 0)) {
        ResponsiveSnackBar.showError(
          context,
          message: l10n.playerQueueSaveUnavailable,
        );
        return;
      }

      final session = saver.session;
      final name = await showDialog<String>(
        context: context,
        builder:
            (_) => _QueuePlaylistNameDialog(partial: state.queueLoadIncomplete),
      );
      if (name == null) return;
      result = await saver.save(name: name, songs: songs, session: session);
    }
    if (!context.mounted || result == null) return;
    switch (result.status) {
      case QueueSaveStatus.saved:
        ResponsiveSnackBar.showSuccess(
          context,
          message:
              result.skipped > 0
                  ? l10n.playlistAddedWithSkipped(result.added, result.skipped)
                  : l10n.playlistCreated,
        );
      case QueueSaveStatus.retry:
        ResponsiveSnackBar.showError(
          context,
          message: l10n.playerQueueSaveRetry,
        );
      case QueueSaveStatus.failed:
        ResponsiveSnackBar.showError(
          context,
          message: l10n.createPlaylistFailed,
        );
    }
  }
}

class _QueuePlaylistNameDialog extends StatefulWidget {
  final bool partial;

  const _QueuePlaylistNameDialog({required this.partial});

  @override
  State<_QueuePlaylistNameDialog> createState() =>
      _QueuePlaylistNameDialogState();
}

class _QueuePlaylistNameDialogState extends State<_QueuePlaylistNameDialog> {
  final _formKey = GlobalKey<FormState>();
  String _value = '';

  void _submit() {
    if (_formKey.currentState?.validate() == true) {
      Navigator.of(context).pop(_value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        widget.partial ? l10n.playerQueueSaveLoaded : l10n.playerQueueSave,
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.playlistNameLabel),
          onChanged: (value) => _value = value.trim(),
          validator: (_) => _value.isEmpty ? l10n.playlistNameRequired : null,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.playlistCreate)),
      ],
    );
  }
}
