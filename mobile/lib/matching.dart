import 'dart:math';

/// A pure utility class providing normalization and Levenshtein distance matching algorithms.
class MatchingEngine {
  static final RegExp _punctuationRegex = RegExp(r'[^\w\s]+');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  /// Normalizes a title by stripping punctuation and extra whitespaces, and downcasing.
  static String normaliseTitle(String title) {
    String noPunct = title.toLowerCase().replaceAll(_punctuationRegex, ' ');
    return noPunct.replaceAll(_whitespaceRegex, ' ').trim();
  }

  /// Calculates the Levenshtein edit distance between [a] and [b].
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

  /// Evaluates whether a candidate film matches a given query, matching years or fuzzy titles.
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

/// Represents a single film case spine extracted from an image.
class RecognisedSpine {
  /// The raw text printed on the spine.
  final String rawTitle;

  /// The year of release, if read from the spine.
  final int? year;

  /// The format guess ("bluray", "dvd", or null).
  final String? formatGuess;

  /// The confidence rating score ("high", "medium", or "low").
  final String confidence;

  /// Creates a [RecognisedSpine] instance.
  RecognisedSpine({
    required this.rawTitle,
    this.year,
    this.formatGuess,
    required this.confidence,
  });

  /// Factory constructor to parse a [RecognisedSpine] from a JSON map.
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

/// Represents a recognized spine that has been resolved to a TMDB entry.
class CanonicalSpine {
  /// The underlying recognized spine.
  final RecognisedSpine spine;

  /// The resolved TMDB unique identifier.
  final int? tmdbId;

  /// The canonical title of the movie.
  final String? canonicalTitle;

  /// The canonical release year.
  final int? releaseYear;

  /// Creates a [CanonicalSpine] instance.
  CanonicalSpine({
    required this.spine,
    this.tmdbId,
    this.canonicalTitle,
    this.releaseYear,
  });
}

/// Represents a classified matching result row inside a bucket category.
class BucketEntry {
  /// The resolved TMDB movie ID.
  final int? tmdbId;

  /// The canonical title of the movie.
  final String canonicalTitle;

  /// The canonical release year.
  final int? releaseYear;

  /// The raw title parsed from the case spine.
  final String rawTitle;

  /// The confidence score rating.
  final String confidence;

  /// The guessed format.
  final String? formatGuess;

  /// Whether the entry matches a wanted wishlist item.
  final bool wanted;

  /// Creates a [BucketEntry] instance.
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

/// Contains the segmented collections of matching output groups.
class ShopCheckResult {
  /// List of matches owned on Blu-ray.
  final List<BucketEntry> ownedBluray;

  /// List of matches owned on DVD.
  final List<BucketEntry> ownedDvd;

  /// List of matches that are not owned.
  final List<BucketEntry> notOwned;

  /// List of spine entries that could not be recognized.
  final List<RecognisedSpine> unrecognised;

  /// Creates a [ShopCheckResult] instance.
  ShopCheckResult({
    required this.ownedBluray,
    required this.ownedDvd,
    required this.notOwned,
    required this.unrecognised,
  });
}

/// Intermediary structure representing a catalogue inventory item.
class CatalogueItem {
  /// The unique database identifier.
  final String id;

  /// The TMDB unique identifier.
  final int? tmdbId;

  /// The canonical title of the film.
  final String canonicalTitle;

  /// The release year of the film.
  final int? releaseYear;

  /// The format ("bluray" or "dvd").
  final String format;

  /// The read confidence rating score.
  final String sourceConfidence;

  /// Creates a [CatalogueItem] instance.
  CatalogueItem({
    required this.id,
    this.tmdbId,
    required this.canonicalTitle,
    this.releaseYear,
    required this.format,
    required this.sourceConfidence,
  });
}

/// Intermediary structure representing a wishlist entry item.
class WantedItem {
  /// The unique database identifier.
  final String id;

  /// The TMDB unique identifier.
  final int tmdbId;

  /// The canonical title of the movie.
  final String canonicalTitle;

  /// The release year of the movie.
  final int releaseYear;

  /// The format constraint restriction if selected ("dvd", "bluray", or null).
  final String? format;

  /// Creates a [WantedItem] instance.
  WantedItem({
    required this.id,
    required this.tmdbId,
    required this.canonicalTitle,
    required this.releaseYear,
    this.format,
  });
}

/// The core processor evaluating matching lists against local inventory and wishlist records.
class MatchingProcessor {
  /// The catalog list of owned films.
  final List<CatalogueItem> catalogue;

  /// The wishlist of wanted films.
  final List<WantedItem> wantedList;

  late final Map<String, CatalogueItem> _catByTmdb;
  late final Map<String, CatalogueItem> _catByTitle;
  late final Map<int, WantedItem> _wantedByTmdb;
  late final Map<String, WantedItem> _wantedByTitle;

  /// Initializes maps for TMDB IDs and titles for fast catalog search resolution.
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

  /// Classifies a list of resolved canonical spines into owned, not-owned, and unrecognised buckets.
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
