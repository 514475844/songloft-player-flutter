import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../config/constants.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/models/artist.dart';
import '../../../../shared/models/song.dart';
import '../providers/songs_provider.dart';

String songCategoryLocation(
  String field,
  String value, {
  String? coverUrl,
  bool fromPlayer = false,
}) =>
    Uri(
      path:
          fromPlayer
              ? '/player/categories/$field'
              : '/library/categories/$field',
      queryParameters: {
        'value': value,
        if (coverUrl != null && coverUrl.isNotEmpty) 'cover': coverUrl,
      },
    ).toString();

enum SongCategoryField { artist, album }

class SongCategoryLink extends ConsumerWidget {
  const SongCategoryLink({
    super.key,
    required this.song,
    required this.field,
    this.placeholder = '',
    this.style,
    this.textAlign,
    this.enabled = true,
  });

  final Song song;
  final SongCategoryField field;
  final String placeholder;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = switch (field) {
      SongCategoryField.artist => song.artist,
      SongCategoryField.album => song.album,
    };
    final canOpen =
        enabled &&
        song.id > 0 &&
        song.type != AppConstants.songTypeRadio &&
        value != null &&
        value.trim().isNotEmpty;
    final text = Text(
      value ?? placeholder,
      style:
          canOpen
              ? (style ?? DefaultTextStyle.of(context).style).copyWith(
                decoration: TextDecoration.underline,
              )
              : style,
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    if (!canOpen) return text;

    void open() => _open(context, ref, value);
    return Semantics(
      container: true,
      label: value,
      link: true,
      onTap: open,
      excludeSemantics: true,
      child: InkWell(onTap: open, child: text),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, String value) async {
    var name = value;
    if (field == SongCategoryField.artist && value.contains(' & ')) {
      // Verify the stored credits before treating a separator as a duet.
      final names = <String>{};
      try {
        final credits = await ref
            .read(songsRepositoryProvider)
            .getSongArtists(song.id);
        names.addAll(
          credits
              .where((credit) => credit.role == ArtistRole.artist)
              .map((credit) => credit.artist.name)
              .where((name) => name.isNotEmpty),
        );
      } on Exception {
        // The existing display name is also the fallback for older servers.
      }
      if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      if (names.length > 1) {
        final selected = await showDialog<String>(
          context: context,
          builder:
              (dialogContext) => SimpleDialog(
                title: Text(
                  AppLocalizations.of(dialogContext).categoryFieldArtist,
                ),
                children: [
                  for (final name in names)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(dialogContext, name),
                      child: Text(name),
                    ),
                ],
              ),
        );
        if (!context.mounted || selected == null) return;
        name = selected;
      } else if (names.isNotEmpty) {
        name = names.single;
      }
    }

    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final current = GoRouterState.of(context).uri;
    final target = songCategoryLocation(
      field.name,
      name,
      coverUrl: field == SongCategoryField.album ? song.coverUrl : null,
      fromPlayer:
          current.path == '/player' ||
          current.path.startsWith('/player/categories/'),
    );
    final destination = Uri.parse(target);
    if (current.path == destination.path &&
        current.queryParameters['value'] == name) {
      return;
    }
    await router.push<void>(target);
  }
}
