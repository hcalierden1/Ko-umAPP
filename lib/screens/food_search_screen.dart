import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../logic/food_search.dart';
import '../models/food_item.dart';
import '../services/open_food_facts.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _amber = Color(0xFFE0A100);

/// Search-as-you-type over USDA basics, Open Food Facts products, recent
/// foods and home dishes; pops with a [FoodItem].
class FoodSearchScreen extends StatefulWidget {
  final OpenFoodFacts api;
  final bool startWithScanner;
  final List<FoodItem> recent;
  const FoodSearchScreen({
    super.key,
    required this.api,
    this.startWithScanner = false,
    this.recent = const [],
  });

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  final _q = TextEditingController();
  late final FoodSearchController _search = FoodSearchController(
    api: widget.api,
    recent: () => widget.recent,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );
  bool _lookingUp = false;
  String? _barcodeError;

  @override
  void initState() {
    super.initState();
    if (widget.startWithScanner) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _q.dispose();
    super.dispose();
  }

  bool _isBarcode(String s) => RegExp(r'^\d{8,14}$').hasMatch(s.trim());

  void _changed(String text) {
    _barcodeError = null;
    if (_isBarcode(text)) {
      setState(() {});
      return;
    }
    _search.setQuery(text);
  }

  void _submit() {
    final q = _q.text.trim();
    if (_isBarcode(q)) {
      _lookup(q);
    } else {
      _search.submit();
    }
  }

  Future<void> _pick(FoodItem f) async {
    if (f.check == KcalCheck.inconsistent) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded, color: AppColors.warn),
          title: const Text('Kalori bilgisi tutarsız'),
          content: Text(
            '${f.checkNote}\n\nPaketin etiketindeki değeri '
            'kontrol edip kaloriyi elle düzeltmeni öneririm.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Etiketle düzelteceğim'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (mounted) Navigator.pop(context, f);
  }

  Future<void> _lookup(String code) async {
    setState(() {
      _lookingUp = true;
      _barcodeError = null;
    });
    try {
      final p = await widget.api.byBarcode(code);
      if (!mounted) return;
      if (p == null) {
        _barcodeError =
            'Bu barkod ($code) Open Food Facts\'te yok ya da kalori '
            'bilgisi girilmemiş. Ürünü adıyla arayabilir veya kaloriyi '
            'etiketten elle yazabilirsin.';
      } else {
        await _pick(p);
      }
    } on OffException catch (e) {
      _barcodeError = e.message;
    } finally {
      if (mounted) setState(() => _lookingUp = false);
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScanScreen()),
    );
    if (code != null && mounted) {
      _q.text = code;
      await _lookup(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final r = _search.results;
    final barcode = _isBarcode(_q.text);
    final typed = _q.text.trim().isNotEmpty && !barcode;
    final error = _barcodeError ?? _search.error;
    return Scaffold(
      appBar: AppBar(title: const Text('Yiyecek ara')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _q,
                    autofocus: !widget.startWithScanner,
                    textInputAction: TextInputAction.search,
                    onChanged: _changed,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText: 'Örn. yumurta, çikolatalı gofret, 8690…',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _q.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Temizle',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _q.clear();
                                _changed('');
                              },
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Barkod okut',
                  onPressed: _scan,
                  icon: const Icon(Icons.qr_code_scanner),
                ),
              ],
            ),
          ),
          if (_lookingUp || (typed && _search.loading))
            const LinearProgressIndicator(minHeight: 2)
          else
            const SizedBox(height: 2),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      error,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.warn),
                    ),
                  ),
                if (barcode && !_lookingUp && _barcodeError == null)
                  FilledButton.icon(
                    onPressed: () => _lookup(_q.text.trim()),
                    icon: const Icon(Icons.qr_code),
                    label: Text('${_q.text.trim()} barkodunu bul'),
                  ),
                if (!typed && !barcode)
                  const EmptyHint(
                    icon: Icons.local_grocery_store_outlined,
                    text:
                        'Yazmaya başla, sonuçlar her harfte süzülür.\n'
                        'Paketli ürünler için barkodu da okutabilirsin.',
                  ),
                if (typed) ...[
                  _Section('Son yediklerin', r.recent, onTap: _pick),
                  _Section(
                    'Türk yemekleri · ev tarifinden hesaplandı',
                    r.dishes,
                    onTap: _pick,
                  ),
                  _Section(
                    'Temel besinler · USDA laboratuvar verisi',
                    r.usda,
                    onTap: _pick,
                  ),
                  _Section(
                    'Paketli ürünler · Open Food Facts',
                    r.products,
                    onTap: _pick,
                    trailing: _search.loading ? 'aranıyor…' : null,
                  ),
                  if (r.isEmpty && !_search.loading && error == null)
                    const EmptyHint(
                      icon: Icons.search_off,
                      text: 'Sonuç yok. Farklı ya da daha kısa yazmayı dene.',
                    ),
                  if (r.hidden > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        '${r.hidden} ürün, etiketteki kalori kendi besin '
                        'değerleriyle çeliştiği için gösterilmedi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                ],
                const SizedBox(height: 18),
                _Legend(muted: muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<FoodItem> items;
  final void Function(FoodItem) onTap;
  final String? trailing;
  const _Section(this.title, this.items, {required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && trailing == null) return const SizedBox.shrink();
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (trailing != null)
                Text(trailing!, style: TextStyle(fontSize: 12, color: muted)),
            ],
          ),
        ),
        for (final f in items) _FoodTile(f, onTap: () => onTap(f)),
      ],
    );
  }
}

class _FoodTile extends StatelessWidget {
  final FoodItem f;
  final VoidCallback onTap;
  const _FoodTile(this.f, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final per100 = f.kcalPer100;
    final sub = [
      if (f.brand.isNotEmpty) f.brand,
      if (f.quantity.isNotEmpty) f.quantity,
      if (f.source == FoodSource.usda && f.portions.isNotEmpty)
        '${f.portions.first.$1} = ${fmtNum(f.portions.first.$2)} g',
      if (f.source == FoodSource.dish && f.portions.isNotEmpty)
        '${f.portions.first.$1} ≈ ${fmtInt(f.kcalPer100! * f.portions.first.$2 / 100)} kcal',
      if (f.source == FoodSource.off && f.servingGrams != null)
        'porsiyon ${fmtNum(f.servingGrams!)} g',
    ].join(' · ');
    final showBadge = f.source == FoodSource.usda || f.source == FoodSource.off;
    final state = f.source == FoodSource.usda ? weightState(f.name) : null;
    final ok = f.check == KcalCheck.verified;
    return SoftCard(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      onTap: onTap,
      child: Row(
        children: [
          if (showBadge) ...[
            Tooltip(
              message: f.checkNote,
              child: Icon(
                ok ? Icons.verified : Icons.help_outline,
                size: 20,
                color: ok ? AppColors.good : _amber,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  f.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (sub.isNotEmpty || state != null)
                  Text.rich(
                    TextSpan(
                      children: [
                        if (state != null)
                          TextSpan(
                            text: sub.isEmpty ? state.$1 : '${state.$1} · ',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: state.$2,
                            ),
                          ),
                        TextSpan(text: sub),
                      ],
                    ),
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                fmtInt(per100 ?? (f.portionKcal ?? 0).toDouble()),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                per100 != null ? 'kcal/100 g' : 'kcal/porsiyon',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color muted;
  const _Legend({required this.muted});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 11, color: muted, height: 1.4);
    Widget row(IconData i, Color c, String t) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(i, size: 14, color: c),
          const SizedBox(width: 6),
          Expanded(child: Text(t, style: style)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row(
          Icons.verified,
          AppColors.good,
          'Doğrulandı: USDA laboratuvar ölçümü ya da etiketteki kalori kendi '
          'protein/karbonhidrat/yağ değerleriyle uyumlu.',
        ),
        row(
          Icons.help_outline,
          _amber,
          'Doğrulanamadı: etikette makro bilgisi eksik ya da değer benzer ürünlerden çok farklı; paketle karşılaştır.',
        ),
        Text(
          'Kaynaklar: USDA FoodData Central (kamu malı), Open Food Facts '
          '(ODbL). Etiketiyle çelişen ürünler listelenmez.',
          style: style,
        ),
      ],
    );
  }
}

/// Camera barcode scanner; pops with the first EAN/UPC code it reads.
class BarcodeScanScreen extends StatefulWidget {
  const BarcodeScanScreen({super.key});

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  final _ctrl = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );
  bool _done = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Barkodu okut',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Fener',
            onPressed: _ctrl.toggleTorch,
            icon: const Icon(Icons.flashlight_on_outlined),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _ctrl,
            onDetect: (capture) {
              if (_done) return;
              for (final b in capture.barcodes) {
                final v = b.rawValue;
                if (v != null && v.isNotEmpty) {
                  _done = true;
                  Navigator.pop(context, v);
                  return;
                }
              }
            },
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Kamera açılamadı (${error.errorCode.name}).\n'
                  'Kamera iznini kontrol et ya da barkod numarasını arama '
                  'kutusuna yaz.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 280,
              height: 160,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 40,
            child: Text(
              'Barkodu çerçevenin içine getir',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether a generic food's values are for raw or cooked weight, read from
/// its name, so the user knows what to put on the scale.
(String, Color)? weightState(String name) {
  final n = name.toLowerCase();
  if (n.contains('(çiğ')) return ('ÇİĞ AĞIRLIK', const Color(0xFF2E7D32));
  const cooked = ['pişmiş', 'haşlanmış', 'ızgara', 'kızarmış', 'fırında'];
  if (cooked.any(n.contains)) {
    return ('PİŞMİŞ AĞIRLIK', const Color(0xFFB26A00));
  }
  return null;
}
