import 'package:allabort_app/core/theme/app_tokens.dart';
import 'package:allabort_app/core/widgets/oled_eye_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('OledEyeWidget renders all moods and curiosity indicator', (
    tester,
  ) async {
    for (final mood in ['DEFAULT', 'HAPPY', 'ANGRY', 'TIRED']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OledEyeWidget(
              mood: mood,
              curiosity: true,
              isOnline: true,
              enableBlink: false,
            ),
          ),
        ),
      );
      expect(find.byType(OledEyeWidget), findsOneWidget);
    }
  });

  test('OledEyeWidget maps semantic mood colors accurately', () {
    expect(OledEyeWidget.colorForMood('DEFAULT'), AppColors.moodDefault);
    expect(OledEyeWidget.colorForMood('HAPPY'), AppColors.moodHappy);
    expect(OledEyeWidget.colorForMood('ANGRY'), AppColors.moodAngry);
    expect(OledEyeWidget.colorForMood('TIRED'), AppColors.moodTired);
    expect(
      OledEyeWidget.colorForMood('HAPPY', isOnline: false),
      AppColors.darkTextMuted,
    );
  });
}
