import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/models/app_user.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';

/// Profil fotoğrafı seçer; 128 px JPEG'e küçültüp base64 döndürür
/// (Firebase Storage yerine, bkz. DECISIONS D7).
class PhotoPickerAvatar extends StatelessWidget {
  const PhotoPickerAvatar({
    super.key,
    required this.user,
    required this.onPicked,
  });

  final AppUser user;
  final ValueChanged<String> onPicked;

  Future<void> _pick(BuildContext context) async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 128,
        maxHeight: 128,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 200 * 1024) return; // güvenlik sınırı
      onPicked(base64Encode(bytes));
    } catch (_) {
      // Galeri erişimi yoksa sessizce yoksay.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          onTap: () => _pick(context),
          child: UserAvatar(user: user, radius: 48),
        ),
        TextButton.icon(
          onPressed: () => _pick(context),
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(context.l10n.choosePhoto),
        ),
      ],
    );
  }
}
