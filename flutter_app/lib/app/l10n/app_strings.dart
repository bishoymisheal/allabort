import 'package:flutter/material.dart';

/// Bilingual EN / AR (RTL) localization for ALLABORT FE1, FE2, and FE4.
class AppStrings {
  const AppStrings._(this.isArabic);

  final bool isArabic;

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AppStrings._(code == 'ar');
  }

  static AppStrings fromLocaleCode(String code) => AppStrings._(code == 'ar');

  // Brand & Navigation
  String get appName => isArabic ? 'اللابورت' : 'ALLABORT';
  String get appSubtitle => isArabic ? 'مساعد الروبوت الذكي' : 'AI Companion Robot';
  String get navCockpit => isArabic ? 'لوحة التحكم' : 'Cockpit';
  String get navDevices => isArabic ? 'الأجهزة' : 'Devices';
  String get navChat => isArabic ? 'المحادثة' : 'Chat';
  String get navCommands => isArabic ? 'الأوامر' : 'Commands';
  String get navEvents => isArabic ? 'الأحداث' : 'Events';

  // Cockpit / Dashboard Page (Page 02 — FE3)
  String get cockpitTitle => isArabic ? 'لوحة التحكم' : 'Robot cockpit';
  String cockpitSubtitle(String deviceName) => isArabic
      ? '$deviceName · التحكم المباشر في الروبوت'
      : '$deviceName · live hardware control';
  String get pingAction => isArabic ? 'فحص' : 'Ping';
  String get eyeExpressionTitle =>
      isArabic ? 'تعبيرات العين' : 'Eye expression';
  String get activeBadge => isArabic ? 'نشط' : 'ACTIVE';
  String get curiosityModeTitle => isArabic ? 'وضع الفضول' : 'Curiosity mode';
  String get quickSpeakTitle => isArabic ? 'تحدث سريعاً' : 'Quick speak';
  String get quickSpeakHint =>
      isArabic ? 'خلّي الروبوت يتكلم...' : 'Make robot say...';
  String get speakNow => isArabic ? 'تحدّث الآن' : 'Speak now';
  String get buzzerSoundboardTitle =>
      isArabic ? 'لوحة أصوات الـ Buzzer' : 'Buzzer soundboard';
  String get happyChime => isArabic ? 'نغمة سعيدة' : 'Happy chime';
  String get quickBeep => isArabic ? 'صفارة سريعة' : 'Quick beep';
  String get alertTone => isArabic ? 'تنبيه' : 'Alert';
  String get lowBoop => isArabic ? 'صوت منخفض' : 'Low boop';
  String get customToneTitle => isArabic ? 'نغمة مخصصة' : 'Custom tone';
  String get frequencyLabel => isArabic ? 'التردد' : 'Frequency';
  String get durationLabel => isArabic ? 'المدة' : 'Duration';
  String get playTone => isArabic ? 'تشغيل النغمة' : 'Play tone';
  String get hardwareSectionTitle => isArabic ? 'الهاردوير' : 'Hardware';
  String get speakerVolumeLabel =>
      isArabic ? 'مستوى السماعة' : 'Speaker volume';
  String get syncConfigAction => isArabic ? 'مزامنة الإعدادات' : 'Sync config';
  String get rebootAction => isArabic ? 'إعادة تشغيل' : 'Reboot';
  String get rebootConfirmTitle =>
      isArabic ? 'إعادة تشغيل الروبوت؟' : 'Reboot ESP32 robot?';
  String get rebootConfirmBody => isArabic
      ? 'سيؤدي هذا إلى إعادة تشغيل شريحة ESP32 مؤقتاً وانقطاع الاتصال لعدة ثوانٍ.'
      : 'This reboots the physical ESP32 microcontroller and briefly disconnects the robot.';
  String get offlineQueueBanner => isArabic
      ? 'الروبوت غير متصل حالياً — ستُحفظ الأوامر في الطابور (Pending) حتى يتصل.'
      : 'Device offline — commands will queue as Pending for ESP32 pickup.';
  String get cmdFeedbackSending => isArabic ? 'جارٍ الإرسال...' : 'Sending...';
  String get cmdFeedbackSent => isArabic ? 'تم الإرسال' : 'Command sent';
  String get cmdFeedbackPending =>
      isArabic ? 'في الطابور (Pending)' : 'Queued · Pending';
  String get cmdFeedbackAck =>
      isArabic ? 'تأكيد الروبوت · ACK ✓' : 'Command ACK ✓';
  String get cmdFeedbackFailed => isArabic ? 'فشل التنفيذ' : 'Command failed';
  List<String> get quickSpeakPhrases => isArabic
      ? const ['أهلاً يا بطل!', 'أنا جاهز', 'صباح الفل!']
      : const ['صباح الفل يا صاحبي!', 'أهلاً يا بطل!', 'أنا جاهز'];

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
  String get all => isArabic ? 'الكل' : 'All';
  String get online => isArabic ? 'متصل' : 'Online';
  String get offline => isArabic ? 'غير متصل' : 'Offline';
  String get wsLive => isArabic ? 'بث مباشر' : 'WS Live';
  String get wsReconnecting => isArabic ? 'إعادة الاتصال...' : 'Reconnecting';
  String get wsOffline => isArabic ? 'WS مغلق' : 'WS Offline';
  String get settings => isArabic ? 'الإعدادات' : 'Settings';
  String get devices => isArabic ? 'الأجهزة' : 'Devices';
  String get switchOrManageRobots =>
      isArabic ? 'إدارة جميع الأجهزة...' : 'Manage all robots...';

  // Devices Page (Page 01 — FE1)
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
  String get serverUrlHint => 'http://127.0.0.1:8000';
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

  // Register Robot Sheet (FE1)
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

  // Voice Chat Page (Page 03 — FE2)
  String get voiceChatTitle => isArabic ? 'المحادثة الصوتية' : 'Voice chat';
  String get voiceChatSubtitle => isArabic
      ? 'سجل المحادثات مع الذكاء الاصطناعي وتشغيل الصوت'
      : 'AI companion · conversation history';
  String get filterVoiceAi => isArabic ? 'صوت / ذكاء اصطناعي' : 'Voice / AI';
  String get filterRemoteTts => isArabic ? 'نطق مباشر' : 'Remote TTS';
  String get clearAction => isArabic ? 'مسح' : 'Clear';
  String get youLabel => isArabic ? 'أنت' : 'You';
  String get allabortSpeakerLabel => isArabic ? 'اللابورت' : 'Allabort';
  String get remoteTtsLabel => 'Remote TTS';
  String get askAiMode => isArabic ? 'اسأل AI' : 'Ask AI';
  String get speakOnlyMode => isArabic ? 'نطق فقط' : 'Speak only';
  String get ttsModeTitle => isArabic ? 'وضع النطق المباشر (TTS)' : 'TTS mode';
  String get ttsModeSubtitle => isArabic
      ? 'نطق النص مباشرة بصوت الروبوت بدون استدعاء الذكاء الاصطناعي.'
      : 'Speak text without generating an AI response.';
  String get messageHintAskAi =>
      isArabic ? 'اكتب رسالتك للروبوت...' : 'Message...';
  String get messageHintSpeakOnly =>
      isArabic ? 'اكتب النص لنطقه...' : 'Speak exact text...';
  String get sendAction => isArabic ? 'إرسال' : 'Send';
  String get speakAction => isArabic ? 'انطق' : 'Speak';
  String get loadOlderMessages =>
      isArabic ? 'تحميل رسائل أقدم' : 'Load older messages';
  String get noMessagesTitle =>
      isArabic ? 'لا توجد رسائل بعد' : 'No conversation history yet';
  String get noMessagesBody => isArabic
      ? 'أرسل سؤالاً للذكاء الاصطناعي أو جرّب وضع النطق المباشر لسماع صوت الروبوت.'
      : 'Send an AI message or test Remote TTS to start chatting with your robot.';
  String get clearChatTitle =>
      isArabic ? 'مسح سجل المحادثة؟' : 'Clear conversation history?';
  String get clearChatBody => isArabic
      ? 'سيتم حذف جميع الرسائل وملفات الصوت (WAV) المحفوظة لهذا الروبوت نهائياً.'
      : 'This deletes all saved messages and synthesized WAV audio files for this robot.';
  String clearedChatToast(int deleted, int files) => isArabic
      ? 'تم مسح $deleted رسالة و $files ملف صوتي'
      : 'Cleared $deleted messages and $files audio files';
  String pipelineStateTitle(String state) {
    switch (state.toLowerCase()) {
      case 'listening':
        return isArabic ? 'اللابورت يستمع...' : 'Allabort is listening...';
      case 'speaking':
        return isArabic ? 'اللابورت يتحدث...' : 'Allabort is speaking...';
      default:
        return isArabic ? 'اللابورت يفكر...' : 'Allabort is thinking...';
    }
  }

  // Commands Page (Page 04 — FE4)
  String get commandsTitle => isArabic ? 'الأوامر' : 'Commands';
  String get commandsSubtitle => isArabic
      ? 'طابور الأوامر وسجل الاستجابة من الروبوت'
      : 'Queue & command delivery history';
  String get commandTypeFilterLabel =>
      isArabic ? 'نوع الأمر' : 'Command type';
  String get sendTestCommand =>
      isArabic ? 'أمر تجريبي' : 'Test command';
  String get noCommandsTitle =>
      isArabic ? 'لا توجد أوامر مسجلة' : 'No commands in history';
  String get noCommandsBody => isArabic
      ? 'ستظهر هنا كل الأوامر المرسلة للروبوت مع حالة الاستلام (ACK) وزمن التنفيذ.'
      : 'Commands dispatched to the robot will appear here with live ACK status and payloads.';
  String get commandDetailsTitle =>
      isArabic ? 'تفاصيل الأمر' : 'Command details';
  String get createdLabel => isArabic ? 'وقت الإنشاء' : 'Created';
  String get executedLabel => isArabic ? 'وقت التنفيذ' : 'Executed';
  String get executionDeltaLabel =>
      isArabic ? 'زمن التنفيذ' : 'Execution delta';
  String get payloadLabel => 'Payload';
  String get responseLabel => 'Response';
  String get actionsLabel => isArabic ? 'الإجراءات' : 'Actions';
  String get resendRetry => isArabic ? 'إعادة إرسال' : 'Retry';
  String get debugOverrideLabel => isArabic
      ? 'تشخيص (Debug): تغيير الحالة يدوياً'
      : 'Debug: mark failed / ack';
  String get debugMarkAck => isArabic ? 'Debug: تعيين ACK' : 'Debug: mark ACK';
  String get debugMarkFailed =>
      isArabic ? 'Debug: تعيين Failed' : 'Debug: mark Failed';
  String get debugOverrideWarning => isArabic
      ? 'هذا التعديل لأغراض التشخيص فقط ولا يعني استجابة حقيقية من الهاردوير.'
      : 'Manual debug override for diagnostics only — not a physical hardware ACK.';
  String get confirmRebootRetryTitle =>
      isArabic ? 'إعادة إرسال أمر Reboot؟' : 'Resend hardware reboot?';
  String get confirmRebootRetryBody => isArabic
      ? 'سيؤدي هذا إلى إعادة تشغيل شريحة ESP32 إذا كانت متصلة.'
      : 'This dispatches a physical reboot command to the ESP32 if online.';
  String get deleteCommandTitle =>
      isArabic ? 'حذف هذا الأمر؟' : 'Delete command?';
  String get deleteCommandBody => isArabic
      ? 'سيتم إلغاء/حذف سجل هذا الأمر من طابور السيرفر.'
      : 'This removes the command record from the device queue.';
  String get commandRetriedToast =>
      isArabic ? 'تم إرسال أمر جديد بنفس البيانات' : 'Dispatched fresh retry command';

  String commandStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return isArabic ? 'بانتظار الإرسال (PENDING)' : 'PENDING';
      case 'sent':
        return isArabic ? 'أُرسل (SENT)' : 'SENT';
      case 'ack':
        return isArabic ? 'مؤكّد (ACK)' : 'ACK';
      case 'failed':
        return isArabic ? 'فشل (FAILED)' : 'FAILED';
      default:
        return status.toUpperCase();
    }
  }

  // Events Page (Page 05 — FE4)
  String get eventsTitle => isArabic ? 'الأحداث' : 'Events';
  String get eventsSubtitle => isArabic
      ? 'البث الحي للتشخيص وسجل أحداث الروبوت'
      : 'Live telemetry & diagnostics';
  String get liveTailTitle => isArabic ? 'البث المباشر (Live tail)' : 'Live tail';
  String get liveTailSubtitle =>
      isArabic ? 'متابعة أحداث الروبوت لحظياً' : 'Streaming robot events';
  String get noEventsTitle =>
      isArabic ? 'لا توجد أحداث مسجلة' : 'No telemetry events';
  String get noEventsBody => isArabic
      ? 'ستظهر هنا أحداث اتصال الروبوت والمايكروفون ومراحل الذكاء الاصطناعي والأخطاء.'
      : 'Robot connection lifecycle, mic triggers, AI stages, and errors appear here.';
  String get logEventAction => isArabic ? 'تسجيل حدث' : 'Log event';
  String get purgeLogsAction => isArabic ? 'تنظيف السجل' : 'Purge logs';
  String get logCustomEventTitle =>
      isArabic ? 'تسجيل حدث تشخيصي (QA)' : 'Log diagnostic event';
  String get eventTypeLabel => isArabic ? 'نوع الحدث' : 'Event type';
  String get eventMessageLabel => isArabic ? 'رسالة الحدث' : 'Message';
  String get eventMessageHint =>
      isArabic ? 'مثال: اختبار زر المايكروفون' : 'e.g. Manual QA diagnostic ping';
  String get eventMetadataLabel =>
      isArabic ? 'بيانات إضافية JSON (اختياري)' : 'Metadata JSON (optional)';
  String get invalidJsonError =>
      isArabic ? 'صيغة JSON غير صحيحة' : 'Enter a valid JSON object (e.g. {"test": true})';
  String get debugBadge => 'DEBUG';
  String get purgeEventLogsTitle =>
      isArabic ? 'تنظيف سجل الأحداث' : 'Purge event logs';
  String get purgeChooseScope =>
      isArabic ? 'اختر نطاق الحذف المطلوب' : 'Choose the data to remove';
  String get purgeAllTitle => isArabic ? 'مسح كل الأحداث' : 'Clear all events';
  String get purgeAllSubtitle => isArabic
      ? 'يحذف كامل سجل الأحداث لهذا الروبوت.'
      : 'Removes history for this device.';
  String get purgeByTypeTitle =>
      isArabic ? 'حسب نوع الحدث المحدد' : 'Selected event type';
  String get purgeOlderThanTitle => isArabic ? 'أقدم من تاريخ/وقت' : 'Older than';
  String get purgeSelectDateTime =>
      isArabic ? 'اختر التاريخ والوقت' : 'Pick cutoff date & time';
  String get reviewAndConfirm =>
      isArabic ? 'مراجعة وتأكيد الحذف' : 'Review & confirm';
  String get confirmPurgeTitle =>
      isArabic ? 'تأكيد حذف الأحداث؟' : 'Confirm event purge?';
  String purgedEventsToast(int count) =>
      isArabic ? 'تم حذف $count حدث من السجل' : 'Purged $count event records';

  // Settings Page (Page 06 — FE1)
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
