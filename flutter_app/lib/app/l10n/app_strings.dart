import 'package:flutter/material.dart';

/// Bilingual EN / AR (RTL) localization for ALLABORT FE1 (Devices & Settings).
class AppStrings {
  const AppStrings._(this.isArabic);

  final bool isArabic;

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AppStrings._(code == 'ar');
  }

  static AppStrings fromLocaleCode(String code) => AppStrings._(code == 'ar');

  // Brand
  String get appName => isArabic ? 'اللابورت' : 'ALLABORT';
  String get appSubtitle => isArabic ? 'مساعد الروبوت الذكي' : 'AI Companion Robot';

  // Common
  String get cancel => isArabic ? 'إلغاء' : 'Cancel';
  String get save => isArabic ? 'حفظ' : 'Save';
  String get delete => isArabic ? 'حذف' : 'Delete';
  String get retry => isArabic ? 'إعادة المحاولة' : 'Retry';
  String get copy => isArabic ? 'نسخ' : 'Copy';
  String get copied => isArabic ? 'تم النسخ' : 'Copied to clipboard';
  String get reveal => isArabic ? 'إظهار' : 'Reveal';
  String get hide => isArabic ? 'إخفاء' : 'Hide';
  String get edit => isArabic ? 'تعديل' : 'Edit';
  String get online => isArabic ? 'متصل' : 'Online';
  String get offline => isArabic ? 'غير متصل' : 'Offline';
  String get wsLive => isArabic ? 'بث مباشر' : 'WS Live';
  String get wsReconnecting => isArabic ? 'إعادة الاتصال...' : 'Reconnecting';
  String get wsOffline => isArabic ? 'WS مغلق' : 'WS Offline';
  String get settings => isArabic ? 'الإعدادات' : 'Settings';
  String get devices => isArabic ? 'الأجهزة' : 'Devices';

  // Devices Page (Page 01)
  String get yourRobots => isArabic ? 'روبوتاتك' : 'Your robots';
  String get manageAndConnect =>
      isArabic ? 'إدارة والاتصال بأحد الأجهزة' : 'Manage & connect to a device';
  String get serverConnection => isArabic ? 'اتصال السيرفر' : 'Server connection';
  String get healthy => isArabic ? 'سليم' : 'Healthy';
  String get degraded => isArabic ? 'غير مستقر' : 'Degraded';
  String get serverUnreachable =>
      isArabic ? 'تعذر الوصول للسيرفر' : 'Server unreachable';
  String get notChecked => isArabic ? 'لم يُفحص' : 'Not checked';
  String get test => isArabic ? 'اختبار' : 'Test';
  String get testing => isArabic ? 'جارٍ الفحص...' : 'Testing...';
  String get editServerUrl => isArabic ? 'تعديل رابط السيرفر' : 'Edit server URL';
  String get serverUrlHint => 'http://192.168.1.50:8000';
  String get invalidServerUrl => isArabic
      ? 'أدخل رابطاً صحيحاً يبدأ بـ http:// أو https://'
      : 'Enter a valid URL starting with http:// or https://';
  String get registeredRobots =>
      isArabic ? 'الروبوتات المسجلة' : 'Registered robots';
  String get addRobot => isArabic ? '+ إضافة روبوت' : '+ Add robot';
  String get loadMore => isArabic ? 'تحميل المزيد' : 'Load more';
  String get noRobotsTitle =>
      isArabic ? 'لا توجد روبوتات مسجلة بعد' : 'No robots registered yet';
  String get noRobotsBody => isArabic
      ? 'سجّل أول روبوت ALLABORT لديك لتبدأ التحكم به وتخصيص شخصيته.'
      : 'Register your first ALLABORT robot to manage its brain, voice, and expressions.';
  String get failedToLoadDevices =>
      isArabic ? 'فشل تحميل قائمة الأجهزة' : 'Failed to load devices';
  String get serverOfflineHint => isArabic
      ? 'تحقق من عنوان السيرفر واضغط Test ثم أعد المحاولة.'
      : 'Verify the server URL, run Test Connection, and retry.';
  String get seenJustNow => isArabic ? 'ظهر للتو' : 'Seen just now';
  String get neverSeen => isArabic ? 'لم يتصل بعد' : 'Never seen';
  String seenMinutesAgo(int m) => isArabic ? 'منذ $m دقيقة' : 'Seen ${m}m ago';
  String seenHoursAgo(int h) => isArabic ? 'منذ $h ساعة' : 'Seen ${h}h ago';
  String seenDaysAgo(int d) => isArabic ? 'منذ $d يوم' : 'Seen ${d}d ago';
  String get deleteDeviceTitle => isArabic ? 'حذف الروبوت؟' : 'Delete robot?';
  String deleteDeviceBody(String name, String id) => isArabic
      ? 'سيتم حذف "$name" ($id) وجميع رسائله وسجلاته نهائياً من السيرفر. هل أنت متأكد؟'
      : 'This permanently deletes "$name" ($id) and its history from the server. Continue?';
  String deviceDeleted(String id) =>
      isArabic ? 'تم حذف الجهاز $id' : 'Deleted device $id';

  // Register Robot Sheet
  String get registerNewRobot =>
      isArabic ? 'تسجيل روبوت جديد' : 'Register new robot';
  String get createDeviceInBackend =>
      isArabic ? 'إنشاء جهاز جديد على السيرفر' : 'Create a device in the backend';
  String get deviceIdLabel => isArabic ? 'معرّف الجهاز (Device ID)' : 'Device ID';
  String get deviceIdHint => 'robo-03';
  String get deviceIdValidation => isArabic
      ? 'استخدم حروف إنجليزية وأرقام و (-) و (_) فقط'
      : 'Use letters, numbers, hyphens (-) and underscores (_) only';
  String get robotNameLabel => isArabic ? 'اسم الروبوت' : 'Robot name';
  String get robotNameHint => isArabic ? 'روبوت المكتب' : 'Study Buddy';
  String get robotNameRequired =>
      isArabic ? 'اسم الروبوت مطلوب' : 'Robot name is required';
  String get voiceLabel => isArabic ? 'الصوت' : 'Voice';
  String get volumeLabel => isArabic ? 'مستوى الصوت' : 'Volume';
  String get systemPromptLabel =>
      isArabic ? 'شخصية الروبوت (System prompt)' : 'System prompt';
  String get systemPromptHint => isArabic
      ? 'صديق مصري ودود يتحدث بالعامية ويساعد في المهام اليومية...'
      : 'Friendly Egyptian companion...';
  String get apiTokenOptionalLabel =>
      isArabic ? 'رمز التوثيق (اختياري)' : 'API token (optional)';
  String get apiTokenHint =>
      isArabic ? 'يولَّد تلقائياً إذا تُرك فارغاً' : 'Auto-generated if empty';
  String get registerRobotCta => isArabic ? 'تسجيل الروبوت' : 'Register robot';
  String get robotRegistered =>
      isArabic ? 'تم تسجيل الروبوت بنجاح' : 'Robot registered successfully';

  // Settings Page (Page 06)
  String get robotSettingsTitle =>
      isArabic ? 'إعدادات الروبوت' : 'Robot settings';
  String get robotSettingsSubtitle => isArabic
      ? 'الهوية والشخصية والصوت وتفضيلات التطبيق'
      : 'Identity, brain, speech & app preferences';
  String get noActiveDeviceTitle =>
      isArabic ? 'اختر روبوتاً أولاً' : 'No robot selected';
  String get noActiveDeviceBody => isArabic
      ? 'اختر روبوتاً من قائمة الأجهزة لتعديل شخصيته وصوته وإعدادات ESP32.'
      : 'Select a robot from your fleet to edit its brain, voice, and ESP32 settings.';
  String get openDevicesList =>
      isArabic ? 'فتح قائمة الأجهزة' : 'Open devices list';
  String get identitySection => isArabic ? 'الهوية والشخصية' : 'Identity';
  String get voiceAudioSection => isArabic ? 'الصوت والكلام' : 'Voice & audio';
  String get customVoiceOption =>
      isArabic ? '+ معرّف صوت Edge TTS مخصص' : '+ Custom Edge TTS Voice ID';
  String get customVoiceHint => 'ar-EG-SalmaNeural';
  String get testVoice => isArabic ? 'تجربة الصوت' : 'Test voice';
  String get testVoiceSent => isArabic
      ? 'تم إرسال أمر تجربة الصوت (بانتظار استجابة الروبوت)'
      : 'Test voice command dispatched (awaiting robot ACK)';
  String get testVoiceSample => isArabic
      ? 'أهلاً بك! أنا اللابورت، وصوتي شغال تمام.'
      : 'Hello! I am Allabort, and my voice is ready.';
  String get restingExpressionSection =>
      isArabic ? 'التعبير الافتراضي' : 'Resting expression';
  String get curiosityMode => isArabic ? 'وضع الفضول' : 'Curiosity';
  String get saveChanges => isArabic ? 'حفظ التغييرات' : 'Save changes';
  String get settingsSaved => isArabic
      ? 'تم حفظ إعدادات الروبوت ومزامنتها'
      : 'Robot settings saved & synced';
  String get esp32FirmwareSection =>
      isArabic ? 'اتصال ESP32' : 'ESP32 firmware';
  String get apiTokenLabel => isArabic ? 'رمز API Token' : 'API token';
  String get wsUrlLabel => isArabic ? 'رابط WebSocket' : 'WebSocket URL';
  String get base64JsonMode => 'Base64 JSON';
  String get binaryWavMode => 'Binary WAV';
  String get tokenMaskedHint => isArabic
      ? 'الرمز مخفي افتراضياً لحمايتك.'
      : 'Token masked by default.';
  String get appPreferencesSection =>
      isArabic ? 'تفضيلات التطبيق' : 'App preferences';
  String get themeLabel => isArabic ? 'المظهر' : 'Theme';
  String get themeDark => isArabic ? 'داكن' : 'Dark';
  String get themeLight => isArabic ? 'فاتح' : 'Light';
  String get themeSystem => isArabic ? 'النظام' : 'System';
  String get languageLabel => isArabic ? 'اللغة' : 'Language';
  String get serverUrlLabel => isArabic ? 'رابط السيرفر' : 'Server URL';
  String get autoReconnectLabel =>
      isArabic ? 'إعادة الاتصال التلقائي' : 'Auto-reconnect';
  String get savePreferences =>
      isArabic ? 'حفظ التفضيلات' : 'Save preferences';
  String get preferencesSaved =>
      isArabic ? 'تم حفظ تفضيلات التطبيق محلياً' : 'App preferences saved locally';

  // Mood labels
  String moodLabel(String mood) {
    switch (mood.toUpperCase()) {
      case 'HAPPY':
        return isArabic ? 'سعيد' : 'HAPPY';
      case 'ANGRY':
        return isArabic ? 'غاضب' : 'ANGRY';
      case 'TIRED':
        return isArabic ? 'متعب' : 'TIRED';
      default:
        return isArabic ? 'افتراضي' : 'DEFAULT';
    }
  }
}
