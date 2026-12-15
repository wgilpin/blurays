import 'package:flutter/material.dart';
import 'theme.dart';
import 'database.dart';
import 'location_service.dart';

/// Modal dialog prompting the user to select or create a shop location before/during shelf scanning.
class LocationPickerModal extends StatefulWidget {
  /// The local database instance.
  final AppDatabase database;

  /// The latitude coordinate, if extracted.
  final double? latitude;

  /// The longitude coordinate, if extracted.
  final double? longitude;

  /// Optional pre-selected shop.
  final ShopLocation? initialShop;

  /// Creates a [LocationPickerModal] instance.
  const LocationPickerModal({
    super.key,
    required this.database,
    this.latitude,
    this.longitude,
    this.initialShop,
  });

  /// Static helper to display the [LocationPickerModal] as a brutalist bottom sheet modal.
  static Future<ShopLocation?> show(
    BuildContext context, {
    required AppDatabase database,
    double? latitude,
    double? longitude,
    ShopLocation? initialShop,
  }) {
    return showModalBottomSheet<ShopLocation>(
      context: context,
      isScrollControlled: true,
      backgroundColor: IndustrialSepiaTheme.surfaceBase,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: LocationPickerModal(
          database: database,
          latitude: latitude,
          longitude: longitude,
          initialShop: initialShop,
        ),
      ),
    );
  }

  @override
  State<LocationPickerModal> createState() => _LocationPickerModalState();
}

class _LocationPickerModalState extends State<LocationPickerModal> {
  final TextEditingController _nameController = TextEditingController();
  List<ShopLocation> _allShops = [];
  List<ShopLocationWithDistance> _nearbyShops = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadShops();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadShops() async {
    final shops = await widget.database.getAllShopLocations();
    List<ShopLocationWithDistance> nearby = [];

    if (widget.latitude != null && widget.longitude != null) {
      final candidates = shops.map((s) => ShopLocationCandidate(
        id: s.id,
        name: s.name,
        latitude: s.latitude,
        longitude: s.longitude,
      )).toList();

      nearby = LocationService.findNearbyShops(
        latitude: widget.latitude!,
        longitude: widget.longitude!,
        candidates: candidates,
      );
    }

    if (mounted) {
      setState(() {
        _allShops = shops;
        _nearbyShops = nearby;
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmManualEntry() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final shop = await widget.database.upsertShopLocation(
      name: name,
      latitude: widget.latitude,
      longitude: widget.longitude,
    );

    if (mounted) {
      Navigator.of(context).pop(shop);
    }
  }

  Future<void> _selectShop(ShopLocation shop) async {
    // If coordinates were extracted, update shop location coordinates if missing
    if (widget.latitude != null && widget.longitude != null && (shop.latitude == null || shop.longitude == null)) {
      final updated = await widget.database.upsertShopLocation(
        name: shop.name,
        latitude: widget.latitude,
        longitude: widget.longitude,
        existingId: shop.id,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } else {
      if (mounted) Navigator.of(context).pop(shop);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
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
                Text(
                  'TAG SHOP LOCATION',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: IndustrialSepiaTheme.primaryDark),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (widget.latitude != null && widget.longitude != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                color: IndustrialSepiaTheme.surfaceContainer,
                child: Text(
                  'GPS: ${widget.latitude!.toStringAsFixed(4)}, ${widget.longitude!.toStringAsFixed(4)}',
                  style: theme.textTheme.labelSmall,
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                color: IndustrialSepiaTheme.surfaceContainer,
                child: Text(
                  'NO GPS DETECTED — SELECT OR ENTER NAME',
                  style: theme.textTheme.labelSmall,
                ),
              ),
            const SizedBox(height: 16),

            if (_isLoading)
              const Center(child: Padding(
                padding: EdgeInsets.all(20.0),
                child: CircularProgressIndicator(),
              ))
            else ...[
              // NEARBY SHOPS SECTION (< 100 YDS)
              if (_nearbyShops.isNotEmpty) ...[
                Text(
                  'NEARBY SUGGESTIONS (< 100 YDS)',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: IndustrialSepiaTheme.primaryDark,
                  ),
                ),
                const SizedBox(height: 8),
                ..._nearbyShops.map((match) {
                  final rawShop = _allShops.firstWhere((s) => s.id == match.id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Material(
                      color: IndustrialSepiaTheme.accentOrange.withValues(alpha: 0.35),
                      child: InkWell(
                        onTap: () => _selectShop(rawShop),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: IndustrialSepiaTheme.primaryDark, width: 1.5),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.near_me, size: 20, color: IndustrialSepiaTheme.primaryDark),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  match.name,
                                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                              Text(
                                '${match.distanceYards.toStringAsFixed(0)} yds away',
                                style: theme.textTheme.labelSmall?.copyWith(color: IndustrialSepiaTheme.primaryDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
              ],

              // RECENT SHOPS SECTION
              if (_allShops.isNotEmpty && _nearbyShops.isEmpty) ...[
                Text(
                  'RECENT SHOPS',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: IndustrialSepiaTheme.secondaryCoffee,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _allShops.take(4).map((s) {
                    return ActionChip(
                      label: Text(s.name),
                      backgroundColor: IndustrialSepiaTheme.surfaceContainer,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                      side: const BorderSide(color: IndustrialSepiaTheme.dividerBrown),
                      onPressed: () => _selectShop(s),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
              ],

              // MANUAL SINGLE-LINE TEXT INPUT
              Text(
                'OR ENTER NEW / OTHER SHOP NAME',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: IndustrialSepiaTheme.secondaryCoffee,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: 'e.g. Oxfam North Street',
                  labelText: 'SHOP NAME',
                ),
                onSubmitted: (_) => _confirmManualEntry(),
              ),
              const SizedBox(height: 16),
              SepiaButton(
                text: 'USE THIS SHOP',
                onClick: _confirmManualEntry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
