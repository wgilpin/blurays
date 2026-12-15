import 'package:flutter/material.dart';
import 'theme.dart';
import 'database.dart';

/// Modal bottom sheet displaying all active shop sightings for a specific wanted film.
class WantedSightingsSheet extends StatefulWidget {
  /// The wanted film entry.
  final WantedEntry entry;

  /// The local database instance.
  final AppDatabase database;

  /// Creates a [WantedSightingsSheet] instance.
  const WantedSightingsSheet({
    super.key,
    required this.entry,
    required this.database,
  });

  /// Static helper to display the [WantedSightingsSheet].
  static Future<void> show(
    BuildContext context, {
    required WantedEntry entry,
    required AppDatabase database,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: IndustrialSepiaTheme.surfaceBase,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (_) => WantedSightingsSheet(
        entry: entry,
        database: database,
      ),
    );
  }

  @override
  State<WantedSightingsSheet> createState() => _WantedSightingsSheetState();
}

class _WantedSightingsSheetState extends State<WantedSightingsSheet> {
  List<({SpottedSighting sighting, ShopLocation shop})> _sightingsWithShops = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSightings();
  }

  Future<void> _loadSightings() async {
    setState(() => _isLoading = true);
    final sightings = await widget.database.getActiveSightingsForTitle(
      canonicalTitle: widget.entry.canonicalTitle,
      tmdbId: widget.entry.tmdbId,
    );

    final results = <({SpottedSighting sighting, ShopLocation shop})>[];
    for (var s in sightings) {
      final shop = await widget.database.getShopLocationById(s.locationId);
      if (shop != null) {
        results.add((sighting: s, shop: shop));
      }
    }

    if (mounted) {
      setState(() {
        _sightingsWithShops = results;
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Future<void> _handleBought(SpottedSighting s) async {
    await widget.database.markSightingBought(
      sightingId: s.id,
      canonicalTitle: s.canonicalTitle,
      format: s.format,
      tmdbId: s.tmdbId,
      releaseYear: s.releaseYear,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _handleGone(SpottedSighting s) async {
    await widget.database.clearSighting(s.id);
    await _loadSightings();
    if (_sightingsWithShops.isEmpty && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(20.0),
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: IndustrialSepiaTheme.primaryDark, width: 2.0),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.entry.canonicalTitle.toUpperCase(),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ACTIVE SIGHTINGS ACROSS SHOPS',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: IndustrialSepiaTheme.secondaryCoffee,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: IndustrialSepiaTheme.primaryDark),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Center(child: Padding(
                padding: EdgeInsets.all(20.0),
                child: CircularProgressIndicator(),
              ))
            else if (_sightingsWithShops.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Text(
                  'No active sightings recorded for this film.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: IndustrialSepiaTheme.secondaryCoffee,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              )
            else
              ..._sightingsWithShops.map((item) {
                final s = item.sighting;
                final shop = item.shop;
                final isBluray = s.format.toLowerCase().contains('bluray') || s.format.toLowerCase().contains('blu-ray');

                return Container(
                  margin: const EdgeInsets.only(bottom: 12.0),
                  padding: const EdgeInsets.all(12.0),
                  decoration: BoxDecoration(
                    color: IndustrialSepiaTheme.surfaceContainer,
                    border: Border.all(color: IndustrialSepiaTheme.dividerBrown, width: 1.0),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.storefront, size: 18, color: IndustrialSepiaTheme.primaryDark),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              shop.name.toUpperCase(),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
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
                      const SizedBox(height: 6),
                      Text(
                        'SPOTTED ON: ${_formatDate(s.spottedAt)}',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 10),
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
                            onPressed: () => _handleGone(s),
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
                            onPressed: () => _handleBought(s),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
