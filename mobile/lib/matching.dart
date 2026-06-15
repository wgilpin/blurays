import 'dart:math';

class MatchingEngine {
  static final RegExp _punctuationRegex = RegExp(r'[^\w\s]+');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  /// Normalises a string for matching (case + punctuation stripped).
  /// Replicates python normalise_title:
  /// re.sub(r"\s+", " ", re.sub(r"[^\w\s]+", " ", title.casefold())).strip()
  static String normaliseTitle(String title) {
    String noPunct = title.toLowerCase().replaceAll(_punctuationRegex, ' ');
    return noPunct.replaceAll(_whitespaceRegex, ' ').trim();
  }

  /// Calculates Levenshtein distance between two strings.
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
        ].reduce(min);
      }
      prev = List<int>.from(curr);
    }
    return prev[b.length];
  }

  /// Evaluates fuzzy matching parameters (Accepts Levenshtein distance <= 2).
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

class RecognisedSpine {
  final String rawTitle;
  final int? year;
  final String? formatGuess; // "bluray", "dvd", or null
  final String confidence; // "high", "medium", "low"

  RecognisedSpine({
    required this.rawTitle,
    this.year,
    this.formatGuess,
    required this.confidence,
  });

  factory RecognisedSpine.fromJson(Map<String, dynamic> json) {
    String? fmt = json['format'];
    String? resolvedFormat;
    if (fmt == 'Blu-ray') resolvedFormat = 'bluray';
    if (fmt == 'DVD') resolvedFormat = 'dvd';

    return RecognisedSpine(
      rawTitle: json['title'] ?? '',
      year: json['year'],
      formatGuess: resolvedFormat,
      confidence: json['confidence'] ?? 'medium',
    );
  }
}

class CanonicalSpine {
  final RecognisedSpine spine;
  final int? tmdbId;
  final String? canonicalTitle;
  final int? releaseYear;

  CanonicalSpine({
    required this.spine,
    this.tmdbId,
    this.canonicalTitle,
    this.releaseYear,
  });
}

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

// Intermediary structures for catalog representation
class CatalogueItem {
  final String id;
  final int? tmdbId;
  final String canonicalTitle;
  final int? releaseYear;
  final String format; // "bluray", "dvd"
  final String sourceConfidence;

  CatalogueItem({
    required this.id,
    this.tmdbId,
    required this.canonicalTitle,
    this.releaseYear,
    required this.format,
    required this.sourceConfidence,
  });
}

class WantedItem {
  final String id;
  final int tmdbId;
  final String canonicalTitle;
  final int releaseYear;
  final String? format; // "dvd", "bluray", or null

  WantedItem({
    required this.id,
    required this.tmdbId,
    required this.canonicalTitle,
    required this.releaseYear,
    this.format,
  });
}

class MatchingProcessor {
  final List<CatalogueItem> catalogue;
  final List<WantedItem> wantedList;

  late final Map<String, CatalogueItem> _catByTmdb;
  late final Map<String, CatalogueItem> _catByTitle;
  late final Map<int, WantedItem> _wantedByTmdb;
  late final Map<String, WantedItem> _wantedByTitle;

  MatchingProcessor(this.catalogue, this.wantedList) {
    _catByTmdb = {
      for (var entry in catalogue.where((e) => e.tmdbId != null))
        "${entry.tmdbId}:${entry.format}": entry
    };
    
    _catByTitle = {
      for (var entry in catalogue)
        "${MatchingEngine.normaliseTitle(entry.canonicalTitle)}:${entry.format}": entry
    };

    _wantedByTmdb = {
      for (var w in wantedList) w.tmdbId: w
    };
    
    _wantedByTitle = {
      for (var w in wantedList) MatchingEngine.normaliseTitle(w.canonicalTitle): w
    };
  }

  CatalogueItem? _lookup(String format, int? tmdbId, String normTitle) {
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

      final wantedEntry = (tmdbId != null) ? _wantedByTmdb[tmdbId] : _wantedByTitle[norm];
      bool wantedFlag = false;
      if (wantedEntry != null) {
        final wantedFormat = wantedEntry.format;
        if (wantedFormat == null || wantedFormat.isEmpty) {
          wantedFlag = !isOwned;
        } else if (wantedFormat == 'bluray') {
          wantedFlag = (spine.formatGuess == 'bluray') && (blurayHit == null);
        } else if (wantedFormat == 'dvd') {
          wantedFlag = (spine.formatGuess == 'dvd') && (dvdHit == null);
        }
      }

      final entry = BucketEntry(
        tmdbId: tmdbId,
        canonicalTitle: canonTitle,
        releaseYear: releaseYear,
        rawTitle: spine.rawTitle,
        confidence: spine.confidence,
        formatGuess: spine.formatGuess,
        wanted: wantedFlag,
      );

      // A spine still goes into unrecognised if and only if the recognition
      // confidence is low AND it has no tmdb_id — i.e. we couldn't read the title cleanly.
      // Anything we have a title for either matches the catalogue or lands in not_owned.
      if (spine.confidence == 'low' && tmdbId == null && (spine.rawTitle.isEmpty || canonTitle.isEmpty)) {
        unrecognised.add(spine);
        continue;
      }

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
