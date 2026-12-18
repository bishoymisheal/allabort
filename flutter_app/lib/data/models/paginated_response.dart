import 'package:flutter/foundation.dart';

/// DRF standard pagination envelope (`count`, `next`, `previous`, `results`).
@immutable
class PaginatedResponse<T> {
  const PaginatedResponse({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final String? next;
  final String? previous;
  final List<T> results;

  bool get hasMore => next != null && next!.isNotEmpty;

  factory PaginatedResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) fromItem,
  ) {
    final rawResults = json['results'] as List<dynamic>? ?? const [];
    return PaginatedResponse<T>(
      count: (json['count'] as num?)?.toInt() ?? rawResults.length,
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: rawResults
          .whereType<Map<String, dynamic>>()
          .map(fromItem)
          .toList(),
    );
  }
}
