import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/media/avatar_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../data/suswallet_repository.dart';
import '../../state/session_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';

enum _PhotoAction { gallery, camera, remove }

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const _maxAvatarBytes = 5 * 1024 * 1024; // 5 MB
  static final RegExp _phonePattern = RegExp(r'^\+?[0-9\s\-()]{7,20}$');

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _saving = false;
  bool _updatingPhoto = false;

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
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null; // Phone is optional on the backend.
    if (!_phonePattern.hasMatch(trimmed)) {
      return 'Enter a valid phone number (e.g. +90 532 123 45 12).';
    }
    return null;
  }

  Future<void> _openPhotoOptions(bool hasAvatar) async {
    if (_updatingPhoto || _saving) return;

    final palette = context.palette;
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
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primary,
              ),
              title: Text(
                'Choose from gallery',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () => Navigator.of(sheetContext).pop(_PhotoAction.gallery),
            ),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: AppColors.primary,
              ),
              title: Text(
                'Take a photo',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () => Navigator.of(sheetContext).pop(_PhotoAction.camera),
            ),
            if (hasAvatar)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.danger,
                ),
                title: const Text(
                  'Remove photo',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onTap: () =>
                    Navigator.of(sheetContext).pop(_PhotoAction.remove),
              ),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;
    switch (action) {
      case _PhotoAction.gallery:
        await _pickAndUploadPhoto(AvatarSource.gallery);
      case _PhotoAction.camera:
        await _pickAndUploadPhoto(AvatarSource.camera);
      case _PhotoAction.remove:
        await _removePhoto();
    }
  }

  Future<void> _pickAndUploadPhoto(AvatarSource source) async {
    PickedAvatar? picked;
    try {
      picked = await ref.read(avatarPickerProvider).pick(source);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, describeError(error), error: true);
      return;
    }

    if (picked == null || !mounted) return;
    if (picked.bytes.isEmpty) {
      showAppSnack(context, 'Selected image is empty.', error: true);
      return;
    }
    if (picked.bytes.length > _maxAvatarBytes) {
      showAppSnack(
        context,
        'Choose an image smaller than 5 MB.',
        error: true,
      );
      return;
    }

    setState(() => _updatingPhoto = true);
    try {
      final updated = await ref.read(repositoryProvider).uploadAvatar(
        bytes: picked.bytes,
        fileName: picked.fileName,
      );
      ref.read(sessionProvider.notifier).updateUser(updated);
      if (!mounted) return;
      showAppSnack(context, 'Profile photo updated.');
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, describeError(error), error: true);
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _updatingPhoto = true);
    try {
      final updated = await ref.read(repositoryProvider).removeAvatar();
      ref.read(sessionProvider.notifier).updateUser(updated);
      if (!mounted) return;
      showAppSnack(context, 'Profile photo removed.');
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, describeError(error), error: true);
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Future<void> _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Save profile changes?',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: Text(
          'Update your display name to "${_nameController.text.trim()}"'
              '${_phoneController.text.trim().isNotEmpty ? ' and phone to "${_phoneController.text.trim()}"' : ''}?',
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
    try {
      final updated = await ref.read(repositoryProvider).updateProfile(
        fullName: _nameController.text,
        phone: _phoneController.text,
      );
      ref.read(sessionProvider.notifier).updateUser(updated);
      if (!mounted) return;
      showAppSnack(context, 'Profile updated successfully.');
      Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, describeError(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final user = ref.watch(sessionProvider).value;
    final hasAvatar = user?.resolvedAvatarUrl != null;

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
                        onTap: _updatingPhoto
                            ? null
                            : () => _openPhotoOptions(hasAvatar),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            UserAvatar(user: user, size: 82),
                            if (_updatingPhoto)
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
                        onPressed: _updatingPhoto
                            ? null
                            : () => _openPhotoOptions(hasAvatar),
                        child: Text(
                          _updatingPhoto ? 'Updating photo…' : 'Change photo',
                          style: const TextStyle(color: Colors.white),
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
                              hintText: 'Student Name',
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
                            value: user?.studentId ?? '00000',
                          ),
                          const SizedBox(height: 16),
                          _LockedField(
                            label: 'SU username',
                            value: user?.suUsername ?? 'username',
                          ),
                          const SizedBox(height: 16),
                          _LockedField(
                            label: 'University email',
                            value: user?.email ?? 'name@sabanciuniv.edu',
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
                      onPressed: _saving || _updatingPhoto ? null : _handleSave,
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