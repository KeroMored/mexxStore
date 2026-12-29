import 'dart:convert';
import 'package:crypto/crypto.dart';

void main() {
  final password = '2020';
  final bytes = utf8.encode(password);
  final digest = sha256.convert(bytes);
  print('Password: $password');
  print('Hash: $digest');
}
