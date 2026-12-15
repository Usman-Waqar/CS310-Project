import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/media/avatar_picker.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};

class _FakeAvatarPicker implements AvatarPicker {
  _FakeAvatarPicker({this.nextResult});

  PickedAvatar? nextResult;
  final requestedSources = <AvatarSource>[];

  @override
  Future<PickedAvatar?> pick(AvatarSource source) async {
    requestedSources.add(source);
    return nextResult;
  }
}

Future<void> _openEditProfile(WidgetTester tester) async {
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('uploads a picked gallery photo and updates the user avatar', (
      tester,
      ) async {
    final repository = FakeRepository();
    final picker = _FakeAvatarPicker(
      nextResult: const PickedAvatar(
        bytes: [1, 2, 3, 4],
        fileName: 'campus_pic.jpg',
      ),
    );

    await pumpApp(
      tester,
      prefs: _signedIn,
      repository: repository,
      overrides: [avatarPickerProvider.overrideWithValue(picker)],
    );
    await _openEditProfile(tester);

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();

    // No avatar yet, so "Remove photo" is hidden.
    expect(find.text('Remove photo'), findsNothing);

    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(picker.requestedSources, [AvatarSource.gallery]);
    expect(repository.avatarPath, '/storage/avatars/campus_pic.jpg');
    expect(find.text('Profile photo updated.'), findsOneWidget);
  });

  testWidgets('canceling photo picker makes no upload', (tester) async {
    final repository = FakeRepository();
    final picker = _FakeAvatarPicker(nextResult: null);

    await pumpApp(
      tester,
      prefs: _signedIn,
      repository: repository,
      overrides: [avatarPickerProvider.overrideWithValue(picker)],
    );
    await _openEditProfile(tester);

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();

    expect(picker.requestedSources, [AvatarSource.camera]);
    expect(repository.avatarPath, isNull);
    expect(find.text('Profile photo updated.'), findsNothing);
  });

  testWidgets('removes an existing profile photo', (tester) async {
    final repository = FakeRepository()
      ..avatarPath = '/storage/avatars/existing.jpg';

    await pumpApp(
      tester,
      prefs: _signedIn,
      repository: repository,
      overrides: [avatarPickerProvider.overrideWithValue(_FakeAvatarPicker())],
    );
    await _openEditProfile(tester);

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    expect(find.text('Remove photo'), findsOneWidget);

    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();

    expect(repository.avatarPath, isNull);
    expect(find.text('Profile photo removed.'), findsOneWidget);
  });
}