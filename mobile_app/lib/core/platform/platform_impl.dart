import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite_mobile;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'platform_contracts.dart';

bool get isMobilePlatform => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

class AppMediaService implements MediaService {
  final ImagePicker _picker = ImagePicker();

  @override
  Future<String?> pickFromCamera() async {
    if (!isMobilePlatform) return null; // Desktop uses file picker, no live camera
    final file = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
    return file?.path;
  }

  @override
  Future<String?> pickFromGallery() async {
    if (isMobilePlatform) {
      final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      return file?.path;
    }
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files == null || files.isEmpty) return null;
    return files.first.path;
  }

  @override
  Future<List<String>> pickMediaFiles() async {
    final files = await FilePicker.pickFiles(type: FileType.media);
    return files?.map((f) => f.path).whereType<String>().toList() ?? <String>[];
  }
}

class AppStorageService implements StorageService {
  @override
  Future<String> saveBytes(String fileName, List<int> bytes) async {
    final dir = await getApplicationDocumentsDirectory();
    final outFile = File(p.join(dir.path, fileName));
    await outFile.writeAsBytes(bytes, flush: true);
    return outFile.path;
  }

  @override
  Future<void> shareFile(String filePath) async {
    // Hook share_plus or native share sheet when needed
    if (!await File(filePath).exists()) {
      throw FileSystemException('File not found for sharing', filePath);
    }
  }
}

class AppLocalDbService implements LocalDbService {
  @override
  Future<Database> openLocalDb() async {
    if (!isMobilePlatform) {
      sqfliteFfiInit();
      final factory = databaseFactoryFfi;
      final dir = await getApplicationDocumentsDirectory();
      return factory.openDatabase(
        p.join(dir.path, 'biotwin_local.db'),
        options: OpenDatabaseOptions(version: 1, onCreate: _onCreate),
      );
    }
    final dbPath = await sqflite_mobile.getDatabasesPath();
    return sqflite_mobile.openDatabase(
      p.join(dbPath, 'biotwin_local.db'),
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scans_cache (
        id TEXT PRIMARY KEY,
        crop_name TEXT NOT NULL,
        health_score INTEGER NOT NULL,
        diagnosis TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
  }
}