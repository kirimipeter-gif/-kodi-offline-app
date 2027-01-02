
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

const orange = Color(0xFFF47B20);
const String kodiAppVersion = '1.0.0';
String kodiText(
  BuildContext context,
  String english,
  String kiswahili,
) {
  return Localizations.localeOf(context).languageCode == 'sw'
      ? kiswahili
      : english;
}

String _whatsAppNumber(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');

  if (digits.startsWith('0') && digits.length == 10) {
    return '254${digits.substring(1)}';
  }

  if (digits.startsWith('254') && digits.length == 12) {
    return digits;
  }

  if (digits.length == 9 &&
      (digits.startsWith('7') || digits.startsWith('1'))) {
    return '254$digits';
  }

  return digits;
}

const categories = [
  'Houses, Rooms & Apartments',
  'Hostels & Student Accommodation',
  'Shops & Business Premises',
  'Offices & Workspaces',
  'Plots & Agricultural Land',
  'Godowns & Storage Spaces',
  'Event & Conference Venues',
  'Leisure & Recreation Spaces'
];

 const counties = [
  '001 - Mombasa',
  '002 - Kwale',
  '003 - Kilifi',
  '004 - Tana River',
  '005 - Lamu',
  '006 - Taita-Taveta',
  '007 - Garissa',
  '008 - Wajir',
  '009 - Mandera',
  '010 - Marsabit',
  '011 - Isiolo',
  '012 - Meru',
  '013 - Tharaka-Nithi',
  '014 - Embu',
  '015 - Kitui',
  '016 - Machakos',
  '017 - Makueni',
  '018 - Nyandarua',
  '019 - Nyeri',
  '020 - Kirinyaga',
  '021 - Murang’a',
  '022 - Kiambu',
  '023 - Turkana',
  '024 - West Pokot',
  '025 - Samburu',
  '026 - Trans Nzoia',
  '027 - Uasin Gishu',
  '028 - Elgeyo-Marakwet',
  '029 - Nandi',
  '030 - Baringo',
  '031 - Laikipia',
  '032 - Nakuru',
  '033 - Narok',
  '034 - Kajiado',
  '035 - Kericho',
  '036 - Bomet',
  '037 - Kakamega',
  '038 - Vihiga',
  '039 - Bungoma',
  '040 - Busia',
  '041 - Siaya',
  '042 - Kisumu',
  '043 - Homa Bay',
  '044 - Migori',
  '045 - Kisii',
  '046 - Nyamira',
  '047 - Nairobi',
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KodiApp());
}


class TownAreaFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final words = newValue.text.trim().isEmpty
        ? <String>[]
        : newValue.text.trim().split(RegExp(r'\s+'));

    if (words.length > 3) {
      return oldValue;
    }

    return newValue;
  }
}


class RentAmountFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.contains('.')) {
      return oldValue;
    }

    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.length > 12) {
      return oldValue;
    }

    final formatted = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );

    final digitsBeforeCursor = newValue.text
        .substring(
          0,
          newValue.selection.baseOffset.clamp(0, newValue.text.length),
        )
        .replaceAll(RegExp(r'[^0-9]'), '')
        .length;

    var cursor = 0;
    var counted = 0;

    while (cursor < formatted.length && counted < digitsBeforeCursor) {
      if (formatted[cursor] != ',') {
        counted++;
      }
      cursor++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}

String formatRentAmount(Object? value) {
  final amount = num.tryParse(
    (value ?? '').toString().replaceAll(',', ''),
  );

  if (amount == null) return '';

  return amount.round().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => ',',
  );
}


class LocalStore {
  LocalStore._();

  static final instance = LocalStore._();

  late Database db;
  Future<void>? _ready;

  Future<void> get ready => _ready ??= open();
  static const maxPhotos = 6;
  static const maxDescriptionWords = 250;
  static const maxListingDays = 30;
  static const maxPromoDays = 14;

  Future<void> open() async {
    final base = await getApplicationDocumentsDirectory();

    db = await openDatabase(
      p.join(base.path, 'kodi_local.db'),
      version: 9,
      onCreate: (d, v) async {
        await d.execute('''
          CREATE TABLE accounts(
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT NOT NULL,
            email TEXT UNIQUE,
            role TEXT NOT NULL,
            profile_picture TEXT,
            salt TEXT NOT NULL,
            pass_hash TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');

        await d.execute('''
          CREATE TABLE listings(
            id TEXT PRIMARY KEY,
            owner_id TEXT NOT NULL,
            title TEXT NOT NULL,
            category TEXT NOT NULL,
            county TEXT NOT NULL,
            town TEXT NOT NULL,
            rent REAL NOT NULL,
            period TEXT NOT NULL,
            description TEXT NOT NULL,
            phone TEXT NOT NULL,
            transaction_type TEXT NOT NULL DEFAULT 'Rental',
            photo TEXT,
            photos_json TEXT NOT NULL DEFAULT '[]',
            listing_days INTEGER NOT NULL DEFAULT 30,
            starts_at TEXT,
            expires_at TEXT,
            property_fingerprint TEXT,
            status TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');

          await d.execute('''
            CREATE TABLE likes(
              customer_id TEXT NOT NULL,
              listing_id TEXT NOT NULL,
              created_at TEXT NOT NULL,
              PRIMARY KEY(customer_id, listing_id)
            )
          ''');      
        await _createAdminTables(d);
      },
      onUpgrade: (d, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createAdminTables(d);
          await d.update(
            'listings',
            {'status': 'Approved'},
            where: "status='Local preview'",
          );
        }


        if (oldVersion < 3) {
          await d.execute(
            "ALTER TABLE listings ADD COLUMN photos_json TEXT NOT NULL DEFAULT '[]'",
          );
          await d.execute(
            'ALTER TABLE listings ADD COLUMN listing_days INTEGER NOT NULL DEFAULT 30',
          );
          await d.execute(
            'ALTER TABLE listings ADD COLUMN starts_at TEXT',
          );
          await d.execute(
            'ALTER TABLE listings ADD COLUMN expires_at TEXT',
          );
          await d.execute(
            'ALTER TABLE listings ADD COLUMN property_fingerprint TEXT',
          );
          await d.execute(
            "UPDATE listings SET photos_json = CASE WHEN photo IS NULL THEN '[]' ELSE json_array(photo) END",
          );
          await d.execute('''
            CREATE TABLE IF NOT EXISTS promo_campaign(
              id INTEGER PRIMARY KEY CHECK(id=1),
              enabled INTEGER NOT NULL DEFAULT 0,
              daily_rate REAL NOT NULL DEFAULT 0,
              starts_at TEXT,
              ends_at TEXT,
              max_days INTEGER NOT NULL DEFAULT 14
            )
          ''');
        }

        if (oldVersion < 4) {
          await d.execute('''
            CREATE TABLE accounts_new(
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              phone TEXT NOT NULL,
              email TEXT UNIQUE,
              role TEXT NOT NULL,
              salt TEXT NOT NULL,
              pass_hash TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');

          await d.execute('''
            INSERT INTO accounts_new
            (id, name, phone, email, role, salt, pass_hash, created_at)
            SELECT id, name, phone, email, role, salt, pass_hash, created_at
            FROM accounts
          ''');

          await d.execute('DROP TABLE accounts');

          await d.execute(
            'ALTER TABLE accounts_new RENAME TO accounts',
          );
        }

        if (oldVersion < 5) {
          await d.execute(
            "ALTER TABLE listings ADD COLUMN transaction_type TEXT NOT NULL DEFAULT 'Rental'",
          );
        }

        if (oldVersion < 6) {
          await d.execute('''
            CREATE TABLE favourites(
              customer_id TEXT NOT NULL,
              listing_id TEXT NOT NULL,
              created_at TEXT NOT NULL,
              PRIMARY KEY(customer_id, listing_id)
            )
          ''');
        }

        if (oldVersion < 7) {
          await d.execute('''
            CREATE TABLE likes(
              customer_id TEXT NOT NULL,
              listing_id TEXT NOT NULL,
              created_at TEXT NOT NULL,
              PRIMARY KEY(customer_id, listing_id)
            )
          ''');
        }

        if (oldVersion < 8) {
          await d.execute(
            'ALTER TABLE accounts ADD COLUMN profile_picture TEXT',
          );
        }
        if (oldVersion >= 2 && oldVersion < 9) {
          await d.execute(
            'ALTER TABLE admin_credentials ADD COLUMN profile_picture TEXT',
          );
          await d.execute(
            'ALTER TABLE admin_credentials ADD COLUMN name TEXT',
          );
          await d.execute(
            'ALTER TABLE admin_credentials ADD COLUMN phone TEXT',
          );
          await d.execute(
            'ALTER TABLE admin_credentials ADD COLUMN email TEXT',
          );
        }
      },
    );
  }

  Future<void> _createAdminTables(DatabaseExecutor d) async {
    await d.execute('''
      CREATE TABLE IF NOT EXISTS admin_credentials(
        id INTEGER PRIMARY KEY CHECK(id=1),
        username TEXT NOT NULL UNIQUE,
        name TEXT,
        phone TEXT,
        email TEXT,
        salt TEXT NOT NULL,
        pass_hash TEXT NOT NULL,
        profile_picture TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await d.execute('''
      CREATE TABLE IF NOT EXISTS app_settings(
        setting_key TEXT PRIMARY KEY,
        setting_value TEXT NOT NULL
      )
    ''');

    await d.execute('''
      CREATE TABLE IF NOT EXISTS rate_history(
        id TEXT PRIMARY KEY,
        old_rate REAL NOT NULL,
        new_rate REAL NOT NULL,
        changed_at TEXT NOT NULL
      )
    ''');

    await d.insert(
      'app_settings',
      {
        'setting_key': 'daily_listing_rate',
        'setting_value': '50'
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await d.execute('''
      CREATE TABLE IF NOT EXISTS promo_campaign(
        id INTEGER PRIMARY KEY CHECK(id=1),
        enabled INTEGER NOT NULL DEFAULT 0,
        daily_rate REAL NOT NULL DEFAULT 0,
        starts_at TEXT,
        ends_at TEXT,
        max_days INTEGER NOT NULL DEFAULT 14
      )
    ''');
  }

  String hash(String password, String salt) {
    return sha256.convert(utf8.encode('$salt:$password')).toString();
  }


  Future<void> register(
    String name,
    String phone,
    String email,
    String role,
    String password, [
    String? profilePicturePath,
  ]) async {
    final salt = const Uuid().v4();
    final emailValue = email.trim().toLowerCase();

    String? savedProfilePicture;

    if (profilePicturePath != null) {
      final appDirectory = await getApplicationDocumentsDirectory();
      final profileDirectory = Directory(
        p.join(appDirectory.path, 'profile_pictures'),
      );

      await profileDirectory.create(recursive: true);

      final extension = p.extension(profilePicturePath);
      final fileName =
          '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}';

      final savedFile = await File(profilePicturePath).copy(
        p.join(profileDirectory.path, fileName),
      );

      savedProfilePicture = savedFile.path;
    }

    await db.insert('accounts', {
      'id': const Uuid().v4(),
      'name': name.trim(),
      'phone': phone.trim(),
      'email': emailValue.isEmpty ? null : emailValue,
      'role': role,
      'salt': salt,
      'pass_hash': hash(password, salt),
      'profile_picture': savedProfilePicture,
      'created_at': DateTime.now().toIso8601String(),
    });
  }


Future<Map<String, Object?>?> login(
  String identifier,
  String password,
) async {
  final value = identifier.trim();

  final rows = await db.query(
    'accounts',
    where: 'email=? OR phone=?',
    whereArgs: [value.toLowerCase(), value],
    limit: 1,
  );

  if (rows.isEmpty) return null;

  final a = rows.first;

  return hash(password, a['salt'] as String) == a['pass_hash']
      ? a
      : null;
}

  Future<List<Map<String, Object?>>> accounts() {
    return db.query('accounts', orderBy: 'created_at DESC');
  }

  Future<Map<String, Object?>?> accountById(String id) async {
    final rows = await db.query(
      'accounts',
      where: 'id=?',
      whereArgs: [id],
      limit: 1,
    );

    return rows.isEmpty ? null : rows.first;
  }

  Future<String?> updateAccountProfilePicture(
    String accountId,
    String? sourcePath,
  ) async {
    String? savedProfilePicture;

    if (sourcePath != null) {
      final appDirectory = await getApplicationDocumentsDirectory();
      final profileDirectory = Directory(
        p.join(appDirectory.path, 'profile_pictures'),
      );

      await profileDirectory.create(recursive: true);

      final extension = p.extension(sourcePath);
      final fileName =
          '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}';

      final savedFile = await File(sourcePath).copy(
        p.join(profileDirectory.path, fileName),
      );

      savedProfilePicture = savedFile.path;
    }

    await db.update(
      'accounts',
      {'profile_picture': savedProfilePicture},
      where: 'id=?',
      whereArgs: [accountId],
    );

    return savedProfilePicture;
  }

  Future<void> addFavourite(
    String customerId,
    String listingId,
  ) async {
    await db.insert(
      'favourites',
      {
        'customer_id': customerId,
        'listing_id': listingId,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeFavourite(
    String customerId,
    String listingId,
  ) async {
    await db.delete(
      'favourites',
      where: 'customer_id=? AND listing_id=?',
      whereArgs: [customerId, listingId],
    );
  }

  Future<bool> isFavourite(
    String customerId,
    String listingId,
  ) async {
    final rows = await db.query(
      'favourites',
      where: 'customer_id=? AND listing_id=?',
      whereArgs: [customerId, listingId],
      limit: 1,
    );

    return rows.isNotEmpty;
  }

  Future<List<Map<String, Object?>>> favouriteListings(
    String customerId,
  ) async {
    return db.rawQuery(
      '''
      SELECT listings.*
      FROM listings
      INNER JOIN favourites
        ON listings.id = favourites.listing_id
      WHERE favourites.customer_id=?
      ORDER BY favourites.created_at DESC
      ''',
      [customerId],
    );
  }  
    Future<bool> addLike(
    String customerId,
    String listingId,
  ) async {
    final inserted = await db.insert(
      'likes',
      {
        'customer_id': customerId,
        'listing_id': listingId,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    return inserted != 0;
  }

  Future<int> likeCount(String listingId) async {
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM likes WHERE listing_id=?',
      [listingId],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<bool> hasLiked(
    String customerId,
    String listingId,
  ) async {
    final rows = await db.query(
      'likes',
      where: 'customer_id=? AND listing_id=?',
      whereArgs: [customerId, listingId],
      limit: 1,
    );

    return rows.isNotEmpty;
  }

  Future<List<Map<String, Object?>>> likedListings(
    String customerId,
  ) async {
    return db.rawQuery(
      '''
      SELECT listings.*
      FROM listings
      INNER JOIN likes
        ON listings.id = likes.listing_id
      WHERE likes.customer_id=?
      ORDER BY likes.created_at DESC
      ''',
      [customerId],
    );
  }
  
  Future<bool> adminExists() async {
    return (await db.query('admin_credentials', limit: 1)).isNotEmpty;
  }

  Future<String?> createAdmin(
    String username,
    String password, [
    String? profilePicturePath,
  ]) async {
    final salt = const Uuid().v4();

    String? savedProfilePicture;

    if (profilePicturePath != null) {
      final appDirectory = await getApplicationDocumentsDirectory();
      final profileDirectory = Directory(
        p.join(appDirectory.path, 'profile_pictures'),
      );

      await profileDirectory.create(recursive: true);

      final extension = p.extension(profilePicturePath);
      final fileName =
          '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}';

      final savedFile = await File(profilePicturePath).copy(
        p.join(profileDirectory.path, fileName),
      );

      savedProfilePicture = savedFile.path;
    }

    await db.insert('admin_credentials', {
      'id': 1,
      'username': username.trim(),
      'salt': salt,
      'pass_hash': hash(password, salt),
      'profile_picture': savedProfilePicture,
      'created_at': DateTime.now().toIso8601String(),
    });

    return savedProfilePicture;
  }

  Future<bool> adminLogin(String username, String password) async {
    final rows = await db.query(
      'admin_credentials',
      where: 'username=?',
      whereArgs: [username.trim()],
      limit: 1,
    );

    if (rows.isEmpty) return false;

    final a = rows.first;

    return hash(password, a['salt'] as String) == a['pass_hash'];
  }


   Future<bool> changeAdminPassword(
    String currentPassword,
    String newPassword,
  ) async {
    final rows = await db.query(
      'admin_credentials',
      where: 'id=?',
      whereArgs: [1],
      limit: 1,
    );

    if (rows.isEmpty) return false;

    final admin = rows.first;

    if (hash(currentPassword, admin['salt'] as String) !=
        admin['pass_hash']) {
      return false;
    }

    final newSalt = const Uuid().v4();

    await db.update(
      'admin_credentials',
      {
        'salt': newSalt,
        'pass_hash': hash(newPassword, newSalt),
      },
      where: 'id=?',
      whereArgs: [1],
    );

    return true;
  }
  
  Future<String?> adminProfilePicture() async {
    final rows = await db.query(
      'admin_credentials',
      columns: ['profile_picture'],
      where: 'id=?',
      whereArgs: [1],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    return rows.first['profile_picture'] as String?;
  }

    Future<void> updateAdminProfilePicture(String imagePath) async {
    final appDirectory = await getApplicationDocumentsDirectory();
    final profileDirectory = Directory(
      p.join(appDirectory.path, 'profile_pictures'),
    );

    await profileDirectory.create(recursive: true);

    final extension = p.extension(imagePath);
    final fileName =
        '${const Uuid().v4()}${extension.isEmpty ? '.jpg' : extension}';

    final savedFile = await File(imagePath).copy(
      p.join(profileDirectory.path, fileName),
    );

    await db.update(
      'admin_credentials',
      {'profile_picture': savedFile.path},
      where: 'id=?',
      whereArgs: [1],
    );
  }

  Future<Map<String, Object?>?> adminProfile() async {
    final rows = await db.query(
      'admin_credentials',
      columns: ['name', 'phone', 'email'],
      where: 'id=?',
      whereArgs: [1],
      limit: 1,
    );

    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, Object?>?> adminAccountInformation() async {
    final rows = await db.query(
      'admin_credentials',
      columns: ['username', 'phone', 'email', 'created_at'],
      where: 'id=?',
      whereArgs: [1],
      limit: 1,
    );

    return rows.isEmpty ? null : rows.first;
  }

  Future<void> updateAdminProfile({
    required String name,
    required String phone,
    required String email,
  }) async {
    await db.update(
      'admin_credentials',
      {
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
      },
      where: 'id=?',
      whereArgs: [1],
    );
  }
  
  Future<Map<String, Object?>?> promo() async {
    final r = await db.query(
      'promo_campaign',
      where: 'id=1',
      limit: 1,
    );

    return r.isEmpty ? null : r.first;
  }

  Future<void> setPromo({
    required bool enabled,
    required double rate,
    required DateTime starts,
    required DateTime ends,
  }) async {
    final days = ends.difference(starts).inDays;

    if (days < 1 || days > maxPromoDays) {
      throw ArgumentError('Promotional campaign must be 1–14 days.');
    }

    await db.insert(
      'promo_campaign',
      {
        'id': 1,
        'enabled': enabled ? 1 : 0,
        'daily_rate': rate,
        'starts_at': starts.toIso8601String(),
        'ends_at': ends.toIso8601String(),
        'max_days': maxPromoDays,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<double> effectiveRate() async {
    final c = await promo();

    if (c != null &&
        c['enabled'] == 1 &&
        c['starts_at'] != null &&
        c['ends_at'] != null) {
      final now = DateTime.now();
      final a = DateTime.parse(c['starts_at'] as String);
      final b = DateTime.parse(c['ends_at'] as String);

      if (!now.isBefore(a) && !now.isAfter(b)) {
        return (c['daily_rate'] as num).toDouble();
      }
    }

    return dailyRate();
  }

  Future<double> dailyRate() async {
    final rows = await db.query(
      'app_settings',
      where: 'setting_key=?',
      whereArgs: ['daily_listing_rate'],
      limit: 1,
    );

    return rows.isEmpty
        ? 50
        : double.tryParse(rows.first['setting_value'] as String) ?? 50;
  }

  Future<void> setDailyRate(double value) async {
    final old = await dailyRate();

    await db.transaction((txn) async {
      await txn.insert('rate_history', {
        'id': const Uuid().v4(),
        'old_rate': old,
        'new_rate': value,
        'changed_at': DateTime.now().toIso8601String(),
      });

      await txn.insert(
        'app_settings',
        {
          'setting_key': 'daily_listing_rate',
          'setting_value': value.toStringAsFixed(2),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<String> themePreference() async {
    final rows = await db.query(
      'app_settings',
      where: 'setting_key=?',
      whereArgs: ['theme_mode'],
      limit: 1,
    );

    if (rows.isEmpty) return 'system';

    final value = rows.first['setting_value'] as String;

    if (value == 'dark' || value == 'light' || value == 'system') {
      return value;
    }

    return 'system';
  }

  Future<void> setThemePreference(String value) async {
    final preference =
        value == 'dark' || value == 'light' ? value : 'system';

    await db.insert(
      'app_settings',
      {
        'setting_key': 'theme_mode',
        'setting_value': preference,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String> languagePreference() async {
    final rows = await db.query(
      'app_settings',
      where: 'setting_key=?',
      whereArgs: ['language'],
      limit: 1,
    );

    if (rows.isEmpty) return 'en';

    final value = rows.first['setting_value'] as String;

    if (value == 'en' || value == 'sw') {
      return value;
    }

    return 'en';
  }

  Future<void> setLanguagePreference(String value) async {
    final language = value == 'sw' ? 'sw' : 'en';

    await db.insert(
      'app_settings',
      {
        'setting_key': 'language',
        'setting_value': language,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  
  Future<List<Map<String, Object?>>> rateHistory() {
    return db.query('rate_history', orderBy: 'changed_at DESC');
  }

  Future<List<Map<String, Object?>>> listings({
    String? owner,
    String? query,
    String? category,
    String? county,
    bool allStatuses = false,
  }) async {
    final clauses = <String>[];
    final args = <Object?>[];

    if (owner != null) {
      clauses.add('owner_id=?');
      args.add(owner);
    }

    if (query != null && query.trim().isNotEmpty) {
      clauses.add('(title LIKE ? OR town LIKE ? OR description LIKE ?)');
      final q = '%${query.trim()}%';
      args.addAll([q, q, q]);
    }

    if (category != null && category.isNotEmpty) {
      clauses.add('category=?');
      args.add(category);
    }

    if (county != null && county.isNotEmpty) {
      clauses.add('county=?');
      args.add(county);
    }

    if (owner == null && !allStatuses) {
      clauses.add("status='Approved'");
    }

    return db.query(
      'listings',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, Object?>>> adminReportRecords({
    required String reportTitle,
    required DateTime start,
    required DateTime end,
    String search = '',
    int limit = 32,
    int offset = 0,
  }) async {
    final startDate =
        DateTime(start.year, start.month, start.day);
    final endDate =
        DateTime(end.year, end.month, end.day)
            .add(const Duration(days: 1));

    final clauses = <String>[];
    final args = <Object?>[];
    final q = '%${search.trim()}%';

    String table;
    String orderBy = 'created_at DESC';

    switch (reportTitle) {
      case 'Property Listings Report':
        table = 'listings';
        clauses.add('created_at >= ? AND created_at < ?');
        args.addAll([
          startDate.toIso8601String(),
          endDate.toIso8601String(),
        ]);
        if (search.trim().isNotEmpty) {
          clauses.add(
            '(title LIKE ? OR town LIKE ? OR county LIKE ?)',
          );
          args.addAll([q, q, q]);
        }
        break;

      case 'Customer Accounts Report':
      case 'Owner Accounts Report':
        table = 'accounts';
        clauses.add('lower(role) = ?');
        args.add(
          reportTitle == 'Customer Accounts Report'
              ? 'customer'
              : 'owner',
        );
        clauses.add('created_at >= ? AND created_at < ?');
        args.addAll([
          startDate.toIso8601String(),
          endDate.toIso8601String(),
        ]);
        if (search.trim().isNotEmpty) {
          clauses.add(
            '(name LIKE ? OR phone LIKE ? OR email LIKE ?)',
          );
          args.addAll([q, q, q]);
        }
        break;

      case 'Listing Expiry Report':
        table = 'listings';
        clauses.add('expires_at IS NOT NULL');
        clauses.add('expires_at >= ? AND expires_at < ?');
        args.addAll([
          startDate.toIso8601String(),
          endDate.toIso8601String(),
        ]);
        if (search.trim().isNotEmpty) {
          clauses.add('(title LIKE ? OR town LIKE ?)');
          args.addAll([q, q]);
        }
        orderBy = 'expires_at DESC';
        break;

      case 'Promotions Report':
        table = 'promo_campaign';
        orderBy = 'starts_at DESC';
        break;

      default:
        return [];
    }

    return db.query(
      table,
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
      limit: limit.clamp(1, 32).toInt(),
      offset: offset < 0 ? 0 : offset,
    );
  }

  Future<Map<String, Object?>> adminPlatformOverview({
    required DateTime start,
    required DateTime end,
  }) async {
    final startDate =
        DateTime(start.year, start.month, start.day);
    final endDate =
        DateTime(end.year, end.month, end.day)
            .add(const Duration(days: 1));

    final startText = startDate.toIso8601String();
    final endText = endDate.toIso8601String();

    final customerResult = await db.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM accounts
      WHERE lower(role) = 'customer'
      AND created_at >= ? AND created_at < ?
      ''',
      [startText, endText],
    );

    final ownerResult = await db.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM accounts
      WHERE lower(role) = 'owner'
      AND created_at >= ? AND created_at < ?
      ''',
      [startText, endText],
    );

    final listingResult = await db.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM listings
      WHERE created_at >= ? AND created_at < ?
      ''',
      [startText, endText],
    );

    final statusResults = await db.rawQuery(
      '''
      SELECT status, COUNT(*) AS total
      FROM listings
      WHERE created_at >= ? AND created_at < ?
      GROUP BY status
      ORDER BY status
      ''',
      [startText, endText],
    );

    final rate = await dailyRate();

    return {
      'customerAccounts': customerResult.first['total'] ?? 0,
      'ownerAccounts': ownerResult.first['total'] ?? 0,
      'propertyListings': listingResult.first['total'] ?? 0,
      'listingStatuses': statusResults,
      'dailyListingRate': rate,
    };
  }
  
  Future<void> saveListing(Map<String, Object?> row) async {
    await db.insert(
      'listings',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateStatus(String id, String status) async {
    await db.update(
      'listings',
      {'status': status},
      where: 'id=?',
      whereArgs: [id],
    );
  }

  Future<void> deleteListing(String id) async {
    await db.delete(
      'listings',
      where: 'id=?',
      whereArgs: [id],
    );
  }
}

class KodiApp extends StatefulWidget {
  const KodiApp({super.key});

  @override
  State<KodiApp> createState() => _KodiAppState();
}

class _KodiAppState extends State<KodiApp> {
  ThemeMode themeMode = ThemeMode.system;
  Locale appLocale = const Locale('en');

  @override
  void initState() {
    super.initState();
    _loadThemePreference();
    _loadLanguagePreference();
  }

  Future<void> _loadThemePreference() async {
    await LocalStore.instance.ready;
    final preference = await LocalStore.instance.themePreference();

    if (!mounted) return;

    setState(() {
      switch (preference) {
        case 'dark':
          themeMode = ThemeMode.dark;
          break;
        case 'light':
          themeMode = ThemeMode.light;
          break;
        default:
          themeMode = ThemeMode.system;
      }
    });
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    final preference = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };

    await LocalStore.instance.setThemePreference(preference);

    if (!mounted) return;

    setState(() {
      themeMode = mode;
    });
  }

  Future<void> _loadLanguagePreference() async {
    await LocalStore.instance.ready;
    final preference =
        await LocalStore.instance.languagePreference();

    if (!mounted) return;

    setState(() {
      appLocale = Locale(preference);
    });
  }

  Future<void> _setLanguage(String language) async {
    final preference = language == 'sw' ? 'sw' : 'en';

    await LocalStore.instance.setLanguagePreference(preference);

    if (!mounted) return;

    setState(() {
      appLocale = Locale(preference);
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'KODI.',
        restorationScopeId: 'kodi_app',
        locale: appLocale,
        supportedLocales: const [
          Locale('en'),
          Locale('sw'),
        ],
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: orange),
          scaffoldBackgroundColor: const Color(0xFFF7F7F7),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            elevation: 0,
          ),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: orange,
            brightness: Brightness.dark,
          ),
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        themeMode: themeMode,
        home: _SessionRoot(
          onThemeChanged: _setThemeMode,
          onLanguageChanged: _setLanguage,
        ),
      );
}

class KodiLoadingView extends StatelessWidget {
  const KodiLoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFFFFBF7),
      width: double.infinity,
      height: double.infinity,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/kodi_logo.png',
              height: 130,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                color: orange,
                strokeWidth: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionRoot extends StatefulWidget {
  final Future<void> Function(ThemeMode) onThemeChanged;
  final Future<void> Function(String) onLanguageChanged;

  const _SessionRoot({
    required this.onThemeChanged,
    required this.onLanguageChanged,
  });

  @override
  State<_SessionRoot> createState() => _SessionRootState();
}

class _SessionRootState extends State<_SessionRoot>
    with RestorationMixin {
  final RestorableString _savedSession = RestorableString('');
  final RestorableString _authPage = RestorableString('welcome');
  Map<String, Object?>? user;

  @override
  String? get restorationId => 'kodi_session_root';

  @override
  void restoreState(
    RestorationBucket? oldBucket,
    bool initialRestore,
  ) {
    registerForRestoration(_savedSession, 'active_user_session');
    registerForRestoration(_authPage, 'auth_page');

    final saved = _savedSession.value;

    if (saved.isEmpty) {
      user = null;
      return;
    }

    try {
      final decoded = jsonDecode(saved);

      if (decoded is Map<String, dynamic> &&
          decoded['id'] is String &&
          decoded['role'] is String) {
        user = Map<String, Object?>.from(decoded);
      } else {
        user = null;
        _savedSession.value = '';
      }
    } catch (_) {
      user = null;
      _savedSession.value = '';
    }
  }

  void _setUser(Map<String, Object?>? nextUser) {
    final safeSession = nextUser == null
        ? null
        : <String, Object?>{
            'id': nextUser['id'],
            'name': nextUser['name'],
            'phone': nextUser['phone'],
            'email': nextUser['email'],
            'role': nextUser['role'],
            'profile_picture': nextUser['profile_picture'],
          };

    setState(() {
      user = safeSession;
      _savedSession.value =
          safeSession == null ? '' : jsonEncode(safeSession);

      if (safeSession == null) {
        _authPage.value = 'welcome';
      }
    });
  }

  void _browseAsGuest() {
    _setUser({
      'id': 'guest',
      'name': 'Guest',
      'phone': '',
      'email': '',
      'role': 'Customer',
    });
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return AuthScreen(
        onLogin: _setUser,
        onBrowseGuest: _browseAsGuest,
        authPage: _authPage,
      );
    }

    return FutureBuilder<void>(
      future: LocalStore.instance.ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const KodiLoadingView();
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text('Could not load KODI. Please restart the app.'),
            ),
          );
        }

        if (user!['role'] == 'Administrator') {
          return AdminScreen(
            onLogout: () => _setUser(null),
            onThemeChanged: widget.onThemeChanged,
            onLanguageChanged: widget.onLanguageChanged,
          );
        }

        return MainScreen(
          user: user!,
          onLogout: () => _setUser(null),
          onSwitch: _setUser,
          onThemeChanged: widget.onThemeChanged,
          onLanguageChanged: widget.onLanguageChanged,
        );
      },
    );
  }

  @override
  void dispose() {
    _savedSession.dispose();
    _authPage.dispose();
    super.dispose();
  }
}

class AuthScreen extends StatefulWidget {
  final ValueChanged<Map<String, Object?>> onLogin;
  final VoidCallback onBrowseGuest;
  final RestorableString authPage;

  const AuthScreen({
    super.key,
    required this.onLogin,
    required this.onBrowseGuest,
    required this.authPage,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with RestorationMixin {
  final _restorableEmail = RestorableTextEditingController();

  String get page => widget.authPage.value;
  set page(String value) => widget.authPage.value = value;

  TextEditingController get email => _restorableEmail.value;

  bool busy = false;
  bool showLoginPassword = false;
  bool showCreatePassword = false;
  bool showConfirmPassword = false;
  bool adminExists = false;
  bool adminLoading = true;
  bool showAdminPassword = false;
  bool showAdminConfirmPassword = false;
  int _logoTapCount = 0;
  final _restorableName = RestorableTextEditingController();
  final _restorablePhone = RestorableTextEditingController();
  final _restorableRole = RestorableString('Customer');
  final _restorableProfilePicture = RestorableString('');
  final _restorableAdminUsername = RestorableTextEditingController();
  final _restorableAdminProfilePicture = RestorableString('');

  TextEditingController get adminUsername =>
      _restorableAdminUsername.value;

  String? get selectedAdminProfilePicture =>
      _restorableAdminProfilePicture.value.isEmpty
          ? null
          : _restorableAdminProfilePicture.value;
  set selectedAdminProfilePicture(String? value) =>
      _restorableAdminProfilePicture.value = value ?? '';
  TextEditingController get name => _restorableName.value;
  TextEditingController get phone => _restorablePhone.value;
  String get role => _restorableRole.value;
  set role(String value) => _restorableRole.value = value;

  String? get selectedProfilePicture =>
      _restorableProfilePicture.value.isEmpty
          ? null
          : _restorableProfilePicture.value;
  set selectedProfilePicture(String? value) =>
      _restorableProfilePicture.value = value ?? '';

  final ImagePicker profileImagePicker = ImagePicker();

  final password = TextEditingController();
  final confirmPassword = TextEditingController();

  @override
  String? get restorationId => 'auth_screen';

  @override
  void restoreState(
    RestorationBucket? oldBucket,
    bool initialRestore,
  ) {
    registerForRestoration(_restorableEmail, 'auth_email');
    registerForRestoration(_restorableName, 'auth_name');
    registerForRestoration(_restorablePhone, 'auth_phone');
    registerForRestoration(_restorableRole, 'auth_role');
    registerForRestoration(
      _restorableProfilePicture,
      'auth_profile_picture',
    );
    registerForRestoration(
      _restorableAdminUsername,
      'auth_admin_username',
    );
    registerForRestoration(
      _restorableAdminProfilePicture,
      'auth_admin_profile_picture',
    );

    if (page == 'admin') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && page == 'admin') {
          _loadAdmin();
        }
      });
    }
  }

  @override
  void dispose() {
    password.dispose();
    confirmPassword.dispose();
    _restorableEmail.dispose();
    _restorableName.dispose();
    _restorablePhone.dispose();
    _restorableRole.dispose();
    _restorableProfilePicture.dispose();
    _restorableAdminUsername.dispose();
    _restorableAdminProfilePicture.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (email.text.trim().isEmpty || password.text.length < 6) {
      snack(context, 'Enter your email and password.');
      return;
    }

    setState(() => busy = true);

    try {
      await LocalStore.instance.ready;
      final u = await LocalStore.instance.login(
        email.text.trim(),
        password.text,
      );

      if (!mounted) return;

      if (u == null) {
        snack(context, 'Account not found or password is incorrect.');
      } else {
        widget.onLogin(u);
      }
    } catch (e) {
      if (mounted) {
        snack(context, 'Unable to log in. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _loadAdmin() async {
    if (!mounted) return;

    setState(() => adminLoading = true);

    try {
      await LocalStore.instance.ready;
      final exists = await LocalStore.instance.adminExists();

      if (!mounted) return;

      setState(() {
        adminExists = exists;
        adminLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => adminLoading = false);
      snack(context, 'Could not load the administrator account.');
    }
  }

  void _returnToAdmin() {
    setState(() => page = 'admin');
    _loadAdmin();
  }

  Future<void> _submitAdmin() async {
    if (adminUsername.text.trim().isEmpty ||
        password.text.length < 10) {
      snack(
        context,
        'Enter an admin username and a password of at least 10 characters.',
      );
      return;
    }

    if (!adminExists && password.text != confirmPassword.text) {
      snack(context, 'The passwords do not match.');
      return;
    }

    setState(() => busy = true);

    try {
      await LocalStore.instance.ready;

      if (!adminExists) {
        final adminProfilePicture =
            await LocalStore.instance.createAdmin(
          adminUsername.text,
          password.text,
          selectedAdminProfilePicture,
        );

        if (!mounted) return;

        widget.onLogin({
          'id': 'admin',
          'name': 'KODI Administrator',
          'role': 'Administrator',
          'profile_picture': adminProfilePicture,
        });
      } else {
        final ok = await LocalStore.instance.adminLogin(
          adminUsername.text,
          password.text,
        );

        if (!mounted) return;

        if (ok) {
          final adminProfilePicture =
              await LocalStore.instance.adminProfilePicture();

          if (!mounted) return;

          widget.onLogin({
            'id': 'admin',
            'name': 'KODI Administrator',
            'role': 'Administrator',
            'profile_picture': adminProfilePicture,
          });
        } else {
          snack(
            context,
            'Administrator username or password is incorrect.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        snack(context, 'Could not access the administrator account.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pickProfilePicture() async {
    final XFile? image = await profileImagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null || !mounted) return;

    setState(() {
      selectedAdminProfilePicture = image.path;
    });
  }
  
  Future<void> _pickCreateAccountProfilePicture() async {
    final XFile? image = await profileImagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null || !mounted) return;

    setState(() {
      selectedProfilePicture = image.path;
    });
  }
  
  Future<void> _createAccount() async {
    final emailValue = email.text.trim();
    final phoneValue = phone.text.trim();

    if (name.text.trim().isEmpty ||
        phoneValue.isEmpty ||
        password.text.isEmpty ||
        confirmPassword.text.isEmpty) {
      snack(context, 'Fill all fields (*).');
      return;
    }

    if (!RegExp('^[0-9]{10}\$').hasMatch(phoneValue)) {
      snack(
        context,
        'Phone/Whatsapp number must contain exactly 10 digits.',
      );
      return;
    }

    if (emailValue.isNotEmpty &&
        (!emailValue.contains('@') || !emailValue.contains('.'))) {
      snack(context, 'Please enter a valid email address.');
      return;
    }

    if (password.text.length < 6) {
      snack(context, 'Password must be at least 6 characters.');
      return;
    }

    if (password.text != confirmPassword.text) {
      snack(context, 'The passwords do not match.');
      return;
    }

    setState(() => busy = true);

    try {
      await LocalStore.instance.ready;
      await LocalStore.instance.register(
        name.text.trim(),
        phoneValue,
        emailValue,
        role,
        password.text,
        selectedProfilePicture,
      );

      if (!mounted) return;

      final u = await LocalStore.instance.login(
        phoneValue,
        password.text,
      );

      if (!mounted) return;

      if (u == null) {
        snack(context, 'Account created. Please log in.');
        setState(() => page = 'login');
      } else {
        widget.onLogin(u);
      }
    } catch (e) {
      if (mounted) {
        snack(
          context,
          'Could not create account. This phone number or email may already be registered.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openAdmin() async {
    setState(() => page = 'admin');
    await _loadAdmin();
  }
  void _handleLogoTap() {
    _logoTapCount++;

    if (_logoTapCount >= 10) {
      _logoTapCount = 0;
      
      _openAdmin();
    }
  }
  
  Widget _logo() {
    return GestureDetector(
      onTap: _handleLogoTap,
      child: Image.asset(
        'assets/kodi_logo.png',
        height: 190,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool visible,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: controller,
      obscureText: !visible,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          onPressed: onToggle,
          icon: Icon(
            visible ? Icons.visibility : Icons.visibility_off,
          ),
        ),
      ),
    );
  }

  Widget _backButton() {
    return TextButton.icon(
      onPressed: () => setState(() => page = 'welcome'),
      icon: const Icon(Icons.arrow_back),
      label: const Text('Back'),
    );
  }

  Widget _welcomePage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        _logo(),
        const SizedBox(height: 24),
        const Text(
          'Welcome to KODI.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Find your space directly from the owner.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 30),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            padding: const EdgeInsets.all(17),
          ),
          onPressed: widget.onBrowseGuest,
          icon: const Icon(Icons.search),
          label: const Text('Browse Rent'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: () => snack(
            context,
            'Property Buy & Sale browsing will be added next.',
          ),
          icon: const Icon(Icons.home_work_outlined),
          label: const Text('Browse Buy & Sale'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: () => setState(() => page = 'login'),
          child: const Text('Log in'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: () => setState(() => page = 'register'),
          child: const Text('Create Account'),
        ),
        const SizedBox(height: 18),
        Text(
          'Explore properties without creating an account.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Offline mode • Accounts and listings stay on this device',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      ],
    );
  }


  Widget _loginPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _logo(),
        const SizedBox(height: 20),
        const Text(
          'Log in',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Welcome back to KODI.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        TextField(
          controller: email,
          keyboardType: TextInputType.text,
          decoration: const InputDecoration(
            labelText: 'Email/Phone/Whatsapp number',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        _passwordField(
          controller: password,
          label: 'Password',
          visible: showLoginPassword,
          onToggle: () {
            setState(() => showLoginPassword = !showLoginPassword);
          },
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => setState(() => page = 'forgot'),
            child: const Text('Forgot Password?'),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: busy ? null : _submitLogin,
          child: Text(busy ? 'Please wait...' : 'Log in'),
        ),
        TextButton(
          onPressed: () => setState(() => page = 'register'),
          child: const Text("Don't have an account? Create Account"),
        ),
        _backButton(),
      ],
    );
  }


  Widget _registerPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _logo(),
        const SizedBox(height: 20),
        const Text(
          'Create Account',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Join the direct-owner rental marketplace.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: Column(
            children: [
              CircleAvatar(
                radius: 42,
                backgroundColor: Colors.black12,
                backgroundImage: selectedProfilePicture != null
                    ? FileImage(File(selectedProfilePicture!))
                    : null,
                child: selectedProfilePicture == null
                    ? const Icon(
                        Icons.person,
                        size: 48,
                        color: Colors.black,
                      )
                    : null,
              ),
              TextButton.icon(
                onPressed: _pickCreateAccountProfilePicture,
                icon: const Icon(Icons.photo_library),
                label: const Text('Upload Profile Picture (Optional)'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Full name *',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          decoration: const InputDecoration(
            labelText: 'Phone/Whatsapp number *',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: role,
          decoration: const InputDecoration(
            labelText: 'Account type *',
            border: OutlineInputBorder(),
          ),
          items: ['Customer', 'Owner']
              .map(
                (x) => DropdownMenuItem<String>(
                  value: x,
                  child: Text(x),
                ),
              )
              .toList(),
          onChanged: (v) {
            setState(() => role = v ?? 'Customer');
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email address',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        _passwordField(
          controller: password,
          label: 'Password * (minimum 6 characters)',
          visible: showCreatePassword,
          onToggle: () {
            setState(() => showCreatePassword = !showCreatePassword);
          },
        ),
        const SizedBox(height: 12),
        _passwordField(
          controller: confirmPassword,
          label: 'Re-enter Password *',
          visible: showConfirmPassword,
          onToggle: () {
            setState(() => showConfirmPassword = !showConfirmPassword);
          },
        ),
        const SizedBox(height: 22),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: busy ? null : _createAccount,
          child: Text(busy ? 'Please wait...' : 'Create Account'),
        ),
        TextButton(
          onPressed: () => setState(() => page = 'login'),
          child: const Text('Already have an account? Log in'),
        ),
        _backButton(),
      ],
    );
  }


  Widget _forgotPasswordPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _logo(),
        const SizedBox(height: 24),
        const Text(
          'Forgot Password?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Password recovery requires an internet connection.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'This feature will be available in the online version of KODI. Your password cannot be reset in offline mode.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 28),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: () => setState(() => page = 'login'),
          child: const Text('Back to Log in'),
        ),
      ],
    );
  }

  Widget _adminForgotPasswordPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.lock_reset,
          size: 54,
          color: orange,
        ),
        const SizedBox(height: 24),
        const Text(
          'Forgot Administrator Password?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Password recovery requires an internet connection.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        const Text(
          'This feature will be available in the online version of KODI. Your administrator password cannot be reset in offline mode.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: _returnToAdmin,
          child: const Text('Back to Administrator Login'),
        ),
      ],
    );
  }

  Widget _adminPage() {
    if (adminLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.admin_panel_settings,
          size: 54,
          color: orange,
        ),
        const SizedBox(height: 12),
        Text(
          adminExists
              ? 'Administrator login'
              : 'Set up private administrator',
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          adminExists
              ? 'This private area is not part of public registration.'
              : 'Create the KODI administrator account once on this device. Keep these credentials private.',
          textAlign: TextAlign.center,
        ),
        if (!adminExists) ...[
          const SizedBox(height: 16),
          CircleAvatar(
            radius: 42,
            backgroundColor: Colors.black12,
            backgroundImage: selectedAdminProfilePicture != null
                ? FileImage(File(selectedAdminProfilePicture!))
                : null,
            child: selectedAdminProfilePicture == null
                ? const Icon(
                    Icons.person,
                    size: 48,
                    color: Colors.black,
                  )
                : null,
          ),
          TextButton.icon(
            onPressed: busy ? null : _pickProfilePicture,
            icon: const Icon(Icons.photo_library),
            label: const Text('Upload Profile Picture (Optional)'),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: adminUsername,
          decoration: const InputDecoration(
            labelText: 'Administrator username',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        _passwordField(
          controller: password,
          label: 'Password (minimum 10 characters)',
          visible: showAdminPassword,
          onToggle: () {
            setState(() {
              showAdminPassword = !showAdminPassword;
            });
          },
        ),
        if (adminExists)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() => page = 'admin_forgot'),
              child: const Text('Forgot Password?'),
            ),
          ),
        if (!adminExists) ...[
          const SizedBox(height: 12),
          _passwordField(
            controller: confirmPassword,
            label: 'Confirm password',
            visible: showAdminConfirmPassword,
            onToggle: () {
              setState(() {
                showAdminConfirmPassword =
                    !showAdminConfirmPassword;
              });
            },
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: orange,
            padding: const EdgeInsets.all(16),
          ),
          onPressed: busy ? null : _submitAdmin,
          child: Text(
            busy
                ? 'Please wait...'
                : adminExists
                    ? 'Unlock admin dashboard'
                    : 'Create administrator account',
          ),
        ),
        TextButton(
          onPressed: () => setState(() => page = 'welcome'),
          child: const Text('Back to Welcome'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (page == 'login') {
      content = _loginPage();
    } else if (page == 'register') {
      content = _registerPage();
    } else if (page == 'forgot') {
      content = _forgotPasswordPage();
    } else if (page == 'admin') {
      content = _adminPage();
    } else if (page == 'admin_forgot') {
      content = _adminForgotPasswordPage();
    } else {
      content = _welcomePage();
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (page == 'login') {
          setState(() => page = 'welcome');
        } else if (page == 'forgot') {
          setState(() => page = 'login');
        } else if (page == 'register') {
          setState(() => page = 'welcome');
        } else if (page == 'admin') {
          setState(() => page = 'welcome');
        } else if (page == 'admin_forgot') {
          _returnToAdmin();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: busy || (page == 'admin' && adminLoading)
              ? const KodiLoadingView()
              : Center(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: content,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class AdminAccessScreen extends StatefulWidget {
  const AdminAccessScreen({super.key});

  @override
  State<AdminAccessScreen> createState() => _AdminAccessScreenState();
}

class _AdminAccessScreenState extends State<AdminAccessScreen> {
  final username = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  final ImagePicker adminImagePicker = ImagePicker();

  String? selectedAdminProfilePicture;

  bool exists = false;
  bool loading = true;
  bool busy = false;

  Future<void> _pickAdminProfilePicture() async {
    final XFile? image = await adminImagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null || !mounted) return;

    setState(() {
      selectedAdminProfilePicture = image.path;
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    exists = await LocalStore.instance.adminExists();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _submit() async {
    if (username.text.trim().isEmpty || password.text.length < 10) {
      snack(
        context,
        'Enter an admin username and a password of at least 10 characters.',
      );
      return;
    }

    setState(() => busy = true);

    if (!exists) {
      if (password.text != confirm.text) {
        snack(context, 'The passwords do not match.');
        setState(() => busy = false);
        return;
      }

      try {
        final adminProfilePicture =
            await LocalStore.instance.createAdmin(
          username.text,
          password.text,
          selectedAdminProfilePicture,
        );

        if (mounted) {
          Navigator.pop(context, {
            'id': 'admin',
            'name': 'KODI Administrator',
            'role': 'Administrator',
            'profile_picture': adminProfilePicture,
          });
        }
      } catch (e) {
        snack(context, 'Could not create administrator.');
      }
    } else {
      final ok = await LocalStore.instance.adminLogin(
        username.text,
        password.text,
      );

      if (ok && mounted) {
        final adminProfilePicture =
            await LocalStore.instance.adminProfilePicture();

        if (!mounted) return;

        Navigator.pop(context, {
          'id': 'admin',
          'name': 'KODI Administrator',
          'role': 'Administrator',
          'profile_picture': adminProfilePicture,
        });
      } else if (mounted) {
        snack(context, 'Administrator username or password is incorrect.');
      }
    }

    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Private administrator access')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Icon(
                    Icons.admin_panel_settings,
                    size: 54,
                    color: orange,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    exists
                        ? 'Administrator login'
                        : 'Set up private administrator',
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    exists
                        ? 'This private area is not part of public registration.'
                        : 'Create the KODI administrator account once on this device. Keep these credentials private.',
                    textAlign: TextAlign.center,
                  ),
                  if (!exists) ...[
                    Center(
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 42,
                            backgroundColor: Colors.black12,
                            backgroundImage:
                                selectedAdminProfilePicture != null
                                    ? FileImage(
                                        File(selectedAdminProfilePicture!),
                                      )
                                    : null,
                            child: selectedAdminProfilePicture == null
                                ? const Icon(
                                    Icons.person,
                                    size: 48,
                                    color: Colors.black,
                                  )
                                : null,
                          ),
                          TextButton.icon(
                            onPressed: _pickAdminProfilePicture,
                            icon: const Icon(Icons.photo_library),
                            label: const Text(
                              'Upload Profile Picture (Optional)',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 24),
                  TextField(
                    controller: username,
                    decoration: const InputDecoration(
                      labelText: 'Administrator username',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password (minimum 10 characters)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (!exists) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirm,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: orange,
                      padding: const EdgeInsets.all(15),
                    ),
                    onPressed: busy ? null : _submit,
                    child: Text(
                      busy
                          ? 'Please wait...'
                          : exists
                              ? 'Unlock admin dashboard'
                              : 'Create administrator account',
                    ),
                  ),
                ],
              ),
      );
}

class AdminScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final Future<void> Function(ThemeMode) onThemeChanged;
  final Future<void> Function(String) onLanguageChanged;

  const AdminScreen({
    super.key,
    required this.onLogout,
    required this.onThemeChanged,
    required this.onLanguageChanged,
  });

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with RestorationMixin {
  final RestorableInt _tab = RestorableInt(0);

  int get tab => _tab.value;
  set tab(int value) => _tab.value = value;

  @override
  String? get restorationId => 'admin_screen';

  @override
  void restoreState(
    RestorationBucket? oldBucket,
    bool initialRestore,
  ) {
    registerForRestoration(_tab, 'admin_selected_tab');
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'KODI. Admin',
      'Listings',
      'Rates',
      'Reports',
      'Profile',
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (tab != 0) {
          setState(() => tab = 0);
        } else {
          widget.onLogout();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            titles[tab],
            style: const TextStyle(
              color: orange,
              fontWeight: FontWeight.w900,
            ),
          ),
          leading: tab == 0
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() => tab = 0),
                ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: () => setState(() {}),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Lock administrator',
              onPressed: () => confirmLogout(context, widget.onLogout),
              icon: const Icon(Icons.lock),
            ),
          ],
        ),
        body: tab == 0
            ? _dashboardPage()
            : tab == 1
                ? _moderationPage()
                : tab == 2
                    ? _ratesPage()
                    : tab == 3
                        ? _reportsPage()
                        : const AdminProfileScreen(),
      ),
    );
  }

  Widget _reportsPage() {
    const reports = [
      'Platform Overview Report',
      'Property Listings Report',
      'Customer Accounts Report',
      'Owner Accounts Report',
      'Revenue Report',
      'Payments Report',
      'Listing Expiry Report',
      'Listing Renewal Report',
      'Admin Activity Report',
      'Promotions Report',
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: reports.map((title) {
        return Card(
          child: ListTile(
            leading: const Icon(
              Icons.assessment_outlined,
              color: orange,
            ),
            title: Text(title),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.restorablePush<void>(
                context,
                _adminReportRouteBuilder,
                arguments: <String, Object?>{
                  'title': title,
                },
              );
            },
          ),
        );
      }).toList(),
    );
  }
  
  Widget _dashboardPage() {
    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: 2,
      crossAxisSpacing: 14,
      mainAxisSpacing: 14,
      childAspectRatio: 1.45,
      children: [
        _dashboardTile('Listings', Icons.fact_check_outlined, 1),
        _dashboardTile('Rates', Icons.payments_outlined, 2),
        _dashboardTile('Reports', Icons.assessment_outlined, 3),
        _dashboardTile('Profile', Icons.person_outline, 4),
      ],
    );
  }

  Widget _dashboardTile(String title, IconData icon, int destination) {
    return Material(
      color: orange,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => tab = destination),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 34),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _moderationPage() {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: LocalStore.instance.listings(allStatuses: true),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const KodiLoadingView();
        }

        final rows = snapshot.data!;

        if (rows.isEmpty) {
          return const Center(
            child: Text('No property listings have been submitted yet.'),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Review and manage property listings',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...rows.map(
              (r) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r['title'] as String,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${r['town']}, ${r['county']} • ${r['category']}',
                      ),
                      Text('Owner phone: ${r['phone']}'),
                      Text(
                        'Status: ${r['status']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: orange,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (r['status'] != 'Approved')
                            OutlinedButton(
                              onPressed: () async {
                                await LocalStore.instance.updateStatus(
                                  r['id'] as String,
                                  'Approved',
                                );
                                setState(() {});
                              },
                              child: const Text('Approve'),
                            ),
                          if (r['status'] != 'Suspended')
                            OutlinedButton(
                              onPressed: () async {
                                await LocalStore.instance.updateStatus(
                                  r['id'] as String,
                                  'Suspended',
                                );
                                setState(() {});
                              },
                              child: const Text('Suspend'),
                            ),
                          if (r['status'] == 'Suspended')
                            OutlinedButton(
                              onPressed: () async {
                                await LocalStore.instance.updateStatus(
                                  r['id'] as String,
                                  'Pending approval',
                                );
                                setState(() {});
                              },
                              child: const Text('Return to review'),
                            ),
                          TextButton(
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Remove listing?'),
                                  content: const Text(
                                    'Are you sure you want to permanently remove this listing? '
                                    'This action cannot be undone.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext, true),
                                      child: const Text('Remove'),
                                    ),
                                  ],
                                ),
                              );

                              if (!mounted) return;
                              if (confirm != true) return;

                              await LocalStore.instance.deleteListing(
                                r['id'] as String,
                              );

                              if (!mounted) return;
                              setState(() {});
                            },
                            child: const Text(
                              'Remove permanently',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _ratesPage() {
    return FutureBuilder<double>(
      future: LocalStore.instance.dailyRate(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const KodiLoadingView();
        }

        final rate = snapshot.data!;

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Listing fee settings',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Set the standard price per active listing day. KSh 0 is allowed for a platform-wide launch promotion. Standard listing periods are capped at 30 days; promotional campaigns are capped at 14 days.',
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('CURRENT DAILY RATE'),
                    Text(
                      'KSh ${rate.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: orange,
                      ),
                    ),
                    Text('7 days: KSh ${(rate * 7).toStringAsFixed(0)}'),
                    Text('30 days: KSh ${(rate * 30).toStringAsFixed(0)}'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _changeRate,
                      icon: const Icon(Icons.edit),
                      label: const Text('Change daily rate'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _managePromotion,
                      icon: const Icon(Icons.campaign_outlined),
                      label: const Text('Manage platform-wide promotion'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Rate change history',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            FutureBuilder<List<Map<String, Object?>>>(
              future: LocalStore.instance.rateHistory(),
              builder: (context, history) {
                if (!history.hasData || history.data!.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('No rate changes recorded.'),
                  );
                }

                return Column(
                  children: history.data!.map((r) {
                    return ListTile(
                      dense: true,
                      title: Text(
                        'KSh ${(r['old_rate'] as num).toStringAsFixed(0)} → KSh ${(r['new_rate'] as num).toStringAsFixed(0)}',
                      ),
                      subtitle: Text(r['changed_at'] as String),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _managePromotion() async {
    final existing = await LocalStore.instance.promo();

    final rateCtl = TextEditingController(
      text: existing == null
          ? '0'
          : (existing['daily_rate'] as num).toStringAsFixed(0),
    );

    final daysCtl = TextEditingController(text: '14');
    bool enabled = existing?['enabled'] == 1;

    if (!mounted) return;

    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Platform-wide promotion'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Promotion active'),
                subtitle: const Text(
                  'Applies to all advertisers and eligible listings',
                ),
                value: enabled,
                onChanged: (v) => setDialog(() => enabled = v),
              ),
              TextField(
                controller: rateCtl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  prefixText: 'KSh ',
                  labelText: 'Promotional daily rate (0 allowed)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: daysCtl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Campaign duration (1–14 days)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final rate = double.tryParse(rateCtl.text.trim());
                final days = int.tryParse(daysCtl.text.trim());

                if (rate == null ||
                    rate < 0 ||
                    days == null ||
                    days < 1 ||
                    days > LocalStore.maxPromoDays) {
                  return;
                }

                Navigator.pop(ctx, {
                  'enabled': enabled,
                  'rate': rate,
                  'days': days,
                });
              },
              child: const Text('Save campaign'),
            ),
          ],
        ),
      ),
    );

    if (result == null) return;

    final start = DateTime.now();

    await LocalStore.instance.setPromo(
      enabled: result['enabled'] as bool,
      rate: result['rate'] as double,
      starts: start,
      ends: start.add(Duration(days: result['days'] as int)),
    );

    if (mounted) {
      setState(() {});
      snack(
        context,
        'Promotion settings saved. Campaign is global and ends automatically.',
      );
    }
  }

  Future<void> _changeRate() async {
    final current = await LocalStore.instance.dailyRate();
    final ctl = TextEditingController(text: current.toStringAsFixed(0));

    if (!mounted) return;

    final value = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change daily listing rate'),
        content: TextField(
          controller: ctl,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          decoration: const InputDecoration(
            prefixText: 'KSh ',
            labelText: 'New daily rate',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final n = double.tryParse(ctl.text.trim());
              if (n != null && n >= 0) Navigator.pop(ctx, n);
            },
            child: const Text('Save rate'),
          ),
        ],
      ),
    );

    if (value != null) {
      await LocalStore.instance.setDailyRate(value);
      if (mounted) setState(() {});
    }
  }
}

@pragma('vm:entry-point')
Route<void> _adminReportRouteBuilder(
  BuildContext context,
  Object? arguments,
) {
  final args = arguments as Map<dynamic, dynamic>;

  return MaterialPageRoute<void>(
    builder: (_) => AdminReportScreen(
      title: args['title'] as String,
    ),
  );
}

class AdminReportScreen extends StatefulWidget {
  final String title;

  const AdminReportScreen({
    super.key,
    required this.title,
  });

  @override
  State<AdminReportScreen> createState() => _AdminReportScreenState();
}

class _AdminReportScreenState extends State<AdminReportScreen> {
  String _selectedPeriod = 'Today';
  DateTimeRange? _customRange;
  final TextEditingController _searchController =
      TextEditingController();

  List<Map<String, Object?>> _records = [];
  Map<String, Object?>? _overview;
  bool _loading = false;
  bool _hasMore = true;

  bool get _isPlatformOverview =>
      widget.title == 'Platform Overview Report';

  bool get _reportDataAvailable => _isPlatformOverview ||
      const [
        'Property Listings Report',
        'Customer Accounts Report',
        'Owner Accounts Report',
        'Listing Expiry Report',
      ].contains(widget.title);

  @override
  void initState() {
    super.initState();
    _loadReportRecords();
  }

  Future<void> _loadReportRecords({bool reset = true}) async {
    if (_loading) return;

    if (!_reportDataAvailable) {
      setState(() {
        _records.clear();
        _overview = null;
        _hasMore = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      if (reset) {
        _records.clear();
        _overview = null;
        _hasMore = true;
      }
    });

    try {
      await LocalStore.instance.ready;
      final range = _currentPeriod();

      if (_isPlatformOverview) {
        final overview =
            await LocalStore.instance.adminPlatformOverview(
          start: range.start,
          end: range.end,
        );

        if (!mounted) return;

        setState(() {
          _overview = overview;
          _records.clear();
          _hasMore = false;
          _loading = false;
        });
        return;
      }

      final results =
          await LocalStore.instance.adminReportRecords(
        reportTitle: widget.title,
        start: range.start,
        end: range.end,
        search: _searchController.text,
        limit: 32,
        offset: reset ? 0 : _records.length,
      );

      if (!mounted) return;

      setState(() {
        _records.addAll(results);
        _hasMore = results.length == 32;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not load report records.'),
        ),
      );
    }
  }

  Future<void> _loadMoreRecords() async {
    if (_loading || !_hasMore) return;
    await _loadReportRecords(reset: false);
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  DateTimeRange _currentPeriod() {
    final today = DateTime.now();

    switch (_selectedPeriod) {
      case 'Last 7 days':
        return DateTimeRange(
          start: today.subtract(const Duration(days: 6)),
          end: today,
        );
      case 'Last 30 days':
        return DateTimeRange(
          start: today.subtract(const Duration(days: 29)),
          end: today,
        );
      case 'Last 32 days':
        return DateTimeRange(
          start: today.subtract(const Duration(days: 31)),
          end: today,
        );
      case 'Custom date range':
        return _customRange ??
            DateTimeRange(start: today, end: today);
      default:
        return DateTimeRange(start: today, end: today);
    }
  }

  Future<void> _chooseCustomRange() async {
    final today = DateTime.now();

    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      initialDateRange: _customRange ??
          DateTimeRange(start: today, end: today),
    );

    if (selected != null) {
      setState(() {
        _customRange = selected;
        _selectedPeriod = 'Custom date range';
      });
      await _loadReportRecords();
    }
  }

  String get _periodText {
    final range = _currentPeriod();
    return '${_formatDate(range.start)} - ${_formatDate(range.end)}';
  }
  Future<List<Map<String, Object?>>> _loadAllReportRecordsForPdf() async {
    if (!_reportDataAvailable) return [];

    await LocalStore.instance.ready;
    final range = _currentPeriod();
    final allRecords = <Map<String, Object?>>[];
    var offset = 0;

    while (true) {
      final batch =
          await LocalStore.instance.adminReportRecords(
        reportTitle: widget.title,
        start: range.start,
        end: range.end,
        search: _searchController.text,
        limit: 32,
        offset: offset,
      );

      if (batch.isEmpty) break;

      allRecords.addAll(batch);
      offset += batch.length;

      if (batch.length < 32) break;
    }

    return allRecords;
  }

  List<MapEntry<String, String>> _platformOverviewRows(
    Map<String, Object?> overview,
  ) {
    final rows = <MapEntry<String, String>>[
      MapEntry(
        'Customer Accounts',
        overview['customerAccounts'].toString(),
      ),
      MapEntry(
        'Owner Accounts',
        overview['ownerAccounts'].toString(),
      ),
      MapEntry(
        'Property Listings',
        overview['propertyListings'].toString(),
      ),
      MapEntry(
        'Daily Listing Rate',
        'KSh ${overview['dailyListingRate']}',
      ),
    ];

    final statuses =
        overview['listingStatuses'] as List? ?? [];

    for (final item in statuses) {
      final status = item as Map;
      rows.add(
        MapEntry(
          'Listings — ${status['status'] ?? 'Other'}',
          (status['total'] ?? 0).toString(),
        ),
      );
    }

    return rows;
  }
  
  Future<pw.Document> _createReportPdf() async {
    await LocalStore.instance.ready;

    final range = _currentPeriod();
    final overview = _isPlatformOverview
        ? await LocalStore.instance.adminPlatformOverview(
            start: range.start,
            end: range.end,
          )
        : null;

    final reportRecords = _isPlatformOverview
        ? <Map<String, Object?>>[]
        : await _loadAllReportRecordsForPdf();

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Text(
            'KODI.',
            style: pw.TextStyle(
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            widget.title,
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Reporting period: $_periodText'),
          pw.Divider(),
          pw.SizedBox(height: 12),
          if (_isPlatformOverview)
            ..._platformOverviewRows(overview!).map(
              (row) => pw.Text('${row.key}: ${row.value}'),
            )
          else if (reportRecords.isEmpty)
            pw.Text('No records found for this reporting period.')
          else
            ...reportRecords.map((record) {
              final recordTitle =
                  record['title']?.toString() ??
                  record['name']?.toString() ??
                  'Record';

              final details = [
                record['category'],
                record['county'],
                record['town'],
                record['phone'],
                record['email'],
                record['status'],
                record['expires_at'],
                record['created_at'],
              ]
                  .where((value) =>
                      value != null &&
                      value.toString().isNotEmpty)
                  .map((value) => value.toString())
                  .join(' • ');

              return pw.Column(
                crossAxisAlignment:
                    pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    recordTitle,
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    details.isEmpty
                        ? 'No additional details'
                        : details,
                  ),
                  pw.Divider(),
                ],
              );
            }),
        ],
      ),
    );

    return pdf;
  }

  Future<void> _downloadPdf() async {
    try {
      final pdf = await _createReportPdf();
      final directory =
          await getApplicationDocumentsDirectory();
      final fileName = widget.title
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
      final file = File(
        '${directory.path}/${fileName}_report.pdf',
      );

      await file.writeAsBytes(await pdf.save());

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF saved to ${file.path}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the report PDF.'),
        ),
      );
    }
  }

  Future<void> _printReport() async {
    try {
      final pdf = await _createReportPdf();

      await Printing.layoutPdf(
        onLayout: (format) => pdf.save(),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the print screen.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: orange,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(
            child: Text(
              'KODI.',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: orange,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Reporting period: $_periodText',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            value: _selectedPeriod,
            decoration: const InputDecoration(
              labelText: 'Date period',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'Today',
                child: Text('Today'),
              ),
              DropdownMenuItem(
                value: 'Last 7 days',
                child: Text('Last 7 days'),
              ),
              DropdownMenuItem(
                value: 'Last 30 days',
                child: Text('Last 30 days'),
              ),
              DropdownMenuItem(
                value: 'Last 32 days',
                child: Text('Last 32 days'),
              ),
              DropdownMenuItem(
                value: 'Custom date range',
                child: Text('Custom date range'),
              ),
            ],
            onChanged: (value) async {
              if (value == null) return;

              if (value == 'Custom date range') {
                await _chooseCustomRange();
              } else {
                setState(() {
                  _selectedPeriod = value;
                });
                await _loadReportRecords();
              }
            },
          ),
          if (_selectedPeriod == 'Custom date range') ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _chooseCustomRange,
              icon: const Icon(Icons.date_range),
              label: const Text('Choose date range'),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            onSubmitted: (_) => _loadReportRecords(),
            decoration: InputDecoration(
              labelText: 'Search report',
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _searchController.clear();
                  _loadReportRecords();
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (!_reportDataAvailable)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Data source is not yet available for this report.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else if (_isPlatformOverview &&
              _loading &&
              _overview == null)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_isPlatformOverview && _overview != null)
            ..._platformOverviewRows(_overview!).map((row) {
              return Card(
                child: ListTile(
                  title: Text(row.key),
                  trailing: Text(
                    row.value,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            })
          else if (_loading && _records.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_records.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No records found for this period.'),
              ),
            )
          else ...[
            ..._records.map((record) {
              final title =
                  record['title']?.toString() ??
                  record['name']?.toString() ??
                  'Record';

              final details = [
                record['category'],
                record['county'],
                record['town'],
                record['phone'],
                record['email'],
                record['status'],
                record['expires_at'],
                record['created_at'],
              ]
                  .where((value) =>
                      value != null &&
                      value.toString().isNotEmpty)
                  .map((value) => value.toString())
                  .join(' • ');

              return Card(
                child: ListTile(
                  title: Text(title),
                  subtitle: Text(
                    details.isEmpty ? 'No additional details' : details,
                  ),
                ),
              );
            }),
          ],
          if (!_isPlatformOverview) ...[
            const Divider(),
            Text(
              'Records loaded: ${_records.length}',
              textAlign: TextAlign.center,
            ),
            if (_hasMore && _reportDataAvailable)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton(
                  onPressed: _loading ? null : _loadMoreRecords,
                  child: Text(
                    _loading ? 'Loading...' : 'Load More (32)',
                  ),
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: _downloadPdf,
                icon: const Icon(Icons.download),
                label: const Text('Download PDF'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _printReport,
                style: FilledButton.styleFrom(
                  backgroundColor: orange,
                ),
                icon: const Icon(Icons.print),
                label: const Text('Print Report'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

@pragma('vm:entry-point')
Route<void> _adminPersonalDetailsRouteBuilder(
  BuildContext context,
  Object? arguments,
) {
  return MaterialPageRoute<void>(
    builder: (_) => const AdminPersonalDetailsScreen(),
  );
}

class AdminPersonalDetailsScreen extends StatefulWidget {
  const AdminPersonalDetailsScreen({super.key});

  @override
  State<AdminPersonalDetailsScreen> createState() =>
      _AdminPersonalDetailsScreenState();
}

class _AdminPersonalDetailsScreenState
    extends State<AdminPersonalDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final profile = await LocalStore.instance.adminProfile();

    if (!mounted) return;

    _name.text = profile?['name'] as String? ?? '';
    _phone.text = profile?['phone'] as String? ?? '';
    _email.text = profile?['email'] as String? ?? '';

    setState(() => loading = false);
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => saving = true);

    try {
      await LocalStore.instance.updateAdminProfile(
        name: _name.text,
        phone: _phone.text,
        email: _email.text,
      );

      if (!mounted) return;

      snack(context, 'Administrator details saved.');
    } catch (_) {
      if (!mounted) return;

      snack(context, 'Could not save administrator details.');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Personal Details'),
      ),
      body: loading
          ? const KodiLoadingView()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter your full name.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null ||
                          !RegExp(r'^\d{10}$').hasMatch(value.trim())) {
                        return 'Enter a valid 10-digit phone number.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Address (Optional)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isNotEmpty &&
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(email)) {
                        return 'Enter a valid email address.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: saving ? null : _saveProfile,
                    style: FilledButton.styleFrom(
                      backgroundColor: orange,
                      padding: const EdgeInsets.all(16),
                    ),
                    child: Text(
                      saving ? 'Saving...' : 'Save Details',
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}


class AdminProfileScreen extends StatelessWidget {
  const AdminProfileScreen({super.key});

  void _notReady(BuildContext context) {
    snack(context, 'This section has not been set up yet.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline, color: orange),
              title: const Text('Personal Details'),
              subtitle: const Text('View and edit your personal details'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.restorablePush<void>(
                  context,
                  _adminPersonalDetailsRouteBuilder,
                );
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: orange),
              title: const Text('Profile Picture'),
              subtitle: const Text('View or update your profile picture'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.restorablePush<void>(
                  context,
                  _adminProfilePictureRouteBuilder,
                );
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline, color: orange),
              title: const Text('Change Password'),
              subtitle: const Text('Update your administrator password'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.restorablePush<void>(
                  context,
                  _adminChangePasswordRouteBuilder,
                );
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: orange),
              title: const Text('Account Information'),
              subtitle: const Text('View your administrator account details'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.restorablePush<void>(
                  context,
                  _adminAccountInformationRouteBuilder,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

@pragma('vm:entry-point')
Route<void> _adminProfilePictureRouteBuilder(
  BuildContext context,
  Object? arguments,
) {
  return MaterialPageRoute<void>(
    builder: (_) => const AdminProfilePictureScreen(),
  );
}

class AdminProfilePictureScreen extends StatefulWidget {
  const AdminProfilePictureScreen({super.key});

  @override
  State<AdminProfilePictureScreen> createState() =>
      _AdminProfilePictureScreenState();
}

class _AdminProfilePictureScreenState
    extends State<AdminProfilePictureScreen> {
  String? profilePicturePath;
  bool loading = true;
  bool uploading = false;

  final ImagePicker imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadPicture();
  }

  Future<void> _loadPicture() async {
    final path = await LocalStore.instance.adminProfilePicture();

    if (!mounted) return;

    setState(() {
      profilePicturePath = path;
      loading = false;
    });
  }

  Future<void> _uploadPicture() async {
    final XFile? image = await imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null || !mounted) return;

    setState(() => uploading = true);

    try {
      await LocalStore.instance.updateAdminProfilePicture(image.path);
      final path = await LocalStore.instance.adminProfilePicture();

      if (!mounted) return;

      setState(() => profilePicturePath = path);
      snack(context, 'Profile picture updated.');
    } catch (e) {
      if (mounted) {
        snack(context, 'Could not update profile picture.');
      }
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPicture = profilePicturePath != null &&
        File(profilePicturePath!).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Profile Picture'),
      ),
      body: Center(
        child: loading
            ? const CircularProgressIndicator(color: orange)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 64,
                    backgroundColor: Colors.black12,
                    backgroundImage: hasPicture
                        ? FileImage(File(profilePicturePath!))
                        : null,
                    child: hasPicture
                        ? null
                        : const Icon(
                            Icons.person,
                            size: 72,
                            color: Colors.black,
                          ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: uploading ? null : _uploadPicture,
                    style: FilledButton.styleFrom(
                      backgroundColor: orange,
                    ),
                    child: const Text('Upload Picture'),
                  ),
                ],
              ),
      ),
    );
  }
}

@pragma('vm:entry-point')
Route<void> _adminChangePasswordRouteBuilder(
  BuildContext context,
  Object? arguments,
) {
  return MaterialPageRoute<void>(
    builder: (_) => const AdminChangePasswordScreen(),
  );
}

class AdminChangePasswordScreen extends StatefulWidget {
  const AdminChangePasswordScreen({super.key});

  @override
  State<AdminChangePasswordScreen> createState() =>
      _AdminChangePasswordScreenState();
}

class _AdminChangePasswordScreenState
    extends State<AdminChangePasswordScreen> {
  final currentPassword = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();

  bool currentVisible = false;
  bool newVisible = false;
  bool confirmVisible = false;
  bool saving = false;

  @override
  void dispose() {
    currentPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool visible,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: controller,
      obscureText: !visible,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          onPressed: onToggle,
          icon: Icon(
            visible ? Icons.visibility : Icons.visibility_off,
          ),
        ),
      ),
    );
  }

  Future<void> _savePassword() async {
    if (currentPassword.text.isEmpty ||
        newPassword.text.isEmpty ||
        confirmPassword.text.isEmpty) {
      snack(context, 'Please fill in all password fields.');
      return;
    }

    if (newPassword.text.length < 10) {
      snack(context, 'New password must be at least 10 characters.');
      return;
    }

    if (newPassword.text != confirmPassword.text) {
      snack(context, 'New passwords do not match.');
      return;
    }

    if (currentPassword.text == newPassword.text) {
      snack(context, 'Choose a different password.');
      return;
    }

    setState(() => saving = true);

    try {
      final changed = await LocalStore.instance.changeAdminPassword(
        currentPassword.text,
        newPassword.text,
      );

      if (!mounted) return;

      if (!changed) {
        snack(context, 'Current password is incorrect.');
        return;
      }

      currentPassword.clear();
      newPassword.clear();
      confirmPassword.clear();

      snack(context, 'Administrator password changed successfully.');
    } catch (e) {
      if (mounted) {
        snack(context, 'Could not change administrator password.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Change Password'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _passwordField(
            controller: currentPassword,
            label: 'Current Password',
            visible: currentVisible,
            onToggle: () {
              setState(() => currentVisible = !currentVisible);
            },
          ),
          const SizedBox(height: 16),
          _passwordField(
            controller: newPassword,
            label: 'New Password (minimum 10 characters)',
            visible: newVisible,
            onToggle: () {
              setState(() => newVisible = !newVisible);
            },
          ),
          const SizedBox(height: 16),
          _passwordField(
            controller: confirmPassword,
            label: 'Confirm New Password',
            visible: confirmVisible,
            onToggle: () {
              setState(() => confirmVisible = !confirmVisible);
            },
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: saving ? null : _savePassword,
            style: FilledButton.styleFrom(
              backgroundColor: orange,
              padding: const EdgeInsets.all(16),
            ),
            child: Text(
              saving ? 'Saving...' : 'Change Password',
            ),
          ),
        ],
      ),
    );
  }
}

@pragma('vm:entry-point')
Route<void> _adminAccountInformationRouteBuilder(
  BuildContext context,
  Object? arguments,
) {
  return MaterialPageRoute<void>(
    builder: (_) => const AdminAccountInformationScreen(),
  );
}

class AdminAccountInformationScreen extends StatefulWidget {
  const AdminAccountInformationScreen({super.key});

  @override
  State<AdminAccountInformationScreen> createState() =>
      _AdminAccountInformationScreenState();
}

class _AdminAccountInformationScreenState
    extends State<AdminAccountInformationScreen> {
  Map<String, Object?>? account;
  bool loading = true;
  bool loadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadAccountInformation();
  }

  Future<void> _loadAccountInformation() async {
    try {
      final result =
          await LocalStore.instance.adminAccountInformation();

      if (!mounted) return;

      setState(() {
        account = result;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        loadFailed = true;
        loading = false;
      });
    }
  }

  String _value(String key) {
    final value = account?[key]?.toString().trim() ?? '';
    return value.isEmpty ? 'Not provided' : value;
  }

  String _creationDate() {
    final rawDate = account?['created_at']?.toString();
    final date = DateTime.tryParse(rawDate ?? '');

    if (date == null) return 'Not available';

    final localDate = date.toLocal();

    return '${localDate.day.toString().padLeft(2, '0')}/'
        '${localDate.month.toString().padLeft(2, '0')}/'
        '${localDate.year}';
  }

  Widget _informationTile(String label, String value) {
    return Card(
      child: ListTile(
        title: Text(label),
        subtitle: Text(value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Account Information'),
      ),
      body: loading
          ? const KodiLoadingView()
          : loadFailed
              ? const Center(
                  child: Text(
                    'Could not load administrator account information.',
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    _informationTile(
                      'Administrator Username',
                      _value('username'),
                    ),
                    _informationTile(
                      'Phone Number',
                      _value('phone'),
                    ),
                    _informationTile(
                      'Email Address',
                      _value('email'),
                    ),
                    _informationTile(
                      'Account Creation Date',
                      _creationDate(),
                    ),
                  ],
                ),
    );
  }
}

class MainScreen extends StatefulWidget {
  final Map<String, Object?> user;
  final VoidCallback onLogout;
  final ValueChanged<Map<String, Object?>> onSwitch;
  final Future<void> Function(ThemeMode) onThemeChanged;
  final Future<void> Function(String) onLanguageChanged;

  const MainScreen({
    super.key,
    required this.user,
    required this.onLogout,
    required this.onSwitch,
    required this.onThemeChanged,
    required this.onLanguageChanged,
  });

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>
    with RestorationMixin {
  final RestorableInt _tab = RestorableInt(0);
  final RestorableTextEditingController _searchController =
      RestorableTextEditingController();
  final RestorableString _category = RestorableString('');
  final RestorableString _county = RestorableString('');
  final RestorableBool _hasSearched = RestorableBool(false);
  final RestorableBool _showAddListing = RestorableBool(false);
  @override
  String? get restorationId => 'main_screen';
  @override
  void restoreState(
    RestorationBucket? oldBucket,
    bool initialRestore,
  ) {
    registerForRestoration(_tab, 'selected_tab');
    registerForRestoration(_searchController, 'search_text');
    search = _searchController.value.text;
    registerForRestoration(_category, 'selected_category');
    category = _category.value;
    registerForRestoration(_county, 'selected_county');
    county = _county.value;
    registerForRestoration(_hasSearched, 'search_results_shown');
    hasSearched = _hasSearched.value;
    registerForRestoration(_showAddListing, 'show_add_listing');
  }
  
  @override
  void dispose() {
    _tab.dispose();
    _searchController.dispose();
    _category.dispose();
    _county.dispose();
    _hasSearched.dispose();
    _showAddListing.dispose();
    super.dispose();
  }
  
  String search = '';
  String category = '';
  String county = '';
  bool hasSearched = false;

  @override
  void didUpdateWidget(covariant MainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.user['id'] != widget.user['id'] ||
        oldWidget.user['role'] != widget.user['role']) {
      _tab.value = 0;
      _searchController.value.clear();
      search = '';
      _category.value = '';
      category = '';
      _county.value = '';
      county = '';
      hasSearched = false;
      _hasSearched.value = false;
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final owner = widget.user['role'] == 'Owner';
    final guest = widget.user['id'] == 'guest';

    final pages = owner
        ? [_ownerPage(), _profilePage()]
        : guest
            ? [_browsePage()]
            : [_browsePage(), _profilePage()];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (_showAddListing.value) {
          setState(() => _showAddListing.value = false);
        } else if (_tab.value != 0) {
          setState(() => _tab.value = 0);
        } else {
          widget.onLogout();
        }
      },
      child: Scaffold(
        appBar: _showAddListing.value ? null : AppBar(
          title: const Text(
            'KODI.',
            style: TextStyle(
              color: orange,
              fontWeight: FontWeight.w900,
              fontSize: 25,
            ),
          ),
          actions: [
            if (!guest)
              IconButton(
                tooltip: 'Switch account',
                onPressed: _switch,
                icon: const Icon(Icons.switch_account),
              ),
            IconButton(
              tooltip: 'Refresh',
              onPressed: () => setState(() {}),
              icon: const Icon(Icons.refresh),
            ),
            PopupMenuButton<String>(
              onSelected: _menuAction,
              itemBuilder: (menuContext) => [
                PopupMenuItem(
                  value: 'settings',
                  child: Text(kodiText(menuContext, 'Settings', 'Mipangilio')),
                ),
                PopupMenuItem(
                  value: 'version',
                  child: Text(kodiText(menuContext, 'App version', 'Toleo la programu')),
                ),
                PopupMenuItem(
                  value: 'help',
                  child: Text(kodiText(menuContext, 'Help & FAQs', 'Msaada na Maswali')),
                ),
                PopupMenuItem(
                  value: 'contact',
                  child: Text(kodiText(menuContext, 'Contact us', 'Wasiliana nasi')),
                ),
                PopupMenuItem(value: 'about', child: Text('About KODI.')),
                PopupMenuItem(value: 'notifications', child: Text('Notifications')),
                PopupMenuItem(value: 'terms', child: Text('Terms & Conditions')),
                PopupMenuItem(value: 'privacy', child: Text('Privacy Policy')),
              ],
            ),
          ],
        ),
        body: _showAddListing.value
            ? AddListing(
                user: Map<String, Object?>.from(widget.user),
                onClose: () {
                  setState(() {
                    _showAddListing.value = false;
                  });
                },
                onSaved: () {
                  setState(() {
                    _showAddListing.value = false;
                  });
                },
              )
            : IndexedStack(
                index: _tab.value,
                children: pages,
              ),
        bottomNavigationBar: _showAddListing.value
            ? null
            : NavigationBar(
                selectedIndex: _tab.value,
                onDestinationSelected: (v) {
                  if (guest && v == 1) {
                    widget.onLogout();
                    return;
                  }
                  setState(() => _tab.value = v);
                },
                destinations: owner
                    ? const [
                        NavigationDestination(
                          icon: Icon(Icons.home_work_outlined),
                          label: 'My Listings',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.person_outline),
                          label: 'Profile',
                        ),
                      ]
                    : guest
                        ? const [
                            NavigationDestination(
                              icon: Icon(Icons.search),
                              label: 'Search',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.arrow_back),
                              label: 'Back',
                            ),
                          ]
                        : const [
                            NavigationDestination(
                              icon: Icon(Icons.search),
                              label: 'Search',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.person_outline),
                              label: 'Profile',
                            ),
                          ],
              ),
      ),
    );
  }

  Widget _browsePage() => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Find your space.',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Search rental properties directly from owners.',
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _category.value.isEmpty ? null : _category.value,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: categories
                      .map(
                        (x) => DropdownMenuItem(
                          value: x,
                          child: Text(
                            x,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      category = v ?? '';
                      _category.value = category;
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _county.value.isEmpty ? null : _county.value,
                  decoration: const InputDecoration(
                    labelText: 'County',
                    border: OutlineInputBorder(),
                  ),
                  items: counties
                      .map(
                        (x) => DropdownMenuItem(
                          value: x,
                          child: Text(x),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      county = v ?? '';
                      _county.value = county;
                    });
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    Text('Property, Town and Description'),
                    Text(
                      '(Optional)',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _searchController.value,
                  onChanged: (v) => setState(() => search = v),
                  onSubmitted: (_) {
                    setState(() {
                      search = _searchController.value.text;
                      hasSearched = true;
                      _hasSearched.value = true;
                    });
                  },
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      setState(() {
                        search = _searchController.value.text;
                        hasSearched = true;
                        _hasSearched.value = true;
                      });
                    },
                    icon: const Icon(Icons.search),
                    label: const Text('Search'),
                  ),
                ),
              ],
            ),
          ),        
          Expanded(
            child: !hasSearched
                ? const Center(
                    child: Text(
                      'Use the filters and tap search to view properties.',
                    ),
                  )
                : FutureBuilder(
                    future: LocalStore.instance.listings(
                      query: search,
                      category: category,
                      county: county,
                    ),
                    builder: (c, s) {
                      if (!s.hasData) {
                        return const KodiLoadingView();
                      }

                      final rows = s.data!;

                      if (rows.isEmpty) {
                        return const Center(
                          child: Text(
                            'No approved properties available on this phone yet.',
                          ),
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: rows.length,
                        itemBuilder: (c, i) => ListingCard(
                          key: ValueKey(rows[i]['id']),
                          row: rows[i],
                          isOwner: false,
                          customerId: widget.user['role'] == 'Customer'
                              ? widget.user['id'] as String
                              : null,
                        ),
                      );
                    },
                  ),
          ),
        ],
      );

  Widget _ownerPage() => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Your properties',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: orange,
                  ),
                  onPressed: _addListing,
                  icon: const Icon(Icons.add),
                  label: const Text('Add property'),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder(
              future: LocalStore.instance.listings(
                owner: widget.user['id'] as String,
                allStatuses: true,
              ),
              builder: (c, s) {
                if (!s.hasData) {
                  return const KodiLoadingView();
                }

                final rows = s.data!;

                if (rows.isEmpty) {
                  return const Center(
                    child: Text('You have not added any properties yet.'),
                  );
                }

                return ListView.builder(
                  restorationId: 'owner_listings_scroll',
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  itemBuilder: (c, i) => ListingCard(
                    row: rows[i],
                    isOwner: true,
                    onChanged: () => setState(() {}),
                  ),
                );
              },
            ),
          ),
        ],
      );


  Widget _profilePage() {
    final isOwner = widget.user['role'] == 'Owner';

    return SingleChildScrollView(
      restorationId: 'owner_profile_scroll',
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor: Colors.black12,
              backgroundImage:
                  (widget.user['profile_picture'] as String?) != null
                      ? FileImage(
                          File(widget.user['profile_picture'] as String),
                        )
                      : null,
              child: widget.user['profile_picture'] == null
                  ? const Icon(
                      Icons.person,
                      size: 56,
                      color: Colors.black,
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.user['name'] as String,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          if ((widget.user['phone'] as String?)?.isNotEmpty == true)
            Text(widget.user['phone'] as String),
          if ((widget.user['email'] as String?)?.isNotEmpty == true)
            Text(widget.user['email'] as String),
          const SizedBox(height: 8),
          Chip(label: Text(widget.user['role'] as String)),
          const Divider(height: 32),
          const Text(
            'KODI. • Rent. Fast. Easy.',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: orange,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Offline account. Your profile and property records are stored on this device. They are not shared with other phones.',
          ),
          const SizedBox(height: 20),

          if (isOwner) ...[
            _profileOption(Icons.edit_outlined, 'Edit Profile'),
            _profileOption(Icons.delete_outline, 'Delete Account'),
          ] else ...[
            _profileOption(Icons.favorite, 'My Likes'),
            _profileOption(Icons.bookmark_outline, 'Saved Searches'),
            _profileOption(Icons.history, 'Recently Viewed'),
            _profileOption(Icons.compare_arrows, 'Compare Properties'),
            _profileOption(Icons.contact_phone_outlined, 'Contact History'),
            _profileOption(Icons.notifications_outlined, 'Notifications'),
            _profileOption(Icons.report_outlined, 'Report a Property'),
            _profileOption(Icons.edit_outlined, 'Edit Profile'),
            _profileOption(Icons.delete_outline, 'Delete Account'),
          ],

          TextButton.icon(
            onPressed: () => confirmLogout(context, widget.onLogout),
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
    );
  }

  Future<void> _editProfilePicture() async {
    final picker = ImagePicker();
    String? selectedPicture;

    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Edit Profile'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: Colors.black12,
                backgroundImage: selectedPicture != null
                    ? FileImage(File(selectedPicture!))
                    : null,
                child: selectedPicture == null
                    ? const Icon(
                        Icons.person,
                        size: 56,
                        color: Colors.black,
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () async {
                  final image = await picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 85,
                  );

                  if (!dialogContext.mounted) return;
                  if (image != null) {
                    setDialogState(() {
                      selectedPicture = image.path;
                    });
                  }
                },
                icon: const Icon(Icons.photo_library),
                label: const Text('Upload Picture'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, {
                  'save': true,
                  'path': selectedPicture,
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (result == null || result['save'] != true) return;

    final savedPicture =
        await LocalStore.instance.updateAccountProfilePicture(
      widget.user['id'] as String,
      result['path'] as String?,
    );

    final updatedAccount = await LocalStore.instance.accountById(
      widget.user['id'] as String,
    );

    if (!mounted || updatedAccount == null) return;

    widget.onSwitch(updatedAccount);
    setState(() {});

    snack(
      context,
      savedPicture == null
          ? 'Profile picture set to default.'
          : 'Profile picture updated.',
    );
  }
 
  Widget _profileOption(IconData icon, String label) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        if (label == 'My Likes') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MyLikesPage(
                customerId: widget.user['id'] as String,
              ),
            ),
          );
          return;
        }

        if (label == 'Edit Profile') {
          _editProfilePicture();
          return;
        }

        snack(context, '$label will be available in the online release.');
      },
    );
  }
  Future<void> _checkForUpdates() async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                kodiText(
                  dialogContext,
                  'Checking for updates...',
                  'Inatafuta masasisho...',
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);

    Map<String, dynamic>? release;
    bool noRelease = false;

    try {
      final request = await client.getUrl(
        Uri.parse(
          'https://api.github.com/repos/'
          'kirimipeter-gif/-kodi-offline-app/releases/latest',
        ),
      );

      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'KODI-Android-App',
      );

      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );

      if (response.statusCode == 404) {
        noRelease = true;
      } else if (response.statusCode != 200) {
        throw HttpException('Update check failed.');
      } else {
        final body = await utf8.decoder.bind(response).join();

        release = jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (_) {
      release = null;
    } finally {
      client.close(force: true);
    }

    if (!mounted) return;

    Navigator.of(context, rootNavigator: true).pop();

    if (release == null && !noRelease) {
      snack(
        context,
        'Unable to check for updates. Please connect to the internet and try again.',
      );
      return;
    }

    if (noRelease || release == null) {
      snack(context, 'No published update is available yet.');
      return;
    }

    final latestVersion = (release['tag_name'] as String? ?? '')
        .replaceFirst(RegExp(r'^[vV]'), '');

    final currentParts = kodiAppVersion
        .split('.')
        .map((part) => int.tryParse(part) ?? 0)
        .toList();

    final latestParts = latestVersion
        .split('.')
        .map((part) => int.tryParse(part) ?? 0)
        .toList();

    bool updateAvailable = false;

    for (int i = 0; i < currentParts.length || i < latestParts.length; i++) {
      final current = i < currentParts.length ? currentParts[i] : 0;
      final latest = i < latestParts.length ? latestParts[i] : 0;

      if (latest > current) {
        updateAvailable = true;
        break;
      }

      if (latest < current) break;
    }

    final releaseUrl = release['html_url'] as String? ?? '';

    String downloadUrl = releaseUrl;

    final assets = release['assets'] as List<dynamic>? ?? [];

    for (final asset in assets) {
      if (asset is Map<String, dynamic>) {
        final name = asset['name'] as String? ?? '';

        if (name.toLowerCase().endsWith('.apk')) {
          downloadUrl =
              asset['browser_download_url'] as String? ?? releaseUrl;
          break;
        }
      }
    }

    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          updateAvailable
              ? kodiText(
                  dialogContext,
                  'Update available',
                  'Sasisho linapatikana',
                )
              : kodiText(
                  dialogContext,
                  'No update available',
                  'Hakuna sasisho jipya',
                ),
        ),
        content: Text(
          updateAvailable
              ? 'KODI. $latestVersion is available. '
                  'Your version is $kodiAppVersion.'
              : 'You are using the latest version of KODI.',
        ),
        actions: [
          if (updateAvailable)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                launchUrl(
                  Uri.parse(downloadUrl),
                  mode: LaunchMode.externalApplication,
                );
              },
              child: const Text('Download update'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
  
  void _menuAction(String value) {
    if (value == 'notifications') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (pageContext) => Scaffold(
            body: Center(
              child: ElevatedButton.icon(
                onPressed: () {
                  snack(
                    pageContext,
                    'The KODI. WhatsApp Channel link will be added later.',
                  );
                },
                icon: const Icon(Icons.search),
                label: const Text('Notifications'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return;
    }
    
    if (value == 'settings') {
      showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(kodiText(c, 'Settings', 'Mipangilio')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE2C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  kodiText(c, 'Appearance', 'Mwonekano'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.brightness_auto),
                title: Text(
                  kodiText(c, 'System Default', 'Chaguomsingi ya mfumo'),
                ),
                onTap: () async {
                  Navigator.pop(c);
                  await widget.onThemeChanged(ThemeMode.system);
                },
              ),
              ListTile(
                leading: const Icon(Icons.light_mode),
                title: Text(kodiText(c, 'Light Mode', 'Hali ya mwanga')),
                onTap: () async {
                  Navigator.pop(c);
                  await widget.onThemeChanged(ThemeMode.light);
                },
              ),
              ListTile(
                leading: const Icon(Icons.dark_mode),
                title: Text(kodiText(c, 'Dark Mode', 'Hali ya giza')),
                onTap: () async {
                  Navigator.pop(c);
                  await widget.onThemeChanged(ThemeMode.dark);
                },
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE2C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  kodiText(c, 'Language', 'Lugha'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.language),
                title: const Text('English'),
                onTap: () async {
                  Navigator.pop(c);
                  await widget.onLanguageChanged('en');
                },
              ),
              ListTile(
                leading: const Icon(Icons.language),
                title: const Text('Kiswahili'),
                onTap: () async {
                  Navigator.pop(c);
                  await widget.onLanguageChanged('sw');
                },
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE2C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  kodiText(c, 'App Information', 'Taarifa za Programu'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(
                  kodiText(c, 'App Version', 'Toleo la Programu'),
                ),
                subtitle: const Text('KODI. Offline • Version 1.0.0'),
              ),
              ListTile(
                leading: const Icon(Icons.system_update),
                title: Text(
                  kodiText(
                    c,
                    'Check for Updates',
                    'Angalia Masasisho',
                  ),
                ),
                onTap: () async {
                  Navigator.pop(c);
                  await _checkForUpdates();
                },
              ),
              const SizedBox(height: 8),
              Center(
                child: ElevatedButton.icon(
                  onPressed: () {
                    snack(
                      c,
                      'The KODI. WhatsApp Channel link will be added later.',
                    );
                  },
                  icon: const Icon(Icons.search),
                  label: const Text('Notifications'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                  ),
                ),
              ),            
            ],
          ),
        ),
      );
      return;
    }

    final messages = {
      'version': 'KODI. Offline • Version 1.0.0',
      'help': 'For assistance, contact KODI support.',
      'contact': 'Contact details will be published before public launch.',
      'about':
          'KODI. connects property owners directly with people looking to rent. Rent. Fast. Easy.',
      'terms':
          'Terms and Conditions must be reviewed and published before public launch.',
      'privacy':
          'Privacy Policy must be reviewed and published before public launch.',
    };

    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(value[0].toUpperCase() + value.substring(1)),
        content: Text(messages[value] ?? ''),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _switch() async {
    final list = await LocalStore.instance.accounts();

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text(
                'Choose an account',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            ...list.map(
              (a) => ListTile(
                leading: CircleAvatar(
                  radius: 22,
                  backgroundColor: Colors.black12,
                  backgroundImage: a['profile_picture'] != null
                      ? FileImage(
                          File(a['profile_picture'] as String),
                        )
                      : null,
                  child: a['profile_picture'] == null
                      ? const Icon(
                          Icons.person,
                          size: 26,
                          color: Colors.black,
                        )
                      : null,
                ),
                title: Text(a['name'] as String),
subtitle: Text(
  '${a['role']} • ${a['email'] ?? 'No email added'}',
),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onSwitch(a);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addListing() {
    setState(() {
      _showAddListing.value = true;
    });
  }
}

class MyLikesPage extends StatelessWidget {
  final String customerId;

  const MyLikesPage({
    super.key,
    required this.customerId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Likes'),
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: LocalStore.instance.likedListings(customerId),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const KodiLoadingView();
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load your Likes.'),
            );
          }

          final rows = snapshot.data ?? [];

          if (rows.isEmpty) {
            return const Center(
              child: Text('You have not Liked any properties yet.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              return ListingCard(
                row: rows[index],
                isOwner: false,
                customerId: customerId,
              );
            },
          );
        },
      ),
    );
  }
}

class AddListing extends StatefulWidget {
  static final Map<String, Map<String, Object?>> drafts = {};

  final Map<String, Object?> user;
  final Map<String, Object?>? listing;
  final VoidCallback? onClose;
  final VoidCallback? onSaved;

  const AddListing({
    super.key,
    required this.user,
    this.listing,
    this.onClose,
    this.onSaved,
  });
  
  @pragma('vm:entry-point')
  static Route<Object?> restorationRouteBuilder(
    BuildContext context,
    Object? arguments,
  ) {
    final data = arguments as Map;

    return MaterialPageRoute<Object?>(
      builder: (_) => AddListing(
        user: Map<String, Object?>.from(data['user'] as Map),
        listing: data['listing'] == null
            ? null
            : Map<String, Object?>.from(data['listing'] as Map),
      ),
    );
  }
  
  @override
  State<AddListing> createState() => _AddListingState();
}

class _AddListingState extends State<AddListing>
    with RestorationMixin {
  TextEditingController get title => _restorableTitle.value;
  TextEditingController get town => _restorableTown.value;
  TextEditingController get rent => _restorableRent.value;
  TextEditingController get salePrice => _restorableSalePrice.value;
  TextEditingController get desc => _restorableDesc.value;

  final _restorableTitle = RestorableTextEditingController();
  final _restorableTown = RestorableTextEditingController();
  final _restorableRent = RestorableTextEditingController();
  final _restorableSalePrice = RestorableTextEditingController();
  final _restorableDesc = RestorableTextEditingController();

  String cat = categories.first;
  String county = 'Mombasa';
  final _restorableCategory = RestorableString('');
  final _restorableCounty = RestorableString('');
  
  String period = 'Per month';
  final _restorablePeriod = RestorableString('Per month');
  String transactionType = 'Rental';
  final _restorableTransactionType = RestorableString('Rental');

  final List<String> photos = [];
  final _restorablePhotos = RestorableString('[]');
  bool saving = false;
  bool _draftListenersAttached = false;
  String get _draftKey =>
      'add_listing_draft_${widget.user['id'] ?? widget.user['phone'] ?? 'owner'}';

  @override
  String? get restorationId => 'add_listing_form';

  void _saveDraft() {
    if (widget.listing != null) return;

    AddListing.drafts[_draftKey] = {
      'title': title.text,
      'town': town.text,
      'rent': rent.text,
      'salePrice': salePrice.text,
      'description': desc.text,
      'category': cat,
      'county': county,
      'period': period,
      'transactionType': transactionType,
      'photos': List<String>.from(photos),
    };
  }

  void _restoreDraft() {
    if (widget.listing != null) return;

    final draft = AddListing.drafts[_draftKey];
    if (draft == null) return;

    title.text = (draft['title'] ?? '').toString();
    town.text = (draft['town'] ?? '').toString();
    rent.text = (draft['rent'] ?? '').toString();
    salePrice.text = (draft['salePrice'] ?? '').toString();
    desc.text = (draft['description'] ?? '').toString();

    if (categories.contains(draft['category'])) {
      cat = draft['category'] as String;
      _restorableCategory.value = cat;
    }

    if (counties.contains(draft['county'])) {
      county = draft['county'] as String;
      _restorableCounty.value = county;
    }

    period = (draft['period'] ?? period).toString();
    transactionType =
        (draft['transactionType'] ?? transactionType).toString();

    _restorablePeriod.value = period;
    _restorableTransactionType.value = transactionType;

    final savedPhotos = draft['photos'];
    if (savedPhotos is List) {
      photos
        ..clear()
        ..addAll(
          savedPhotos
              .whereType<String>()
              .where((path) => path.isNotEmpty && File(path).existsSync())
              .take(LocalStore.maxPhotos),
        );
    }

    _restorablePhotos.value = jsonEncode(photos);
  }

  @override
  void restoreState(
    RestorationBucket? oldBucket,
    bool initialRestore,
  ) {
    registerForRestoration(_restorableTitle, 'listing_title');
    registerForRestoration(_restorableTown, 'listing_town');
    registerForRestoration(_restorableRent, 'listing_rent');
    registerForRestoration(_restorableSalePrice, 'listing_sale_price');
    registerForRestoration(_restorableDesc, 'listing_description');
    registerForRestoration(_restorableCategory, 'listing_category');
    registerForRestoration(_restorableCounty, 'listing_county');
    registerForRestoration(
      _restorableTransactionType,
      'listing_transaction_type',
    );

    if (bucket?.contains('listing_transaction_type') == true) {
      transactionType = _restorableTransactionType.value;
    } else {
      _restorableTransactionType.value = transactionType;
    }

    registerForRestoration(
      _restorablePeriod,
      'listing_rent_period',
    );

    if (bucket?.contains('listing_rent_period') == true) {
      period = _restorablePeriod.value;
    } else {
      _restorablePeriod.value = period;
    }
    registerForRestoration(
      _restorablePhotos,
      'listing_photo_paths',
    );

    if (bucket?.contains('listing_photo_paths') == true) {
      try {
        final restoredPhotos = jsonDecode(_restorablePhotos.value);
        if (restoredPhotos is List) {
          photos
            ..clear()
            ..addAll(
              restoredPhotos
                  .whereType<String>()
                  .where(
                    (path) =>
                        path.isNotEmpty && File(path).existsSync(),
                  )
                  .take(LocalStore.maxPhotos),
            );
        }
      } catch (_) {}
    } else {
      _restorablePhotos.value = jsonEncode(photos);
    }   
    
    if (_restorableCategory.value.isEmpty) {
      _restorableCategory.value = cat;
    } else {
      cat = _restorableCategory.value;
    }

    if (_restorableCounty.value.isEmpty) {
      _restorableCounty.value = county;
    } else {
      county = _restorableCounty.value;
    }
    if (widget.listing != null &&
        bucket?.contains('listing_title') != true) {
      title.text = (widget.listing!['title'] ?? '').toString();
      town.text = (widget.listing!['town'] ?? '').toString();
      rent.text = formatRentAmount(widget.listing!['rent']);
      desc.text = (widget.listing!['description'] ?? '').toString();
    }

    if (widget.listing == null) {
      _restoreDraft();

      if (!_draftListenersAttached) {
        title.addListener(_saveDraft);
        town.addListener(_saveDraft);
        rent.addListener(_saveDraft);
        salePrice.addListener(_saveDraft);
        desc.addListener(_saveDraft);
        _draftListenersAttached = true;
      }
    }
  }

  @override
  void initState() {
    super.initState();

    final listing = widget.listing;
    if (listing != null) {

      if (categories.contains(listing['category'])) {
        cat = listing['category'] as String;
      }
      if (counties.contains(listing['county'])) {
        county = listing['county'] as String;
      }

      period = (listing['period'] ?? period).toString();
      transactionType =
          (listing['transaction_type'] ?? 'Rental').toString();

      try {
        final decoded =
            jsonDecode(listing['photos_json'] as String? ?? '[]');

        if (decoded is List) {
          photos.addAll(
            decoded
                .whereType<String>()
                .where((path) => path.isNotEmpty && File(path).existsSync())
                .take(LocalStore.maxPhotos),
          );
        }
      } catch (_) {}

      if (photos.isEmpty) {
        final first = listing['photo'] as String?;
        if (first != null &&
            first.isNotEmpty &&
            File(first).existsSync()) {
          photos.add(first);
        }
      }
    }
  }
  
  @override
  void dispose() {
    _restorableTitle.dispose();
    _restorableTown.dispose();
    _restorableRent.dispose();
    _restorableSalePrice.dispose();
    _restorableDesc.dispose();
    _restorableCategory.dispose();
    _restorableCounty.dispose();
    _restorablePeriod.dispose();
    _restorableTransactionType.dispose();
    _restorablePhotos.dispose();
    super.dispose();
  }  
  
  int get wordCount {
    return desc.text.trim().isEmpty
        ? 0
        : desc.text.trim().split(RegExp(r'\s+')).length;
  }

  Future<void> pickPhotos() async {
    if (photos.length >= LocalStore.maxPhotos) {
      snack(context, 'Maximum 6 photos per property.');
      return;
    }

    final xs = await ImagePicker().pickMultiImage(
      imageQuality: 82,
      maxWidth: 1600,
    );

    if (!mounted) return;
    if (xs.isEmpty) return;

    final dir = await getApplicationDocumentsDirectory();

    for (final x in xs.take(LocalStore.maxPhotos - photos.length)) {
      final dest = p.join(
        dir.path,
        'property_${const Uuid().v4()}${p.extension(x.path)}',
      );

      await File(x.path).copy(dest);
      photos.add(dest);
    }

    if (!mounted) return;

    _restorablePhotos.value = jsonEncode(photos);
    _saveDraft();
    setState(() {});
  }

  Future<void> save() async {
    if (transactionType == 'Sale') {
      snack(
        context,
        'Buy & Sale submission is not available yet.',
      );
      return;
    }
    
final amount = int.tryParse(rent.text.replaceAll(',', ''));

    if (title.text.trim().isEmpty ||
        town.text.trim().isEmpty ||
        amount == null ||
        amount <= 0) {
      snack(context, 'Enter a title, town and valid rent amount.');
      return;
    }

    if (wordCount > LocalStore.maxDescriptionWords) {
      snack(context, 'Description cannot exceed 250 words.');
      return;
    }

    if (photos.isEmpty) {
      snack(context, 'Please add at least one property photo.');
      return;
    }

    setState(() => saving = true);

    try {
      final now = DateTime.now();

      final existing = widget.listing;

      final listingToSave = existing == null
          ? <String, Object?>{
              'id': const Uuid().v4(),
              'owner_id': widget.user['id'],
              'transaction_type': transactionType,
              'title': title.text.trim(),
              'category': cat,
              'county': county,
              'town': town.text.trim(),
              'rent': amount,
              'period': period,
              'description': desc.text.trim(),
              'phone': widget.user['phone'],
              'photo': photos.first,
              'photos_json': jsonEncode(photos),
              'listing_days': 30,
              'starts_at': null,
              'expires_at': null,
              'property_fingerprint':
                  '${cat.toLowerCase()}|${county.toLowerCase()}|${town.text.trim().toLowerCase()}|${title.text.trim().toLowerCase()}',
              'status': 'Pending approval',
              'created_at': now.toIso8601String(),
            }
          : <String, Object?>{
              ...existing,
              'title': title.text.trim(),
              'rent': amount,
              'period': period,
              'description': desc.text.trim(),
              'status': 'Pending approval',
            };

      await LocalStore.instance.saveListing(listingToSave);
      if (existing == null) {
        AddListing.drafts.remove(_draftKey);
      }
      if (mounted) {
        if (widget.onSaved != null) {
          widget.onSaved!();
        } else {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        snack(context, 'Could not submit property. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
Widget build(BuildContext context) => saving
      ? const Scaffold(
          body: KodiLoadingView(),
        )
      : Scaffold(
        appBar: AppBar(
          leading: widget.onClose == null
              ? null
              : IconButton(
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.arrow_back),
                ),
          title: Text(
            widget.listing == null ? 'Add property' : 'Edit Listing',
          ),
        ),
        body: ListView(
          restorationId: 'listing_scroll_position',
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          children: [
            TextField(
              controller: title,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Property title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
DropdownButtonFormField<String>(
              value: cat,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: categories
                  .map(
(x) => DropdownMenuItem<String>(
                      value: x,
                      child: Text(x),
                    ),
                  )
                  .toList(),
              onChanged: widget.listing == null
                  ? (v) => setState(() {
                      cat = v ?? cat;
                      _restorableCategory.value = cat;
                      _saveDraft();
                    })
                  : null,
            ),
            const SizedBox(height: 12),
DropdownButtonFormField<String>(
              value: county,
              decoration: const InputDecoration(
                labelText: 'County',
                border: OutlineInputBorder(),
              ),
              items: counties
                  .map(
(x) => DropdownMenuItem<String>(
                      value: x,
                      child: Text(x),
                    ),
                  )
                  .toList(),
              onChanged: widget.listing == null
                  ? (v) => setState(() {
                      county = v ?? county;
                      _restorableCounty.value = county;
                      _saveDraft();
                    })
                  : null,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: town,
              readOnly: widget.listing != null,
              maxLength: 50,
              inputFormatters: [
                TownAreaFormatter(),
              ],
              decoration: const InputDecoration(
                labelText: 'Town / area (maximum 3 words)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: desc,
              maxLines: 4,
              maxLength: 2000,
onChanged: (value) {
  final words = value.trim().isEmpty
      ? <String>[]
      : value.trim().split(RegExp(r'\s+'));

  if (words.length > LocalStore.maxDescriptionWords) {
    final limited = words
        .take(LocalStore.maxDescriptionWords)
        .join(' ');

    desc.value = TextEditingValue(
      text: limited,
      selection: TextSelection.collapsed(
        offset: limited.length,
      ),
    );
  }

  setState(() {});
},
              decoration: InputDecoration(
                labelText: 'Description (maximum 250 words)',
                helperText: '$wordCount / 250 words',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: pickPhotos,
              icon: const Icon(Icons.photo_library),
              label: Text('Add property photos (${photos.length}/6)'),
            ),
            if (photos.isNotEmpty)
              SizedBox(
                height: 125,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: photos
                      .map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Image.file(
                            File(f),
                            width: 150,
                            fit: BoxFit.cover,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
             const SizedBox(height: 20),
            const Text(
              'SELECT LISTING TYPE',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            RadioListTile<String>(
              title: const Text('RENT'),
              value: 'Rental',
              groupValue: transactionType,
              activeColor: orange,
              onChanged: widget.listing == null
                  ? (value) {
                      setState(() {
                        transactionType = value!;
                        _restorableTransactionType.value =
                            transactionType;
                        _saveDraft();
                      });
                    }
                  : null,
            ),
            RadioListTile<String>(
              title: const Text('SALE'),
              value: 'Sale',
              groupValue: transactionType,
              activeColor: orange,
              onChanged: widget.listing == null
                  ? (value) {
                      setState(() {
                        transactionType = value!;
                        _restorableTransactionType.value =
                            transactionType;
                        _saveDraft();
                      });
                    }
                  : null,
            ),
            if (transactionType == 'Rental') ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: rent,
                      keyboardType: TextInputType.number,
                      inputFormatters: [RentAmountFormatter()],
                      decoration: const InputDecoration(
                        labelText: 'Rent (KSh)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField(
                      value: period,
                      decoration: const InputDecoration(
                        labelText: 'Rent period',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        'Per month',
                        'Per week',
                        'Per day',
                        'Total price',
                      ].map((x) => DropdownMenuItem(
                        value: x,
                        child: Text(x),
                      )).toList(),
                      onChanged: (v) {
                        setState(() {
                          period = v ?? period;
                          _restorablePeriod.value = period;
                          _saveDraft();
                        });
                      },
                    ),
                  ),
                ],
              ),
            ] else ...[
              TextField(
                controller: salePrice,
                keyboardType: TextInputType.number,
                inputFormatters: [RentAmountFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Sale price (KSh)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Buy & Sale submission will be enabled in a later build.',
                style: TextStyle(color: Colors.black54),
              ),
            ],      
            const SizedBox(height: 16),
            const Text(
              'Your listing will be reviewed by KODI administration before it appears to customers.',
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: orange,
                padding: const EdgeInsets.all(15),
              ),
              onPressed: saving ? null : save,
              child: Text(
                saving
                    ? 'Saving...'
                    : widget.listing == null
                        ? 'Submit for approval'
                        : 'Submit for Review',
              ),
            ),
          ),
        ),
      );
}
                    
class ListingCard extends StatefulWidget {
  final Map<String, Object?> row;
  final bool isOwner;
  final VoidCallback? onChanged;
  final String? customerId;

  const ListingCard({
    super.key,
    required this.row,
    required this.isOwner,
    this.onChanged,
    this.customerId,
  });

  @override
  State<ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends State<ListingCard> {
  late Future<Map<String, Object?>?> _ownerFuture;
  int _likeCount = 0;
  int _currentCardPhotoIndex = 0;
  bool _hasLiked = false;

  @override
  void initState() {
    super.initState();

    final ownerId = widget.row['owner_id'] as String?;

    _ownerFuture = ownerId == null || ownerId.isEmpty
        ? Future.value(null)
        : LocalStore.instance.accountById(ownerId);

    _loadLikeData();
  }

  Future<void> _loadLikeData() async {
    final listingId = widget.row['id']?.toString() ?? '';

    if (listingId.isEmpty) return;

    final count = await LocalStore.instance.likeCount(listingId);

    final hasLiked = widget.customerId == null
        ? false
        : await LocalStore.instance.hasLiked(
            widget.customerId!,
            listingId,
          );

    if (!mounted) return;

    setState(() {
      _likeCount = count;
      _hasLiked = hasLiked;
    });
  }

  Future<void> _confirmLike() async {
    final customerId = widget.customerId;
    final listingId = widget.row['id']?.toString() ?? '';

    if (customerId == null ||
        listingId.isEmpty ||
        _hasLiked) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Like this property?'),
        content: const Text(
          'You can Like a property only once. '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm Like'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await LocalStore.instance.addLike(
      customerId,
      listingId,
    );

    await _loadLikeData();
  }
  
  List<String> _getPhotos() {
    final saved = widget.row['photos_json'] as String? ?? '[]';

    try {
      final decoded = jsonDecode(saved);
      if (decoded is List) {
        final photos = decoded
            .whereType<String>()
            .where((path) => path.isNotEmpty && File(path).existsSync())
            .take(6)
            .toList();

        if (photos.isNotEmpty) return photos;
      }
    } catch (_) {}

    final first = widget.row['photo'] as String?;
    if (first != null && first.isNotEmpty && File(first).existsSync()) {
      return [first];
    }

    return [];
  }

  void _openDetails() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PropertyDetailsPage(row: widget.row),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = _getPhotos();


    if (!widget.isOwner) {
      return InkWell(
        onTap: _openDetails,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 110,
                height: 90,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EnlargedPropertyView(
                              row: widget.row,
                              initialIndex: _currentCardPhotoIndex,
                            ),
                          ),
                        );
                      },
                      child: photos.isNotEmpty
                          ? PageView.builder(
                              itemCount: photos.length,
                              onPageChanged: (index) {
                                setState(() {
                                  _currentCardPhotoIndex = index;
                                });
                              },
                              itemBuilder: (context, index) {
                                return Image.file(
                                  File(photos[index]),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: Colors.black12,
                                    child: const Icon(
                                      Icons.image_not_supported,
                                    ),
                                  ),
                                );
                              },
                            )
                          : Container(
                              color: Colors.black12,
                              child: const Icon(Icons.image_not_supported),
                            ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: Material(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          onTap: widget.customerId == null || _hasLiked
                              ? null
                              : _confirmLike,
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _hasLiked
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: Colors.amber,
                                  size: 18,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '$_likeCount',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(
                width: 110,
                child: Text(
                  'Tap photo to enlarge',
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.black54,
                  ),
                ),
              ),
              const SizedBox(height: 2),

              SizedBox(
                width: 110,
                child: Text(
                  widget.row['town'] as String? ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.black54,
                  ),
                ),
              ),
              FutureBuilder<Map<String, Object?>?>(
                future: _ownerFuture,
                builder: (context, snapshot) {
                  final owner = snapshot.data;
                  final ownerName =
                      owner?['name'] as String? ?? '';
                  final ownerPhone =
                      owner?['phone'] as String? ??
                      widget.row['phone'] as String? ??
                      '';
                  final ownerDigits =
                      _whatsAppNumber(ownerPhone);

                  return SizedBox(
                    width: 110,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.black12,
                                child: owner?['profile_picture'] != null
                                    ? ClipOval(
                                        child: Image.file(
                                          File(
                                            owner!['profile_picture']
                                                as String,
                                          ),
                                          width: 24,
                                          height: 24,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) =>
                                                  const Icon(
                                            Icons.person,
                                            size: 16,
                                            color: Colors.black,
                                          ),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.person,
                                        size: 16,
                                        color: Colors.black,
                                      ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    if (ownerName.isNotEmpty)
                                      Text(
                                        'Owner: $ownerName',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 9),
                                      ),
                                    if (ownerPhone.isNotEmpty)
                                      Text(
                                        'Phone: $ownerPhone',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 9),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (ownerPhone.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Call Owner',
                                  onPressed: () => _contact(
                                    context,
                                    'tel:$ownerPhone',
                                  ),
                                  icon: const Icon(
                                    Icons.call,
                                    size: 16,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints:
                                      const BoxConstraints.tightFor(
                                    width: 32,
                                    height: 28,
                                  ),
                                  visualDensity:
                                      VisualDensity.compact,
                                ),
                                IconButton(
                                  tooltip: 'WhatsApp Owner',
                                  onPressed: ownerDigits.isEmpty
                                      ? null
                                      : () => _contact(
                                          context,
                                          'https://wa.me/$ownerDigits',
                                        ),
                                  icon: const Icon(
                                    Icons.chat,
                                    size: 16,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints:
                                      const BoxConstraints.tightFor(
                                    width: 32,
                                    height: 28,
                                  ),
                                  visualDensity:
                                      VisualDensity.compact,
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    }

    
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
if (photos.isNotEmpty)
  GestureDetector(
    onTap: _openDetails,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          File(photos.first),
          width: 110,
          height: 90,
          fit: BoxFit.cover,
        ),
      ),
    ),
  ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: _openDetails,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.row['title'] as String? ?? '',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${widget.row['town']}, '
                        '${widget.row['county']} • '
                        '${widget.row['category']}',
                        style: const TextStyle(
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'KSh ${formatRentAmount(widget.row['rent'])} '
                        '${widget.row['period']}',
                        style: const TextStyle(
                          color: orange,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if ((widget.row['description'] as String? ?? '')
                          .isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            widget.row['description'] as String,
                          ),
                        ),
                    ],
                  ),
                ),

                FutureBuilder<Map<String, Object?>?>(
                  future: _ownerFuture,
                  builder: (context, snapshot) {
                    final owner = snapshot.data;
                    final ownerName =
                        owner?['name'] as String? ?? 'Not available';
                    final ownerPhone =
                        owner?['phone'] as String? ??
                        widget.row['phone'] as String? ??
                        '';
                    final ownerEmail =
                        owner?['email'] as String? ?? '';

                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.black12,
                                child: owner?['profile_picture'] != null
                                    ? ClipOval(
                                        child: Image.file(
                                          File(
                                            owner!['profile_picture']
                                                as String,
                                          ),
                                          width: 24,
                                          height: 24,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) =>
                                                  const Icon(
                                            Icons.person,
                                            size: 16,
                                            color: Colors.black,
                                          ),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.person,
                                        size: 16,
                                        color: Colors.black,
                                      ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Owner: $ownerName'),
                                    Text('Phone / WhatsApp: $ownerPhone'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (ownerEmail.isNotEmpty)
                            Text('Email: $ownerEmail'),
                        ],
                      ),
                    );
                  },
                ),   
                
                if (widget.isOwner)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Status: ${widget.row['status']}',
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'Edit') {
                            final owner = await _ownerFuture;

                            if (!mounted) return;

                            if (owner == null) {
                              snack(context, 'Owner account not found.');
                              return;
                            }

                            final result = await Navigator.push<Object?>(
                              context,
                              MaterialPageRoute<Object?>(
                                builder: (_) => AddListing(
                                  user: Map<String, Object?>.from(owner),
                                  listing: Map<String, Object?>.from(
                                    widget.row,
                                  ),
                                ),
                              ),
                            );

                            if (!mounted) return;

                            if (result == true) {
                              widget.onChanged?.call();
                            }
                            return;
                          }

                          if (v == 'Remove') {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                title: const Text('Remove listing?'),
                                content: const Text(
                                  'Are you sure you want to permanently remove this listing? '
                                  'This action cannot be undone.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, true),
                                    child: const Text('Remove'),
                                  ),
                                ],
                              ),
                            );

                            if (!mounted) return;

                            if (confirm != true) return;

                            await LocalStore.instance.deleteListing(
                              widget.row['id'] as String,
                            );
                          } else {
                            await LocalStore.instance.updateStatus(
                              widget.row['id'] as String,
                              v,
                            );
                          }

                          if (!mounted) return;

                          widget.onChanged?.call();
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'Edit',
                            child: Text('Edit Listing'),
                          ),
                          if (widget.row['status'] == 'Approved')
                            const PopupMenuItem(
                              value: 'Paused',
                              child: Text('Pause Listing'),
                            ),
                          if (widget.row['status'] == 'Paused')
                            const PopupMenuItem(
                              value: 'Approved',
                              child: Text('Resume Listing'),
                            ),
                          const PopupMenuItem(
                            value: 'Remove',
                            child: Text('Remove Listing'),
                          ),
                        ],
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _contact(
                          context,
                          'tel:${widget.row['phone']}',
                        ),
                        icon: const Icon(Icons.call),
                        label: const Text('Call owner'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF218C54),
                        ),
                        onPressed: () => _contact(
                          context,
                          'https://wa.me/${_whatsAppNumber(widget.row['phone'] as String)}',
                        ),
                        icon: const Icon(Icons.chat),
                        label: const Text('WhatsApp'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _contact(BuildContext context, String value) async {
    final uri = Uri.parse(value);

    if (!await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        ) &&
        context.mounted) {
      snack(context, 'Could not open the contact app.');
    }
  }
}


void snack(BuildContext c, String message) {
  ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

Future<void> confirmLogout(
  BuildContext context,
  VoidCallback onLogout,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text(
        'Are you sure you want to log out?',
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    onLogout();
  }
}


class PropertyDetailsPage extends StatelessWidget {
  final Map<String, Object?> row;

  const PropertyDetailsPage({
    super.key,
    required this.row,
  });

  List<String> _getPhotos() {
    final saved = row['photos_json'] as String? ?? '[]';

    try {
      final decoded = jsonDecode(saved);
      if (decoded is List) {
        final photos = decoded
            .whereType<String>()
            .where((path) => path.isNotEmpty && File(path).existsSync())
            .take(6)
            .toList();

        if (photos.isNotEmpty) return photos;
      }
    } catch (_) {}

    final first = row['photo'] as String?;
    if (first != null && first.isNotEmpty && File(first).existsSync()) {
      return [first];
    }

    return [];
  }

  Future<void> _contact(BuildContext context, String value) async {
    final uri = Uri.parse(value);

    if (!await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        ) &&
        context.mounted) {
      snack(context, 'Could not open the contact app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = _getPhotos();
    final ownerId = row['owner_id'] as String?;

    final ownerFuture = ownerId == null
        ? Future<Map<String, Object?>?>.value(null)
        : LocalStore.instance.accountById(ownerId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Property details'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (photos.isNotEmpty)
            PropertyPhotoGallery(
              photos: photos,
              onPhotoTap: (index) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EnlargedPropertyView(
                      row: row,
                      initialIndex: index,
                    ),
                  ),
                );
              },
            )
          else
            Container(
              height: 220,
              color: Colors.black12,
              alignment: Alignment.center,
              child: const Text('No photos available'),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row['title'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${row['town']}, ${row['county']} • ${row['category']}',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'KSh ${formatRentAmount(row['rent'])} ${row['period']}',
                  style: const TextStyle(
                    color: orange,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Divider(height: 28),
                const Text(
                  'Property description',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  row['description'] as String? ?? '',
                  style: const TextStyle(fontSize: 16),
                ),
                const Divider(height: 28),
                const Text(
                  'Owner information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                FutureBuilder<Map<String, Object?>?>(
                  future: ownerFuture,
                  builder: (context, snapshot) {
                    final owner = snapshot.data;

                    final ownerName =
                        owner?['name'] as String? ??
                        'Not available';

                    final ownerPhone =
                        owner?['phone'] as String? ??
                        row['phone'] as String? ??
                        '';

                    final ownerEmail =
                        owner?['email'] as String? ?? '';

                    final digits =
                        _whatsAppNumber(ownerPhone);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Owner: $ownerName'),
                        Text(
                          'Phone / WhatsApp: '
                          '${ownerPhone.isEmpty ? 'Not available' : ownerPhone}',
                        ),
                        if (ownerEmail.isNotEmpty)
                          Text('Email: $ownerEmail'),
                        const SizedBox(height: 12),
                        if (ownerPhone.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _contact(
                                  context,
                                  'tel:$ownerPhone',
                                ),
                                icon: const Icon(Icons.call),
                                label: const Text('Call Owner'),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      const Color(0xFF218C54),
                                ),
                                onPressed: digits.isEmpty
                                    ? null
                                    : () => _contact(
                                        context,
                                        'https://wa.me/$digits',
                                      ),
                                icon: const Icon(Icons.chat),
                                label: const Text('WhatsApp Owner'),
                              ),
                            ],
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}




class EnlargedPropertyView extends StatefulWidget {
  final Map<String, Object?> row;
  final int initialIndex;

  const EnlargedPropertyView({
    super.key,
    required this.row,
    required this.initialIndex,
  });

  @override
  State<EnlargedPropertyView> createState() =>
      _EnlargedPropertyViewState();
}

class _EnlargedPropertyViewState
    extends State<EnlargedPropertyView> {
  late final PageController _pageController;
  late final Future<Map<String, Object?>?> _ownerFuture;
  late int currentIndex;

  List<String> _getPhotos() {
    final saved =
        widget.row['photos_json'] as String? ?? '[]';

    try {
      final decoded = jsonDecode(saved);

      if (decoded is List) {
        final photos = decoded
            .whereType<String>()
            .where(
              (path) =>
                  path.isNotEmpty && File(path).existsSync(),
            )
            .take(6)
            .toList();

        if (photos.isNotEmpty) return photos;
      }
    } catch (_) {}

    final first = widget.row['photo'] as String?;

    if (first != null &&
        first.isNotEmpty &&
        File(first).existsSync()) {
      return [first];
    }

    return [];
  }

  @override
  void initState() {
    super.initState();

    final photos = _getPhotos();

    currentIndex = photos.isEmpty
        ? 0
: widget.initialIndex.clamp(0, photos.length - 1).toInt();

    _pageController = PageController(
      initialPage: currentIndex,
    );

    final ownerId = widget.row['owner_id'] as String?;

    _ownerFuture = ownerId == null
        ? Future.value(null)
        : LocalStore.instance.accountById(ownerId);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _contact(String value) async {
    final uri = Uri.parse(value);

    if (!await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        ) &&
        mounted) {
      snack(context, 'Could not open the contact app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = _getPhotos();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Property'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (photos.isNotEmpty)
            SizedBox(
              height: 360,
              child: PageView.builder(
                controller: _pageController,
                itemCount: photos.length,
                onPageChanged: (index) {
                  setState(() => currentIndex = index);
                },
                itemBuilder: (context, index) {
                  return Center(
                    child: Image.file(
                      File(photos[index]),
                      width: double.infinity,
                      height: 360,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Center(
                        child: Text('Photo unavailable'),
                      ),
                    ),
                  );
                },
              ),
            )
          else
            Container(
              height: 220,
              color: Colors.black12,
              alignment: Alignment.center,
              child: const Text('No photos available'),
            ),
          if (photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${currentIndex + 1}/${photos.length}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.row['title'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.row['town']}, '
                  '${widget.row['county']} • '
                  '${widget.row['category']}',
                  style: const TextStyle(fontSize: 15),
                ),
                const SizedBox(height: 12),
                Text(
                  'KSh ${formatRentAmount(widget.row['rent'])} '
                  '${widget.row['period']}',
                  style: const TextStyle(
                    color: orange,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Divider(height: 28),
                const Text(
                  'Property description',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.row['description'] as String? ?? '',
                  style: const TextStyle(fontSize: 16),
                ),
                const Divider(height: 28),
                const Text(
                  'Owner information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                FutureBuilder<Map<String, Object?>?>(
                  future: _ownerFuture,
                  builder: (context, snapshot) {
                    final owner = snapshot.data;

                    final ownerName =
                        owner?['name'] as String? ??
                        'Not available';

                    final ownerPhone =
                        owner?['phone'] as String? ??
                        widget.row['phone'] as String? ??
                        '';

                    final ownerEmail =
                        owner?['email'] as String? ?? '';

                    final digits =
                        _whatsAppNumber(ownerPhone);

                    return Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.black12,
                              child: owner?['profile_picture'] != null
                                  ? ClipOval(
                                      child: Image.file(
                                        File(
                                          owner!['profile_picture']
                                              as String,
                                        ),
                                        width: 24,
                                        height: 24,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                const Icon(
                                          Icons.person,
                                          size: 16,
                                          color: Colors.black,
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person,
                                      size: 16,
                                      color: Colors.black,
                                    ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Owner: $ownerName'),
                                  Text(
                                    'Phone / WhatsApp: '
                                    '${ownerPhone.isEmpty ? 'Not available' : ownerPhone}',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (ownerEmail.isNotEmpty)
                          Text('Email: $ownerEmail'),
                        const SizedBox(height: 12),
                        if (ownerPhone.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _contact(
                                  'tel:$ownerPhone',
                                ),
                                icon: const Icon(Icons.call),
                                label: const Text('Call Owner'),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      const Color(0xFF218C54),
                                ),
                                onPressed: digits.isEmpty
                                    ? null
                                    : () => _contact(
                                        'https://wa.me/$digits',
                                      ),
                                icon: const Icon(Icons.chat),
                                label: const Text('WhatsApp'),
                              ),
                            ],
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PropertyPhotoGallery extends StatefulWidget {
  final List<String> photos;
  final ValueChanged<int>? onPhotoTap;

  const PropertyPhotoGallery({
    super.key,
    required this.photos,
    this.onPhotoTap,
  });

  @override
  State<PropertyPhotoGallery> createState() =>
      _PropertyPhotoGalleryState();
}

class _PropertyPhotoGalleryState extends State<PropertyPhotoGallery> {
  int currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 260,
          child: PageView.builder(
            itemCount: widget.photos.length,
            onPageChanged: (index) {
              setState(() => currentIndex = index);
            },
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () => widget.onPhotoTap?.call(index),
                child: Image.file(
                  File(widget.photos[index]),
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Text('Photo unavailable'),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Swipe left or right to view all photos.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${currentIndex + 1} of ${widget.photos.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Tap any photo to enlarge it.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class FullScreenPhotoViewer extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;

  const FullScreenPhotoViewer({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

  @override
  State<FullScreenPhotoViewer> createState() =>
      _FullScreenPhotoViewerState();
}

class _FullScreenPhotoViewerState
    extends State<FullScreenPhotoViewer> {
  late final PageController controller;
  late int currentIndex;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${currentIndex + 1} of ${widget.photos.length}',
        ),
      ),
      body: PageView.builder(
        controller: controller,
        itemCount: widget.photos.length,
        onPageChanged: (index) {
          setState(() => currentIndex = index);
        },
        itemBuilder: (context, index) {
          return Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Image.file(
                File(widget.photos[index]),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text(
                  'Photo unavailable',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
