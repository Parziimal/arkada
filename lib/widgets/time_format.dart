import 'package:material_ui/material_ui.dart';

import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  String get lang => Localizations.localeOf(this).languageCode;
}

String timeAgo(BuildContext context, DateTime t) {
  final l = context.l10n;
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return l.justNow;
  if (d.inMinutes < 60) return l.minutesAgo(d.inMinutes.toString());
  return l.hoursAgo(d.inHours.toString());
}

/// Saat (yerel, cihazın 12/24 saat tercihine göre): 18:42 / 6:42 PM.
String clockTime(BuildContext context, DateTime t) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(t.toLocal()),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// İleri saatli buluşmanın başlangıcı (D153): "bugün 19:00", "yarın 09:30"
/// ya da "Cum 19 Ara 19:00". [time] çağıranın biçimlediği saat.
String dayAndTime(AppLocalizations l, String lang, DateTime at, DateTime now, String time) {
  // UTC takvim günleri: yaz saati geçişinde gün 23/25 saat olmasın.
  final days = DateTime.utc(at.year, at.month, at.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  if (days <= 0) return l.whenToday(time);
  if (days == 1) return l.whenTomorrow(time);
  return l.whenOn(DateFormat.MMMEd(lang).format(at), time);
}

/// [dayAndTime], ekranda (cihazın saat biçimiyle).
String startsText(BuildContext context, DateTime at) => dayAndTime(
    context.l10n, context.lang, at, DateTime.now(), clockTime(context, at));

/// Cümle başı için ilk harf büyük ("bugün 19:00" → "Bugün 19:00").
String capitalized(String s, String lang) {
  if (s.isEmpty) return s;
  final first = s[0];
  final up = lang == 'tr' && first == 'i' ? 'İ' : first.toUpperCase();
  return up + s.substring(1);
}

