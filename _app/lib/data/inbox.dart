/// Messages to the SWABUD inbox (reports, contact, account deletion): the same FormSubmit
/// endpoint the website's forms use (assets/js/main.js, sendToInbox), so nothing opens outside the app.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

const inboxEmail = 'info@swabud.tech';

/// Sends [data] with [subject]. Returns null when delivered, otherwise a short reason.
Future<String?> sendToInbox(Map<String, String> data, String subject, {String page = 'contact.html'}) async {
  final payload = <String, String>{
    ...data,
    '_subject': subject,
    '_template': 'table',
    '_captcha': 'false',
    'sent_from': 'SWABUD Android app',
    if ((data['email'] ?? '').contains('@')) '_replyto': data['email']!,
  };
  try {
    final r = await http
        .post(
          Uri.parse('https://formsubmit.co/ajax/$inboxEmail'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            // FormSubmit identifies the form by the page it was sent from: the matching swabud.tech form.
            'Referer': 'https://www.swabud.tech/$page',
            'Origin': 'https://www.swabud.tech',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 20));
    Object? j;
    try {
      j = jsonDecode(r.body);
    } catch (_) {}
    final ok = j is Map ? (j['success'] == true || j['success'] == 'true') : r.statusCode == 200;
    return ok ? null : 'The message service didn\'t accept it right now.';
  } catch (_) {
    return 'No internet connection.';
  }
}
