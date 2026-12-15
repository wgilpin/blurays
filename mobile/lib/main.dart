import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:drift/drift.dart' as drift;
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

// Local Imports
import 'theme.dart';
import 'database.dart';
import 'matching.dart';
import 'api.dart';
import 'backup_manager.dart';
import 'db_diagnostics.dart';
import 'model_config.dart';
import 'location_service.dart';
import 'location_picker_modal.dart';
import 'shops_tab.dart';
import 'wanted_sightings_sheet.dart';

// Single global references for simplicity in this serverless app
late AppDatabase db;
const secureStorage = FlutterSecureStorage();
late ImagePicker imagePicker;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  db = AppDatabase();
  imagePicker = ImagePicker();
  runApp(const MyApp());
}

/// The root widget of the application initializing the theme configuration.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Blu-ray Dedup',
      theme: IndustrialSepiaTheme.themeData,
      home: const MainNavigationScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

/// The main layout screen coordinating index switching across tab screens.
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: IndustrialSepiaTheme.surfaceBase,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'BLU-RAY & DVD LEDGER',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: IndustrialSepiaTheme.dividerBrown,
            height: 1,
          ),
        ),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          ShopCheckTab(isActive: _currentIndex == 0),
          ShopsTab(database: db),
          const CatalogueTab(),
          const WantedListTab(),
          const SettingsTab(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          backgroundColor: IndustrialSepiaTheme.surfaceContainer,
          selectedItemColor: IndustrialSepiaTheme.primaryDark,
          unselectedItemColor: IndustrialSepiaTheme.secondaryCoffee,
          selectedLabelStyle: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
          unselectedLabelStyle: theme.textTheme.labelSmall,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.camera_alt_outlined),
              activeIcon: Icon(Icons.camera_alt),
              label: 'SHOP CHECK',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.storefront_outlined),
              activeIcon: Icon(Icons.storefront),
              label: 'SHOPS',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.list_alt_outlined),
              activeIcon: Icon(Icons.list_alt),
              label: 'CATALOGUE',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bookmark_outline),
              activeIcon: Icon(Icons.bookmark),
              label: 'WANTED',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings),
              label: 'SETTINGS',
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------
// TAB 1: SHOP CHECK
// ----------------------------------------------------
/// The tab screen displaying shop-shelf check camera/gallery scanning results.
class ShopCheckTab extends StatefulWidget {
  final bool isActive;
  const ShopCheckTab({super.key, required this.isActive});

  @override
  State<ShopCheckTab> createState() => _ShopCheckTabState();
}

class _ShopCheckTabState extends State<ShopCheckTab> {
  bool _isLoading = false;
  String? _statusMessage;
  ShopCheckResult? _result;
  List<CanonicalSpine>? _lastCanonicalised;
  ShopLocation? _activeShop;

  @override
  void initState() {
    super.initState();
    _checkApiKey();
  }

  @override
  void didUpdateWidget(covariant ShopCheckTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _checkApiKey();
    }
  }

  Future<void> _checkApiKey() async {
    final geminiKey = await secureStorage.read(key: 'gemini_api_key') ?? '';
    if (mounted) {
      setState(() {
        if (geminiKey.isEmpty) {
          _statusMessage = 'Gemini API key is missing. Please configure it in Settings.';
        } else {
          if (_statusMessage != null && _statusMessage!.contains('API key is missing')) {
            _statusMessage = null;
          }
        }
      });
    }
  }

  Future<void> _processImage(XFile file) async {
    setState(() {
      _isLoading = true;
      _result = null;
      _statusMessage = 'Reading image metadata & location...';
    });

    try {
      // 1. Fetch credentials
      final geminiKey = await secureStorage.read(key: 'gemini_api_key') ?? '';
      final tmdbKey = await secureStorage.read(key: 'tmdb_api_key') ?? '';

      if (geminiKey.isEmpty) {
        throw Exception('Gemini API key is missing. Please configure it in Settings.');
      }

      // 2. Extract Location / Prompt User if no active shop session
      ShopLocation? selectedShop = _activeShop;
      if (selectedShop == null) {
        final gps = await LocationService.extractGpsFromXFile(file);
        if (!mounted) return;

        selectedShop = await LocationPickerModal.show(
          context,
          database: db,
          latitude: gps?.latitude,
          longitude: gps?.longitude,
          initialShop: _activeShop,
        );

        if (selectedShop == null) {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _statusMessage = 'Scan cancelled: Shop location required.';
            });
          }
          return;
        }
        _activeShop = selectedShop;
      }
      final shop = selectedShop;

      if (mounted) {
        setState(() {
          _statusMessage = 'Analyzing cases with Gemini Flash for ${shop.name}...';
        });
      }

      final bytes = await file.readAsBytes();

      // 3. Call Gemini
      final modelName = await ModelConfig.getGoogleFastModel();
      final geminiClient = GeminiClient(geminiKey, modelName: modelName);
      final rawSpines = await geminiClient.extractSpines(bytes);

      if (rawSpines.isEmpty) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'No DVD or Blu-ray cases detected on the shelf.';
        });
        return;
      }

      setState(() {
        _statusMessage = 'Resolving ${rawSpines.length} spines against TMDB...';
      });

      // 4. Concurrent TMDB Lookups
      final tmdbClient = tmdbKey.isNotEmpty ? TmdbClient(tmdbKey) : null;
      final List<CanonicalSpine> canonicalised = await Future.wait(
        rawSpines.map((spine) async {
          if (spine.confidence == 'low' || tmdbClient == null) {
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
          } catch (_) {
            return CanonicalSpine(spine: spine, tmdbId: null, canonicalTitle: null, releaseYear: null);
          }
        }),
      );

      setState(() {
        _statusMessage = 'Comparing against local inventory...';
      });

      // 5. Query Database
      final catRows = await db.select(db.catalogueEntries).get();
      final catItems = catRows.map((r) => CatalogueItem(
        id: r.id,
        tmdbId: r.tmdbId,
        canonicalTitle: r.canonicalTitle,
        releaseYear: r.releaseYear,
        format: r.format,
        sourceConfidence: r.sourceConfidence,
      )).toList();

      final wantedRows = await db.select(db.wantedEntries).get();
      final wantedItems = wantedRows.map((r) => WantedItem(
        id: r.id,
        tmdbId: r.tmdbId,
        canonicalTitle: r.canonicalTitle,
        releaseYear: r.releaseYear,
        format: r.format,
      )).toList();

      // 6. Run matching engine
      final processor = MatchingProcessor(catItems, wantedItems);
      final checkResult = processor.bucketSpines(canonicalised);

      // 7. Persist sightings for this shop
      final sightingsToRecord = canonicalised.map((c) => SpottedSightingsCompanion.insert(
        locationId: shop.id,
        canonicalTitle: c.canonicalTitle ?? c.spine.rawTitle,
        format: c.spine.formatGuess ?? 'bluray',
        confidence: c.spine.confidence,
        tmdbId: drift.Value(c.tmdbId),
        releaseYear: drift.Value(c.releaseYear),
      )).toList();

      await db.recordSightings(
        locationId: shop.id,
        sightings: sightingsToRecord,
      );

      // 8. Log audit
      await db.into(db.recognitionAuditLogs).insert(
        RecognitionAuditLogsCompanion.insert(
          purpose: 'shop_check',
          photoBytesSize: bytes.length,
          modelName: geminiClient.modelName,
          geminiStatus: 'OK',
          spinesReturned: rawSpines.length,
          tmdbLookups: canonicalised.where((c) => c.tmdbId != null).length,
          durationMs: 0, // Placeholder
        ),
      );

      setState(() {
        _lastCanonicalised = canonicalised;
        _result = checkResult;
        _isLoading = false;
        _statusMessage = null;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = 'Error: ${e.toString().replaceAll('Exception: ', '')}';
      });
    }
  }

  Future<void> _reRunMatching() async {
    if (_lastCanonicalised == null) return;
    final catRows = await db.select(db.catalogueEntries).get();
    final catItems = catRows.map((r) => CatalogueItem(
      id: r.id,
      tmdbId: r.tmdbId,
      canonicalTitle: r.canonicalTitle,
      releaseYear: r.releaseYear,
      format: r.format,
      sourceConfidence: r.sourceConfidence,
    )).toList();

    final wantedRows = await db.select(db.wantedEntries).get();
    final wantedItems = wantedRows.map((r) => WantedItem(
      id: r.id,
      tmdbId: r.tmdbId,
      canonicalTitle: r.canonicalTitle,
      releaseYear: r.releaseYear,
      format: r.format,
    )).toList();

    final processor = MatchingProcessor(catItems, wantedItems);
    final checkResult = processor.bucketSpines(_lastCanonicalised!);
    setState(() {
      _result = checkResult;
    });
  }

  Future<void> _capturePhoto(ImageSource source) async {
    try {
      final image = await imagePicker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
      if (image != null) {
        await _processImage(image);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to capture photo: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'CHECK SHOP SHELF',
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Photograph a charity shop shelf spine-on to see what is missing or wanted.',
                textAlign: TextAlign.center,
                style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee),
              ),
              const SizedBox(height: 16),
              if (_activeShop != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 16.0),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: IndustrialSepiaTheme.surfaceContainer,
                    border: Border.all(color: IndustrialSepiaTheme.primaryDark, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.storefront, size: 20, color: IndustrialSepiaTheme.primaryDark),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ACTIVE SESSION: ${_activeShop!.name.toUpperCase()}',
                              style: theme.textTheme.labelMedium?.copyWith(color: IndustrialSepiaTheme.primaryDark),
                            ),
                            Text(
                              'Photos in this session tag to this shop',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final newShop = await LocationPickerModal.show(context, database: db, initialShop: _activeShop);
                          if (newShop != null && mounted) {
                            setState(() => _activeShop = newShop);
                          }
                        },
                        child: const Text('SWITCH', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: IndustrialSepiaTheme.primaryDark)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18, color: IndustrialSepiaTheme.secondaryCoffee),
                        onPressed: () => setState(() => _activeShop = null),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: SepiaButton(
                      text: 'Take Photo',
                      onClick: _isLoading ? null : () => _capturePhoto(ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SepiaButton(
                      text: 'Select Gallery',
                      isSecondary: true,
                      onClick: _isLoading ? null : () => _capturePhoto(ImageSource.gallery),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (_isLoading) ...[
                const LinearProgressIndicator(
                  color: IndustrialSepiaTheme.primaryDark,
                  backgroundColor: IndustrialSepiaTheme.surfaceContainer,
                ),
                const SizedBox(height: 16),
                Text(
                  _statusMessage ?? 'Processing...',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: IndustrialSepiaTheme.secondaryCoffee,
                  ),
                  textAlign: TextAlign.center,
                ),
              ] else if (_statusMessage != null) ...[
                BrutalistBanner(text: _statusMessage!, icon: Icons.warning_amber_outlined),
              ],
              if (_result != null) ...[
                Expanded(
                  child: DefaultTabController(
                    length: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TabBar(
                          isScrollable: false,
                          indicatorColor: IndustrialSepiaTheme.primaryDark,
                          labelColor: IndustrialSepiaTheme.primaryDark,
                          unselectedLabelColor: IndustrialSepiaTheme.secondaryCoffee,
                          labelStyle: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
                          tabs: [
                            Tab(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('WANTED'),
                                  Text('(${_result!.notOwned.where((e) => e.wanted).length})'),
                                ],
                              ),
                            ),
                            Tab(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('NEW'),
                                  Text('(${_result!.notOwned.where((e) => !e.wanted).length})'),
                                ],
                              ),
                            ),
                            Tab(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('OWNED'),
                                  Text('(${_result!.ownedBluray.length + _result!.ownedDvd.length})'),
                                ],
                              ),
                            ),
                            Tab(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('LOW'),
                                  Text('(${_result!.unrecognised.length})'),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: TabBarView(
                            children: [
                              _buildResultList(_result!.notOwned.where((e) => e.wanted).toList()),
                              _buildResultList(_result!.notOwned.where((e) => !e.wanted).toList()),
                              _buildResultList([
                                ..._result!.ownedBluray,
                                ..._result!.ownedDvd,
                              ]),
                              _buildUnrecognisedList(_result!.unrecognised),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultList(List<BucketEntry> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No titles in this category.',
          style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee, fontStyle: FontStyle.italic),
        ),
      );
    }

    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        String ownedFmt = 'Not Owned';
        if (_result!.ownedBluray.contains(item)) ownedFmt = 'Owned (BR)';
        if (_result!.ownedDvd.contains(item)) ownedFmt = 'Owned (DVD)';

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            if (item.tmdbId != null) {
              final selected = await _askWantedFormat(context, item.canonicalTitle);
              if (selected == null) return;
              final formatVal = selected == 'any' ? null : selected;
              
              final existing = await (db.select(db.wantedEntries)..where((tbl) => tbl.tmdbId.equals(item.tmdbId!))).getSingleOrNull();
              if (existing != null) {
                await (db.update(db.wantedEntries)..where((tbl) => tbl.id.equals(existing.id))).write(
                  WantedEntriesCompanion(format: drift.Value(formatVal))
                );
              } else {
                await db.into(db.wantedEntries).insert(
                  WantedEntriesCompanion.insert(
                    tmdbId: item.tmdbId!,
                    canonicalTitle: item.canonicalTitle,
                    releaseYear: item.releaseYear ?? 0,
                    format: drift.Value(formatVal),
                  ),
                );
              }
              await _reRunMatching();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Updated ${item.canonicalTitle} wishlist format.')),
                );
              }
            } else {
              await showSearchWantedDialog(context, initialQuery: item.canonicalTitle);
              await _reRunMatching();
            }
          },
          child: LedgerRow(
            title: item.canonicalTitle,
            format: item.formatGuess ?? 'unknown',
            statusText: item.wanted ? 'Wanted' : ownedFmt,
            isWantedHighlight: item.wanted,
          ),
        );
      },
    );
  }

  Widget _buildUnrecognisedList(List<RecognisedSpine> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No unrecognised titles.',
          style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee, fontStyle: FontStyle.italic),
        ),
      );
    }

    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            await showSearchWantedDialog(context, initialQuery: item.rawTitle.isEmpty ? null : item.rawTitle);
            await _reRunMatching();
          },
          child: LedgerRow(
            title: item.rawTitle.isEmpty ? '[Obscured spine]' : item.rawTitle,
            format: item.formatGuess ?? 'unknown',
            statusText: 'Low Confidence',
            isWantedHighlight: false,
          ),
        );
      },
    );
  }
}

// Custom Brutalist Ledger Line Row
class LedgerRow extends StatelessWidget {
  final String title;
  final String format;
  final String statusText;
  final bool isWantedHighlight;

  const LedgerRow({
    super.key,
    required this.title,
    required this.format,
    required this.statusText,
    required this.isWantedHighlight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isWantedHighlight ? IndustrialSepiaTheme.accentOrange : Colors.transparent,
        border: const Border(
          bottom: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: IndustrialSepiaTheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  format.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: IndustrialSepiaTheme.secondaryCoffee,
                    letterSpacing: 0.5,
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
              border: Border.all(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
            ),
            child: Text(
              statusText.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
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

// ----------------------------------------------------
// TAB 2: CATALOGUE TAB
// ----------------------------------------------------
/// The tab screen displaying the catalogue inventory checklist.
class CatalogueTab extends StatefulWidget {
  const CatalogueTab({super.key});

  @override
  State<CatalogueTab> createState() => _CatalogueTabState();
}

class _CatalogueTabState extends State<CatalogueTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: StreamBuilder<List<CatalogueEntry>>(
            stream: db.select(db.catalogueEntries).watch(),
            builder: (context, snapshot) {
              final list = snapshot.data ?? [];
              final headerTitle = snapshot.hasData
                  ? 'OWNED COLLECTION (${list.length})'
                  : 'OWNED COLLECTION';

              Widget content;
              if (snapshot.hasError) {
                content = Center(
                  child: BrutalistBanner(
                    text: 'Database error loading catalogue: ${snapshot.error}',
                    icon: Icons.error_outline,
                  ),
                );
              } else if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                content = const Center(
                  child: CircularProgressIndicator(color: IndustrialSepiaTheme.primaryDark),
                );
              } else {
                final filtered = list.where((item) {
                  if (_searchQuery.isEmpty) return true;
                  return item.canonicalTitle.toLowerCase().contains(_searchQuery.toLowerCase());
                }).toList();

                if (filtered.isEmpty) {
                  content = Center(
                    child: Text(
                      list.isEmpty
                          ? 'No films found in catalogue.'
                          : 'No films matching "$_searchQuery".',
                      style: const TextStyle(
                        fontStyle: FontStyle.italic,
                        color: IndustrialSepiaTheme.secondaryCoffee,
                      ),
                    ),
                  );
                } else {
                  content = ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      return Container(
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0)),
                        ),
                        child: ListTile(
                          title: Text(entry.canonicalTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${entry.format.toUpperCase()} • ${entry.releaseYear ?? "Unknown Year"}'),
                          trailing: PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert, color: IndustrialSepiaTheme.primaryDark),
                            color: IndustrialSepiaTheme.surfaceBase,
                            shape: const Border(
                              top: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                              left: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                              right: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                              bottom: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                            ),
                            onSelected: (action) {
                              if (action == 'edit') {
                                _editEntry(entry);
                              } else if (action == 'delete') {
                                _deleteEntry(entry);
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem<String>(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 18, color: IndustrialSepiaTheme.primaryDark),
                                    SizedBox(width: 8),
                                    Text('EDIT ITEM', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                              const PopupMenuItem<String>(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline, size: 18, color: IndustrialSepiaTheme.errorRed),
                                    SizedBox(width: 8),
                                    Text('DELETE ITEM', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: IndustrialSepiaTheme.errorRed)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                }
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    headerTitle,
                    style: theme.textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                    decoration: const InputDecoration(
                      labelText: 'SEARCH CATALOGUE',
                      prefixIcon: Icon(Icons.search, color: IndustrialSepiaTheme.primaryDark),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(child: content),
                  const SizedBox(height: 16),
                  SepiaButton(
                    text: 'Add Title Manually',
                    onClick: () => _showAddDialog(context),
                  )
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _deleteEntry(CatalogueEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: IndustrialSepiaTheme.surfaceBase,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        title: const Text('DELETE ENTRY', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to remove ${entry.canonicalTitle} from your collection?'),
        actions: [
          TextButton(
            child: const Text('CANCEL', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          TextButton(
            child: const Text('DELETE', style: TextStyle(color: IndustrialSepiaTheme.errorRed, fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await (db.delete(db.catalogueEntries)..where((tbl) => tbl.id.equals(entry.id))).go();
    }
  }

  Future<void> _editEntry(CatalogueEntry entry) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => FilmFormDialog(
        title: 'EDIT COLLECTION ITEM',
        initialTitle: entry.canonicalTitle,
        initialYear: entry.releaseYear,
        initialFormat: entry.format,
      ),
    );

    if (result != null) {
      await (db.update(db.catalogueEntries)
        ..where((tbl) => tbl.id.equals(entry.id)))
        .write(CatalogueEntriesCompanion(
          canonicalTitle: drift.Value(result['title']),
          releaseYear: drift.Value(result['year']),
          format: drift.Value(result['format']),
          tmdbId: const drift.Value(null),
          sourceConfidence: const drift.Value('high'),
        ));
    }
  }

  void _showAddDialog(BuildContext context) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const FilmFormDialog(
        title: 'MANUAL ADD TO CATALOGUE',
        initialFormat: 'bluray',
      ),
    );

    if (result != null) {
      await db.into(db.catalogueEntries).insert(
        CatalogueEntriesCompanion.insert(
          canonicalTitle: result['title'],
          releaseYear: drift.Value(result['year']),
          format: result['format'],
          sourceConfidence: 'high',
        ),
      );
    }
  }
}

/// Prompts the user to select which format restriction ("any", "bluray", "dvd") to apply to a wanted entry.
Future<String?> _askWantedFormat(BuildContext context, String title) async {
  return showDialog<String?>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: IndustrialSepiaTheme.surfaceBase,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      title: Text('WANTED FORMAT FOR\n${title.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      content: const Text('Which format would you like to add to your wishlist?'),
      actions: [
        TextButton(
          child: const Text('ANY FORMAT', style: TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold)),
          onPressed: () => Navigator.of(ctx).pop('any'),
        ),
        TextButton(
          child: const Text('BLU-RAY', style: TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold)),
          onPressed: () => Navigator.of(ctx).pop('bluray'),
        ),
        TextButton(
          child: const Text('DVD', style: TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold)),
          onPressed: () => Navigator.of(ctx).pop('dvd'),
        ),
      ],
    ),
  );
}

/// Splits the longest word in [query] into all possible 3+ character segment combinations.
List<String> _generateSplitQueries(String query) {
  final cleanQuery = query.trim();
  if (cleanQuery.isEmpty) return [cleanQuery];

  final words = cleanQuery.split(RegExp(r'\s+'));
  String longestWord = "";
  int longestIdx = -1;

  for (int i = 0; i < words.length; i++) {
    final word = words[i];
    final cleanWord = word.replaceAll(RegExp(r'[^\w]'), '');
    if (cleanWord.length >= 6 && RegExp(r'^[a-zA-Z]+$').hasMatch(cleanWord)) {
      if (cleanWord.length > longestWord.length) {
        longestWord = cleanWord;
        longestIdx = i;
      }
    }
  }

  if (longestIdx == -1) {
    return [cleanQuery];
  }

  final List<String> results = [cleanQuery];
  final origWord = words[longestIdx];

  for (int i = 3; i <= origWord.length - 3; i++) {
    final part1 = origWord.substring(0, i);
    final part2 = origWord.substring(i);
    final List<String> splitWords = List.from(words);
    splitWords[longestIdx] = '$part1 $part2';
    results.add(splitWords.join(' '));
  }

  return results;
}

/// Opens a dialog to search TMDB for movies and add them to the wishlist database.
Future<void> showSearchWantedDialog(BuildContext context, {String? initialQuery}) {
  final searchController = TextEditingController(text: initialQuery);
  bool isSearching = false;
  List<TmdbSearchHit> searchHits = [];
  bool autoSearched = false;

  return showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setStateDialog) {
        Future<void> performSearch() async {
          final query = searchController.text.trim();
          if (query.isEmpty) return;

          setStateDialog(() {
            isSearching = true;
            searchHits = [];
          });

          try {
            final tmdbKey = await secureStorage.read(key: 'tmdb_api_key') ?? '';
            if (tmdbKey.isEmpty) {
              throw Exception('Please configure a TMDB API key in Settings.');
            }

            final dio = Dio();
            final queriesToRun = _generateSplitQueries(query);

            final List<Response> responses = [];
            for (var q in queriesToRun) {
              try {
                final res = await dio.get(
                  'https://api.themoviedb.org/3/search/movie',
                  queryParameters: {
                    'api_key': tmdbKey,
                    'query': q,
                    'include_adult': 'false',
                    'language': 'en-US',
                  },
                );
                responses.add(res);
              } catch (e) {
                // If the first request fails due to DNS, fail the whole search so the user knows
                if (responses.isEmpty) rethrow; 
              }
            }

            final List<TmdbSearchHit> hits = [];
            final Set<int> seenIds = {};

            for (var response in responses) {
              final List results = response.data['results'] ?? [];
              for (var raw in results) {
                final id = raw['id'];
                final title = raw['title'] ?? raw['original_title'] ?? '';
                final dateStr = raw['release_date'] as String?;
                int? year;
                if (dateStr != null && dateStr.length >= 4) {
                  year = int.tryParse(dateStr.substring(0, 4));
                }

                if (id != null && title.isNotEmpty && year != null) {
                  if (!seenIds.contains(id)) {
                    seenIds.add(id);
                    hits.add(TmdbSearchHit(tmdbId: id, title: title, releaseYear: year));
                  }
                }
              }
            }

            setStateDialog(() {
              searchHits = hits;
              isSearching = false;
            });
          } catch (e) {
            setStateDialog(() {
              isSearching = false;
            });
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Search failed: $e')),
              );
            }
          }
        }

        if (initialQuery != null && initialQuery.isNotEmpty && !autoSearched) {
          autoSearched = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            performSearch();
          });
        }

        return AlertDialog(
          backgroundColor: IndustrialSepiaTheme.surfaceBase,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          title: const Text('SEARCH TMDB', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: searchController,
                        decoration: const InputDecoration(labelText: 'MOVIE TITLE'),
                        onSubmitted: (_) => performSearch(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.search, color: IndustrialSepiaTheme.primaryDark),
                      onPressed: performSearch,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (isSearching)
                  const Center(child: CircularProgressIndicator(color: IndustrialSepiaTheme.primaryDark))
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: searchHits.length,
                      itemBuilder: (context, index) {
                        final hit = searchHits[index];
                        return ListTile(
                          title: Text(hit.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Released: ${hit.releaseYear}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.bookmark_add, color: IndustrialSepiaTheme.primaryDark),
                            onPressed: () async {
                              final selected = await _askWantedFormat(context, hit.title);
                              if (selected == null) return;
                              if (!context.mounted) return;
                              final formatVal = selected == 'any' ? null : selected;
                              try {
                                await db.into(db.wantedEntries).insert(
                                  WantedEntriesCompanion.insert(
                                    tmdbId: hit.tmdbId,
                                    canonicalTitle: hit.title,
                                    releaseYear: hit.releaseYear,
                                    format: drift.Value(formatVal),
                                  ),
                                );
                                if (ctx.mounted) Navigator.of(ctx).pop();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Added ${hit.title} to wishlist.')),
                                  );
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Title is already in wanted list.')),
                                  );
                                }
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              child: const Text('CLOSE', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        );
      },
    ),
  );
}

// ----------------------------------------------------
// TAB 3: WANTED LIST TAB
// ----------------------------------------------------
/// The tab screen displaying the wishlist / wanted entries table.
class WantedListTab extends StatefulWidget {
  const WantedListTab({super.key});

  @override
  State<WantedListTab> createState() => _WantedListTabState();
}

class _WantedListTabState extends State<WantedListTab> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: StreamBuilder<List<WantedEntry>>(
            stream: db.select(db.wantedEntries).watch(),
            builder: (context, snapshot) {
              final list = snapshot.data ?? [];
              final headerTitle = snapshot.hasData
                  ? 'WANTED WISHLIST (${list.length})'
                  : 'WANTED WISHLIST';

              Widget content;
              if (snapshot.hasError) {
                content = Center(
                  child: BrutalistBanner(
                    text: 'Database error loading wishlist: ${snapshot.error}',
                    icon: Icons.error_outline,
                  ),
                );
              } else if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                content = const Center(
                  child: CircularProgressIndicator(color: IndustrialSepiaTheme.primaryDark),
                );
              } else if (list.isEmpty) {
                content = const Center(
                  child: Text(
                    'Your wanted list is currently empty.',
                    style: TextStyle(fontStyle: FontStyle.italic, color: IndustrialSepiaTheme.secondaryCoffee),
                  ),
                );
              } else {
                content = ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final entry = list[index];
                    return FutureBuilder<List<SpottedSighting>>(
                      future: db.getActiveSightingsForTitle(
                        canonicalTitle: entry.canonicalTitle,
                        tmdbId: entry.tmdbId,
                      ),
                      builder: (context, sightingSnapshot) {
                        final sightings = sightingSnapshot.data ?? [];
                        final isSpotted = sightings.isNotEmpty;

                        return Container(
                          decoration: BoxDecoration(
                            color: isSpotted ? IndustrialSepiaTheme.accentOrange.withValues(alpha: 0.15) : Colors.transparent,
                            border: const Border(bottom: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0)),
                          ),
                          child: ListTile(
                            onTap: isSpotted
                                ? () => WantedSightingsSheet.show(context, entry: entry, database: db)
                                : null,
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(entry.canonicalTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
                                if (isSpotted)
                                  InkWell(
                                    onTap: () => WantedSightingsSheet.show(context, entry: entry, database: db),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: IndustrialSepiaTheme.accentOrange,
                                        border: Border.all(color: IndustrialSepiaTheme.primaryDark, width: 1.0),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.near_me, size: 12, color: IndustrialSepiaTheme.primaryDark),
                                          const SizedBox(width: 4),
                                          Text(
                                            'SPOTTED (${sightings.length})',
                                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: IndustrialSepiaTheme.primaryDark),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Text('Released: ${entry.releaseYear} | Format: ${entry.format?.toUpperCase() ?? 'ANY'}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.bookmark_remove_outlined, color: IndustrialSepiaTheme.errorRed),
                              onPressed: () async {
                                await (db.delete(db.wantedEntries)..where((tbl) => tbl.id.equals(entry.id))).go();
                              },
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    headerTitle,
                    style: theme.textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Priority films you are actively searching for in shops.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee),
                  ),
                  const SizedBox(height: 24),
                  Expanded(child: content),
                  const SizedBox(height: 16),
                  SepiaButton(
                    text: 'Search TMDB & Add',
                    onClick: () => showSearchWantedDialog(context),
                  )
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Represents a single movie hit result from a TMDB search query.
class TmdbSearchHit {
  /// The TMDB movie identifier.
  final int tmdbId;

  /// The movie title.
  final String title;

  /// The movie release year.
  final int releaseYear;

  TmdbSearchHit({
    required this.tmdbId,
    required this.title,
    required this.releaseYear,
  });
}

// ----------------------------------------------------
// TAB 4: SETTINGS & BACKUPS
// ----------------------------------------------------
/// The tab screen displaying settings configuration and database backup/restore operations.
class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final _geminiKeyController = TextEditingController();
  final _tmdbKeyController = TextEditingController();
  bool _isSeeding = false;
  String? _seedStatus;
  bool _isRunningDiagnostics = false;
  String? _diagnosticsReport;
  List<AutoBackupInfo> _autoBackups = const [];

  @override
  void initState() {
    super.initState();
    _loadKeys();
    _loadAutoBackups();
  }

  Future<void> _loadAutoBackups() async {
    final snapshots = await DbBackupManager.listSnapshots();
    if (!mounted) return;
    setState(() {
      _autoBackups = snapshots;
    });
  }

  Future<void> _loadKeys() async {
    final gemini = await secureStorage.read(key: 'gemini_api_key') ?? '';
    final tmdb = await secureStorage.read(key: 'tmdb_api_key') ?? '';
    setState(() {
      _geminiKeyController.text = gemini;
      _tmdbKeyController.text = tmdb;
    });
  }

  Future<void> _saveKeys() async {
    await secureStorage.write(key: 'gemini_api_key', value: _geminiKeyController.text.trim());
    await secureStorage.write(key: 'tmdb_api_key', value: _tmdbKeyController.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Keys saved securely in device Keystore.')),
    );
  }

  Future<void> _exportBackup() async {
    try {
      final catalogue = await db.getAllCatalogueCompanions();
      final wanted = await db.select(db.wantedEntries).get();
      final shops = await db.select(db.shopLocations).get();
      final sightings = await db.select(db.spottedSightings).get();

      final data = {
        'schema_version': db.schemaVersion,
        'exported_at': DateTime.now().toUtc().toIso8601String(),
        'catalogue': catalogue.map((e) => {
          'id': e.id.value,
          'tmdb_id': e.tmdbId.value,
          'canonical_title': e.canonicalTitle.value,
          'release_year': e.releaseYear.value,
          'format': e.format.value,
          'source_confidence': e.sourceConfidence.value,
        }).toList(),
        'wanted': wanted.map((e) => {
          'tmdb_id': e.tmdbId,
          'canonical_title': e.canonicalTitle,
          'release_year': e.releaseYear,
          'format': e.format,
        }).toList(),
        'shop_locations': shops.map((s) => {
          'id': s.id,
          'name': s.name,
          'latitude': s.latitude,
          'longitude': s.longitude,
          'created_at': s.createdAt.toUtc().toIso8601String(),
          'last_visited_at': s.lastVisitedAt.toUtc().toIso8601String(),
        }).toList(),
        'spotted_sightings': sightings.map((s) => {
          'id': s.id,
          'location_id': s.locationId,
          'tmdb_id': s.tmdbId,
          'canonical_title': s.canonicalTitle,
          'release_year': s.releaseYear,
          'format': s.format,
          'confidence': s.confidence,
          'status': s.status,
          'spotted_at': s.spottedAt.toUtc().toIso8601String(),
          'created_at': s.createdAt.toUtc().toIso8601String(),
        }).toList(),
      };

      final jsonStr = const JsonEncoder.withIndent('  ').convert(data);
      final bytes = utf8.encode(jsonStr);

      final String? path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Library Backup',
        fileName: 'blurays_backup.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: Uint8List.fromList(bytes),
      );

      if (path != null) {
        if (!Platform.isAndroid && !Platform.isIOS) {
          final file = File(path);
          await file.writeAsBytes(bytes);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup saved: ${p.basename(path)} '
              '(${catalogue.length} catalogue, ${wanted.length} wanted, '
              '${shops.length} shops, ${sightings.length} sightings)',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup failed: $e')),
      );
    }
  }

  DateTime? _parseIsoDate(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  Future<void> _importBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result == null || result.files.single.path == null) return;

      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid backup format: expected a JSON object.');
      }

      final List rawCat = (decoded['catalogue'] as List?) ?? const [];
      final List rawWanted = (decoded['wanted'] as List?) ?? const [];
      final bool hasShopData =
          decoded.containsKey('shop_locations') || decoded.containsKey('spotted_sightings');
      final List rawShops = (decoded['shop_locations'] as List?) ?? const [];
      final List rawSightings = (decoded['spotted_sightings'] as List?) ?? const [];

      final companions = rawCat.map((item) => CatalogueEntriesCompanion.insert(
        id: drift.Value(item['id'] ?? const Uuid().v4()),
        tmdbId: drift.Value(item['tmdb_id']),
        canonicalTitle: item['canonical_title'] ?? 'Unknown Film',
        releaseYear: drift.Value(item['release_year']),
        format: item['format'] ?? 'bluray',
        sourceConfidence: item['source_confidence'] ?? 'high',
      )).toList();

      final wantedCompanions = rawWanted.map((item) => WantedEntriesCompanion.insert(
        tmdbId: item['tmdb_id'] ?? 0,
        canonicalTitle: item['canonical_title'] ?? 'Unknown Film',
        releaseYear: item['release_year'] ?? 0,
        format: drift.Value(item['format']),
      )).toList();

      final shopCompanions = hasShopData
          ? rawShops.map((item) {
              final created = _parseIsoDate(item['created_at']);
              final visited = _parseIsoDate(item['last_visited_at']);
              return ShopLocationsCompanion.insert(
                id: drift.Value(item['id'] ?? const Uuid().v4()),
                name: item['name'] ?? 'Unknown Shop',
                latitude: drift.Value((item['latitude'] as num?)?.toDouble()),
                longitude: drift.Value((item['longitude'] as num?)?.toDouble()),
                createdAt: created != null ? drift.Value(created) : const drift.Value.absent(),
                lastVisitedAt: visited != null ? drift.Value(visited) : const drift.Value.absent(),
              );
            }).toList()
          : null;

      final sightingCompanions = hasShopData
          ? rawSightings.map((item) {
              final spotted = _parseIsoDate(item['spotted_at']);
              final created = _parseIsoDate(item['created_at']);
              return SpottedSightingsCompanion.insert(
                id: drift.Value(item['id'] ?? const Uuid().v4()),
                locationId: item['location_id'] ?? '',
                tmdbId: drift.Value(item['tmdb_id']),
                canonicalTitle: item['canonical_title'] ?? 'Unknown Film',
                releaseYear: drift.Value(item['release_year']),
                format: item['format'] ?? 'bluray',
                confidence: item['confidence'] ?? 'high',
                status: item['status'] != null
                    ? drift.Value(item['status'] as String)
                    : const drift.Value.absent(),
                spottedAt: spotted != null ? drift.Value(spotted) : const drift.Value.absent(),
                createdAt: created != null ? drift.Value(created) : const drift.Value.absent(),
              );
            }).where((s) => s.locationId.value.isNotEmpty).toList()
          : null;

      final currentCatCount = (await db.select(db.catalogueEntries).get()).length;
      final currentWantedCount = (await db.select(db.wantedEntries).get()).length;
      final currentShopsCount = (await db.select(db.shopLocations).get()).length;
      final currentSightingsCount = (await db.select(db.spottedSightings).get()).length;

      if (!mounted) return;

      final bool emptyCatalogueGuard = currentCatCount > 0 && companions.isEmpty;
      final shopsSummary = hasShopData
          ? ', ${shopCompanions!.length} shops, ${sightingCompanions!.length} sightings'
          : ' (existing $currentShopsCount shops / $currentSightingsCount sightings preserved)';

      final decision = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: IndustrialSepiaTheme.surfaceBase,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          title: Text(
            emptyCatalogueGuard ? 'WARNING: EMPTY CATALOGUE IN BACKUP' : 'CONFIRM IMPORT',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: emptyCatalogueGuard ? IndustrialSepiaTheme.errorRed : IndustrialSepiaTheme.primaryDark,
            ),
          ),
          content: Text(
            'Import ${companions.length} catalogue, ${wantedCompanions.length} wanted$shopsSummary\n'
            '— currently $currentCatCount catalogue, $currentWantedCount wanted.\n\n'
            'An automatic local backup will be saved first.'
            '${emptyCatalogueGuard ? '\n\nThis file contains 0 catalogue entries. Importing it with overwrite would wipe your $currentCatCount owned films.' : ''}',
          ),
          actions: [
            TextButton(
              child: const Text('CANCEL', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
              onPressed: () => Navigator.of(ctx).pop(null),
            ),
            if (emptyCatalogueGuard) ...[
              TextButton(
                child: const Text(
                  'KEEP CATALOGUE (WANTED ONLY)',
                  style: TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold),
                ),
                onPressed: () => Navigator.of(ctx).pop('keep_catalogue'),
              ),
              TextButton(
                child: const Text(
                  'WIPE CATALOGUE ANYWAY',
                  style: TextStyle(color: IndustrialSepiaTheme.errorRed, fontWeight: FontWeight.bold),
                ),
                onPressed: () => Navigator.of(ctx).pop('wipe_confirmed_step1'),
              ),
            ] else
              TextButton(
                child: const Text(
                  'IMPORT',
                  style: TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold),
                ),
                onPressed: () => Navigator.of(ctx).pop('replace_all'),
              ),
          ],
        ),
      );

      if (decision == null || !mounted) return;

      bool replaceCatalogueData = decision != 'keep_catalogue';
      if (decision == 'wipe_confirmed_step1') {
        final finalConfirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: IndustrialSepiaTheme.surfaceBase,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            title: const Text(
              'FINAL CONFIRMATION',
              style: TextStyle(fontWeight: FontWeight.bold, color: IndustrialSepiaTheme.errorRed),
            ),
            content: Text(
              'Are you sure you want to permanently wipe all $currentCatCount films from your catalogue with an empty backup?',
            ),
            actions: [
              TextButton(
                child: const Text('CANCEL', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
              TextButton(
                child: const Text(
                  'YES, WIPE CATALOGUE',
                  style: TextStyle(color: IndustrialSepiaTheme.errorRed, fontWeight: FontWeight.bold),
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        );
        if (finalConfirm != true) return;
      }

      await db.importBackupData(
        catalogue: companions,
        wanted: wantedCompanions,
        shops: shopCompanions,
        sightings: sightingCompanions,
        replaceCatalogueData: replaceCatalogueData,
      );
      await _loadAutoBackups();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            replaceCatalogueData
                ? 'Imported ${companions.length} catalogue and ${wantedCompanions.length} wanted items.'
                : 'Imported ${wantedCompanions.length} wanted items (preserved $currentCatCount catalogue items).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }

  Future<void> _restoreLatestAutoBackup() async {
    await _loadAutoBackups();
    if (_autoBackups.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No automatic local backups available yet.')),
      );
      return;
    }

    final latest = _autoBackups.first;
    try {
      final counts = await AppDatabase.inspectSnapshotCounts(latest.file);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: IndustrialSepiaTheme.surfaceBase,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          title: const Text('RESTORE AUTO-BACKUP', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Text(
            'Snapshot: ${latest.fileName}\n'
            'Reason: ${latest.reason}\n'
            'Saved: ${latest.createdAt.toLocal()}\n\n'
            'Contains: ${counts['catalogue']} catalogue, ${counts['wanted']} wanted, '
            '${counts['shops']} shops, ${counts['sightings']} sightings.\n\n'
            'Your current state will also be auto-backed up before restoring.',
          ),
          actions: [
            TextButton(
              child: const Text('CANCEL', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            TextButton(
              child: const Text(
                'RESTORE',
                style: TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      final restored = await db.restoreFromSnapshotFile(latest.file);
      await _loadAutoBackups();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${restored['catalogue']} catalogue, ${restored['wanted']} wanted, '
            '${restored['shops']} shops.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Restore failed: $e')),
      );
    }
  }

  List<CatalogueEntriesCompanion>? _seedingPreviewList;

  Future<void> _seedFromPhoto(ImageSource source) async {
    final geminiKey = _geminiKeyController.text.trim();
    final tmdbKey = _tmdbKeyController.text.trim();

    if (geminiKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a Gemini key first.')),
      );
      return;
    }

    try {
      final image = await imagePicker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );

      if (image == null) return;

      setState(() {
        _isSeeding = true;
        _seedStatus = 'Calling Gemini to extract spines...';
      });

      final bytes = await image.readAsBytes();
      final modelName = await ModelConfig.getGoogleFastModel();
      final geminiClient = GeminiClient(geminiKey, modelName: modelName);
      final rawSpines = await geminiClient.extractSpines(bytes);

      if (rawSpines.isEmpty) {
        throw Exception('No cases detected in photo. Please ensure clear lighting.');
      }

      setState(() {
        _seedStatus = 'Resolving ${rawSpines.length} spines concurrently...';
      });

      final tmdbClient = tmdbKey.isNotEmpty ? TmdbClient(tmdbKey) : null;
      final List<CatalogueEntriesCompanion> entries = [];

      await Future.wait(
        rawSpines.map((spine) async {
          if (spine.confidence == 'low' || tmdbClient == null) {
            entries.add(CatalogueEntriesCompanion.insert(
              canonicalTitle: spine.rawTitle,
              releaseYear: drift.Value(spine.year),
              format: spine.formatGuess ?? 'bluray',
              sourceConfidence: spine.confidence,
            ));
            return;
          }

          try {
            final hit = await tmdbClient.searchMovie(spine.rawTitle, spine.year);
            entries.add(CatalogueEntriesCompanion.insert(
              tmdbId: drift.Value(hit?.tmdbId),
              canonicalTitle: hit?.canonicalTitle ?? spine.rawTitle,
              releaseYear: drift.Value(hit?.releaseYear ?? spine.year),
              format: spine.formatGuess ?? 'bluray',
              sourceConfidence: spine.confidence,
            ));
          } catch (_) {
            entries.add(CatalogueEntriesCompanion.insert(
              canonicalTitle: spine.rawTitle,
              releaseYear: drift.Value(spine.year),
              format: spine.formatGuess ?? 'bluray',
              sourceConfidence: spine.confidence,
            ));
          }
        }),
      );

      setState(() {
        _seedingPreviewList = entries;
        _isSeeding = false;
        _seedStatus = null;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Successfully processed ${entries.length} films. Please review the list.')),
        );
      }
    } catch (e) {
      setState(() {
        _isSeeding = false;
        _seedStatus = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Seeding failed: $e')),
        );
      }
    }
  }

  void _editPreviewItem(int index) async {
    final item = _seedingPreviewList![index];
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => FilmFormDialog(
        title: 'EDIT SEED ITEM',
        initialTitle: item.canonicalTitle.value,
        initialYear: item.releaseYear.value,
        initialFormat: item.format.value,
      ),
    );

    if (result != null) {
      setState(() {
        _seedingPreviewList![index] = CatalogueEntriesCompanion.insert(
          id: item.id,
          tmdbId: const drift.Value(null),
          canonicalTitle: result['title'],
          releaseYear: drift.Value(result['year']),
          format: result['format'],
          sourceConfidence: 'high',
        );
      });
    }
  }

  void _addManualPreviewItem() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const FilmFormDialog(
        title: 'ADD NEW SEED ITEM',
        initialFormat: 'bluray',
        confirmButtonText: 'ADD',
      ),
    );

    if (result != null) {
      setState(() {
        _seedingPreviewList!.add(CatalogueEntriesCompanion.insert(
          canonicalTitle: result['title'],
          releaseYear: drift.Value(result['year']),
          format: result['format'],
          sourceConfidence: 'high',
        ));
      });
    }
  }

  void _replacePreviewItem(int index) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const FilmFormDialog(
        title: 'REPLACE SEED ITEM',
        initialFormat: 'bluray',
        confirmButtonText: 'REPLACE',
      ),
    );

    if (result != null) {
      setState(() {
        _seedingPreviewList![index] = CatalogueEntriesCompanion.insert(
          canonicalTitle: result['title'],
          releaseYear: drift.Value(result['year']),
          format: result['format'],
          sourceConfidence: 'high',
        );
      });
    }
  }

  Future<void> _saveSeededLibrary() async {
    if (_seedingPreviewList == null || _seedingPreviewList!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preview list is empty. Cannot save.')),
      );
      return;
    }

    final currentCount = (await db.select(db.catalogueEntries).get()).length;
    if (!mounted) return;

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: IndustrialSepiaTheme.surfaceBase,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        title: const Text('SAVE SCANNED TITLES', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          'Ready to save ${_seedingPreviewList!.length} scanned titles (current catalogue: $currentCount).\n\n'
          'APPEND (RECOMMENDED): Add new titles to your existing collection, skipping duplicates.\n'
          'OVERWRITE: Replace your entire catalogue (requires a second confirmation and saves an auto-backup first).',
        ),
        actions: [
          TextButton(
            child: const Text('CANCEL', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
            onPressed: () => Navigator.of(ctx).pop(null),
          ),
          TextButton(
            child: const Text('OVERWRITE...', style: TextStyle(color: IndustrialSepiaTheme.errorRed)),
            onPressed: () => Navigator.of(ctx).pop('overwrite'),
          ),
          TextButton(
            child: const Text('APPEND (SAFE)', style: TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop('append'),
          ),
        ],
      ),
    );

    if (choice == null || !mounted) return;

    if (choice == 'overwrite' && currentCount > 0) {
      final confirmOverwrite = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: IndustrialSepiaTheme.surfaceBase,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          title: const Text(
            'CONFIRM OVERWRITE',
            style: TextStyle(fontWeight: FontWeight.bold, color: IndustrialSepiaTheme.errorRed),
          ),
          content: Text(
            'This will replace all $currentCount existing films in your catalogue with '
            '${_seedingPreviewList!.length} newly scanned titles. An automatic local backup will be saved first.\n\n'
            'Are you sure you want to overwrite?',
          ),
          actions: [
            TextButton(
              child: const Text('CANCEL', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            TextButton(
              child: const Text(
                'YES, OVERWRITE',
                style: TextStyle(color: IndustrialSepiaTheme.errorRed, fontWeight: FontWeight.bold),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );
      if (confirmOverwrite != true || !mounted) return;
    }

    setState(() {
      _isSeeding = true;
      _seedStatus = 'Writing to database...';
    });

    try {
      int savedCount = 0;
      if (choice == 'overwrite') {
        await db.replaceCatalogue(_seedingPreviewList!);
        savedCount = _seedingPreviewList!.length;
        await _loadAutoBackups();
      } else {
        savedCount = await db.appendCatalogue(_seedingPreviewList!);
      }

      setState(() {
        _seedingPreviewList = null;
        _isSeeding = false;
        _seedStatus = null;
      });

      if (mounted) {
        final message = choice == 'overwrite'
            ? 'Inventory seeded successfully (overwrote with $savedCount films).'
            : 'Inventory seeded successfully (merged $savedCount new films).';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      setState(() {
        _isSeeding = false;
        _seedStatus = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saving library failed: $e')),
        );
      }
    }
  }

  Widget _buildSeedingPreviewUI(ThemeData theme) {
    return Scaffold(
      backgroundColor: IndustrialSepiaTheme.surfaceBase,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'CONFIRM SEED LIBRARY',
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Review and edit the processed shelf titles before saving to your library.',
                textAlign: TextAlign.center,
                style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: _seedingPreviewList!.length,
                  itemBuilder: (context, index) {
                    final entry = _seedingPreviewList![index];
                    return Container(
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0)),
                      ),
                      child: ListTile(
                        title: Text(entry.canonicalTitle.value, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${entry.format.value.toUpperCase()} • ${entry.releaseYear.value ?? "Unknown Year"}'),
                        trailing: PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, color: IndustrialSepiaTheme.primaryDark),
                          color: IndustrialSepiaTheme.surfaceBase,
                          shape: const Border(
                            top: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                            left: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                            right: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                            bottom: BorderSide(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                          ),
                          onSelected: (action) {
                            if (action == 'edit') {
                              _editPreviewItem(index);
                            } else if (action == 'replace') {
                              _replacePreviewItem(index);
                            } else if (action == 'delete') {
                              setState(() {
                                _seedingPreviewList!.removeAt(index);
                              });
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem<String>(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18, color: IndustrialSepiaTheme.primaryDark),
                                  SizedBox(width: 8),
                                  Text('EDIT ITEM', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            const PopupMenuItem<String>(
                              value: 'replace',
                              child: Row(
                                children: [
                                  Icon(Icons.find_replace, size: 18, color: IndustrialSepiaTheme.primaryDark),
                                  SizedBox(width: 8),
                                  Text('REPLACE MANUALLY', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            const PopupMenuItem<String>(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 18, color: IndustrialSepiaTheme.errorRed),
                                  SizedBox(width: 8),
                                  Text('DELETE ITEM', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: IndustrialSepiaTheme.errorRed)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: SepiaButton(
                      text: 'Add Title',
                      isSecondary: true,
                      onClick: _addManualPreviewItem,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SepiaButton(
                      text: 'Cancel',
                      isSecondary: true,
                      onClick: () {
                        setState(() {
                          _seedingPreviewList = null;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SepiaButton(
                text: 'CONFIRM & SAVE LIBRARY',
                onClick: _saveSeededLibrary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _runDiagnostics() async {
    setState(() {
      _isRunningDiagnostics = true;
    });
    try {
      final report = await DbDiagnostics.collect(db);
      if (!mounted) return;
      setState(() {
        _diagnosticsReport = report;
        _isRunningDiagnostics = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _diagnosticsReport = 'Diagnostics failed: $e';
        _isRunningDiagnostics = false;
      });
    }
  }

  Future<void> _copyDiagnostics() async {
    final report = _diagnosticsReport;
    if (report == null || report.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Diagnostics report copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_seedingPreviewList != null) {
      return _buildSeedingPreviewUI(theme);
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'SYSTEM SETTINGS',
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _geminiKeyController,
                  obscureText: false,
                  decoration: const InputDecoration(
                    labelText: 'GEMINI API KEY',
                    prefixIcon: Icon(Icons.key, color: IndustrialSepiaTheme.primaryDark),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _tmdbKeyController,
                  obscureText: false,
                  decoration: const InputDecoration(
                    labelText: 'TMDB API KEY (OPTIONAL)',
                    prefixIcon: Icon(Icons.api, color: IndustrialSepiaTheme.primaryDark),
                  ),
                ),
                const SizedBox(height: 16),
                SepiaButton(
                  text: 'Save Credentials',
                  onClick: _saveKeys,
                ),
                const SizedBox(height: 32),
                const Divider(color: IndustrialSepiaTheme.dividerBrown, height: 1),
                const SizedBox(height: 24),
                Text(
                  'SEED COLLECTION',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Scan shelf photos to populate your home library. Appends new titles by default without wiping existing inventory.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee, fontSize: 13),
                ),
                const SizedBox(height: 16),
                if (_isSeeding) ...[
                  const LinearProgressIndicator(color: IndustrialSepiaTheme.primaryDark),
                  const SizedBox(height: 8),
                  Text(_seedStatus ?? 'Seeding...', textAlign: TextAlign.center, style: const TextStyle(fontStyle: FontStyle.italic)),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: SepiaButton(
                          text: 'Seed via Camera',
                          onClick: () => _seedFromPhoto(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: SepiaButton(
                          text: 'Seed via Gallery',
                          isSecondary: true,
                          onClick: () => _seedFromPhoto(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 32),
                const Divider(color: IndustrialSepiaTheme.dividerBrown, height: 1),
                const SizedBox(height: 24),
                Text(
                  'BACKUP & RESTORE',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SepiaButton(
                        text: 'Export JSON',
                        onClick: _exportBackup,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: SepiaButton(
                        text: 'Import JSON',
                        isSecondary: true,
                        onClick: _importBackup,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SepiaButton(
                  text: _autoBackups.isEmpty
                      ? 'Restore Last Auto-Backup (None)'
                      : 'Restore Last Auto-Backup (${_autoBackups.length} saved)',
                  isSecondary: true,
                  onClick: _autoBackups.isEmpty ? null : _restoreLatestAutoBackup,
                ),
                const SizedBox(height: 32),
                const Divider(color: IndustrialSepiaTheme.dividerBrown, height: 1),
                const SizedBox(height: 24),
                Text(
                  'DATABASE DIAGNOSTICS',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Read-only inspection of local storage files, SQLite tables, and scan history. Never modifies data or includes API keys.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SepiaButton(
                        text: _isRunningDiagnostics ? 'Inspecting...' : 'Run Diagnostics',
                        isSecondary: true,
                        onClick: _isRunningDiagnostics ? null : _runDiagnostics,
                      ),
                    ),
                    if (_diagnosticsReport != null) ...[
                      const SizedBox(width: 16),
                      Expanded(
                        child: SepiaButton(
                          text: 'Copy Report',
                          onClick: _copyDiagnostics,
                        ),
                      ),
                    ],
                  ],
                ),
                if (_diagnosticsReport != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: IndustrialSepiaTheme.surfaceContainer,
                      border: Border.all(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                    ),
                    child: SelectableText(
                      _diagnosticsReport!,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: IndustrialSepiaTheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FilmFormDialog extends StatefulWidget {
  final String title;
  final String? initialTitle;
  final int? initialYear;
  final String initialFormat;
  final String confirmButtonText;

  const FilmFormDialog({
    super.key,
    required this.title,
    this.initialTitle,
    this.initialYear,
    required this.initialFormat,
    this.confirmButtonText = 'SAVE',
  });

  @override
  State<FilmFormDialog> createState() => _FilmFormDialogState();
}

class _FilmFormDialogState extends State<FilmFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _yearController;
  late String _format;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _yearController = TextEditingController(text: widget.initialYear?.toString() ?? '');
    _format = widget.initialFormat;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: IndustrialSepiaTheme.surfaceBase,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'FILM TITLE'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _yearController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'RELEASE YEAR'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _format,
              decoration: const InputDecoration(labelText: 'FORMAT'),
              dropdownColor: IndustrialSepiaTheme.surfaceBase,
              items: const [
                DropdownMenuItem(value: 'bluray', child: Text('BLU-RAY')),
                DropdownMenuItem(value: 'dvd', child: Text('DVD')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _format = val;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          child: const Text('CANCEL', style: TextStyle(color: IndustrialSepiaTheme.secondaryCoffee)),
          onPressed: () => Navigator.of(context).pop(null),
        ),
        TextButton(
          child: Text(widget.confirmButtonText, style: const TextStyle(color: IndustrialSepiaTheme.primaryDark, fontWeight: FontWeight.bold)),
          onPressed: () {
            final title = _titleController.text.trim();
            final year = int.tryParse(_yearController.text);
            if (title.isNotEmpty) {
              Navigator.of(context).pop({
                'title': title,
                'year': year,
                'format': _format,
              });
            }
          },
        ),
      ],
    );
  }
}
