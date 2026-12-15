import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/service_style.dart';
import '../../core/utils/date_labels.dart';
import '../../models/transaction.dart';

/// Displays a single read-only [LedgerTransaction] inside a Material [Card].
class TransactionCard extends StatelessWidget {
  const TransactionCard({
    super.key,
    required this.transaction,
  });

  final LedgerTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tx = transaction;
    final style = ServiceStyle.of(tx.vendorCode);

    final (IconData icon, Color color) = switch (tx.type) {
      LedgerTransaction.typeDeposit => (Icons.add, AppColors.success),
      LedgerTransaction.typeRefund => (Icons.replay, style.color),
      _ => (style.icon, style.color),
    };

    final amountColor = switch (tx.sign) {
      '+' => AppColors.success,
      '-' => palette.textPrimary,
      _ => AppColors.primary,
    };

    final detailLine = [
      if (tx.subtitle != null && tx.subtitle!.isNotEmpty) tx.subtitle!,
      DateLabels.time(tx.createdAt),
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: palette.divider),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detailLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  tx.amountFormatted,
                  style: TextStyle(
                    color: tx.isRefunded ? palette.textMuted : amountColor,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    decoration:
                    tx.isRefunded ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (tx.isRefunded)
                  Text(
                    'Refunded',
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}