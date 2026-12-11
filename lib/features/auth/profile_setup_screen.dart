import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_service.dart';
import '../../data/models/app_user.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
import '../settings/photo_picker.dart';

/// İlk girişte profil (isim + isteğe bağlı fotoğraf) oluşturma.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key, required this.authUser});

  final AuthUser authUser;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _name = TextEditingController();
  String? _photo;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(userRepoProvider).saveProfile(AppUser(
            uid: widget.authUser.uid,
            displayName: name,
            photoBase64: _photo,
          ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final preview = AppUser(
      uid: widget.authUser.uid,
      displayName: _name.text.isEmpty ? '?' : _name.text,
      photoBase64: _photo,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l.profileSetupTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authServiceProvider).signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: PhotoPickerAvatar(
              user: preview,
              onPicked: (b64) => setState(() => _photo = b64),
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            maxLength: AppUser.maxNameLength,
            decoration: InputDecoration(labelText: l.displayName),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy || _name.text.trim().isEmpty ? null : _save,
            child: Text(l.continueBtn),
          ),
        ],
      ),
    );
  }
}
