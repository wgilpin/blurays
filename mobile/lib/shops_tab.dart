import 'package:flutter/material.dart';
import 'theme.dart';
import 'database.dart';

/// The top-level tab displaying all saved and visited shops with search and sighting summaries.
class ShopsTab extends StatefulWidget {
  /// The local database instance.
  final AppDatabase database;

  /// Creates a [ShopsTab] instance.
  const ShopsTab({super.key, required this.database});

  @override
  State<ShopsTab> createState() => _ShopsTabState();
}

class _ShopsTabState extends State<ShopsTab> {
  final TextEditingController _searchController = TextEditingController();
  List<ShopLocation> _shops = [];
  Map<String, int> _sightingCounts = {};
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadShops();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadShops() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final shops = await widget.database.getAllShopLocations();
      final counts = <String, int>{};

      for (var shop in shops) {
        final sightings = await widget.database.getActiveSightingsForShop(shop.id);
        counts[shop.id] = sightings.length;
      }

      if (mounted) {
        setState(() {
          _shops = shops;
          _sightingCounts = counts;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Database error loading shops: $e';
          _isLoading = false;
        });
      }
    }
  }

  List<ShopLocation> get _filteredShops {
    if (_searchQuery.isEmpty) return _shops;
    final q = _searchQuery.toLowerCase();
    return _shops.where((s) => s.name.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: IndustrialSepiaTheme.surfaceBase,
      body: Column(
        children: [
          // SEARCH HEADER
          Container(
            padding: const EdgeInsets.all(16.0),
            color: IndustrialSepiaTheme.surfaceContainer,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'SEARCH SHOPS BY NAME...',
                prefixIcon: const Icon(Icons.search, color: IndustrialSepiaTheme.primaryDark),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: IndustrialSepiaTheme.primaryDark),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
            ),
          ),
          const Divider(height: 1, color: IndustrialSepiaTheme.dividerBrown),

          // CONTENT
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: BrutalistBanner(
                            text: _errorMessage!,
                            icon: Icons.error_outline,
                          ),
                        ),
                      )
                    : _filteredShops.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text(
                            _shops.isEmpty
                                ? 'NO SHOPS VISITED YET.\nSCAN A SHELF TO LOG YOUR FIRST LOCATION.'
                                : 'NO SHOPS MATCHING "$_searchQuery"',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: IndustrialSepiaTheme.secondaryCoffee,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadShops,
                        color: IndustrialSepiaTheme.primaryDark,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16.0),
                          itemCount: _filteredShops.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final shop = _filteredShops[index];
                            final count = _sightingCounts[shop.id] ?? 0;
                            return _ShopCard(
                              shop: shop,
                              sightingCount: count,
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ShopDetailScreen(
                                      shop: shop,
                                      database: widget.database,
                                    ),
                                  ),
                                );
                                if (mounted) _loadShops();
                              },
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _ShopCard extends StatelessWidget {
  final ShopLocation shop;
  final int sightingCount;
  final VoidCallback onTap;

  const _ShopCard({
    required this.shop,
    required this.sightingCount,
    required this.onTap,
  });

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: IndustrialSepiaTheme.surfaceContainer,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            border: Border.all(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                color: IndustrialSepiaTheme.primaryDark,
                child: const Icon(Icons.storefront, color: IndustrialSepiaTheme.surfaceBase, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name.toUpperCase(),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'LAST VISITED: ${_formatDate(shop.lastVisitedAt)}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  border: Border.all(color: IndustrialSepiaTheme.primaryDark, width: 1.0),
                  color: sightingCount > 0
                      ? IndustrialSepiaTheme.accentOrange.withValues(alpha: 0.4)
                      : Colors.transparent,
                ),
                child: Text(
                  '$sightingCount ${sightingCount == 1 ? 'DISC' : 'DISCS'}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: IndustrialSepiaTheme.primaryDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen displaying all active sightings for a specific shop location, with Wanted items pinned at top.
class ShopDetailScreen extends StatefulWidget {
  /// The selected shop location.
  final ShopLocation shop;

  /// The local database instance.
  final AppDatabase database;

  /// Creates a [ShopDetailScreen] instance.
  const ShopDetailScreen({
    super.key,
    required this.shop,
    required this.database,
  });

  @override
  State<ShopDetailScreen> createState() => _ShopDetailScreenState();
}

class _ShopDetailScreenState extends State<ShopDetailScreen> {
  final TextEditingController _filterController = TextEditingController();
  List<SpottedSighting> _sightings = [];
  List<WantedEntry> _wantedList = [];
  bool _isLoading = true;
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    _loadSightings();
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  Future<void> _loadSightings() async {
    setState(() => _isLoading = true);
    final sightings = await widget.database.getActiveSightingsForShop(widget.shop.id);
    final wanted = await widget.database.select(widget.database.wantedEntries).get();

    if (mounted) {
      setState(() {
        _sightings = sightings;
        _wantedList = wanted;
        _isLoading = false;
      });
    }
  }

  bool _isWanted(SpottedSighting s) {
    final normTitle = s.canonicalTitle.trim().toLowerCase();
    return _wantedList.any((w) {
      if (s.tmdbId != null && w.tmdbId == s.tmdbId) {
        if (w.format == null || w.format!.isEmpty || w.format == s.format) return true;
      }
      if (w.canonicalTitle.trim().toLowerCase() == normTitle) {
        if (w.format == null || w.format!.isEmpty || w.format == s.format) return true;
      }
      return false;
    });
  }

  List<SpottedSighting> get _filteredSightings {
    if (_filterQuery.isEmpty) return _sightings;
    final q = _filterQuery.toLowerCase();
    return _sightings.where((s) => s.canonicalTitle.toLowerCase().contains(q)).toList();
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Future<void> _handleGone(SpottedSighting s) async {
    await widget.database.clearSighting(s.id);
    await _loadSightings();
  }

  Future<void> _handleBought(SpottedSighting s) async {
    await widget.database.markSightingBought(
      sightingId: s.id,
      canonicalTitle: s.canonicalTitle,
      format: s.format,
      tmdbId: s.tmdbId,
      releaseYear: s.releaseYear,
    );
    await _loadSightings();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filteredSightings;

    final wantedItems = filtered.where(_isWanted).toList();
    final otherItems = filtered.where((s) => !_isWanted(s)).toList();

    return Scaffold(
      backgroundColor: IndustrialSepiaTheme.surfaceBase,
      appBar: AppBar(
        backgroundColor: IndustrialSepiaTheme.surfaceBase,
        title: Text(
          widget.shop.name.toUpperCase(),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: IndustrialSepiaTheme.dividerBrown, height: 1),
        ),
      ),
      body: Column(
        children: [
          // Filter input
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            color: IndustrialSepiaTheme.surfaceContainer,
            child: TextField(
              controller: _filterController,
              decoration: const InputDecoration(
                hintText: 'FILTER TITLES IN THIS SHOP...',
                prefixIcon: Icon(Icons.search, color: IndustrialSepiaTheme.primaryDark),
              ),
              onChanged: (val) => setState(() => _filterQuery = val.trim()),
            ),
          ),
          const Divider(height: 1, color: IndustrialSepiaTheme.dividerBrown),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Text(
                          _sightings.isEmpty
                              ? 'NO ACTIVE DISCS SPOTTED AT THIS SHOP.'
                              : 'NO DISCS MATCHING "$_filterQuery"',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: IndustrialSepiaTheme.secondaryCoffee,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadSightings,
                        child: ListView(
                          padding: const EdgeInsets.all(16.0),
                          children: [
                            // WANTED SECTION PINNED TO TOP
                            if (wantedItems.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                color: IndustrialSepiaTheme.accentOrange,
                                child: Row(
                                  children: [
                                    const Icon(Icons.bookmark, size: 18, color: IndustrialSepiaTheme.primaryDark),
                                    const SizedBox(width: 8),
                                    Text(
                                      'WANTED DISCS FOUND HERE (${wantedItems.length})',
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: IndustrialSepiaTheme.primaryDark,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...wantedItems.map((s) => _SightingCard(
                                sighting: s,
                                isWanted: true,
                                formattedDate: _formatDate(s.spottedAt),
                                onGone: () => _handleGone(s),
                                onBought: () => _handleBought(s),
                              )),
                              const SizedBox(height: 16),
                            ],

                            // OTHER INVENTORY SECTION
                            if (otherItems.isNotEmpty) ...[
                              if (wantedItems.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: Text(
                                    'OTHER SPOTTED DISCS (${otherItems.length})',
                                    style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.0),
                                  ),
                                ),
                              ...otherItems.map((s) => _SightingCard(
                                sighting: s,
                                isWanted: false,
                                formattedDate: _formatDate(s.spottedAt),
                                onGone: () => _handleGone(s),
                                onBought: () => _handleBought(s),
                              )),
                            ],
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _SightingCard extends StatelessWidget {
  final SpottedSighting sighting;
  final bool isWanted;
  final String formattedDate;
  final VoidCallback onGone;
  final VoidCallback onBought;

  const _SightingCard({
    required this.sighting,
    required this.isWanted,
    required this.formattedDate,
    required this.onGone,
    required this.onBought,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBluray = sighting.format.toLowerCase().contains('bluray') || sighting.format.toLowerCase().contains('blu-ray');

    return Container(
      margin: const EdgeInsets.only(bottom: 8.0),
      decoration: BoxDecoration(
        color: isWanted
            ? IndustrialSepiaTheme.accentOrange.withValues(alpha: 0.2)
            : IndustrialSepiaTheme.surfaceContainer,
        border: Border.all(
          color: isWanted ? IndustrialSepiaTheme.primaryDark : IndustrialSepiaTheme.dividerBrown,
          width: isWanted ? 1.5 : 1.0,
        ),
      ),
      padding: const EdgeInsets.all(12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  sighting.canonicalTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                color: isBluray ? Colors.blueGrey.shade800 : Colors.brown.shade700,
                child: Text(
                  isBluray ? 'BLU-RAY' : 'DVD',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (sighting.releaseYear != null) ...[
                Text('${sighting.releaseYear}', style: theme.textTheme.labelSmall),
                const Text(' • ', style: TextStyle(color: IndustrialSepiaTheme.dividerBrown)),
              ],
              Text('SPOTTED: $formattedDate', style: theme.textTheme.labelSmall),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: IndustrialSepiaTheme.errorRed,
                  side: const BorderSide(color: IndustrialSepiaTheme.errorRed),
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                ),
                icon: const Icon(Icons.close, size: 14),
                label: const Text('GONE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                onPressed: onGone,
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: IndustrialSepiaTheme.primaryDark,
                  foregroundColor: IndustrialSepiaTheme.surfaceBase,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                ),
                icon: const Icon(Icons.check, size: 14),
                label: const Text('BOUGHT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                onPressed: onBought,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
