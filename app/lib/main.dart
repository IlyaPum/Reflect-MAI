import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

const demoPoint = LatLng(55.810961, 37.500720);
final mapBounds = LatLngBounds(
  const LatLng(55.80574035399517, 37.490725100400695),
  const LatLng(55.814939102516085, 37.50709489959931),
);
const ink = Color(0xff040402);
const paper = Color(0xfff5f5f5);
const green = Color(0xff34c759);

void main() => runApp(MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: ink),
    useMaterial3: true, scaffoldBackgroundColor: paper),
  home: const ReflectDemo(),
));

enum Screen { welcome, map, camera, analysis }

class ReflectDemo extends StatefulWidget {
  const ReflectDemo({super.key});
  @override
  State<ReflectDemo> createState() => _ReflectDemoState();
}

class _ReflectDemoState extends State<ReflectDemo> {
  Screen screen = Screen.welcome;
  Uint8List? photo;
  bool located = false;
  bool picking = false;

  void open(Screen next) => setState(() => screen = next);

  Future<void> pickPhoto() async {
    if (picking) return;
    picking = true;
    try {
      final selected = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (selected == null || !mounted) return;
      await acceptPhoto(selected);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть фото. Попробуйте ещё раз.')));
    } finally { picking = false; }
  }

  Future<void> acceptPhoto(XFile selected) async {
    final bytes = await selected.readAsBytes();
    if (!mounted) return;
    setState(() { photo = bytes; screen = Screen.analysis; });
  }

  void finishAnalysis() {
    if (!mounted || screen != Screen.analysis) return;
    // MVP: the location is intentionally fixed until the visual recognition model is wired in.
    setState(() { located = true; screen = Screen.map; });
  }

  void restart() => setState(() { located = false; photo = null; });

  @override
  Widget build(BuildContext context) {
    final dark = screen == Screen.camera || screen == Screen.analysis;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(opacity: animation,
          child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .025),
            end: Offset.zero).animate(animation), child: child)),
        child: KeyedSubtree(key: ValueKey(screen), child: switch (screen) {
          Screen.welcome => welcome(),
          Screen.map => mapView(),
          Screen.camera => _CameraScreen(onBack: () => open(Screen.map),
            onCapture: acceptPhoto, onGallery: pickPhoto),
          Screen.analysis => _AnalysisScreen(photo: photo, onDone: finishAnalysis,
            onCancel: () => open(Screen.map)),
        }),
      )),
    );
  }

  Widget welcome() => ColoredBox(color: paper, child: SafeArea(child: Center(
    child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/demo/reflect-logo.png', width: 160, height: 168),
        const SizedBox(height: 32),
        const Text('Начните работу с Reflect', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Murs', fontSize: 22, height: 1.15, color: ink)),
        const SizedBox(height: 16),
        const SizedBox(width: 290, child: Text('Пешком по кампусу МАИ. Карта работает офлайн',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Color(0x99040402)))),
        const SizedBox(height: 32),
        _PillButton(label: 'Открыть карту', onPressed: () => open(Screen.map)),
      ])),
  )));

  Widget mapView() => Stack(fit: StackFit.expand, children: [
    FlutterMap(
      key: ValueKey(located),
      options: MapOptions(initialCenter: demoPoint, initialZoom: 18.3),
      children: [
        OverlayImageLayer(overlayImages: [OverlayImage(bounds: mapBounds,
          imageProvider: const AssetImage('assets/mai/mai.webp'))]),
        if (located) MarkerLayer(markers: [Marker(point: demoPoint, width: 76, height: 76,
          child: const _LocationDot())]),
      ],
    ),
    SafeArea(child: Stack(children: [
      if (located) ...[
        const Align(alignment: Alignment.topCenter, child: Padding(
          padding: EdgeInsets.only(top: 14), child: _StatusPill(label: 'Позиция определена · демо'))),
        Align(alignment: Alignment.bottomCenter, child: Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: _PillButton(label: 'Уточнить снова', onPressed: restart))),
      ] else Align(alignment: const Alignment(0, .68), child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: _PositionAlert(onCamera: () => open(Screen.camera), onGallery: pickPhoto))),
    ])),
    const Positioned(right: 10, bottom: 3, child: SafeArea(top: false,
      child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 9, color: Colors.black54)))),
  ]);
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onPressed, this.soft = false});
  final String label;
  final VoidCallback onPressed;
  final bool soft;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(backgroundColor: soft ? const Color(0x29787880) : ink,
      foregroundColor: soft ? ink : paper, minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
      shape: const StadiumBorder(), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
    child: Text(label, textAlign: TextAlign.center),
  );
}

class _PositionAlert extends StatelessWidget {
  const _PositionAlert({required this.onCamera, required this.onGallery});
  final VoidCallback onCamera, onGallery;
  @override
  Widget build(BuildContext context) => ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300),
    child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(34),
      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 48, offset: Offset(0, 8))]),
      child: ClipRRect(borderRadius: BorderRadius.circular(34), child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(
          color: const Color(0xeaffffff), borderRadius: BorderRadius.circular(34),
          border: Border.all(color: const Color(0xffeeeeee))),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8),
              child: Image.asset('assets/demo/reflect-logo.png', width: 52, height: 54))),
            const Padding(padding: EdgeInsets.fromLTRB(8, 16, 8, 8), child: Text('Уточните позицию',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ink))),
            const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 16), child: Text(
              'Снимите ближайший фасад, чтобы определить своё местоположение.',
              style: TextStyle(fontSize: 14, color: ink))),
            _PillButton(label: 'Открыть камеру', onPressed: onCamera, soft: true),
            const SizedBox(height: 10),
            _PillButton(label: 'Загрузить фото', onPressed: onGallery, soft: true),
          ]),
        ),
      )),
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    decoration: const ShapeDecoration(color: ink, shape: StadiumBorder()),
    child: Text(label, style: const TextStyle(color: paper, fontSize: 16, fontWeight: FontWeight.w500)));
}

class _LocationDot extends StatelessWidget {
  const _LocationDot();
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.4, end: 1), duration: const Duration(milliseconds: 700),
    curve: Curves.easeOutBack, builder: (context, value, child) => Transform.scale(scale: value, child: child),
    child: Stack(alignment: Alignment.center, children: [
      Container(width: 72, height: 72, decoration: const BoxDecoration(
        shape: BoxShape.circle, color: Color(0x261a73e8))),
      Container(width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle,
        color: const Color(0xff1a73e8), border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 1))])),
    ]),
  );
}

class _CameraScreen extends StatefulWidget {
  const _CameraScreen({required this.onBack, required this.onCapture, required this.onGallery});
  final VoidCallback onBack, onGallery;
  final Future<void> Function(XFile) onCapture;
  @override
  State<_CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<_CameraScreen> with WidgetsBindingObserver {
  CameraController? camera;
  bool failed = false, capturing = false;
  int generation = 0;
  @override
  void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); unawaited(start()); }
  Future<void> start() async {
    final attempt = ++generation;
    CameraController? next;
    try {
      final cameras = await availableCameras();
      if (!mounted || attempt != generation) return;
      if (cameras.isEmpty) throw StateError('No camera');
      final device = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first);
      next = CameraController(device, ResolutionPreset.high, enableAudio: false);
      await next.initialize();
      if (!mounted || attempt != generation) { await next.dispose(); return; }
      setState(() { camera = next; failed = false; });
    } catch (_) {
      await next?.dispose();
      if (mounted && attempt == generation) setState(() => failed = true);
    }
  }
  Future<void> release() async {
    ++generation;
    final previous = camera;
    camera = null;
    await previous?.dispose();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      unawaited(release());
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && camera == null) { unawaited(start()); }
  }
  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); unawaited(release()); super.dispose(); }
  Future<void> shoot() async {
    final current = camera;
    if (current == null || !current.value.isInitialized || capturing) return;
    setState(() => capturing = true);
    try {
      final file = await current.takePicture();
      if (!mounted) return;
      await widget.onCapture(file);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось сделать снимок.')));
    } finally { if (mounted) setState(() => capturing = false); }
  }
  @override
  Widget build(BuildContext context) => ColoredBox(color: ink, child: SafeArea(child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: Row(children: [
      _RoundButton(icon: Icons.chevron_left, label: 'Назад', onPressed: widget.onBack),
      const SizedBox(width: 10), const Expanded(child: Text('Ваша геолокация',
        style: TextStyle(fontFamily: 'Murs', fontSize: 22, color: Colors.white))),
    ])),
    Expanded(child: Stack(fit: StackFit.expand, children: [
      if (camera case final CameraController active when active.value.isInitialized)
        ClipRect(child: LayoutBuilder(builder: (context, constraints) {
          final portrait = constraints.maxHeight >= constraints.maxWidth;
          final ratio = portrait ? 1 / active.value.aspectRatio : active.value.aspectRatio;
          return FittedBox(fit: BoxFit.cover, child: SizedBox(width: 600, height: 600 / ratio,
            child: CameraPreview(active)));
        }))
      else Center(child: failed ? const Text('Камера недоступна', style: TextStyle(color: Colors.white70))
        : const CircularProgressIndicator(color: Colors.white)),
      Center(child: Padding(padding: const EdgeInsets.all(35), child: AspectRatio(aspectRatio: 1,
        child: CustomPaint(painter: _ScanCorners())))),
    ])),
    Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 24), child: Column(children: [
      Text(failed ? 'Загрузите фотографию фасада' : 'Наведите камеру на фасад',
        style: const TextStyle(color: Colors.white60, fontSize: 16), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _RoundButton(icon: Icons.photo_library_outlined, label: 'Загрузить фото', onPressed: widget.onGallery),
        const SizedBox(width: 32),
        Semantics(button: true, label: 'Сделать снимок', child: GestureDetector(
          onTap: camera != null && !capturing ? shoot : null,
          child: Container(width: 64, height: 64, padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white)),
            child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle,
              color: camera != null && !capturing ? Colors.white : Colors.white38))))),
        const SizedBox(width: 80),
      ]),
    ])),
  ])));
}

class _ScanCorners extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xffff302d)..strokeWidth = 3..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    final l = math.min(56.0, size.width * .18);
    const r = 16.0;
    for (final dx in [0.0, size.width]) {
      for (final dy in [0.0, size.height]) {
        final sx = dx == 0 ? 1.0 : -1.0, sy = dy == 0 ? 1.0 : -1.0;
        final path = Path()..moveTo(dx, dy + sy*l)..lineTo(dx, dy + sy*r)
          ..quadraticBezierTo(dx, dy, dx + sx*r, dy)..lineTo(dx + sx*l, dy);
        canvas.drawPath(path, p);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _ScanCorners oldDelegate) => false;
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onPressed, this.light = false});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool light;
  @override
  Widget build(BuildContext context) => IconButton.filled(onPressed: onPressed, tooltip: label,
    style: IconButton.styleFrom(backgroundColor: light ? Colors.white : const Color(0x1cffffff),
      foregroundColor: light ? ink : Colors.white, fixedSize: const Size(48, 48)), icon: Icon(icon));
}

class _AnalysisScreen extends StatefulWidget {
  const _AnalysisScreen({required this.photo, required this.onDone, required this.onCancel});
  final Uint8List? photo;
  final VoidCallback onDone, onCancel;
  @override
  State<_AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<_AnalysisScreen> with SingleTickerProviderStateMixin {
  late final AnimationController progress;
  @override
  void initState() {
    super.initState();
    progress = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))
      ..addStatusListener((status) { if (status == AnimationStatus.completed) widget.onDone(); })
      ..forward();
  }
  @override
  void dispose() { progress.dispose(); super.dispose(); }
  void toggle() => setState(() { if (progress.isAnimating) { progress.stop(); } else { progress.forward(); } });
  void cancel() { progress.stop(); widget.onCancel(); }
  @override
  Widget build(BuildContext context) => ColoredBox(color: ink, child: SafeArea(child: Column(children: [
    Expanded(child: AnimatedBuilder(animation: progress, builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        child: ConstrainedBox(constraints: BoxConstraints(minHeight: math.max(0.0, constraints.maxHeight-40)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(width: 263, height: 263, child: Stack(alignment: Alignment.center, children: [
              Transform.scale(scale: 1 + .025 * math.sin(progress.value * math.pi * 6),
                child: Image.asset('assets/demo/orb.webp', width: 263, height: 263, fit: BoxFit.contain)),
              const Text('Изучаю снимок', style: TextStyle(fontFamily: 'Murs', fontSize: 18, color: Colors.white)),
            ])),
            const SizedBox(height: 22),
            _step('Обработка фото', 'Изучаю фасады зданий', 0),
            const SizedBox(height: 24),
            _step('Поиск места', 'Сравниваю снимок с базой данных', 1),
            const SizedBox(height: 24),
            _step('Определение координат', 'Демонстрационный результат', 2),
          ]),
        ),
      ),
    ))),
    Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 20), child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      _RoundButton(icon: progress.isAnimating ? Icons.pause : Icons.play_arrow, label: progress.isAnimating ? 'Пауза' : 'Продолжить', onPressed: toggle, light: true),
      const SizedBox(width: 14), _RoundButton(icon: Icons.close, label: 'Отменить', onPressed: cancel),
    ])),
  ])));
  Widget _step(String title, String subtitle, int index) {
    final done = progress.value >= (index + 1) / 3;
    final active = !done && progress.value >= index / 3;
    return Row(children: [
      AnimatedContainer(duration: const Duration(milliseconds: 200), width: 40, height: 40,
        decoration: BoxDecoration(shape: BoxShape.circle, color: done ? green : const Color(0xff202020)),
        child: done ? const Icon(Icons.check, color: Colors.white, size: 20)
          : active ? Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(
            value: (progress.value * 3 - index).clamp(0, 1).toDouble(), color: Colors.white, strokeWidth: 2)))
          : const Icon(Icons.more_horiz, color: Colors.white38, size: 20)),
      const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
        const SizedBox(height: 4), Text(subtitle, style: const TextStyle(fontSize: 13, color: Color(0xff999999))),
      ])),
    ]);
  }
}
