import 'package:flutter/widgets.dart';

/// AppLocalizations provides localized strings for VERITAS.
/// Backed by ARB specifications for English (en) and Hindi (hi).
class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('hi'),
  ];

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  static final Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'appTitle': 'VERITAS',
      'settings': 'Settings',
      'personalization': 'PERSONALIZATION',
      'appearance': 'Appearance',
      'appearanceDesc': 'Theme colors, font scale & corner radius',
      'language': 'Language',
      'languageDesc': 'App language & localized greetings',
      'alerts': 'ALERTS',
      'notifications': 'Notifications',
      'notificationsDesc': 'Push alerts & job completions',
      'privacyAndSecurity': 'PRIVACY & SECURITY',
      'privacy': 'Privacy & Data',
      'privacyDesc': 'Export personal JSON, wipe cache & purge',
      'security': 'Security & Account',
      'securityDesc': 'Password management, credentials & sign out',
      'greeting': 'Hello',
      'readyToVerify': 'Ready to verify?',
      'lightModeTapToGoDark': 'Light mode / Tap to go dark',
      'darkModeTapToGoLight': 'Dark mode / Tap to go light',
      'discard': 'Discard',
      'review': 'Review',
      'apply': 'Apply',
      'cancel': 'Cancel',
      'preview': 'Preview',
      'reviewChangesTitle': 'Review Changes',
      'reviewChangesSubtitle': 'Review pending modifications before applying',
      'exportData': 'Export My Data',
      'clearCache': 'Clear Local Cache',
      'deleteAccount': 'Delete Account',
      'changePassword': 'Change Password',
      'signOut': 'Sign Out',
    },
    'hi': {
      'appTitle': 'वेरिटास',
      'settings': 'सेटिंग्स',
      'personalization': 'वैयक्तिकरण',
      'appearance': 'दिखावट',
      'appearanceDesc': 'थीम रंग, फ़ॉन्ट आकार और कोने की बनावट',
      'language': 'भाषा',
      'languageDesc': 'ऐप भाषा और स्थानीय अभिवादन',
      'alerts': 'अलर्ट और सूचनाएं',
      'notifications': 'सूचनाएं',
      'notificationsDesc': 'पुश अलर्ट और कार्य पूर्णता अलर्ट',
      'privacyAndSecurity': 'गोपनीयता और सुरक्षा',
      'privacy': 'गोपनीयता और डेटा',
      'privacyDesc': 'डेटा निर्यात, कैश हटाएं और खाता मिटाएं',
      'security': 'सुरक्षा और खाता',
      'securityDesc': 'पासवर्ड प्रबंधन, क्रेडेंशियल और साइन आउट',
      'greeting': 'नमस्ते',
      'readyToVerify': 'सत्यापन के लिए तैयार?',
      'lightModeTapToGoDark': 'लाइट मोड / डार्क मोड चालू करें',
      'darkModeTapToGoLight': 'डार्क मोड / लाइट मोड चालू करें',
      'discard': 'अस्वीकार करें',
      'review': 'समीक्षा करें',
      'apply': 'लागू करें',
      'cancel': 'रद्द करें',
      'preview': 'पूर्वावलोकन',
      'reviewChangesTitle': 'परिवर्तनों की समीक्षा करें',
      'reviewChangesSubtitle': 'लागू करने से पहले लंबित परिवर्तनों की समीक्षा करें',
      'exportData': 'मेरा डेटा निर्यात करें',
      'clearCache': 'स्थानीय कैश साफ़ करें',
      'deleteAccount': 'खाता हटाएं',
      'changePassword': 'पासवर्ड बदलें',
      'signOut': 'साइन आउट करें',
    },
  };

  String _get(String key) {
    final lang = locale.languageCode;
    return _localizedValues[lang]?[key] ??
        _localizedValues['en']?[key] ??
        key;
  }

  String get appTitle => _get('appTitle');
  String get settings => _get('settings');
  String get personalization => _get('personalization');
  String get appearance => _get('appearance');
  String get appearanceDesc => _get('appearanceDesc');
  String get language => _get('language');
  String get languageDesc => _get('languageDesc');
  String get alerts => _get('alerts');
  String get notifications => _get('notifications');
  String get notificationsDesc => _get('notificationsDesc');
  String get privacyAndSecurity => _get('privacyAndSecurity');
  String get privacy => _get('privacy');
  String get privacyDesc => _get('privacyDesc');
  String get security => _get('security');
  String get securityDesc => _get('securityDesc');
  String get greeting => _get('greeting');
  String get readyToVerify => _get('readyToVerify');
  String get lightModeTapToGoDark => _get('lightModeTapToGoDark');
  String get darkModeTapToGoLight => _get('darkModeTapToGoLight');
  String get discard => _get('discard');
  String get review => _get('review');
  String get apply => _get('apply');
  String get cancel => _get('cancel');
  String get preview => _get('preview');
  String get reviewChangesTitle => _get('reviewChangesTitle');
  String get reviewChangesSubtitle => _get('reviewChangesSubtitle');
  String get exportData => _get('exportData');
  String get clearCache => _get('clearCache');
  String get deleteAccount => _get('deleteAccount');
  String get changePassword => _get('changePassword');
  String get signOut => _get('signOut');
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['en', 'hi'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
