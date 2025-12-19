import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:permission_handler/permission_handler.dart';

Future<List<fc.Contact>> loadDeviceContacts() async {
  // Ask OS-level permission
  final status = await Permission.contacts.request();
  if (!status.isGranted) {
    return [];
  }

  // Ask plugin-level permission
  if (!await fc.FlutterContacts.requestPermission(readonly: true)) {
    return [];
  }

  // Fetch contacts with phone numbers/emails
  final contacts = await fc.FlutterContacts.getContacts(
    withProperties: true,
  );
  return contacts;
}
