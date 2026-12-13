import 'dart:convert';

import '../domain/repositories/account_repository.dart';
import 'preview_catalog.g.dart';

Career careerFromRow(Map<String, dynamic> row) => Career(
  row['id'] as String,
  row['unit_id'] as String,
  (row['academic_units'] as Map)['name'] as String,
  row['name'] as String,
  row['modality'] == 'dual',
  levelCount: row['level_count'] as int,
  previousLevelCount: row['previous_level_count'] as int?,
  weights: Map.unmodifiable({
    for (final item in row['career_interests'] as List? ?? const [])
      item['interest_id'] as String: item['weight'] as int,
  }),
);

Interest interestFromRow(Map<String, dynamic> row) => Interest(
  row['id'] as String,
  row['name'] as String,
  row['category'] as String,
);

/// Only referenced by the local debug scope.
class PreviewCatalog {
  final _data = jsonDecode(previewCatalog) as Map<String, dynamic>;
  late final careers = (_data['careers'] as List)
      .cast<Map<String, dynamic>>()
      .map(careerFromRow)
      .toList();
  late final interests = (_data['interests'] as List)
      .cast<Map<String, dynamic>>()
      .map(interestFromRow)
      .toList();
}
