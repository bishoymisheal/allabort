import 'dart:convert';

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Formatted monospace JSON viewer card for command payloads/responses and event metadata.
class JsonViewerBox extends StatelessWidget {
  const JsonViewerBox({
    super.key,
    required this.data,
    this.emptyText = '{ }',
  });

  final dynamic data;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    String formatted;
    if (data == null ||
        (data is Map && (data as Map).isEmpty) ||
        (data is String && (data as String).trim().isEmpty)) {
      formatted = emptyText;
    } else {
      try {
        formatted = const JsonEncoder.withIndent('  ').convert(data);
      } catch (_) {
        formatted = data.toString();
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.bgPrimary,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SelectableText(
          formatted,
          style: AppTypography.monoBadge(
            context,
            color: colors.accentSecondary,
          ).copyWith(height: 1.45),
        ),
      ),
    );
  }
}
