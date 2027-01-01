import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/media/avatar_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/phone_number.dart';
import '../../data/suswallet_repository.dart';
import '../../state/session_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';

enum _PhotoAction { gallery, camera, remove, undo }

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  /// Same limit as the backend (`max:2048` KB).
  static const _maxAvatarBytes = 2 * 1024 * 1024;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _saving = false;

  /// Photo chosen on this page, uploaded only when "Save changes" is pressed.
  PickedAvatar? _newPhoto;

  /// The saved photo will be removed when "Save changes" is pressed.
  bool _removePhoto = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).value;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String? _validateFullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter your full name.';
    if (trimmed.length < 2) return 'Full name must be at least 2 characters.';
    if (trimmed.length > 150) return 'Full name cannot exceed 150 characters.';
    return null;
  }

  String? _validatePhone(String? value) {
    final phone = PhoneNumber.normalize(value);
    if (phone.isEmpty) return null; // Phone is optional on the backend.
    if (!PhoneNumber.isValid(phone)) {
      return 'Enter a valid phone number (e.g. +90 532 123 45 12).';
    }
    return null;
  }

  // Compared with the saved profile, so a value typed back to what it was
  // does not count as a change.
  String get _savedName =>
      ref.read(sessionProvider).value?.fullName.trim() ?? '';
  String get _savedPhone =>
      PhoneNumber.normalize(ref.read(sessionProvider).value?.phone);
  String get _newName => _nameController.text.trim();
  String get _newPhone => PhoneNumber.normalize(_phoneController.text);

  bool get _nameChanged => _newName != _savedName;
  bool get _phoneChanged => _newPhone != _savedPhone;
  bool get _photoChanged => _newPhoto != null || _removePhoto;

  /// Whether the avatar currently shows a photo (saved or newly chosen).
  bool _showsPhoto(bool hasSavedPhoto) =>
      _newPhoto != null || (hasSavedPhoto && !_removePhoto);

  Future<void> _openPhotoOptions(bool hasSavedPhoto) async {
    if (_saving) return;

    final palette = context.palette;
    Widget option(
        IconData icon,
        String label,
        _PhotoAction action, {
          Color? color,
        }) =>
        Builder(
          builder: (sheetContext) => ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: Icon(icon, color: color ?? AppColors.primary),
            title: Text(
              label,
              style: TextStyle(
                color: color ?? palette.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            onTap: () => Navigator.of(sheetContext).pop(action),
          ),
        );

    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                'Profile photo',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            option(
              Icons.photo_library_outlined,
              'Choose from gallery',
              _PhotoAction.gallery,
            ),
            option(
              Icons.camera_alt_outlined,
              'Take a photo',
              _PhotoAction.camera,
            ),
            if (_showsPhoto(hasSavedPhoto))
              option(
                Icons.delete_outline_rounded,
                'Remove photo',
                _PhotoAction.remove,
                color: AppColors.danger,
              ),
            if (_photoChanged)
              option(Icons.undo_rounded, 'Undo photo change', _PhotoAction.undo),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;
    switch (action) {
      case _PhotoAction.gallery:
        await _pickPhoto(AvatarSource.gallery);
      case _PhotoAction.camera:
        await _pickPhoto(AvatarSource.camera);
      case _PhotoAction.remove:
        setState(() {
          _newPhoto = null;
          _removePhoto = hasSavedPhoto;
        });
      case _PhotoAction.undo:
        setState(() {
          _newPhoto = null;
          _removePhoto = false;
        });
    }
  }

  /// Only previews the photo; nothing is uploaded until "Save changes".
  Future<void> _pickPhoto(AvatarSource source) async {
    PickedAvatar? picked;
    try {
      picked = await ref.read(avatarPickerProvider).pick(source);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(
        context,
        source == AvatarSource.camera
            ? 'The camera is not available on this device.'
            : describeError(error),
        error: true,
      );
      return;
    }

    if (picked == null || !mounted) return;
    if (picked.bytes.isEmpty) {
      showAppSnack(context, 'Selected image is empty.', error: true);
      return;
    }
    if (picked.bytes.length > _maxAvatarBytes) {
      showAppSnack(context, 'Choose an image smaller than 2 MB.', error: true);
      return;
    }

    setState(() {
      _newPhoto = picked;
      _removePhoto = false;
    });
  }

  /// One line per change, shown in the confirmation dialog.
  List<String> _describeChanges() => [
    if (_nameChanged) 'Full name: "$_newName"',
    if (_phoneChanged)
      _newPhone.isEmpty ? 'Phone: removed' : 'Phone: "$_newPhone"',
    if (_newPhoto != null) 'Profile photo: new photo',
    if (_removePhoto) 'Profile photo: removed',
  ];

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final changes = _describeChanges();
    if (changes.isEmpty) {
      showAppSnack(context, 'No changes to save.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text(
          'Save profile changes?',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final change in changes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $change'),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(104, 42)),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    final repository = ref.read(repositoryProvider);
    final session = ref.read(sessionProvider.notifier);
    var detailsSaved = false;
    try {
      if (_nameChanged || _phoneChanged) {
        session.updateUser(await repository.updateProfile(
          fullName: _nameController.text,
          phone: _newPhone,
        ));
        detailsSaved = true;
      }
      final newPhoto = _newPhoto;
      if (newPhoto != null) {
        session.updateUser(await repository.uploadAvatar(
          bytes: newPhoto.bytes,
          fileName: newPhoto.fileName,
        ));
      } else if (_removePhoto) {
        session.updateUser(await repository.removeAvatar());
      }
      if (!mounted) return;
      showAppSnack(context, 'Profile updated successfully.');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      // Name and phone may already be saved; the photo change stays pending
      // so "Save changes" can try it again.
      showAppSnack(
        context,
        detailsSaved
            ? 'Your details were saved, but the photo was not: '
            '${describeError(error)}'
            : describeError(error),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final user = ref.watch(sessionProvider).value;
    final hasSavedPhoto = user?.resolvedAvatarUrl != null;
    final newPhoto = _newPhoto;
    final photoStatus = newPhoto != null
        ? 'New photo, not saved yet'
        : _removePhoto
        ? 'Photo will be removed when you save'
        : null;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: palette.headerBackground,
              child: PageHeader(
                title: 'Edit profile',
                showBack: true,
                bottomPadding: 26,
                bottom: Center(
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _saving
                            ? null
                            : () => _openPhotoOptions(hasSavedPhoto),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            UserAvatar(
                              user: user,
                              size: 82,
                              photo: newPhoto == null
                                  ? null
                                  : MemoryImage(
                                Uint8List.fromList(newPhoto.bytes),
                              ),
                              showPhoto: !_removePhoto,
                            ),
                            if (_saving && _photoChanged)
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: palette.headerBackground,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_outlined,
                                  color: Colors.white,
                                  size: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => _openPhotoOptions(hasSavedPhoto),
                        child: const Text(
                          'Change photo',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      if (photoStatus != null)
                        Text(
                          photoStatus,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Full name'),
                          TextFormField(
                            controller: _nameController,
                            textInputAction: TextInputAction.next,
                            validator: _validateFullName,
                            decoration: const InputDecoration(
                              hintText: 'Your full name',
                            ),
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel('Phone'),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            validator: _validatePhone,
                            decoration: const InputDecoration(
                              hintText: '+90 532 123 45 12',
                            ),
                          ),
                          const SizedBox(height: 16),
                          _LockedField(
                            label: 'Student ID',
                            value: user?.studentId ?? '—',
                          ),
                          const SizedBox(height: 16),
                          _LockedField(
                            label: 'SU username',
                            value: user?.suUsername ?? '—',
                          ),
                          const SizedBox(height: 16),
                          _LockedField(
                            label: 'University email',
                            value: user?.email ?? '—',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const InfoNote(
                      'Locked fields are managed by the university.',
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _saving ? null : _handleSave,
                      child: _saving
                          ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                          : const Text('Save changes'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LockedField extends StatelessWidget {
  const _LockedField({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        TextFormField(
          initialValue: value,
          enabled: false,
          style: TextStyle(color: palette.textMuted),
          decoration: InputDecoration(
            suffixIcon: Icon(
              Icons.lock_outline_rounded,
              size: 19,
              color: palette.textSubtle,
            ),
          ),
        ),
      ],
    );
  }
}