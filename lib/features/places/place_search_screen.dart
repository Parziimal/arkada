import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../core/geo/geo.dart';
import '../../core/places/place.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/frequent_places.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';

String placeCategoryLabel(AppLocalizations l, PlaceCategory c) => switch (c) {
      PlaceCategory.cafe => l.placeCategoryCafe,
      PlaceCategory.food => l.placeCategoryFood,
      PlaceCategory.dessert => l.placeCategoryDessert,
      PlaceCategory.bar => l.placeCategoryBar,
      PlaceCategory.park => l.placeCategoryPark,
      PlaceCategory.cinema => l.placeCategoryCinema,
    };

/// Yer arama ekranı: yazdıkça (kısa bir beklemeyle) arar, sonuçları yakından
/// uzağa listeler; yazmadan kategoriyle de arar (☕ kafe, 🌳 park…). Seçilen
/// yeri [Navigator.pop] ile döner. DECISIONS D51, D56.
class PlaceSearchScreen extends ConsumerStatefulWidget {
  const PlaceSearchScreen({
    super.key,
    this.near,
    this.mapCenter,
    this.mapArea,
    this.debounce,
  });

  /// Konumum (yoksa harita merkezi). Mesafeler buna göre yazılır.
  final GeoPoint? near;

  /// Haritanın o an gösterdiği yer. Konumumdan uzaksa (başka semtte buluşma
  /// planlarken) arama varsayılan olarak orada yapılır; kullanıcı
  /// "Yakınımda" ile değiştirebilir.
  final GeoPoint? mapCenter;
  final GeoBounds? mapArea;

  /// Harita merkezi konumumdan bu kadar uzaksa iki seçenek gösterilir.
  static const scopeMinDistanceM = 1000.0;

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
  PlaceCategory? _category;
  late bool _inMapArea;

  /// Son aramalar yalnız bu telefonda tutulur (D51).
  static const recentKey = 'recentPlaceSearches';
  static const maxRecent = 6;
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    _recent = ref.read(sharedPrefsProvider).getStringList(recentKey) ?? const [];
    _inMapArea = widget.mapCenter != null &&
        (widget.near == null || _showScope);
  }

  /// "Yakınımda / Haritadaki bölgede" seçimi yalnız ikisi gerçekten farklıysa.
  bool get _showScope {
    final me = widget.near, map = widget.mapCenter;
    return me != null &&
        map != null &&
        haversineMeters(me, map) > PlaceSearchScreen.scopeMinDistanceM;
  }

  /// Aramanın merkezi: harita bölgesi seçiliyse harita merkezi, değilse ben.
  GeoPoint? get _anchor =>
      _inMapArea ? (widget.mapCenter ?? widget.near) : (widget.near ?? widget.mapCenter);

  void _setScope(bool inMap) {
    if (inMap == _inMapArea) return;
    setState(() => _inMapArea = inMap);
    final c = _category;
    if (c != null) {
      _searchCategory(c);
    } else if (_ctrl.text.trim().length >= 2) {
      _search(_ctrl.text);
    }
  }

  void _toggleCategory(PlaceCategory c) {
    _timer?.cancel();
    if (_category == c) {
      setState(() {
        _seq++;
        _category = null;
        _results = const [];
        _searched = '';
        _loading = false;
        _failed = false;
      });
      return;
    }
    _ctrl.clear();
    _searchCategory(c);
  }

  Future<void> _searchCategory(PlaceCategory c) async {
    final anchor = _anchor;
    if (anchor == null) return;
    final my = ++_seq;
    setState(() {
      _category = c;
      _loading = true;
      _failed = false;
    });
    try {
      final r = await ref.read(placeSearchProvider).nearby(
            c,
            near: anchor,
            area: _inMapArea ? widget.mapArea : null,
          );
      if (!mounted || my != _seq) return;
      setState(() {
        _results = r;
        _searched = c.name;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || my != _seq) return;
      setState(() {
        _results = const [];
        _searched = c.name;
        _loading = false;
        _failed = true;
      });
    }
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
    if (q.isNotEmpty && _category != null) setState(() => _category = null);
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
      _category = null;
      _loading = true;
      _failed = false;
    });
    try {
      final r = await ref
          .read(placeSearchProvider)
          .search(query, near: _anchor);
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
    final top = ref.watch(topPlaceProvider);
    Widget body;
    if (_failed) {
      body = _Message(
        text: l.placeSearchFailed,
        action: TextButton(
          onPressed: () {
            final c = _category;
            c != null ? _searchCategory(c) : _search(_ctrl.text);
          },
          child: Text(l.retry),
        ),
      );
    } else if (_results.isEmpty && _searched.isNotEmpty && !_loading) {
      body = _Message(text: l.noPlacesFound);
    } else if (_results.isEmpty &&
        (_recent.isNotEmpty || top != null) &&
        _category == null &&
        _ctrl.text.trim().length < 2) {
      body = ListView(
        children: [
          // En sık yol tarifi alınan yer (D148): tek dokunuşla aranır.
          if (top != null)
            ListTile(
              key: const Key('frequent-place'),
              leading: const Icon(Icons.star_rounded),
              title: Text(top, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(l.frequentPlace),
              onTap: () => _runRecent(top),
            ),
          if (_recent.isNotEmpty)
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
      final list = ListView.separated(
        itemCount: _results.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
        itemBuilder: (context, i) {
          final p = _results[i];
          final near = widget.near ?? _anchor;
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
              if (_category == null) {
                unawaited(_remember(_searched.isNotEmpty ? _searched : _ctrl.text));
              }
              Navigator.of(context).pop(p);
            },
          );
        },
      );
      // Sonuçların hepsi haritada (D121): ör. yakındaki bütün kafeler.
      body = _results.length < 2
          ? list
          : Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8, top: 4),
                    child: TextButton.icon(
                      key: const Key('places-on-map'),
                      icon: const Icon(Icons.map_outlined),
                      label: Text(l.showResultsOnMap(_results.length)),
                      onPressed: () {
                        if (_category == null) {
                          unawaited(_remember(_searched.isNotEmpty ? _searched : _ctrl.text));
                        }
                        Navigator.of(context).pop(PlaceResults(_results, category: _category));
                      },
                    ),
                  ),
                ),
                Expanded(child: list),
              ],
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
          // Çipler en az 48 dp dokunma alanıyla (erişilebilirlik, D57).
          SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              children: [
                for (final c in PlaceCategory.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      key: Key('category-${c.name}'),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      avatar: Text(c.emoji),
                      label: Text(placeCategoryLabel(l, c)),
                      selected: _category == c,
                      showCheckmark: false,
                      onSelected: _anchor == null ? null : (_) => _toggleCategory(c),
                    ),
                  ),
              ],
            ),
          ),
          if (_showScope)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('scope-near'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    avatar: const Icon(Icons.near_me_rounded, size: 18),
                    label: Text(l.searchScopeNearMe),
                    selected: !_inMapArea,
                    showCheckmark: false,
                    onSelected: (_) => _setScope(false),
                  ),
                  ChoiceChip(
                    key: const Key('scope-map'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    avatar: const Icon(Icons.map_outlined, size: 18),
                    label: Text(l.searchScopeMapArea),
                    selected: _inMapArea,
                    showCheckmark: false,
                    onSelected: (_) => _setScope(true),
                  ),
                ],
              ),
            ),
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
