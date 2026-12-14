import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../models/measurement.dart';
import '../models/models.dart';
import '../models/photo.dart';
import '../services/photo_files.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'body_screen.dart' show DateRow;

/// Photos are resized before saving: enough detail to compare, small files.
const _maxSide = 1600.0;
const _quality = 85;

String _dateLabel(DateTime d) => DateFormat('d MMMM y').format(d);

/// Short "92,1 kg" for the weigh-in near a photo's date, if any.
String? _weightAt(TwinStore store, DateTime d) {
  final w = store.weighInNear(d);
  return w == null ? null : '${fmtNum(w.weightKg)} kg';
}

// ---------------------------------------------------------------------------
// Card on the Kilo & Ölçü tab.

class PhotosCard extends StatelessWidget {
  final TwinStore store;
  const PhotosCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final photos = store.photos;
    final canCompare = _comparablePoses(store).isNotEmpty;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'İlerleme fotoğrafları',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (photos.isNotEmpty)
                TextButton(
                  onPressed: () => _open(context, PhotosScreen(store: store)),
                  child: Text('Tümü (${photos.length})'),
                ),
            ],
          ),
          Text(
            photos.isEmpty
                ? 'Değişimini aynada değil fotoğrafta gör. 2–4 haftada bir aynı '
                      'yerde, aynı ışıkta önden, yandan ve arkadan çek. '
                      'Fotoğraflar sadece bu telefonda saklanır.'
                : 'Son fotoğraf: ${dayLabel(photos.first.date, store.now)}. '
                      'Fotoğraflar sadece bu telefonda saklanır.',
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length.clamp(0, 8),
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => _Thumb(
                  photo: photos[i],
                  width: 90,
                  onTap: () => _open(
                    context,
                    PhotoViewer(store: store, photos: photos, initial: i),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => addPhotos(context, store),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(canCompare ? 'Ekle' : 'Fotoğraf ekle'),
                ),
              ),
              if (canCompare) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _open(context, PhotoCompareScreen(store: store)),
                    icon: const Icon(Icons.compare_outlined),
                    label: const Text('Karşılaştır'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

void _open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

/// Poses that have photos on at least two different days.
List<PhotoPose> _comparablePoses(TwinStore store) => [
  for (final pose in PhotoPose.values)
    if ({
          for (final p in store.photos)
            if (p.pose == pose) dayOf(p.date),
        }.length >=
        2)
      pose,
];

class _Thumb extends StatelessWidget {
  final ProgressPhoto photo;
  final double width;
  final VoidCallback? onTap;
  final bool showPose;
  const _Thumb({
    required this.photo,
    required this.width,
    this.onTap,
    this.showPose = true,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: PhotoFiles.provider(photo.file, width: 300),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: Colors.black12,
                child: Icon(Icons.broken_image_outlined),
              ),
            ),
            if (showPose)
              Positioned(
                left: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    photo.pose.label,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Adding photos.

Future<void> addPhotos(BuildContext context, TwinStore store) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!kIsWeb)
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Kamerayla çek'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Galeriden seç'),
            subtitle: const Text('Birden fazla seçebilirsin'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (source == null) return;
  final picker = ImagePicker();
  List<XFile> files;
  try {
    if (source == ImageSource.camera) {
      final f = await picker.pickImage(
        source: source,
        maxWidth: _maxSide,
        maxHeight: _maxSide,
        imageQuality: _quality,
        preferredCameraDevice: CameraDevice.rear,
      );
      files = f == null ? [] : [f];
    } else {
      files = await picker.pickMultiImage(
        maxWidth: _maxSide,
        maxHeight: _maxSide,
        imageQuality: _quality,
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Kamera açılamadı. Kamera iznini kontrol et.'
                : 'Fotoğraflar açılamadı.',
          ),
        ),
      );
    }
    return;
  }
  if (files.isEmpty || !context.mounted) return;
  final bytes = [for (final f in files) await f.readAsBytes()];
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PhotoDetailsSheet(store: store, newImages: bytes),
  );
}

/// Date and pose for new photos, or for editing one saved photo.
class PhotoDetailsSheet extends StatefulWidget {
  final TwinStore store;
  final List<Uint8List>? newImages;
  final ProgressPhoto? existing;
  const PhotoDetailsSheet({
    super.key,
    required this.store,
    this.newImages,
    this.existing,
  });

  @override
  State<PhotoDetailsSheet> createState() => _PhotoDetailsSheetState();
}

class _PhotoDetailsSheetState extends State<PhotoDetailsSheet> {
  late DateTime _date = widget.existing?.date ?? widget.store.now;
  late List<PhotoPose> _poses = widget.existing != null
      ? [widget.existing!.pose]
      : [
          for (var i = 0; i < widget.newImages!.length; i++)
            i < 3 ? PhotoPose.values[i] : PhotoPose.other,
        ];
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final store = widget.store;
    if (widget.existing != null) {
      await store.updatePhoto(
        widget.existing!.copyWith(date: _date, pose: _poses.single),
      );
    } else {
      final imgs = widget.newImages!;
      for (var i = 0; i < imgs.length; i++) {
        await store.addPhoto(imgs[i], _date, _poses[i]);
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final n = _poses.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.existing != null
                  ? 'Fotoğrafı düzenle'
                  : n == 1
                  ? 'Fotoğrafı kaydet'
                  : '$n fotoğrafı kaydet',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Her fotoğrafın hangi açıdan çekildiğini seç.',
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
            const SizedBox(height: 12),
            DateRow(
              date: _date,
              now: widget.store.now,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: n,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 64,
                        height: 86,
                        child: Image(
                          image: widget.existing != null
                              ? PhotoFiles.provider(
                                  widget.existing!.file,
                                  width: 200,
                                )
                              : ResizeImage(
                                  MemoryImage(widget.newImages![i]),
                                  width: 200,
                                ),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final pose in PhotoPose.values)
                            ChoiceChip(
                              label: Text(pose.label),
                              selected: _poses[i] == pose,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => setState(
                                () => _poses = [..._poses]..[i] = pose,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// All photos, grouped by day.

class PhotosScreen extends StatefulWidget {
  final TwinStore store;
  const PhotosScreen({super.key, required this.store});

  @override
  State<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends State<PhotosScreen> {
  PhotoPose? _pose;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final store = widget.store;
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final shown = [
      for (final p in store.photos)
        if (_pose == null || p.pose == _pose) p,
    ];
    final days = <DateTime, List<ProgressPhoto>>{};
    for (final p in shown) {
      days.putIfAbsent(dayOf(p.date), () => []).add(p);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('İlerleme fotoğrafları'),
        actions: [
          if (_comparablePoses(store).isNotEmpty)
            IconButton(
              tooltip: 'Karşılaştır',
              icon: const Icon(Icons.compare_outlined),
              onPressed: () => _open(context, PhotoCompareScreen(store: store)),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => addPhotos(context, store),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final pose in [null, ...PhotoPose.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(pose?.label ?? 'Tümü'),
                      selected: _pose == pose,
                      onSelected: (_) => setState(() => _pose = pose),
                    ),
                  ),
              ],
            ),
          ),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: EmptyHint(
                icon: Icons.photo_outlined,
                text: 'Bu açıdan fotoğraf yok',
              ),
            ),
          for (final e in days.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
              child: Row(
                children: [
                  Text(
                    _dateLabel(e.key),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  if (_weightAt(store, e.key) case final w?)
                    Text(w, style: TextStyle(color: muted)),
                ],
              ),
            ),
            GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 3 / 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final p in e.value)
                  _Thumb(
                    photo: p,
                    width: double.infinity,
                    onTap: () => _open(
                      context,
                      PhotoViewer(
                        store: store,
                        photos: shown,
                        initial: shown.indexOf(p),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Full screen, swipe between photos, pinch to zoom.

class PhotoViewer extends StatefulWidget {
  final TwinStore store;
  final List<ProgressPhoto> photos;
  final int initial;
  const PhotoViewer({
    super.key,
    required this.store,
    required this.photos,
    required this.initial,
  });

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final _page = PageController(initialPage: widget.initial);
  late int _i = widget.initial;
  late List<ProgressPhoto> _photos = widget.photos;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  /// Picks up edits made through the details sheet.
  void _refresh() {
    final byId = {for (final p in widget.store.photos) p.id: p};
    setState(
      () => _photos = [
        for (final p in _photos)
          if (byId[p.id] != null) byId[p.id]!,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_photos.isEmpty) return const Scaffold();
    final p = _photos[_i.clamp(0, _photos.length - 1)];
    final w = _weightAt(widget.store, p.date);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _dateLabel(p.date),
              style: const TextStyle(fontSize: 17, color: Colors.white),
            ),
            Text(
              [p.pose.label, ?w].join(' · '),
              style: const TextStyle(fontSize: 12.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Düzenle',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) =>
                    PhotoDetailsSheet(store: widget.store, existing: p),
              );
              if (mounted) _refresh();
            },
          ),
          IconButton(
            tooltip: 'Sil',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirmDelete(context, 'Fotoğraf')) return;
              await widget.store.deletePhoto(p.id);
              if (!context.mounted) return;
              if (_photos.length == 1) {
                Navigator.pop(context);
              } else {
                _refresh();
                setState(() => _i = _i.clamp(0, _photos.length - 1));
              }
            },
          ),
        ],
      ),
      body: PageView.builder(
        controller: _page,
        itemCount: _photos.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (_, i) => InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Image(
              image: PhotoFiles.provider(_photos[i].file),
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Before / after.

class PhotoCompareScreen extends StatefulWidget {
  final TwinStore store;
  const PhotoCompareScreen({super.key, required this.store});

  @override
  State<PhotoCompareScreen> createState() => _PhotoCompareScreenState();
}

class _PhotoCompareScreenState extends State<PhotoCompareScreen> {
  PhotoPose? _pose;
  String? _beforeId, _afterId;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final poses = _comparablePoses(store);
    if (poses.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Karşılaştır')),
        body: const EmptyHint(
          icon: Icons.compare_outlined,
          text: 'Aynı açıdan iki farklı günde fotoğraf gerekir',
        ),
      );
    }
    final pose = poses.contains(_pose) ? _pose! : poses.first;
    final list = [
      for (final p in store.photos.reversed)
        if (p.pose == pose) p,
    ]; // oldest first
    ProgressPhoto find(String? id, ProgressPhoto fallback) =>
        list.firstWhere((p) => p.id == id, orElse: () => fallback);
    var before = find(_beforeId, list.first);
    var after = find(_afterId, list.last);
    if (after.date.isBefore(before.date)) {
      final t = before;
      before = after;
      after = t;
    }

    final days = dayOf(after.date).difference(dayOf(before.date)).inDays;
    final w0 = store.weighInNear(before.date)?.weightKg;
    final w1 = store.weighInNear(after.date)?.weightKg;
    final waist0 = store.measureNear(MeasureField.waist, before.date);
    final waist1 = store.measureNear(MeasureField.waist, after.date);
    String signed(double d, String unit) =>
        '${d > 0
            ? '+'
            : d < 0
            ? '−'
            : ''}${fmtNum(d.abs())} $unit';

    return Scaffold(
      appBar: AppBar(title: const Text('Önce / sonra')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final p in poses)
                ChoiceChip(
                  label: Text(p.label),
                  selected: p == pose,
                  onSelected: (_) => setState(() {
                    _pose = p;
                    _beforeId = _afterId = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Side(title: 'Önce', photo: before, store: store),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Side(title: 'Sonra', photo: after, store: store),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SoftCard(
            margin: EdgeInsets.zero,
            child: StatRow(
              children: [
                Stat('Süre', '$days gün'),
                Stat(
                  'Kilo',
                  w0 == null || w1 == null ? '—' : signed(w1 - w0, 'kg'),
                  color:
                      w0 != null &&
                          w1 != null &&
                          (store.profile?.gaining == true ? w1 > w0 : w1 < w0)
                      ? AppColors.good
                      : null,
                ),
                Stat(
                  'Bel',
                  waist0 == null || waist1 == null
                      ? '—'
                      : signed(waist1 - waist0, 'cm'),
                  color: waist0 != null && waist1 != null && waist1 < waist0
                      ? AppColors.good
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Önce'),
          _Strip(
            photos: list,
            selected: before,
            onPick: (p) => setState(() => _beforeId = p.id),
          ),
          const SizedBox(height: 10),
          const SectionTitle('Sonra'),
          _Strip(
            photos: list,
            selected: after,
            onPick: (p) => setState(() => _afterId = p.id),
          ),
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  final String title;
  final ProgressPhoto photo;
  final TwinStore store;
  const _Side({required this.title, required this.photo, required this.store});

  @override
  Widget build(BuildContext context) {
    final w = _weightAt(store, photo.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(
          [DateFormat('d MMM y').format(photo.date), ?w].join(' · '),
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: GestureDetector(
              onTap: () => _open(
                context,
                PhotoViewer(store: store, photos: [photo], initial: 0),
              ),
              child: Image(
                image: PhotoFiles.provider(photo.file, width: 800),
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Strip extends StatelessWidget {
  final List<ProgressPhoto> photos;
  final ProgressPhoto selected;
  final ValueChanged<ProgressPhoto> onPick;
  const _Strip({
    required this.photos,
    required this.selected,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final p = photos[i];
          final sel = p.id == selected.id;
          return Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: sel ? primary : Colors.transparent,
                    width: 3,
                  ),
                ),
                height: 72,
                child: _Thumb(
                  photo: p,
                  width: 52,
                  showPose: false,
                  onTap: () => onPick(p),
                ),
              ),
              Text(
                DateFormat('d MMM').format(p.date),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: sel ? FontWeight.w800 : FontWeight.w400,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
