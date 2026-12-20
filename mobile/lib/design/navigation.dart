import 'package:flutter/widgets.dart';

Route<void> kiloRoute(Widget page) => PageRouteBuilder<void>(
  pageBuilder: (_, animation, secondaryAnimation) => page,
  transitionsBuilder: (_, animation, secondaryAnimation, child) =>
      FadeTransition(opacity: animation, child: child),
  transitionDuration: const Duration(milliseconds: 180),
);

String friendlyError(Object error) {
  final message = error.toString().replaceFirst('Exception: ', '');
  if (message.contains('SocketException') ||
      message.contains('TimeoutException') ||
      message.contains('ClientException')) {
    return 'Cannot reach the fleet server. Check your connection and API address.';
  }
  return message;
}
