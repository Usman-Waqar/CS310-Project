import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/features/settings/payment_card_form_sheet.dart';

import 'fake_repository.dart';

Future<void> loadPoppins() async {
  final loader = FontLoader('Poppins');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/Poppins-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

/// Starts the app signed in on a 320x568 screen with 1.5x text.
Future<void> pumpSmall(WidgetTester tester, {FakeRepository? repository}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.5;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  await pumpApp(
    tester,
    prefs: const {'suswallet.auth_token': 'saved-token'},
    repository: repository,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPoppins);

  testWidgets('Home service tile labels stay on one line on a small screen', (
      tester,
      ) async {
    await pumpSmall(tester);

    for (final name in ['Shuttle', 'Cafeteria', 'Printing']) {
      final height =
          tester.renderObject<RenderBox>(find.text(name).first).size.height;
      expect(
        height,
        lessThan(35),
        reason: 'Expected "$name" to fit on one line, got height $height',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('SUCard & Security renders without overflow on a small screen', (
      tester,
      ) async {
    final repository = FakeRepository()
      ..fullName = 'Muhammad Usman Waqar Khan Sabanci University';

    await pumpSmall(tester, repository: repository);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SUCard & Security'));
    await tester.pumpAndSettle();

    expect(find.text('SUCard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Card form renders without overflow on a small screen', (
      tester,
      ) async {
    await pumpSmall(tester);

    final context = tester.element(find.byType(Scaffold).first);
    unawaited(showPaymentCardForm(context, existingCardsCount: 1));
    await tester.pumpAndSettle();

    expect(find.text('Mastercard'), findsOneWidget);
    expect(find.text('Last 4 digits'), findsOneWidget);
    expect(find.text('Expiry (MM/YY)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}