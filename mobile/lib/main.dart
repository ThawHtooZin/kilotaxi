import 'package:flutter/material.dart';
import 'data/local_store.dart';
import 'design/kilo_locale.dart';
import 'driver/access_pages.dart';
import 'meter/meter_controller.dart';
import 'services/fleet_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = MeterController(LocalStore(), FleetService());
  await controller.initialize();
  runApp(KiloTaxiApp(controller: controller));
}

class KiloTaxiApp extends StatelessWidget {
  final MeterController controller;
  const KiloTaxiApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => KiloLocale(
      language: controller.settings['language'] as String? ?? 'en',
      child: MaterialApp(
        title: 'Kilo Taxi',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xff101820),
        ),
        home: RolePage(controller: controller),
      ),
    ),
  );
}
