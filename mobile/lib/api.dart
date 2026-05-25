import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'matching.dart';

class CanonicalFilm {
  final int tmdbId;
  final String canonicalTitle;
  final int releaseYear;

  CanonicalFilm({
    required this.tmdbId,
    required this.canonicalTitle,
    required this.releaseYear,
  });
}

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

  // The Gemini response JSON schema to force structured parsing
  static final Schema _spineResponseSchema = Schema.array(
    description: 'List of visible dvd or blu-ray spine cases',
    items: Schema.object(
      properties: {
        'title': Schema.string(description: 'Title of the film printed on the spine'),
        'year': Schema.integer(description: 'Release year if visibly printed, else null', nullable: true),
        'format': Schema.string(description: 'Format quality guess. Must be one of: "Blu-ray", "DVD", or "unknown"'),
        'confidence': Schema.string(description: 'Read quality score. Must be one of: "high", "medium", or "low"'),
      },
      requiredProperties: ['title', 'format', 'confidence'],
    ),
  );

  static const String _spineRecognitionPrompt = """
You are looking at a photograph of a shelf containing DVD and/or Blu-ray cases,
viewed spine-on (the narrow side with the title printed vertically).

Extract every distinguishable disc case visible in the image. For each one,
return:
- title: the film or series title as printed on the spine. Use the exact
  title; do not expand abbreviations or guess editions. Include every
  qualifier printed on the spine — season / series / volume / part / disc /
  collection numbers, and any subtitle (e.g. "Mad Men Season Five",
  "Battlestar Galactica Season 2.0", "The Hobbit: An Unexpected Journey").
  Do not silently drop trailing detail.
- year: release year if visibly printed on the spine, otherwise null. Do not
  infer the year from your own knowledge — only report it if you can read it.
- format: "Blu-ray" if the case shows the blue top stripe characteristic of
  Blu-ray packaging, text reading "Blu-ray Disc", or any "4K", "4K UHD",
  "4K Ultra HD" or "Ultra HD" marking (4K discs are always Blu-ray, never
  DVD); "DVD" if it is clearly a standard DVD case; "unknown" if you cannot
  tell.
- confidence: "high" if you can clearly read the full title; "medium" if the
  title is partly obscured or you are inferring missing characters; "low" if
  you can only read a fragment.

Critical rules:
- Do NOT invent titles. If you cannot read the spine, omit it rather than
  guessing a plausible film. False positives are worse than false negatives.
- Do not deduplicate. List every visible case, even if two adjacent cases look
  like the same film.
- Ignore CDs, books, ornaments, or any non-disc items on the shelf.
- Box sets: if the spine carries a single box-set name (e.g. "The Bourne
  Trilogy"), return that name as a single entry. If the spine instead lists
  multiple individual film titles (a compilation pack), return them as a
  single entry with the titles joined by " / " — for example
  "Zero Dark Thirty / Lone Survivor / Green Zone".
- Do not include format markings (DVD, Blu-ray, 4K, UHD, etc.) in the title,
  those go in the format field.

Return a JSON array. Empty array if no cases are visible.
""";

  Future<List<RecognisedSpine>> extractSpines(Uint8List imageBytes) async {
    final imagePart = DataPart('image/jpeg', imageBytes);
    final promptPart = TextPart(_spineRecognitionPrompt);

    final response = await _model.generateContent([
      Content.multi([imagePart, promptPart])
    ]);

    final responseText = response.text;
    if (responseText == null || responseText.isEmpty) {
      throw Exception("Empty response received from Gemini API");
    }

    final decoded = jsonDecode(responseText);
    if (decoded is! List) {
      throw Exception("Invalid JSON structure received from Gemini (expected array)");
    }

    return decoded.map((item) => RecognisedSpine.fromJson(item)).toList();
  }
}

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
      receiveTimeout: const Duration(seconds: 8),
    ));
  }

  // Parse release year from raw date string (e.g., '2026-05-25' -> 2026)
  int? _extractYear(String? dateStr) {
    if (dateStr == null || dateStr.length < 4) return null;
    return int.tryParse(dateStr.substring(0, 4));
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
