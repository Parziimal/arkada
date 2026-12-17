import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../data/models/app_user.dart';
import '../../state/event_alerts.dart';
import '../../state/location_tracker.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../widgets/background_write.dart';
import '../../widgets/time_format.dart';
import '../friends/circles_screen.dart';
import '../legal/privacy_policy_screen.dart';
import '../safety/blocked_users_screen.dart';
import '../sharing/battery_guide.dart';
import '../sharing/ghost_duration.dart';
import '../sharing/permission_flow.dart';
import 'account_actions.dart';
import 'appearance_setting.dart';
import 'language_toggle.dart';
import 'photo_picker.dart';
import 'day_history_screen.dart';
import 'offline_maps_screen.dart';
import 'places_screen.dart';
import 'visibility_screen.dart';
import 'whats_new.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    ref.read(locationTrackerProvider.notifier).refreshAccess();
  }

  Future<void> _editName(String current) async {
    final c = TextEditingController(text: current);
    final l = context.l10n;
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.displayName),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: AppUser.maxNameLength,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: Text(l.save),
          ),
        ],
      ),
    );
    final me = ref.read(myProfileProvider).value;
    if (name != null && name.isNotEmpty && me != null && mounted) {
      writeInBackground(
          context, ref.read(userRepoProvider).saveProfile(me.copyWith(displayName: name)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final me = ref.watch(myProfileProvider).value;
    final tracker = ref.watch(locationTrackerProvider);
    final backend = ref.watch(backendProvider);
    final authUser = ref.watch(authStateProvider).value;

    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (me != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    PhotoPickerAvatar(
                      user: me,
                      onPicked: (b64) => ref
                          .read(userRepoProvider)
                          .saveProfile(me.copyWith(photoBase64: b64)),
                    ),
                    ListTile(
                      title: Text(me.displayName),
                      // İletişim bilgisi profilde tutulmaz; oturumdan (D37).
                      subtitle: Text(authUser?.email ?? authUser?.phone ?? ''),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _editName(me.displayName),
                    ),
                    if (authUser?.email != null && !authUser!.emailVerified)
                      EmailVerificationTile(email: authUser.email!),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('ghost-switch'),
                  secondary: const Text('👻', style: TextStyle(fontSize: 24)),
                  title: Text(l.ghostMode),
                  subtitle: Text(l.ghostModeDesc),
                  value: settings.ghostMode,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setGhostMode(v),
                ),
                // Süreli hayalet mod (D134): bir saat, üç saat, sabaha kadar.
                ListTile(
                  key: const Key('ghost-timed'),
                  leading: const Icon(Icons.timer_outlined),
                  title: Text(l.ghostTimed),
                  subtitle: Text(
                    settings.ghostUntil != null
                        ? l.ghostUntil(clockText(context, settings.ghostUntil!))
                        : l.ghostTimedDesc,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => GhostDurationSheet.open(context),
                ),
                ListTile(
                  key: const Key('who-sees-me'),
                  leading: const Icon(Icons.visibility_outlined),
                  title: Text(l.whoSeesMe),
                  // Kaç kişinin gördüğü bir bakışta (D71).
                  subtitle: Text(l.whoSeesMeCount(
                    settings.ghostMode
                        ? 0
                        : (ref.watch(friendsProvider).value ?? const [])
                            .where((f) => f.shareLocation)
                            .length,
                  )),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => VisibilityScreen.open(context),
                ),
                ListTile(
                  key: const Key('my-places'),
                  leading: const Icon(Icons.home_outlined),
                  title: Text(l.myPlaces),
                  subtitle: Text(l.myPlacesDesc),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => PlacesScreen.open(context),
                ),
                ListTile(
                  key: const Key('my-circles'),
                  leading: const Icon(Icons.workspaces_outline),
                  title: Text(l.circles),
                  subtitle: Text(l.circlesDesc),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => CirclesScreen.open(context),
                ),
                ListTile(
                  key: const Key('day-history'),
                  leading: const Icon(Icons.timeline_rounded),
                  title: Text(l.historyTitle),
                  subtitle: Text(l.historyEntryDesc),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => DayHistoryScreen.open(context),
                ),
                ListTile(
                  key: const Key('whats-new'),
                  leading: const ExcludeSemantics(
                    child: Text('✨', style: TextStyle(fontSize: 24)),
                  ),
                  title: Text(l.whatsNewEntry),
                  subtitle: Text(l.whatsNewEntryDesc),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => WhatsNewSheet.open(context, ref),
                ),
                ListTile(
                  key: const Key('offline-maps'),
                  leading: const Icon(Icons.download_for_offline_outlined),
                  title: Text(l.offlineMapsTitle),
                  subtitle: Text(l.offlineMapsEntryDesc),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => OfflineMapsScreen.open(context),
                ),
                SwitchListTile(
                  key: const Key('share-battery'),
                  secondary: const ExcludeSemantics(
                    child: Text('🔋', style: TextStyle(fontSize: 24)),
                  ),
                  title: Text(l.shareBattery),
                  subtitle: Text(l.shareBatteryDesc),
                  value: settings.shareBattery,
                  onChanged: (v) => ref.read(settingsProvider.notifier).setShareBattery(v),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.nightlight_outlined),
                  title: Text(l.backgroundSharing),
                  subtitle: Text(l.backgroundSharingDesc),
                  value: settings.backgroundSharing,
                  onChanged: (v) async {
                    ref.read(settingsProvider.notifier).setBackgroundSharing(v);
                    if (v) {
                      await ref
                          .read(locationSourceProvider)
                          .requestAccess(background: true);
                      await ref.read(locationTrackerProvider.notifier).refreshAccess();
                    }
                  },
                ),
                // Arka planda istek/davet/mesaj/dürt bildirimi (D149).
                SwitchListTile(
                  key: const Key('event-alerts'),
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: Text(l.settingsEventAlerts),
                  subtitle: Text(l.settingsEventAlertsSub),
                  value: settings.eventAlerts,
                  onChanged: (v) {
                    ref.read(settingsProvider.notifier).setEventAlerts(v);
                    if (v) ref.read(localAlertsProvider).requestPermission();
                  },
                ),
                // Pil tasarrufu paylaşımı kesebilir (D131; yalnız Android).
                const BatteryWarningTile(),
                // Düğme sağda değil altta: büyük yazıda (%200) sağdaki düğme
                // satırın tamamını kaplıyor, ListTile hata veriyordu (D57).
                ListTile(
                  leading: const Icon(Icons.my_location_outlined),
                  title: Text(l.permissionStatus(accessLabel(context, tracker.access))),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (tracker.lastUploadAt != null)
                        Text(l.lastUploaded(timeAgo(context, tracker.lastUploadAt!))),
                      TextButton(
                        key: const Key('permission-open-settings'),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () async {
                          await runPermissionFlow(context, ref);
                          await ref.read(locationTrackerProvider.notifier).start();
                        },
                        child: Text(l.openSettings),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.translate),
              title: Text(l.language),
              trailing: const LanguageToggle(),
            ),
          ),
          const SizedBox(height: 12),
          const Card(child: AppearanceSetting()),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(l.about),
                  subtitle: Text(
                    // Hangi demo kurulu, hemen görülsün (CI sürüm adı).
                    '${l.appVersion(const String.fromEnvironment('APP_VERSION', defaultValue: 'dev'))}\n'
                    '${l.mapAttribution}\n'
                    'Backend: ${backend.mode.name}'
                    '${backend.mode != BackendMode.firebase ? ' (demo)' : ''} · '
                    'Routing: ${ref.watch(routeServiceProvider).name}',
                  ),
                ),
                ListTile(
                  key: const Key('sign-out'),
                  leading: const Icon(Icons.logout),
                  title: Text(l.signOut),
                  onTap: () async {
                    await signOutAndForgetLocation(ref);
                    if (context.mounted) {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const Key('blocked-users'),
              leading: const Icon(Icons.block),
              title: Text(l.blockedUsers),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BlockedUsersScreen()),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              key: const Key('crash-reports-switch'),
              secondary: const Icon(Icons.bug_report_outlined),
              title: Text(l.crashReports),
              subtitle: Text(l.crashReportsDesc),
              value: settings.crashReports,
              onChanged: (v) => ref.read(settingsProvider.notifier).setCrashReports(v),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const Key('privacy-policy'),
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(l.privacyPolicy),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => PrivacyPolicyScreen.open(context),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const Key('terms-of-use'),
              leading: const Icon(Icons.gavel_outlined),
              title: Text(l.termsOfUse),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => TermsScreen.open(context),
            ),
          ),
          const SizedBox(height: 12),
          // Açık kaynak lisansları: paketler ve gömülü yazı tipi (D103).
          Card(
            child: ListTile(
              key: const Key('open-source-licenses'),
              leading: const Icon(Icons.description_outlined),
              title: Text(l.openSourceLicenses),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(context: context, applicationName: 'Arkada'),
            ),
          ),
          const SizedBox(height: 12),
          // KVKK md. 11 / GDPR md. 15, 20: bütün verim tek dosyada (D104).
          Card(
            child: ListTile(
              key: const Key('export-data'),
              leading: const Icon(Icons.download_rounded),
              title: Text(l.exportData),
              subtitle: Text(l.exportDataDesc),
              onTap: () => exportMyData(context, ref),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const Key('delete-account'),
              leading: Icon(
                Icons.delete_forever_outlined,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                l.deleteAccount,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              subtitle: Text(l.deleteAccountDesc),
              onTap: () => confirmAndDeleteAccount(context, ref),
            ),
          ),
        ],
      ),
    );
  }
}
