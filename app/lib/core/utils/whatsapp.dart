import 'package:url_launcher/url_launcher.dart';

/// An Indian mobile number as WhatsApp wants it, or blank if there is none.
String whatsAppNumber(Object? phone) {
  final digits = '${phone ?? ''}'.replaceAll(RegExp(r'\D|^0+'), '');
  if (digits.isEmpty) return '';
  // A number saved with its country code already has the 91.
  return digits.length > 10 ? digits : '91$digits';
}

/// Opens WhatsApp with [text] ready to send. Nothing is sent until the coach
/// presses send there.
Future<void> openWhatsApp(String text, {Object? phone}) => launchUrl(
  Uri.parse(
    'https://wa.me/${whatsAppNumber(phone)}?text=${Uri.encodeComponent(text)}',
  ),
  mode: LaunchMode.externalApplication,
);
