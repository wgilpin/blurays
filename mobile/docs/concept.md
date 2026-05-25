# Serverless Cross-Platform Flutter Blu-ray / DVD Charity Shop Dedup App

## 1. Product Vision: Cross-Platform & Serverless

This document outlines the architectural and UI design concept for a **cross-platform, serverless app built with Flutter (Dart)**.

By leveraging Flutter, the app is written once and runs natively on both **Android** (your current device) and **iOS** (your device in 6 months) with 100% code reuse across the database, matching engine, network logic, and UI layer.

### Key Architectural Advantages
1. **Zero Duplicate Effort**: Develop once and deploy to Android today. In 6 months, simply compile the exact same codebase for iOS.
2. **Zero Server Maintenance**: The client communicates directly with APIs (Gemini and TMDB) using the user's personal API keys, avoiding backend server hosting costs.
3. **Local-First & Offline-Capable**: The library inventory and wanted list reside in a local SQLite database (`drift`). Once seeded, matching charity shop shelves runs instantly on-device without internet access.
4. **Unified Custom Rendering**: Flutter's custom rendering engine (Impeller/Skia) guarantees that the brutalist, warm-paper "Industrial Sepia" theme is rendered identically on iOS and Android.

---

## 2. Cross-Platform System Architecture

The serverless Flutter architecture coordinates data persistence, direct API integration, and platform-native hardware layers under a single shared codebase:

```mermaid
graph TD
    %% Styling
    classDef sepiaFill fill:#fdf9f1,stroke:#271310,stroke-width:2px,color:#1c1c17;
    classDef databaseFill fill:#ece8e0,stroke:#271310,stroke-width:2px,color:#1c1c17;
    classDef externalFill fill:#fed7ca,stroke:#75584d,stroke-width:2px,color:#271310;
    
    subgraph Flutter Shared Codebase [Dart / Flutter SDK]
        UI[Flutter UI Layer<br/>'Industrial Sepia' Theme]:::sepiaFill
        State[State Management<br/>Riverpod / BLoC / ChangeNotifier]:::sepiaFill
        Engine[Local Matching Engine<br/>Levenshtein & Normalise]:::sepiaFill
        
        subgraph Shared Storage [On-Device Data]
            DB[Drift / SQLite DB]:::databaseFill
            SecureStorage[Flutter Secure Storage<br/>API Keys & Settings]:::databaseFill
        end
        
        CameraPlugin[camera package]:::sepiaFill
        Dio[Dio / Http Client]:::sepiaFill
    end
    
    subgraph Platform Native [OS Layer]
        Keychain[iOS Keychain]:::databaseFill
        Keystore[Android Keystore]:::databaseFill
        IOSCam[iOS AVFoundation]:::sepiaFill
        AndroidCam[Android Camera2]:::sepiaFill
    end
    
    subgraph External APIs [External APIs]
        Gemini[Google GenAI API<br/>gemini-2.5-flash]:::externalFill
        TMDB[TMDB API<br/>/search/movie & /movie/{id}]:::externalFill
    end
    
    %% Relationships
    UI --> State
    State --> Engine
    State --> CameraPlugin
    CameraPlugin --> IOSCam
    CameraPlugin --> AndroidCam
    State --> DB
    State --> Dio
    Dio --> TMDB
    Engine --> DB
    State --> SecureStorage
    SecureStorage --> Keychain
    SecureStorage --> Keystore
    
    %% External Calls
    State --> Gemini
```

### 2.1 On-Device Storage (`drift` on SQLite)
We use **`drift`** (formerly Moor), the premier reactive database library for Flutter. Drift maps Dart classes into SQLite tables, compile-time checks queries, and handles migrations. It runs on top of native SQLite on both iOS and Android.

### 2.2 Secure Settings & Keys
We store sensitive personal API keys (Gemini and TMDB) using **`flutter_secure_storage`**.
- On **Android**: Encrypted using AES inside `EncryptedSharedPreferences` backed by the **Android Keystore**.
- On **iOS**: Saved securely directly inside the hardware-backed **Keychain**.

---

## 3. Data Model (Drift Schema)

Below is the shared Drift table schema, replicating the SQLAlchemy models from the server.

### 3.1 Drift Database Definition (`database.dart`)

```dart
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'database.g.dart';

// 1. Catalogue Entries Table
class CatalogueEntries extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  IntColumn get tmdbId => integer().nullable()();
  TextColumn get canonicalTitle => text()();
  IntColumn get releaseYear => integer().nullable()();
  TextColumn get format => text()(); // "dvd" or "bluray"
  TextColumn get sourceConfidence => text()(); // "high", "medium", "low"
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 2. Wanted Entries Table
class WantedEntries extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  IntColumn get tmdbId => integer()();
  TextColumn get canonicalTitle => text()();
  IntColumn get releaseYear => integer()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// 3. Recognition Audit Log Table
class RecognitionAuditLogs extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get purpose => text()(); // "seed" or "shop_check"
  IntColumn get photoBytesSize => integer()();
  TextColumn get modelName => text()();
  TextColumn get geminiStatus => text()();
  IntColumn get spinesReturned => integer()();
  IntColumn get tmdbLookups => integer()();
  IntColumn get durationMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

// 4. Database Class
@DriftDatabase(tables: [CatalogueEntries, WantedEntries, RecognitionAuditLogs])
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor e) : super(e);

  @override
  int get schemaVersion => 1;
}
```

---

## 4. Shared Matching Engine (Dart)

All title normalisation, Levenshtein distance computations, and bucketing algorithms are written in pure Dart.

### 4.1 Normalisation and Levenshtein Implementation

```dart
class MatchingEngine {
  static final RegExp _punctuationRegex = RegExp(r'[^\w\s]+');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  /// Normalises a string for matching (case + punctuation stripped)
  /// Matches python normalise_title: re.sub(r"\s+", " ", re.sub(r"[^\w\s]+", " ", s.casefold())).strip()
  static String normaliseTitle(String title) {
    String noPunct = title.toLowerCase().replaceAll(_punctuationRegex, ' ');
    return noPunct.replaceAll(_whitespaceRegex, ' ').trim();
  }

  /// Calculates Levenshtein distance between two strings
  static int levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    List<int> prev = List<int>.generate(b.length + 1, (i) => i);
    List<int> curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        int cost = (a[i - 1] == b[j - 1]) ? 0 : 1;
        curr[j] = [
          curr[j - 1] + 1,     // insertion
          prev[j] + 1,         // deletion
          prev[j - 1] + cost   // substitution
        ].reduce((curr, next) => curr < next ? curr : next);
      }
      prev = List<int>.from(curr);
    }
    return prev[b.length];
  }

  /// Evaluates fuzzy matching parameters (Accepts Levenshtein distance <= 2)
  static bool accepts(
    String query,
    String candidateTitle,
    int? queryYear,
    int? candidateYear,
  ) {
    final q = normaliseTitle(query);
    final c = normaliseTitle(candidateTitle);
    if (q == c) return true;
    if (queryYear != null && candidateYear != null && queryYear == candidateYear) {
      return true;
    }
    return levenshtein(q, c) <= 2;
  }
}
```

### 4.2 Local Bucketing logic
This processor categorises recognised items against the local databases of owned and wanted books:

```dart
class BucketEntry {
  final int? tmdbId;
  final String canonicalTitle;
  final int? releaseYear;
  final String rawTitle;
  final String confidence;
  final String? formatGuess;
  final bool wanted;

  BucketEntry({
    required this.tmdbId,
    required this.canonicalTitle,
    required this.releaseYear,
    required this.rawTitle,
    required this.confidence,
    required this.formatGuess,
    required this.wanted,
  });
}

class ShopCheckResult {
  final List<BucketEntry> ownedBluray;
  final List<BucketEntry> ownedDvd;
  final List<BucketEntry> notOwned;
  final List<RecognisedSpine> unrecognised;

  ShopCheckResult({
    required this.ownedBluray,
    required this.ownedDvd,
    required this.notOwned,
    required this.unrecognised,
  });
}

class MatchingProcessor {
  final List<CatalogueEntry> catalogue;
  final List<WantedEntry> wantedList;

  late final Map<String, CatalogueEntry> _catByTmdb;
  late final Map<String, CatalogueEntry> _catByTitle;
  late final Set<int> _wantedIds;
  late final Set<String> _wantedTitles;

  MatchingProcessor(this.catalogue, this.wantedList) {
    _catByTmdb = {
      for (var entry in catalogue.where((e) => e.tmdbId != null))
        "${entry.tmdbId}:${entry.format}": entry
    };
    
    _catByTitle = {
      for (var entry in catalogue)
        "${MatchingEngine.normaliseTitle(entry.canonicalTitle)}:${entry.format}": entry
    };

    _wantedIds = wantedList.map((w) => w.tmdbId).toSet();
    _wantedTitles = wantedList.map((w) => MatchingEngine.normaliseTitle(w.canonicalTitle)).toSet();
  }

  CatalogueEntry? _lookup(String format, int? tmdbId, String normTitle) {
    if (tmdbId != null) {
      final hit = _catByTmdb["$tmdbId:$format"];
      if (hit != null) return hit;
    }
    return _catByTitle["$normTitle:$format"];
  }

  ShopCheckResult bucketSpines(List<CanonicalSpine> canonicalised) {
    final ownedBluray = <BucketEntry>[];
    final ownedDvd = <BucketEntry>[];
    final notOwned = <BucketEntry>[];
    final unrecognised = <RecognisedSpine>[];

    for (var item in canonicalised) {
      final spine = item.spine;
      final tmdbId = item.tmdbId;
      final canonTitle = item.canonicalTitle ?? spine.rawTitle;
      final releaseYear = item.releaseYear ?? spine.year;

      if (canonTitle.isEmpty && tmdbId == null) {
        unrecognised.add(spine);
        continue;
      }

      final norm = MatchingEngine.normaliseTitle(canonTitle);
      final blurayHit = _lookup("bluray", tmdbId, norm);
      final dvdHit = _lookup("dvd", tmdbId, norm);
      final isOwned = (blurayHit != null || dvdHit != null);

      final wantedMatch = (tmdbId != null && _wantedIds.contains(tmdbId)) || _wantedTitles.contains(norm);
      final wantedFlag = wantedMatch && !isOwned;

      final entry = BucketEntry(
        tmdbId: tmdbId,
        canonicalTitle: canonTitle,
        releaseYear: releaseYear,
        rawTitle: spine.rawTitle,
        confidence: spine.confidence,
        formatGuess: spine.formatGuess,
        wanted: wantedFlag,
      );

      if (blurayHit != null) {
        ownedBluray.add(entry);
      } else if (dvdHit != null) {
        ownedDvd.add(entry);
      } else {
        notOwned.add(entry);
      }
    }

    return ShopCheckResult(
      ownedBluray: ownedBluray,
      ownedDvd: ownedDvd,
      notOwned: notOwned,
      unrecognised: unrecognised,
    );
  }
}
```

---

## 5. Direct APIs (Gemini & TMDB)

### 5.1 Client-Direct Gemini API (`package:google_generative_ai`)
We make direct requests to Gemini via Google’s supported Dart package.

```dart
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiClient {
  final String apiKey;
  late final GenerativeModel _model;

  GeminiClient(this.apiKey) {
    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: _spineResponseSchema,
      ),
    );
  }

  static final Schema _spineResponseSchema = Schema.array(
    description: 'List of visible media cases',
    items: Schema.object(
      properties: {
        'title': Schema.string(description: 'Title from case spine'),
        'year': Schema.integer(description: 'Release year if printed, else null', nullable: true),
        'format': Schema.string(description: 'Case type', enumValues: ['Blu-ray', 'DVD', 'unknown']),
        'confidence': Schema.string(description: 'Confidence score', enumValues: ['high', 'medium', 'low']),
      },
      requiredProperties: ['title', 'format', 'confidence'],
    ),
  );

  suspend Future<List<RecognisedSpine>> extractSpines(List<int> imageBytes) async {
    final imagePart = DataPart('image/jpeg', Uint8List.fromList(imageBytes));
    final promptPart = TextPart(_spineRecognitionPrompt);

    final response = await _model.generateContent([
      Content.multi([imagePart, promptPart])
    ]);

    if (response.text == null) {
      throw Exception("Empty response from Gemini");
    }

    return _parseSpines(response.text!);
  }
}
```

### 5.2 Direct TMDB Requests (`package:dio`)
Using the Dart `dio` library, lookup requests are fired in parallel using standard Dart asynchronous workflows (`Future.wait`).

```dart
import 'package:dio/dio.dart';

class TmdbClient {
  final String apiKey;
  late final Dio _dio;

  TmdbClient(this.apiKey) {
    _dio = Dio(BaseOptions(
      baseUrl: 'https://api.themoviedb.org/3/',
      queryParameters: {
        'api_key': apiKey,
        'language': 'en-US',
      },
      connectTimeout: const Duration(seconds: 8),
    ));
  }

  Future<CanonicalFilm?> searchMovie(String query, int? year) async {
    final Map<String, dynamic> params = {
      'query': query,
      'include_adult': 'false',
    };
    if (year != null) {
      params['primary_release_year'] = year.toString();
      params['year'] = year.toString();
    }

    try {
      final response = await _dio.get('search/movie', queryParameters: params);
      final List results = response.data['results'] ?? [];

      for (var hit in results) {
        final title = hit['title'] ?? hit['original_title'] ?? '';
        final int? candidateYear = _extractYear(hit['release_date']);
        
        if (MatchingEngine.accepts(query, title, year, candidateYear)) {
          if (hit['id'] != null && candidateYear != null && title.isNotEmpty) {
            return CanonicalFilm(
              tmdbId: hit['id'] as int,
              canonicalTitle: title,
              releaseYear: candidateYear,
            );
          }
        }
      }
    } catch (e) {
      // Fallback gracefully on transport failure
      return null;
    }
    return null;
  }
}
```

---

## 6. UI/UX: "Industrial Sepia" in Flutter

We translate the **Industrial Sepia** style design system elements perfectly to Flutter's widget structures. 

### 6.1 Theme Configurations (`theme.dart`)

```dart
import 'package:flutter/material.dart';

class IndustrialSepiaTheme {
  static const Color surfaceBase = Color(0xFFFDF9F1);       // Aged Paper
  static const Color surfaceContainer = Color(0xFFF1EDE5);  // Pale Sand
  static const Color onSurface = Color(0xFF1C1C17);         // Dark Charcoal
  static const Color primaryDark = Color(0xFF271310) ;      // Dark Chocolate
  static const Color secondaryCoffee = Color(0xFF75584D);   // Roasted Coffee
  static const Color dividerBrown = Color(0xFFD1C7BB);      // Dusty Brown
  static const Color accentOrange = Color(0xFFFED7CA);      // Secondary Tint
  static const Color errorRed = Color(0xFFBA1A1A);

  static ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: surfaceBase,
      dividerColor: dividerBrown,
      colorScheme: const ColorScheme.light(
        primary: primaryDark,
        onPrimary: surfaceBase,
        secondary: secondaryCoffee,
        onSecondary: surfaceBase,
        surface: surfaceBase,
        onSurface: onSurface,
        error: errorRed,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.bold,
          fontSize: 40,
          height: 1.1,
          letterSpacing: -0.8,
          color: onSurface,
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 32,
          height: 1.2,
          letterSpacing: -0.4,
          color: onSurface,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.normal,
          fontSize: 16,
          height: 1.5,
          color: onSurface,
        ),
        labelMedium: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.bold,
          fontSize: 14,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}
```

### 6.2 Flat Brutalist Custom Widgets
Flutter builds custom flat UI shapes without native corner rounding or shadows.

```dart
// Custom Brutalist Flat Button
class SepiaButton extends StatelessWidget {
  final String text;
  final VoidCallback onClick;
  final bool isSecondary;

  const SepiaButton({
    Key? key,
    required this.text,
    required this.onClick,
    this.isSecondary = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onClick,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          color: isSecondary ? Colors.transparent : IndustrialSepiaTheme.primaryDark,
          border: Border.all(
            color: IndustrialSepiaTheme.primaryDark,
            width: 1.0,
          ),
        ),
        child: Center(
          child: Text(
            text.toUpperCase(),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: isSecondary 
                  ? IndustrialSepiaTheme.primaryDark 
                  : IndustrialSepiaTheme.surfaceBase,
            ),
          ),
        ),
      ),
    );
  }
}
```

```dart
// Ledger Sheet Item Row
class LedgerItemRow extends StatelessWidget {
  final String title;
  final String format;
  final String statusText;
  final bool isWantedHighlight;

  const LedgerItemRow({
    Key? key,
    required this.title,
    required this.format,
    required this.statusText,
    required this.isWantedHighlight,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: isWantedHighlight ? IndustrialSepiaTheme.accentOrange : Colors.transparent,
        border: Border(
          bottom: BorderSide(
            color: IndustrialSepiaTheme.dividerBrown,
            width: 1.0,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  format.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: IndustrialSepiaTheme.secondaryCoffee,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isWantedHighlight 
                  ? IndustrialSepiaTheme.primaryDark 
                  : IndustrialSepiaTheme.surfaceContainer,
            ),
            child: Text(
              statusText.toUpperCase(),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isWantedHighlight 
                    ? IndustrialSepiaTheme.surfaceBase 
                    : IndustrialSepiaTheme.onSurface,
              ),
            ),
          )
        ],
      ),
    );
  }
}
```

---

## 7. Performance & Operations

### 7.1 Seeding Operations (Bulk Drift Transaction)
In Drift, bulk transactions are encapsulated inside `transaction` calls, ensuring that database updates are atomic and secure.

```dart
Future<void> replaceCatalogue(List<CatalogueEntryCompanion> newEntries) async {
  await transaction(() async {
    // 1. Wipe current catalog
    await delete(catalogueEntries).go();
    // 2. Insert new catalog list in bulk
    await batch((batch) {
      batch.insertAll(catalogueEntries, newEntries);
    });
  });
}
```

### 7.2 Shop Checking Pipeline (Parallel Futures)
We handle the complete visual recognition and lookup sequence inside a high-performance Dart asynchronous loop:

```dart
Future<ShopCheckResult> checkShopShelf(List<int> imageBytes) async {
  final startTime = DateTime.now();

  // 1. Spine extraction via Gemini
  final List<RecognisedSpine> rawSpines = await geminiClient.extractSpines(imageBytes);

  // 2. Parallel TMDB lookups using Future.wait
  final List<CanonicalSpine> canonicalised = await Future.wait(
    rawSpines.map((spine) async {
      if (spine.confidence == 'low') {
        // Skip TMDB queries for low confidence spines (Rule R3)
        return CanonicalSpine(spine: spine, tmdbId: null, canonicalTitle: null, releaseYear: null);
      }
      try {
        final hit = await tmdbClient.searchMovie(spine.rawTitle, spine.year);
        return CanonicalSpine(
          spine: spine,
          tmdbId: hit?.tmdbId,
          canonicalTitle: hit?.canonicalTitle,
          releaseYear: hit?.releaseYear,
        );
      } catch (e) {
        // Fallback on lookup failure
        return CanonicalSpine(spine: spine, tmdbId: null, canonicalTitle: null, releaseYear: null);
      }
    }),
  );

  // 3. Match against loaded local databases
  final List<CatalogueEntry> catalogue = await db.select(db.catalogueEntries).get();
  final List<WantedEntry> wantedList = await db.select(db.wantedEntries).get();

  final processor = MatchingProcessor(catalogue, wantedList);
  final result = processor.bucketSpines(canonicalised);

  // 4. Log the audit results
  final endTime = DateTime.now();
  await db.into(db.recognitionAuditLogs).insert(
    RecognitionAuditLogsCompanion.insert(
      purpose: 'shop_check',
      photoBytesSize: imageBytes.length,
      modelName: 'gemini-2.5-flash',
      geminiStatus: 'OK',
      spinesReturned: rawSpines.length,
      tmdbLookups: canonicalised.where((c) => c.tmdbId != null).length,
      durationMs: endTime.difference(startTime).inMilliseconds,
    ),
  );

  return result;
}
```

---

## 8. Cross-Platform Backup & Import

To keep your catalog safe when changing devices or systems:
1. **JSON Serialization**: The app converts local database tables into a standard, structured JSON file.
2. **Platform Document Pickers**: 
   - Uses Flutter’s **`file_picker`** to open the native OS file systems.
   - On **Android**: Integrates with the SAF (Storage Access Framework) to save the JSON to Google Drive or local folders.
   - On **iOS**: Integrates with the native **Files App** and iCloud Drive out of the box.
3. **PWA Database Migration**: The JSON structure is designed to match the browser PWA's IndexedDB layout, making the migration from your previous PWA to your new Flutter iOS/Android app completely seamless.
