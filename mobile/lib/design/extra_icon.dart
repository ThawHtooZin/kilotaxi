import 'package:flutter/material.dart';

class ExtraIcon extends StatelessWidget {
  final String? name;
  final double size;
  final Color color;
  const ExtraIcon(this.name, {super.key, this.size = 22, required this.color});

  @override
  Widget build(BuildContext context) {
    final icon = switch (name) {
      'passenger' => Icons.group_outlined,
      'luggage' => Icons.luggage_outlined,
      'airport' => Icons.flight_outlined,
      'pet' => Icons.pets_outlined,
      'highway' => Icons.route_outlined,
      'bridge' => Icons.water_outlined,
      'night' => Icons.nightlight_outlined,
      'demand' => Icons.payments_outlined,
      _ => Icons.add_circle_outline,
    };
    return Icon(icon, size: size, color: color);
  }
}
