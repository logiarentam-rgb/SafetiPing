import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../models/location_model.dart';

class LocationCard extends StatefulWidget {
  final LocationData? location;
  final bool isLoading;
  final VoidCallback? onRefresh;
  final bool isDark;
  final bool isEnglish;

  const LocationCard({
    super.key,
    this.location,
    this.isLoading = false,
    this.onRefresh,
    this.isDark = true,
    this.isEnglish = true,
  });

  @override
  State<LocationCard> createState() => _LocationCardState();
}

class _LocationCardState extends State<LocationCard> {
  final MapController _mapController = MapController();
  bool _mapReady = false;
  bool _mapExpanded = false;

  @override
  void didUpdateWidget(covariant LocationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_mapReady &&
        _mapExpanded &&
        widget.location != null &&
        widget.location != oldWidget.location) {
      _mapController.move(
        LatLng(widget.location!.latitude, widget.location!.longitude),
        16,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color cardBg = widget.isDark ? const Color(0xFF161B22) : Colors.white;
    final Color primaryText = widget.isDark ? Colors.white : const Color(0xFF111827);
    final Color secondaryText =
        widget.isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final Color borderColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    final Color rowBg = widget.isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);

    if (widget.location == null) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(Icons.location_searching_rounded,
                size: 28, color: Colors.orange.withValues(alpha: 0.8)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.isEnglish ? 'Acquiring location…' : 'Acquisition de la position…',
                    style: TextStyle(
                        color: primaryText, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.isEnglish ? 'Please wait, this may take a moment' : 'Veuillez patienter',
                    style: TextStyle(color: secondaryText, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (widget.isLoading)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                        Colors.orange.withValues(alpha: 0.7))),
              ),
          ],
        ),
      );
    }

    final loc = widget.location!;
    final position = LatLng(loc.latitude, loc.longitude);

    // Build address rows — only show fields that have data
    final List<_AddressRow> rows = [
      if (loc.country != null)
        _AddressRow(
          icon: Icons.flag_rounded,
          label: widget.isEnglish ? 'Country' : 'Pays',
          value: loc.country!,
        ),
      if (loc.region != null)
        _AddressRow(
          icon: Icons.map_rounded,
          label: widget.isEnglish ? 'Region' : 'Région',
          value: loc.region!,
        ),
      if (loc.city != null)
        _AddressRow(
          icon: Icons.location_city_rounded,
          label: widget.isEnglish ? 'City' : 'Ville',
          value: loc.city!,
        ),
      if (loc.quarter != null)
        _AddressRow(
          icon: Icons.holiday_village_rounded,
          label: widget.isEnglish ? 'Quarter' : 'Quartier',
          value: loc.quarter!,
        ),
      if (loc.street != null)
        _AddressRow(
          icon: Icons.turn_right_rounded,
          label: widget.isEnglish ? 'Street' : 'Rue',
          value: loc.street!,
        ),
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isDark ? 0.2 : 0.06),
            blurRadius: 14,
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Header row (always visible) ─────────────────────────────
          InkWell(
            borderRadius: _mapExpanded
                ? const BorderRadius.vertical(top: Radius.circular(16))
                : BorderRadius.circular(16),
            onTap: () => setState(() => _mapExpanded = !_mapExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.place_rounded,
                        color: Colors.redAccent, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.isEnglish ? 'My Location' : 'Ma position',
                      style: TextStyle(
                          color: primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (widget.onRefresh != null)
                    GestureDetector(
                      onTap: widget.isLoading ? null : widget.onRefresh,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(Icons.refresh_rounded,
                            color: secondaryText.withValues(
                                alpha: widget.isLoading ? 0.3 : 0.8),
                            size: 18),
                      ),
                    ),
                  Icon(
                    _mapExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: secondaryText,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),

          // ── Address detail rows ──────────────────────────────────────
          if (rows.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                children: rows.map((row) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: rowBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(row.icon, size: 15, color: Colors.redAccent.withValues(alpha: 0.7)),
                          const SizedBox(width: 10),
                          Text(
                            row.label,
                            style: TextStyle(
                                color: secondaryText,
                                fontSize: 11,
                                fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              row.value,
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: primaryText,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text(
                widget.isEnglish ? 'Resolving address…' : 'Résolution de l\'adresse…',
                style: TextStyle(color: secondaryText, fontSize: 12),
              ),
            ),

          // ── Expanded map ─────────────────────────────────────────────
          if (_mapExpanded) ...[
            Divider(height: 1, color: borderColor),
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
              child: SizedBox(
                height: 240,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: position,
                    initialZoom: 16,
                    onMapReady: () {
                      if (mounted) setState(() => _mapReady = true);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.safetiping.safetiping_app',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: position,
                          width: 48,
                          height: 48,
                          child: const Icon(Icons.location_pin,
                              color: Colors.red, size: 40),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddressRow {
  final IconData icon;
  final String label;
  final String value;
  const _AddressRow({required this.icon, required this.label, required this.value});
}
