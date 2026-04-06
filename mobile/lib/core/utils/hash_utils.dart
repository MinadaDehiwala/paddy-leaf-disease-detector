import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

Future<String> sha256OfFile(File file) async {
  final bytes = await file.readAsBytes();
  return sha256.convert(bytes).toString();
}

String sha256OfString(String value) {
  return sha256.convert(utf8.encode(value)).toString();
}
