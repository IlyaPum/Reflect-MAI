import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

const demoPoint = LatLng(55.810961, 37.500720);
final mapBounds = LatLngBounds(
  const LatLng(55.80574035399517, 37.490725100400695),
  const LatLng(55.814939102516085, 37.50709489959931),
);

void main() => runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: ReflectDemo()));

enum Screen { welcome, map, camera, analysis }

class ReflectDemo extends StatefulWidget {
  const ReflectDemo({super.key});

  @override
  State<ReflectDemo> createState() => _ReflectDemoState();
}

class _ReflectDemoState extends State<ReflectDemo> {
  MapController controller = MapController();
  Screen screen = Screen.welcome;
  Uint8List? photo;
  bool located = false;

  Future<void> pickPhoto() async {
    final selected = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (selected == null || !mounted) return;
    final bytes = await selected.readAsBytes();
    if (!mounted) return;
    setState(() { photo = bytes; screen = Screen.analysis; });
    await Future<void>.delayed(const Duration(milliseconds: 2600));
    if (!mounted) return;
    setState(() { located = true; controller = MapController(); screen = Screen.map; });
  }

  void open(Screen next) => setState(() {
    if (next == Screen.map && screen != Screen.map) controller = MapController();
    screen = next;
  });

  Widget button(String title, VoidCallback action) => SizedBox(
    height: 52, width: double.infinity,
    child: FilledButton(
      onPressed: action,
      style: FilledButton.styleFrom(backgroundColor: const Color(0xff111111)),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(title), const Icon(Icons.arrow_forward),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: switch (screen) {
      Screen.welcome => welcome(),
      Screen.map => mapView(),
      Screen.camera => cameraView(),
      Screen.analysis => analysisView(),
    },
  );

  Widget welcome() => Container(
    color: const Color(0xfff7f7f5),
    child: Stack(children: [
      const Align(alignment: Alignment(0, -0.5), child: Icon(Icons.navigation, size: 130)),
      Positioned(left: 40, right: 40, bottom: 105, child: Column(children: [
        const Text('Начните работу с Reflect', textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Murs', fontSize: 27, height: 1.05)),
        const SizedBox(height: 17),
        const Text('Определите своё местоположение по фотографии. Карта работает без GPS.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Color(0xff5a5b5d))),
        const SizedBox(height: 31),
        button('Открыть карту', () => open(Screen.map)),
      ])),
    ]),
  );

  Widget mapView() => Stack(children: [
    FlutterMap(
      mapController: controller,
      options: MapOptions(initialCenter: demoPoint, initialZoom: located ? 18.3 : 16.9),
      children: [
        OverlayImageLayer(overlayImages: [OverlayImage(
          bounds: mapBounds,
          imageProvider: const AssetImage('assets/mai/mai.webp'),
        )]),
        if (located) MarkerLayer(markers: [Marker(
          point: demoPoint, width: 42, height: 42,
          child: Container(decoration: BoxDecoration(
            shape: BoxShape.circle, color: Colors.white,
            border: Border.all(color: const Color(0xff42d4a0), width: 5),
            boxShadow: const [BoxShadow(color: Color(0x6642d4a0), blurRadius: 16, spreadRadius: 8)],
          )),
        )]),
      ],
    ),
    Positioned(left: 18, right: 18, top: 45, child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [pill('Reflect', title: true), pill('● Карта офлайн', green: true)],
    )),
    Positioned(right: 18, bottom: 310, child: Column(children: [
      zoom(Icons.add, 1), const SizedBox(height: 7), zoom(Icons.remove, -1),
    ])),
    Positioned(left: 16, right: 16, bottom: 22, child: Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(27),
        boxShadow: const [BoxShadow(color: Color(0x28000000), blurRadius: 24)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(located ? 'ПОЗИЦИЯ ОПРЕДЕЛЕНА' : 'ВАША ГЕОЛОКАЦИЯ',
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
            letterSpacing: 1.3, color: Color(0xff3d926d))),
        const SizedBox(height: 10),
        Text(located ? 'Третий корпус МАИ' : 'Где вы находитесь?',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Text(located ? '55.810961, 37.500720 · по фотографии' :
          'Сфотографируйте ориентир, и Reflect покажет точку на карте.',
          style: const TextStyle(fontSize: 13, color: Color(0xff65676a))),
        const SizedBox(height: 20),
        button(located ? 'Другое фото' : 'Определить по фото', () => open(Screen.camera)),
      ]),
    )),
    const Positioned(right: 20, bottom: 3, child: Text('© OpenStreetMap contributors',
      style: TextStyle(fontSize: 8, color: Colors.black54))),
  ]);

  Widget cameraView() => Stack(fit: StackFit.expand, children: [
    photo == null ? Image.asset('assets/demo/demo-photo.webp', fit: BoxFit.cover) :
      Image.memory(photo!, fit: BoxFit.cover),
    const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0x99000000), Colors.transparent, Color(0xcc000000)],
      stops: [0, .35, 1],
    ))),
    Positioned(top: 43, left: 20, child: Row(children: [
      IconButton(onPressed: () => open(Screen.map), icon: const Icon(Icons.arrow_back, color: Colors.white)),
      const SizedBox(width: 14),
      const Text('Ваша геолокация', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
    ])),
    Center(child: Container(width: 320, height: 380, decoration: BoxDecoration(
      border: Border.all(color: const Color(0xffff544f), width: 3),
      borderRadius: BorderRadius.circular(16),
    ))),
    Positioned(left: 0, right: 0, bottom: 45, child: Column(children: [
      const Text('Наведите камеру на фасад', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
      const SizedBox(height: 7),
      const Text('Выберите готовый снимок', style: TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 25),
      InkWell(onTap: pickPhoto, customBorder: const CircleBorder(), child: Container(
        width: 72, height: 72, decoration: BoxDecoration(
          shape: BoxShape.circle, color: Colors.white,
          border: Border.all(color: Colors.white, width: 4),
        ),
      )),
    ])),
  ]);

  Widget analysisView() => Container(
    color: Colors.black,
    child: Stack(children: [
      Align(alignment: const Alignment(0, -0.5),
        child: Image.asset('assets/demo/orb.webp', width: 280, height: 280)),
      Positioned(left: 35, right: 35, top: MediaQuery.sizeOf(context).height * .51,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Изучаю снимок', style: TextStyle(fontFamily: 'Murs', fontSize: 25, color: Colors.white)),
          const SizedBox(height: 10),
          const Text('Сопоставляю фотографию с базой визуальных ориентиров',
            style: TextStyle(fontSize: 13, color: Color(0xffc1c2cc))),
          const SizedBox(height: 27),
          const LinearProgressIndicator(minHeight: 5, color: Color(0xffff675b)),
          const SizedBox(height: 32),
          for (final step in ['Обработка фото', 'Поиск места', 'Определение координат'])
            Padding(padding: const EdgeInsets.only(bottom: 19),
              child: Text('✓   $step', style: const TextStyle(fontSize: 14, color: Colors.white70))),
        ])),
    ]),
  );

  Widget pill(String text, {bool title = false, bool green = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24),
      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 15)]),
    child: Text(text, style: TextStyle(fontFamily: title ? 'Murs' : null,
      fontSize: title ? 17 : 10, fontWeight: FontWeight.bold,
      color: green ? const Color(0xff2d8e68) : Colors.black)),
  );

  Widget zoom(IconData icon, double change) => Material(
    color: Colors.white, shape: const CircleBorder(), elevation: 3,
    child: IconButton(onPressed: () => controller.move(
      controller.camera.center, controller.camera.zoom + change), icon: Icon(icon)),
  );
}
