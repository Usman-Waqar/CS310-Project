import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/media/avatar_picker.dart';
import 'package:suswallet_mobile/features/settings/edit_profile_screen.dart';
import 'package:suswallet_mobile/models/user_profile.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};
const _photo = PickedAvatar(bytes: [1, 2, 3, 4], fileName: 'campus_pic.jpg');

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

/// Saves name and phone, but the photo upload fails.
class _PhotoUploadFails extends FakeRepository {
  @override
  Future<UserProfile> uploadAvatar({
    required List<int> bytes,
    required String fileName,
  }) async =>
      throw const ApiException(message: 'Upload failed.', statusCode: 500);
}

Future<FakeRepository> _openEditProfile(
  WidgetTester tester, {
  FakeRepository? repository,
  _FakeAvatarPicker? picker,
}) async {
  final repo = await pumpApp(
    tester,
    prefs: _signedIn,
    repository: repository,
    overrides: [
      avatarPickerProvider.overrideWithValue(picker ?? _FakeAvatarPicker()),
    ],
  );
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _choosePhotoOption(WidgetTester tester, String option) async {
  await tester.tap(find.text('Change photo'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
}

Future<void> _pressSave(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Save changes'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Save changes'));
  await tester.pumpAndSettle();
}

Finder _nameField() => find.byType(TextFormField).first;

void main() {
  testWidgets('a new photo is only uploaded after Save changes',
      (tester) async {
    final picker = _FakeAvatarPicker(nextResult: _photo);
    final repository = await _openEditProfile(tester, picker: picker);

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    // No photo yet, so there is nothing to remove or undo.
    expect(find.text('Remove photo'), findsNothing);
    expect(find.text('Undo photo change'), findsNothing);
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(picker.requestedSources, [AvatarSource.gallery]);
    expect(find.text('New photo, not saved yet'), findsOneWidget);
    expect(repository.avatarPath, isNull);

    await _pressSave(tester);
    expect(find.text('• Profile photo: new photo'), findsOneWidget);
    expect(find.textContaining('Full name'), findsOneWidget); // Label only
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(repository.avatarPath, '/storage/avatars/campus_pic.jpg');
    expect(find.text('Profile updated successfully.'), findsOneWidget);
    expect(find.byType(EditProfileScreen), findsNothing);
  });

  testWidgets('cancelling the picker changes nothing', (tester) async {
    final picker = _FakeAvatarPicker();
    final repository = await _openEditProfile(tester, picker: picker);

    await _choosePhotoOption(tester, 'Take a photo');

    expect(picker.requestedSources, [AvatarSource.camera]);
    expect(find.text('New photo, not saved yet'), findsNothing);
    await _pressSave(tester);
    expect(find.text('No changes to save.'), findsOneWidget);
    expect(repository.avatarPath, isNull);
  });

  testWidgets('removing the photo also waits for Save changes',
      (tester) async {
    final repository = await _openEditProfile(
      tester,
      repository: FakeRepository()..avatarPath = '/storage/avatars/old.jpg',
    );

    await _choosePhotoOption(tester, 'Remove photo');
    expect(find.text('Photo will be removed when you save'), findsOneWidget);
    expect(repository.avatarPath, '/storage/avatars/old.jpg');

    await _pressSave(tester);
    expect(find.text('• Profile photo: removed'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(repository.avatarPath, isNull);
  });

  testWidgets('Undo photo change goes back to the saved photo',
      (tester) async {
    final repository = await _openEditProfile(
      tester,
      picker: _FakeAvatarPicker(nextResult: _photo),
    );

    await _choosePhotoOption(tester, 'Choose from gallery');
    await _choosePhotoOption(tester, 'Undo photo change');

    expect(find.text('New photo, not saved yet'), findsNothing);
    await _pressSave(tester);
    expect(find.text('No changes to save.'), findsOneWidget);
    expect(repository.avatarPath, isNull);
  });

  testWidgets('Save without changes says so and opens no dialog',
      (tester) async {
    await _openEditProfile(tester);

    // Typing the same name again is not a change.
    await tester.enterText(_nameField(), ' Student Name ');
    await _pressSave(tester);

    expect(find.text('No changes to save.'), findsOneWidget);
    expect(find.text('Save profile changes?'), findsNothing);
  });

  testWidgets('the dialog lists only what changed, and Cancel saves nothing',
      (tester) async {
    final repository = await _openEditProfile(
      tester,
      picker: _FakeAvatarPicker(nextResult: _photo),
    );

    await tester.enterText(_nameField(), 'Usman Khan');
    await _choosePhotoOption(tester, 'Choose from gallery');
    await _pressSave(tester);

    expect(find.text('• Full name: "Usman Khan"'), findsOneWidget);
    expect(find.text('• Profile photo: new photo'), findsOneWidget);
    expect(find.textContaining('Phone:'), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.fullName, 'Student Name');
    expect(repository.avatarPath, isNull);
    expect(find.text('New photo, not saved yet'), findsOneWidget);
  });

  testWidgets('a photo over 2 MB is refused before saving', (tester) async {
    await _openEditProfile(
      tester,
      picker: _FakeAvatarPicker(
        nextResult: PickedAvatar(
          bytes: List.filled(2 * 1024 * 1024 + 1, 0),
          fileName: 'huge.jpg',
        ),
      ),
    );

    await _choosePhotoOption(tester, 'Choose from gallery');

    expect(find.text('Choose an image smaller than 2 MB.'), findsOneWidget);
    expect(find.text('New photo, not saved yet'), findsNothing);
  });

  testWidgets('if only the photo fails, the page stays open to retry it',
      (tester) async {
    final repository = await _openEditProfile(
      tester,
      repository: _PhotoUploadFails(),
      picker: _FakeAvatarPicker(nextResult: _photo),
    );

    await tester.enterText(_nameField(), 'Usman Khan');
    await _choosePhotoOption(tester, 'Choose from gallery');
    await _pressSave(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(repository.fullName, 'Usman Khan');
    expect(
      find.text('Your details were saved, but the photo was not: '
          'Upload failed.'),
      findsOneWidget,
    );
    expect(find.byType(EditProfileScreen), findsOneWidget);
    expect(find.text('New photo, not saved yet'), findsOneWidget);

    // Only the photo is left to save.
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await _pressSave(tester);
    expect(find.text('• Profile photo: new photo'), findsOneWidget);
    expect(find.textContaining('• Full name'), findsNothing);
  });
}
