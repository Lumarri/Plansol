import 'package:flutter/material.dart';

import 'lima_locations.dart';

/// Both publishing and search use the same zone/district catalog.
class LimaLocationFields extends StatelessWidget {
  const LimaLocationFields({
    super.key,
    required this.zone,
    required this.district,
    required this.onZoneChanged,
    required this.onDistrictChanged,
    required this.keyPrefix,
    this.allowAny = false,
  });

  final LimaZone? zone;
  final String? district;
  final ValueChanged<LimaZone?> onZoneChanged;
  final ValueChanged<String?> onDistrictChanged;
  final String keyPrefix;
  final bool allowAny;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      KeyedSubtree(
        key: Key('$keyPrefix-zone'),
        child: DropdownButtonFormField<LimaZone>(
          key: ValueKey(zone),
          initialValue: zone,
          isExpanded: true,
          menuMaxHeight: 300,
          hint: Text(allowAny ? 'Todas las zonas' : 'Elige una zona'),
          decoration: const InputDecoration(
            labelText: 'Zona de Lima',
            prefixIcon: Icon(Icons.map_outlined),
          ),
          items: [
            if (allowAny)
              const DropdownMenuItem<LimaZone>(
                value: null,
                child: Text('Todas las zonas'),
              ),
            ...LimaZone.values.map(
              (zone) => DropdownMenuItem(value: zone, child: Text(zone.label)),
            ),
          ],
          validator: (value) =>
              !allowAny && value == null ? 'Elige una zona de Lima.' : null,
          onChanged: onZoneChanged,
        ),
      ),
      const SizedBox(height: 16),
      KeyedSubtree(
        key: Key('$keyPrefix-location'),
        child: DropdownButtonFormField<String>(
          // Recreate the form field when its choices change, clearing stale values.
          key: ValueKey('${zone?.name}-$district'),
          initialValue: district,
          isExpanded: true,
          menuMaxHeight: 300,
          hint: Text(allowAny ? 'Todos los distritos' : 'Elige un distrito'),
          decoration: const InputDecoration(
            labelText: 'Distrito',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
          items: [
            if (allowAny)
              const DropdownMenuItem<String>(
                value: null,
                child: Text('Todos los distritos'),
              ),
            ...LimaLocations.inZone(zone).map(
              (district) => DropdownMenuItem(
                value: district.name,
                child: Text(
                  district.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          validator: (value) =>
              !allowAny &&
                  (LimaLocations.find(value) == null ||
                      LimaLocations.find(value)?.zone != zone)
              ? 'Elige un distrito de esta zona.'
              : null,
          onChanged: onDistrictChanged,
        ),
      ),
    ],
  );
}
