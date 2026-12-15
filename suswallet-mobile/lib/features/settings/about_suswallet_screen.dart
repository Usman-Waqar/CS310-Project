import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../widgets/common.dart';

class AboutSusWalletScreen extends StatelessWidget {
  const AboutSusWalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final navyAccent = palette.isDark ? AppColors.primary : AppColors.navy;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: palette.headerBackground,
              child: const PageHeader(
                title: 'About SUSWallet',
                subtitle: 'Unified Campus Multi-Service Wallet',
                showBack: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: palette.primarySoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.credit_card_outlined,
                                color: navyAccent,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SUSWallet Mobile',
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Version 1.0.0 · CS310 Group 22',
                                    style: TextStyle(
                                      color: palette.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'SUSWallet provides Sabancı University students with a single platform to deposit funds, allocate balances across Shuttle, Cafeteria, and Printing wallets, and monitor campus card transactions.',
                          style: TextStyle(
                            color: palette.textMuted,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const InfoNote(
                    'Developed by Group 22 (Tunar Karimov, Mekan Cherkezov, and Muhammad Usman Waqar Khan) for CS310 Mobile Application Development.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}