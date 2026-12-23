import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/kit.dart';

/// Takes or chooses a photo, made small enough to send on a phone network.
/// Null when they changed their mind.
Future<Uint8List?> pickPhoto(BuildContext context) async {
  final source = await showSheet<ImageSource>(
    context,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader('Profile photo'),
        Group(
          children: [
            RowTile(
              'Take a photo',
              icon: Icons.photo_camera_outlined,
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            RowTile(
              'Choose from gallery',
              icon: Icons.photo_library_outlined,
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ],
    ),
  );
  if (source == null) return null;
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 512,
    maxHeight: 512,
    imageQuality: 78,
    preferredCameraDevice: CameraDevice.front,
  );
  return file?.readAsBytes();
}
