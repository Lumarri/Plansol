enum LimaZone {
  center('Lima Centro'),
  north('Lima Norte'),
  east('Lima Este'),
  south('Lima Sur');

  const LimaZone(this.label);
  final String label;
}

class LimaDistrict {
  const LimaDistrict(this.name, this.zone);
  final String name;
  final LimaZone zone;
}

/// Province of Lima (43 districts), grouped using MML's PLANEFA 2025 areas.
/// Source: https://sinia.minam.gob.pe/sites/default/files/archivos/public/docs/PLANEFA%202025.pdf
/// Callao is a separate province and is not part of this catalog.
abstract final class LimaLocations {
  static const districts = <LimaDistrict>[
    LimaDistrict('Barranco', LimaZone.center),
    LimaDistrict('Breña', LimaZone.center),
    LimaDistrict('Cercado de Lima', LimaZone.center),
    LimaDistrict('Jesús María', LimaZone.center),
    LimaDistrict('La Victoria', LimaZone.center),
    LimaDistrict('Lince', LimaZone.center),
    LimaDistrict('Magdalena del Mar', LimaZone.center),
    LimaDistrict('Miraflores', LimaZone.center),
    LimaDistrict('Pueblo Libre', LimaZone.center),
    LimaDistrict('Rímac', LimaZone.center),
    LimaDistrict('San Borja', LimaZone.center),
    LimaDistrict('San Isidro', LimaZone.center),
    LimaDistrict('San Luis', LimaZone.center),
    LimaDistrict('San Miguel', LimaZone.center),
    LimaDistrict('Santiago de Surco', LimaZone.center),
    LimaDistrict('Surquillo', LimaZone.center),
    LimaDistrict('Ancón', LimaZone.north),
    LimaDistrict('Carabayllo', LimaZone.north),
    LimaDistrict('Comas', LimaZone.north),
    LimaDistrict('Independencia', LimaZone.north),
    LimaDistrict('Los Olivos', LimaZone.north),
    LimaDistrict('Puente Piedra', LimaZone.north),
    LimaDistrict('San Martín de Porres', LimaZone.north),
    LimaDistrict('Santa Rosa', LimaZone.north),
    LimaDistrict('Ate', LimaZone.east),
    LimaDistrict('Chaclacayo', LimaZone.east),
    LimaDistrict('Cieneguilla', LimaZone.east),
    LimaDistrict('El Agustino', LimaZone.east),
    LimaDistrict('La Molina', LimaZone.east),
    LimaDistrict('Lurigancho', LimaZone.east),
    LimaDistrict('San Juan de Lurigancho', LimaZone.east),
    LimaDistrict('Santa Anita', LimaZone.east),
    LimaDistrict('Chorrillos', LimaZone.south),
    LimaDistrict('Lurín', LimaZone.south),
    LimaDistrict('Pachacámac', LimaZone.south),
    LimaDistrict('Pucusana', LimaZone.south),
    LimaDistrict('Punta Hermosa', LimaZone.south),
    LimaDistrict('Punta Negra', LimaZone.south),
    LimaDistrict('San Bartolo', LimaZone.south),
    LimaDistrict('San Juan de Miraflores', LimaZone.south),
    LimaDistrict('Santa María del Mar', LimaZone.south),
    LimaDistrict('Villa El Salvador', LimaZone.south),
    LimaDistrict('Villa María del Triunfo', LimaZone.south),
  ];

  static List<LimaDistrict> inZone(LimaZone? zone) => districts
      .where((district) => zone == null || district.zone == zone)
      .toList();

  static LimaDistrict? find(String? value) {
    if (value == null) return null;
    var name = _normalize(value.split(',').first.trim());
    name = switch (name) {
      'lima' || 'lima cercado' => 'cercado de lima',
      'surco' => 'santiago de surco',
      'chosica' ||
      'lurigancho-chosica' ||
      'lurigancho (chosica)' => 'lurigancho',
      'santisimo salvador de pachacamac' => 'pachacamac',
      _ => name,
    };
    for (final district in districts) {
      if (_normalize(district.name) == name) return district;
    }
    return null;
  }

  static String _normalize(String value) {
    var result = value.toLowerCase();
    for (final entry in const {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
    }.entries) {
      result = result.replaceAll(entry.key, entry.value);
    }
    return result;
  }
}
