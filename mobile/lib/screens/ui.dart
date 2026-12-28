import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import '../meter/meter_controller.dart';

const _my = <String, String>{
  'Meter': 'မီတာ',
  'History': 'မှတ်တမ်း',
  'Earnings': 'ဝင်ငွေ',
  'Settings': 'ဆက်တင်များ',
  'Kilo Taxi': 'ကီလို တက္ကစီ',
  'Current fare': 'လက်ရှိ ယာဉ်စီးခ',
  'Starting fare': 'စတင်ခ',
  'Start trip': 'ခရီးစရန်',
  'Pause': 'ခေတ္တရပ်ရန်',
  'Resume': 'ပြန်စရန်',
  'Finish': 'ခရီးဆုံးရန်',
  'Cancel trip': 'ခရီးဖျက်ရန်',
  'Additional charge': 'အပိုကြေး',
  'Distance': 'အကွာအဝေး',
  'Duration': 'ကြာချိန်',
  'Waiting': 'စောင့်ချိန်',
  'Speed': 'အမြန်နှုန်း',
  'GPS status': 'GPS အခြေအနေ',
  'Route map': 'ခရီးလမ်းမြေပုံ',
  'Waiting for GPS': 'GPS ကို စောင့်နေသည်',
  'Paused': 'ခေတ္တရပ်ထားသည်',
  'GPS idle': 'GPS ပိတ်ထားသည်',
  'GPS unavailable': 'GPS မရနိုင်ပါ',
  'Low GPS accuracy': 'GPS တိကျမှုနည်းသည်',
  'Trip recovered. Resume when ready.':
      'ခရီးကို ပြန်ရပါပြီ။ အဆင်သင့်လျှင် ပြန်စပါ။',
  'GPS jump ignored': 'မမှန်သော GPS ကို ကျော်ထားသည်',
  'Local storage unavailable': 'ဒေတာသိမ်းမရပါ',
  'Trip summary': 'ခရီးအကျဉ်းချုပ်',
  'Trip details': 'ခရီးအသေးစိတ်',
  'Total fare': 'စုစုပေါင်း ယာဉ်စီးခ',
  'Base fare': 'အခြေခံခ',
  'Distance charge': 'အကွာအဝေးခ',
  'Waiting charge': 'စောင့်ဆိုင်းခ',
  'Charge per waiting minute': 'စောင့်ဆိုင်းခ တစ်မိနစ်နှုန်း',
  'Resume driving': 'ခရီးဆက်မောင်းရန်',
  'Waiting during trip': 'ခရီးစဉ်အတွင်း စောင့်နေသည်',
  'Extras': 'အပိုကြေးများ',
  'Minimum / rounding': 'အနည်းဆုံးခ / အဝိုင်းကိန်း',
  'Fare adjustment': 'ယာဉ်စီးခ ညှိနှိုင်းမှု',
  'Share receipt': 'ပြေစာမျှဝေရန်',
  'Print receipt': 'ပြေစာထုတ်ရန်',
  'Saved locally': 'ဖုန်းတွင် သိမ်းထားသည်',
  'Cancel': 'ပယ်ဖျက်ရန်',
  'Save': 'သိမ်းရန်',
  'Delete': 'ဖျက်ရန်',
  'Confirm': 'အတည်ပြုရန်',
  'Label': 'အမည်',
  'Amount (MMK)': 'ပမာဏ (ကျပ်)',
  'Add': 'ထည့်ရန်',
  'Close': 'ပိတ်ရန်',
  'Search trips': 'ခရီးရှာရန်',
  'All dates': 'ရက်အားလုံး',
  'No trips yet': 'ခရီးမှတ်တမ်း မရှိသေးပါ',
  'Today': 'ယနေ့',
  'Week': 'တစ်ပတ်',
  'Month': 'တစ်လ',
  'Custom': 'စိတ်ကြိုက်',
  'Total revenue': 'စုစုပေါင်းဝင်ငွေ',
  'Trips': 'ခရီးများ',
  'Revenue chart': 'ဝင်ငွေဇယား',
  'Fare configuration': 'ယာဉ်စီးခ သတ်မှတ်ရန်',
  'Driver profile': 'ယာဉ်မောင်း ကိုယ်ရေးအချက်အလက်',
  'Vehicle information': 'ယာဉ်အချက်အလက်',
  'Receipt & printer': 'ပြေစာနှင့် ပရင်တာ',
  'Preferences': 'နှစ်သက်ရာ ဆက်တင်များ',
  'Fleet connection': 'ယာဉ်အုပ်စု ချိတ်ဆက်မှု',
  'Passenger screen': 'ခရီးသည် မျက်နှာပြင်',
  'Help & about': 'အကူအညီနှင့် အကြောင်း',
  'Name': 'အမည်',
  'Phone': 'ဖုန်း',
  'Vehicle model': 'ယာဉ်မော်ဒယ်',
  'Registration': 'ယာဉ်နံပါတ်',
  'Taxi group': 'တက္ကစီအဖွဲ့',
  'Preset name': 'နှုန်းထားအမည်',
  'Rate per km': 'တစ်ကီလိုနှုန်း',
  'Rate per minute': 'တစ်မိနစ်နှုန်း',
  'Minimum fare': 'အနည်းဆုံးခ',
  'Waiting threshold (km/h)': 'စောင့်ချိန် အမြန်နှုန်း (km/h)',
  'Rounding (MMK)': 'အဝိုင်းကိန်း (ကျပ်)',
  'Language': 'ဘာသာစကား',
  'Dark mode': 'အမှောင်ပုံစံ',
  'Screen wake lock': 'မျက်နှာပြင် ဖွင့်ထားရန်',
  'Sound': 'အသံ',
  'Backup': 'အရန်သိမ်းရန်',
  'Restore backup': 'အရန်မှ ပြန်ယူရန်',
  'Receipt header': 'ပြေစာ ခေါင်းစီး',
  'Receipt footer': 'ပြေစာ အောက်ခြေ',
  'Printer device': 'ပရင်တာစက်',
  'Scan printers': 'ပရင်တာ ရှာရန်',
  'Test print': 'စမ်းသပ်ပုံနှိပ်ရန်',
  'Refresh fleet settings': 'အဖွဲ့ဆက်တင် ပြန်ယူရန်',
  'Sync trips': 'ခရီးများ ပို့ရန်',
  'Pair device': 'စက်ချိတ်ဆက်ရန်',
  'Unpair device': 'စက်ချိတ်ဆက်မှု ဖြုတ်ရန်',
  'API address': 'API လိပ်စာ',
  'Device credential': 'စက်ချိတ်ဆက်ကုဒ်',
  'Taxi hotline': 'တက္ကစီ ဆက်သွယ်ရန်',
  'Hotline not configured': 'ဖုန်းနံပါတ် မသတ်မှတ်ရသေးပါ',
  'Call taxi': 'တက္ကစီကို ဖုန်းခေါ်ရန်',
  'New preset': 'နှုန်းထားအသစ်',
  'Edit preset': 'နှုန်းထား ပြင်ရန်',
  'Delete trip?': 'ခရီးမှတ်တမ်း ဖျက်မလား',
  'Finish trip?': 'ခရီးဆုံးမလား',
  'Cancel this trip?': 'ဤခရီးကို ဖျက်မလား',
  'Select dates': 'ရက်စွဲရွေးရန်',
};

String tr(MeterController controller, String value) =>
    controller.settings['language'] == 'my' ? (_my[value] ?? value) : value;

String mmk(num value) => NumberFormat('#,##0').format(value);
String distance(double meters) => '${(meters / 1000).toStringAsFixed(2)} km';
String duration(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  final hours = seconds ~/ 3600;
  final minutes = (seconds ~/ 60) % 60;
  final remainder = seconds % 60;
  return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
}

Future<void> runAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (context.mounted) {
      final message = error.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: message.contains('phone settings')
              ? SnackBarAction(
                  label: 'Settings',
                  onPressed: () {
                    openAppSettings();
                  },
                )
              : null,
        ),
      );
    }
  }
}

Future<bool> confirmAction(
  BuildContext context,
  String title,
  String message,
  String confirm,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(confirm),
            ),
          ],
        ),
      ) ??
      false;
}

class GroupLogo extends StatelessWidget {
  final String data;
  const GroupLogo(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    try {
      if (data.isEmpty) return const SizedBox.shrink();
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          base64Decode(data),
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      );
    } on FormatException {
      return const SizedBox.shrink();
    }
  }
}

class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const InfoRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
