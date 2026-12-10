import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../core/geo/geo.dart';
import '../../core/places/place.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';

/// Yer arama ekranı: yazdıkça (kısa bir beklemeyle) arar, sonuçları yakından
/// uzağa listeler. Seçilen yeri [Navigator.pop] ile döner. DECISIONS D51.
class PlaceSearchScreen extends ConsumerStatefulWidget {
  const PlaceSearchScreen({super.key, this.near, this.debounce});

  /// Sonuçlar bu noktaya yakınlığa göre sıralanır (konumum ya da harita merkezi).
  final GeoPoint? near;

  /// Yazma ile arama arasındaki bekleme (testlerde kısaltılır).
  final Duration? debounce;

  @override
  ConsumerState<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends ConsumerState<PlaceSearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _timer;
  int _seq = 0;
  bool _loading = false;
  bool _failed = false;
  String _searched = '';
  List<Place> _results = const [];

  /// Son aramalar yalnız bu telefonda tutulur (D51).
  static const recentKey = 'recentPlaceSearches';
  static const maxRecent = 6;
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    _recent = ref.read(sharedPrefsProvider).getStringList(recentKey) ?? const [];
  }

  Future<void> _remember(String query) async {
    final q = query.trim();
    if (q.length < 2) return;
    final next = [
      q,
      for (final r in _recent)
        if (r.toLowerCase() != q.toLowerCase()) r,
    ].take(maxRecent).toList();
    _recent = next;
    await ref.read(sharedPrefsProvider).setStringList(recentKey, next);
  }

  Future<void> _clearRecent() async {
    setState(() => _recent = const []);
    await ref.read(sharedPrefsProvider).remove(recentKey);
  }

  void _runRecent(String q) {
    _ctrl.text = q;
    _ctrl.selection = TextSelection.collapsed(offset: q.length);
    setState(() {});
    _search(q);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _timer?.cancel();
    if (q.trim().length < 2) {
      setState(() {
        _seq++;
        _results = const [];
        _searched = '';
        _loading = false;
        _failed = false;
      });
      return;
    }
    _timer = Timer(
      widget.debounce ?? const Duration(milliseconds: 450),
      () => _search(q),
    );
  }

  Future<void> _search(String q) async {
    _timer?.cancel();
    final query = q.trim();
    if (query.isEmpty) return;
    final my = ++_seq;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final r = await ref
          .read(placeSearchProvider)
          .search(query, near: widget.near);
      if (!mounted || my != _seq) return;
      setState(() {
        _results = r;
        _searched = query;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || my != _seq) return;
      setState(() {
        _results = const [];
        _searched = query;
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lang = context.lang;
    Widget body;
    if (_failed) {
      body = _Message(
        text: l.placeSearchFailed,
        action: TextButton(
          onPressed: () => _search(_ctrl.text),
          child: Text(l.retry),
        ),
      );
    } else if (_results.isEmpty && _searched.isNotEmpty && !_loading) {
      body = _Message(text: l.noPlacesFound);
    } else if (_results.isEmpty && _recent.isNotEmpty && _ctrl.text.trim().length < 2) {
      body = ListView(
        children: [
          ListTile(
            title: Text(l.recentSearches, style: Theme.of(context).textTheme.titleSmall),
            trailing: TextButton(
              key: const Key('recent-clear'),
              onPressed: _clearRecent,
              child: Text(l.clearRecent),
            ),
          ),
          for (final (i, q) in _recent.indexed)
            ListTile(
              key: Key('recent-$i'),
              leading: const Icon(Icons.history_rounded),
              title: Text(q),
              onTap: () => _runRecent(q),
            ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l.searchPlacesIntro,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      );
    } else if (_results.isEmpty) {
      body = _Message(text: l.searchPlacesIntro);
    } else {
      body = ListView.separated(
        itemCount: _results.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
        itemBuilder: (context, i) {
          final p = _results[i];
          final near = widget.near;
          return ListTile(
            key: Key('place-result-$i'),
            leading: CircleAvatar(
              backgroundColor: AppColors.lavender.withValues(alpha: 0.35),
              child: Text(p.emoji, style: const TextStyle(fontSize: 20)),
            ),
            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: p.address == null
                ? null
                : Text(p.address!, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: near == null
                ? null
                : Text(
                    formatDistance(haversineMeters(near, p.point), locale: lang),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
            onTap: () {
              unawaited(_remember(_searched.isNotEmpty ? _searched : _ctrl.text));
              Navigator.of(context).pop(p);
            },
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          key: const Key('place-search-field'),
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          maxLength: 80,
          decoration: InputDecoration(
            hintText: l.searchPlacesHint,
            border: InputBorder.none,
            counterText: '',
          ),
          onChanged: _onChanged,
          onSubmitted: _search,
        ),
        actions: [
          if (_ctrl.text.isNotEmpty)
            IconButton(
              tooltip: l.close,
              icon: const Icon(Icons.clear),
              onPressed: () {
                _ctrl.clear();
                _onChanged('');
              },
            ),
        ],
        bottom: _loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: Column(
        children: [
          Expanded(child: body),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                l.placeSearchAttribution,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🔎', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 12),
              Text(text, textAlign: TextAlign.center),
              ?action,
            ],
          ),
        ),
      );
}
