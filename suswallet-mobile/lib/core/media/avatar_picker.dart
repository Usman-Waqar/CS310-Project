import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

enum AvatarSource { gallery, camera }

class PickedAvatar {
  const PickedAvatar({required this.bytes, required this.fileName});

  final List<int> bytes;
  final String fileName;
}

abstract interface class AvatarPicker {
  Future<PickedAvatar?> pick(AvatarSource source);
}

class ImagePickerAvatarPicker implements AvatarPicker {
  ImagePickerAvatarPicker([ImagePicker? picker])
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedAvatar?> pick(AvatarSource source) async {
    final file = await _picker.pickImage(
      source: switch (source) {
        AvatarSource.gallery => ImageSource.gallery,
        AvatarSource.camera => ImageSource.camera,
      },
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    final name = file.name.trim().isEmpty ? 'avatar.jpg' : file.name.trim();
    return PickedAvatar(bytes: bytes, fileName: name);
  }
}

final avatarPickerProvider = Provider<AvatarPicker>(
      (ref) => ImagePickerAvatarPicker(),
);