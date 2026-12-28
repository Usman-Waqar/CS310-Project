import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/date_labels.dart';
import '../state/sync_status_provider.dart';
import '../state/wallet_providers.dart';

/// Slim bar shown while the screens display saved data that could not be
/// refreshed. Takes no space when everything is up to date.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final lastUpdated = status.lastUpdated;
    if (lastUpdated == null) return const SizedBox.shrink();

    final palette = context.palette;
    return Material(
      color: palette.infoNote,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 8, 2),
        child: Row(
          children: [
            Icon(Icons.cloud_off_rounded, size: 18, color: palette.textPrimary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${status.isOffline ? 'Offline' : 'Could not refresh'}'
                ' · Last updated ${DateLabels.relative(lastUpdated)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.textPrimary, fontSize: 13),
              ),
            ),
            if (status.isSyncing)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              TextButton(
                onPressed: () => ref.read(ledgerActionsProvider).syncQuietly(),
                child: const Text('Refresh'),
              ),
          ],
        ),
      ),
    );
  }
}
