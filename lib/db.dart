import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

const store = FlutterSecureStorage();
String randomKey() { final r = Random.secure(); return base64Encode(List.generate(32, (_) => r.nextInt(256))); }

Future<Database>? _db;
Future<Database> db() => _db ??= _open();
Future<Database> _open() async {
  var key = await store.read(key: 'dbkey');
  if (key == null) { key = randomKey(); await store.write(key: 'dbkey', value: key); }
  return openDatabase(join(await getDatabasesPath(), 'hst.db'), password: key, version: 1,
    onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
    onCreate: (d, _) async {
      await d.execute('CREATE TABLE clients(id INTEGER PRIMARY KEY, name TEXT NOT NULL, nationalId TEXT, phone TEXT, address TEXT, poa TEXT)');
      await d.execute('CREATE TABLE cases(id INTEGER PRIMARY KEY, client_id INTEGER NOT NULL REFERENCES clients(id), fileNo TEXT, caseNo TEXT NOT NULL, year TEXT, category TEXT, court TEXT, circuit TEXT, opponent TEXT, subject TEXT, status TEXT)');
      await d.execute('CREATE TABLE hearings(id INTEGER PRIMARY KEY, case_id INTEGER NOT NULL REFERENCES cases(id), date TEXT NOT NULL, decision TEXT)');
    });
}
