// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appName => 'Screw Out';

  @override
  String get pause => 'रोकें';

  @override
  String get back => 'वापस';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get tray => 'ट्रे';

  @override
  String get trayFull => 'ट्रे भरी';

  @override
  String get undo => 'वापस लें';

  @override
  String hintCount(String count) {
    return 'हिंट · $count';
  }

  @override
  String get hintUnlimited => '∞';

  @override
  String get paused => 'खेल रुका है';

  @override
  String pausedMeta(String code, int moves) {
    return '$code · चाल $moves';
  }

  @override
  String get resume => 'जारी रखें';

  @override
  String get sound => 'आवाज़';

  @override
  String get haptics => 'वाइब्रेशन';

  @override
  String get reducedMotion => 'कम एनिमेशन';

  @override
  String get restart => 'फिर से';

  @override
  String get exitToSheets => 'शीट सूची पर';

  @override
  String get restartConfirmTitle => 'यह शीट फिर से शुरू करें?';

  @override
  String restartConfirmBody(int moves) {
    return 'आपकी $moves चालों की प्रगति मिट जाएगी।';
  }

  @override
  String get cancel => 'रद्द करें';

  @override
  String get stuckTitle => 'कोई खाली स्लॉट नहीं बचा।';

  @override
  String stuckReasonHolding(String plate, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count स्क्रू',
      one: 'एक स्क्रू',
    );
    return '$plate अभी भी बोर्ड पर $_temp0 थामे हुए है। चाल वापस लेने से एक स्लॉट खाली होगा।';
  }

  @override
  String get stuckReasonGeneric =>
      'सारे स्लॉट भरे हैं और कोई प्लेट गिर नहीं सकती। चाल वापस लेने से एक स्लॉट खाली होगा।';

  @override
  String get undoLastMove => 'आखिरी चाल वापस लें';

  @override
  String rescueSlotCoins(int coins) {
    return '+1 स्लॉट · $coins ¢';
  }

  @override
  String get rescueSlotAd => '+1 स्लॉट · वीडियो';

  @override
  String get rescueSlotPro => '+1 स्लॉट · PRO';

  @override
  String get outOfHintsTitle => 'एक और हिंट चाहिए?';

  @override
  String get hintsLeftZero => 'हिंट · 0 बचे';

  @override
  String get outOfHintsBody =>
      'हिंट अगले काम के स्क्रू पर घेरा बनाता है। यह शीट को कभी खुद हल नहीं करता।';

  @override
  String get watchVideo => 'एक छोटा वीडियो देखें';

  @override
  String get watchVideoMeta => 'वैकल्पिक · ~30 सेकंड · +1 हिंट';

  @override
  String useCoins(int coins) {
    return '$coins सिक्के खर्च करें';
  }

  @override
  String useCoinsMeta(int balance) {
    return 'बैलेंस $balance ¢';
  }

  @override
  String get keepThinking => 'थोड़ा और सोचें';

  @override
  String get notEnoughCoins => 'अभी पर्याप्त सिक्के नहीं हैं।';

  @override
  String get adUnavailable => 'अभी कोई वीडियो उपलब्ध नहीं है।';

  @override
  String cleared(String code) {
    return '$code · पूरी';
  }

  @override
  String get disassembled => 'खुल गया।';

  @override
  String get approved => 'स्वीकृत';

  @override
  String get statMoves => 'चालें';

  @override
  String get statTime => 'समय';

  @override
  String get statMastery => 'महारत';

  @override
  String nextSheet(String code) {
    return 'अगली शीट · $code';
  }

  @override
  String get replay => 'दोबारा';

  @override
  String get sheets => 'शीट';

  @override
  String get backHome => 'होम पर जाएं';

  @override
  String chapterComplete(String chapter) {
    return 'अध्याय $chapter · पूरा';
  }

  @override
  String get themeUnlocked => 'थीम अनलॉक';

  @override
  String nextChapter(String chapter) {
    return 'आगे · अध्याय $chapter';
  }

  @override
  String startChapter(String chapter) {
    return 'अध्याय $chapter शुरू करें';
  }

  @override
  String equipTheme(String name) {
    return '$name लगाएं';
  }

  @override
  String get tutorialStep1 => 'कदम 1 · स्क्रू पर टैप करें';

  @override
  String get tutorialLands => '↓ यह ट्रे में जाता है';

  @override
  String get skipTutorial => 'ट्यूटोरियल छोड़ें';

  @override
  String get splashTagline => 'परतों की पहेली';

  @override
  String get splashFooter => 'REV 1.0 · शीट 001';

  @override
  String homeFigure(int plates, int screws) {
    String _temp0 = intl.Intl.pluralLogic(
      plates,
      locale: localeName,
      other: '$plates प्लेटें',
      one: '1 प्लेट',
    );
    String _temp1 = intl.Intl.pluralLogic(
      screws,
      locale: localeName,
      other: 'स्क्रू',
      one: 'स्क्रू',
    );
    return 'चित्र 1\nखुला दृश्य\n$_temp0 · $screws\n$_temp1';
  }

  @override
  String chapterOf(String chapter, String total) {
    return 'अध्याय $chapter/$total';
  }

  @override
  String fastenerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'स्क्रू',
      one: 'स्क्रू',
    );
    return '×$count $_temp0';
  }

  @override
  String get nextSheetLabel => 'अगली शीट';

  @override
  String chapterLabel(String chapter) {
    return 'अध्याय $chapter';
  }

  @override
  String get campaign => 'कैंपेन';

  @override
  String campaignProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String continueSheet(String code) {
    return 'जारी रखें · $code';
  }

  @override
  String get daily => 'रोज़ाना';

  @override
  String get themes => 'थीम';

  @override
  String get allCleared => 'सारी शीट पूरी';

  @override
  String sheetsCount(int done, int total) {
    return '$done / $total शीट';
  }

  @override
  String get chaptersTitle => 'अध्याय';

  @override
  String chapterProgress(int done, int total) {
    return '$done/$total';
  }

  @override
  String get lockedChapter => 'लॉक';

  @override
  String get downloadChapter => 'डाउनलोड';

  @override
  String get downloading => 'डाउनलोड…';

  @override
  String get comingSoon => 'नई शीट जल्द';

  @override
  String newMechanic(String mechanic) {
    return 'नया: $mechanic';
  }

  @override
  String sheetMeta(int plates, int layers, int tray) {
    String _temp0 = intl.Intl.pluralLogic(
      plates,
      locale: localeName,
      other: '$plates प्लेटें',
      one: '1 प्लेट',
    );
    String _temp1 = intl.Intl.pluralLogic(
      layers,
      locale: localeName,
      other: '$layers परतें',
      one: '1 परत',
    );
    return '$_temp0 · $_temp1 · ट्रे $tray';
  }

  @override
  String get theCampaign => 'कैंपेन';

  @override
  String get campaignFooter =>
      'पिछला अध्याय पूरा करने पर अगला खुलता है। महारत के निशान वैकल्पिक हैं। हिंट कभी प्रगति नहीं रोकते।';

  @override
  String get chapterBonus => 'अध्याय बोनस';

  @override
  String get dailySheet => 'रोज़ की शीट';

  @override
  String get dailyInviteBody => 'हर दिन एक शीट, सबके लिए वही।';

  @override
  String dailyStreakDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days दिन की स्ट्रीक',
      one: '1 दिन की स्ट्रीक',
    );
    return '$_temp0';
  }

  @override
  String get dailyTitle => 'नाम';

  @override
  String get dailyPlates => 'प्लेटें';

  @override
  String get dailyReward => 'इनाम';

  @override
  String dailyBody(int streak) {
    String _temp0 = intl.Intl.pluralLogic(
      streak,
      locale: localeName,
      other: '$streak दिन की स्ट्रीक।',
      one: '1 दिन की स्ट्रीक।',
      zero: 'स्ट्रीक शुरू करें।',
    );
    return 'आज सबके लिए एक ही शीट। कोई टाइमर नहीं। $_temp0 एक दिन छूटने से कुछ नहीं जाता।';
  }

  @override
  String get startDaily => 'आज की शीट शुरू करें';

  @override
  String get dailyCompleted => 'आज का काम पूरा · कल फिर मिलेंगे';

  @override
  String get replayDaily => 'आज की शीट दोबारा खेलें';

  @override
  String get themesTitle => 'थीम';

  @override
  String get themesCaption => 'सिर्फ़ लुक · नियम कभी नहीं बदलते';

  @override
  String get equipped => 'लगी है';

  @override
  String get owned => 'आपकी';

  @override
  String priceCoins(int coins) {
    return '$coins ¢';
  }

  @override
  String get proIncluded => 'PRO';

  @override
  String get previewOnly => 'प्रीव्यू';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get feedbackSection => 'आवाज़ और वाइब्रेशन';

  @override
  String get soundEffects => 'साउंड इफ़ेक्ट';

  @override
  String get music => 'संगीत';

  @override
  String get hapticsRow => 'वाइब्रेशन';

  @override
  String get reducedMotionRow => 'कम एनिमेशन';

  @override
  String get reducedMotionCaption => 'उड़ने की जगह धीरे से ओझल';

  @override
  String get generalSection => 'सामान्य';

  @override
  String get highRefreshRate => 'हाई रिफ़्रेश रेट';

  @override
  String highRefreshRateOn(int hz) {
    return 'ज़्यादा स्मूद · $hz Hz तक · बैटरी ज़्यादा खर्च';
  }

  @override
  String get highRefreshRateOff => 'ज़्यादा स्मूद · बैटरी ज़्यादा खर्च';

  @override
  String get highRefreshRateUnsupported => 'यह स्क्रीन एक ही रेट पर चलती है';

  @override
  String get highRefreshRateBattery => 'अभी बैटरी सेवर की वजह से सीमित';

  @override
  String get highRefreshRateHeat => 'फ़ोन गर्म होने तक सीमित';

  @override
  String highRefreshRateNow(int hz) {
    return 'अभी $hz Hz';
  }

  @override
  String get language => 'भाषा';

  @override
  String get notifications => 'रोज़ का रिमाइंडर';

  @override
  String get notificationsCaption => 'नई शीट आने पर एक रिमाइंडर';

  @override
  String get accountSection => 'अकाउंट';

  @override
  String get signInGoogle => 'Google से साइन इन करें';

  @override
  String get signInApple => 'Apple से साइन इन करें';

  @override
  String signedInAs(String name) {
    return 'साइन इन · $name';
  }

  @override
  String get guestCaption =>
      'गेस्ट के तौर पर खेल रहे हैं · प्रगति सेव करने के लिए साइन इन करें';

  @override
  String get signOut => 'साइन आउट';

  @override
  String get deleteAccount => 'अकाउंट हटाएं';

  @override
  String get purchasesSection => 'खरीदारी';

  @override
  String get removeAds => 'विज्ञापन हटाएं';

  @override
  String get restore => 'रीस्टोर';

  @override
  String get proTitle => 'Screw Out Pro';

  @override
  String proPerks(int coins) {
    return 'विज्ञापन नहीं · अनलिमिटेड हिंट · सारी थीम · मुफ़्त रेस्क्यू · हर महीने $coins ¢';
  }

  @override
  String get proMonthly => 'मासिक';

  @override
  String get proYearly => 'सालाना';

  @override
  String proTrialDays(int days) {
    return '$days दिन मुफ़्त';
  }

  @override
  String proThenPrice(String price) {
    return 'फिर $price';
  }

  @override
  String get proTrialTerms =>
      'मुफ़्त ट्रायल के बाद यह अपने आप रिन्यू होता है, जब तक आप रद्द न करें। मासिक सिक्के आपके पहले भुगतान से शुरू होते हैं।';

  @override
  String get proActive => 'PRO · चालू';

  @override
  String get adsRemoved => 'विज्ञापन हटाए गए';

  @override
  String get coinPacks => 'सिक्कों के पैक';

  @override
  String get aboutSection => 'जानकारी';

  @override
  String get privacyPolicy => 'प्राइवेसी पॉलिसी';

  @override
  String get termsOfUse => 'इस्तेमाल की शर्तें';

  @override
  String get refundPolicy => 'रिफ़ंड पॉलिसी';

  @override
  String get privacyChoices => 'प्राइवेसी विकल्प';

  @override
  String get licenses => 'लाइसेंस और क्रेडिट';

  @override
  String versionFooter(String version, String build) {
    return 'SCREW OUT · REV $version ($build)';
  }

  @override
  String get notificationPrimerTitle => 'रोज़ की शीट के लिए रिमाइंडर?';

  @override
  String get notificationPrimerBody =>
      'जब आपने न खेला हो, तब एक शांत-सा रिमाइंडर। दिन में एक से ज़्यादा कभी नहीं।';

  @override
  String get allow => 'अनुमति दें';

  @override
  String get notNow => 'अभी नहीं';

  @override
  String get somethingWentWrong => 'कुछ गड़बड़ हो गई।';

  @override
  String get purchaseThanks => 'धन्यवाद! खरीदारी लागू हो गई।';

  @override
  String get purchasePending => 'खरीदारी बाकी है। पुष्टि होते ही लागू होगी।';

  @override
  String get purchaseFailed => 'खरीदारी पूरी नहीं हुई।';

  @override
  String get restored => 'खरीदारी रीस्टोर हो गई।';

  @override
  String finishChapterFirst(String chapter) {
    return 'पहले अध्याय $chapter पूरा करें।';
  }

  @override
  String get moreSheetsTitle => 'और शीट';

  @override
  String get moreSheetsCaption => 'नए ड्रॉइंग सेट यहां आते हैं';

  @override
  String get equip => 'लगाएं';

  @override
  String buyFor(int coins) {
    return 'खरीदें · $coins ¢';
  }

  @override
  String get close => 'बंद करें';

  @override
  String coinPackAmount(int coins) {
    return '+$coins ¢';
  }

  @override
  String get licensesTitle => 'लाइसेंस';

  @override
  String get licensesCaption => 'ओपन-सोर्स सूचनाएं';

  @override
  String playLevel(String code) {
    return '$code खेलें';
  }

  @override
  String lockedLevel(int number) {
    return 'शीट $number, लॉक';
  }

  @override
  String platesScrews(int plates, int screws) {
    return '$plates · $screws';
  }

  @override
  String get leaderboardTitle => 'लीडरबोर्ड';

  @override
  String get leaderboardCaption => 'साइन-इन खिलाड़ी · लाइव';

  @override
  String get boardSheets => 'शीट';

  @override
  String get boardDaily => 'डेली';

  @override
  String get boardStreak => 'स्ट्रीक';

  @override
  String get boardWeekly => 'हफ़्ता';

  @override
  String get boardWeeklyHint => 'इस हफ़्ते पूरी की गई शीट · सोमवार को रीसेट';

  @override
  String get boardSheetsHint => 'सबसे ज़्यादा पूरी शीट';

  @override
  String get boardDailyHint => 'आज की शीट · सबसे कम चालें, फिर सबसे तेज़';

  @override
  String get boardStreakHint => 'डेली शीट पर लगातार दिन';

  @override
  String boardMastered(int count) {
    return '$count ◆';
  }

  @override
  String boardMovesDetail(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'चालें',
      one: 'चाल',
    );
    return '$_temp0 · $time';
  }

  @override
  String boardDaysDetail(int count, int best) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'दिन',
      one: 'दिन',
    );
    return '$_temp0 · बेस्ट $best';
  }

  @override
  String get boardYou => 'आप';

  @override
  String get boardYourRank => 'आपकी रैंक';

  @override
  String get boardNotRanked => 'अभी रैंक नहीं';

  @override
  String boardOfPlayers(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString में से';
  }

  @override
  String get boardGuest =>
      'बोर्ड पर अपना नाम लाने के लिए साइन इन करें। आपकी प्रगति साथ रहेगी।';

  @override
  String get boardEmpty => 'अभी यहां कोई नहीं। पहले आप बनें।';

  @override
  String get boardOffline => 'अभी लीडरबोर्ड तक नहीं पहुंच पा रहे।';

  @override
  String get leagueTitle => 'लीग';

  @override
  String get leagueCaption => 'साप्ताहिक लीग';

  @override
  String get leagueTierSketch => 'स्केच';

  @override
  String get leagueTierDraft => 'ड्राफ़्ट';

  @override
  String get leagueTierBlueprint => 'ब्लूप्रिंट';

  @override
  String get leagueTierPrototype => 'प्रोटोटाइप';

  @override
  String get leagueTierMasterPlan => 'मास्टर प्लान';

  @override
  String leagueLeftDays(int days, int hours) {
    return '$days दिन $hours घंटे बाकी';
  }

  @override
  String leagueLeftHours(int hours, int minutes) {
    return '$hours घंटे $minutes मिनट बाकी';
  }

  @override
  String get leagueStripJoin => 'जुड़ने के लिए एक शीट पूरी करें';

  @override
  String get leagueStripSignIn => 'जुड़ने के लिए साइन इन करें';

  @override
  String get leagueStripResult => 'आपका नतीजा आ गया';

  @override
  String get leagueStripSettling => 'पिछला हफ़्ता जांचा जा रहा है';

  @override
  String get leagueZoneUp => 'ऊपर जाएंगे';

  @override
  String get leagueZoneDown => 'नीचे जाएंगे';

  @override
  String get leagueHowTo =>
      'ऊपर चढ़ने के लिए नई शीट पूरी करें। हफ़्ता खत्म होने पर ग्रुप के सबसे आगे वाले एक स्तर ऊपर जाते हैं और सिक्के जीतते हैं।';

  @override
  String get leagueNotJoined =>
      'ग्रुप में शामिल होने के लिए इस हफ़्ते एक नई शीट पूरी करें।';

  @override
  String get leaguePlay => 'शीट खेलें';

  @override
  String get leagueSolo =>
      'अभी यहां सिर्फ़ आप हैं। बाकी लोग खेलते ही जुड़ेंगे। कोई नहीं आया तो आपका स्तर वही रहेगा और कोई इनाम नहीं मिलेगा।';

  @override
  String get leagueSettling =>
      'पिछले हफ़्ते की जांच चल रही है। कुछ मिनट बाद देखें।';

  @override
  String get leagueGuest =>
      'साप्ताहिक ग्रुप में शामिल होने के लिए साइन इन करें। आपकी प्रगति साथ रहेगी।';

  @override
  String get leagueResultCaption => 'लीग का नतीजा';

  @override
  String leagueResultUp(String tier) {
    return 'ऊपर पहुंचे: $tier';
  }

  @override
  String leagueResultStay(String tier) {
    return 'अब भी: $tier';
  }

  @override
  String leagueResultDown(String tier) {
    return 'नीचे आए: $tier';
  }

  @override
  String leagueResultLine(int rank, int size, int sheets) {
    String _temp0 = intl.Intl.pluralLogic(
      sheets,
      locale: localeName,
      other: '$sheets शीट',
    );
    return '$size में से स्थान $rank · $_temp0';
  }

  @override
  String get leagueResultSolo =>
      'आपके ग्रुप में कोई और नहीं आया, इसलिए आपका स्तर वही रहेगा।';

  @override
  String get leagueCollect => 'लें';

  @override
  String get leagueContinue => 'आगे बढ़ें';

  @override
  String get leagueCollectFailed =>
      'अभी नहीं मिल सका। कनेक्शन जांचकर फिर कोशिश करें।';

  @override
  String leagueCollected(int coins) {
    return '+$coins सिक्के';
  }

  @override
  String get tryAgainCaps => 'फिर कोशिश';

  @override
  String get todaysBoard => 'आज का बोर्ड';

  @override
  String get signedOutToast =>
      'साइन आउट हो गए · इस डिवाइस का डेटा मिटा दिया गया। प्रगति वापस पाने के लिए फिर से साइन इन करें।';

  @override
  String get welcomeBack => 'फिर से स्वागत है';

  @override
  String welcomeBackName(String name) {
    return 'फिर से स्वागत है, $name';
  }

  @override
  String syncRestored(String who, int sheets, int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      sheets,
      locale: localeName,
      other: '$sheets शीट',
      one: '1 शीट',
    );
    return '$who · $_temp0 और $coins सिक्के वापस आ गए';
  }

  @override
  String syncRestoredEmpty(String who) {
    return '$who · आप साइन इन हैं और प्रगति का बैकअप है';
  }

  @override
  String syncCombined(String who, int sheets, int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      sheets,
      locale: localeName,
      other: '$sheets शीट',
      one: '1 शीट',
    );
    return '$who · इस डिवाइस की प्रगति आपके अकाउंट में जुड़ गई: $_temp0, $coins सिक्के';
  }

  @override
  String syncSavedNew(String name) {
    return '$name के रूप में साइन इन · अब आपकी प्रगति अकाउंट में सेव होती है';
  }

  @override
  String get syncSavedNewPlain =>
      'साइन इन हो गए · अब आपकी प्रगति अकाउंट में सेव होती है';

  @override
  String syncFromOtherDevice(int sheets) {
    String _temp0 = intl.Intl.pluralLogic(
      sheets,
      locale: localeName,
      other: '$sheets नई शीट',
      one: '1 नई शीट',
      zero: 'प्रगति अपडेट हुई',
    );
    return 'दूसरे डिवाइस से सिंक हुआ · $_temp0';
  }

  @override
  String get syncRestoreFailed =>
      'आपकी सेव प्रगति अभी लोड नहीं हो पाई · कनेक्शन लौटते ही यह अपने आप सिंक हो जाएगी';

  @override
  String get signedInOffline =>
      'साइन इन हो गए · ऑनलाइन होते ही प्रगति सिंक हो जाएगी';

  @override
  String get proActivated =>
      'Pro चालू है · कोई विज्ञापन नहीं, सारी थीम और अनलिमिटेड हिंट';

  @override
  String get accountDeletedToast =>
      'आपका अकाउंट और उसका सारा डेटा हटा दिया गया।';

  @override
  String accountDeletedProToast(String store) {
    return 'अकाउंट हटा दिया गया। जब तक आप $store में रद्द नहीं करते, Pro का बिल बनता रहेगा।';
  }

  @override
  String streakBonusLine(int days, int coins) {
    return '$days दिन की स्ट्रीक · +$coins बोनस';
  }

  @override
  String get workshopRecord => 'वर्कशॉप रिकॉर्ड';

  @override
  String workshopRecordButton(int earned, int total) {
    return 'वर्कशॉप रिकॉर्ड · $earned/$total';
  }

  @override
  String get recordCaption => 'उपलब्धियां';

  @override
  String recordEarned(int earned, int total) {
    return '$total में से $earned हासिल';
  }

  @override
  String get badgeEarnedLabel => 'हासिल';

  @override
  String badgeEarnedToast(String name) {
    return 'बैज मिला · $name';
  }

  @override
  String get badgeFirstTurn => 'पहला पेंच';

  @override
  String get badgeApprentice => 'शागिर्द';

  @override
  String get badgeJourneyman => 'कारीगर';

  @override
  String get badgeCraftsman => 'उस्ताद';

  @override
  String get badgeChiefEngineer => 'चीफ़ इंजीनियर';

  @override
  String get badgeMasterOfTheShop => 'वर्कशॉप के उस्ताद';

  @override
  String get badgeCleanWork => 'साफ़ काम';

  @override
  String get badgePerfectionist => 'परफ़ेक्शनिस्ट';

  @override
  String get badgeRegular => 'नियमित खिलाड़ी';

  @override
  String get badgeOnARoll => 'लय में';

  @override
  String get badgeFullWeek => 'पूरा हफ़्ता';

  @override
  String get badgeFortnight => 'दो हफ़्ते';

  @override
  String get badgeFirstDetail => 'अपनी पहली शीट पूरी करें';

  @override
  String badgeClearDetail(int n) {
    return '$n शीट पूरी करें';
  }

  @override
  String badgeChapterDetail(int n) {
    return 'अध्याय $n पूरा करें';
  }

  @override
  String badgeMasterDetail(int n) {
    return '$n शीट पर ◆ पाएं';
  }

  @override
  String badgeDailyDetail(int n) {
    return '$n डेली शीट खेलें';
  }

  @override
  String badgeStreakDetail(int n) {
    return '$n दिन की स्ट्रीक बनाएं';
  }

  @override
  String get share => 'शेयर';

  @override
  String get shareResult => 'नतीजा शेयर करें';

  @override
  String shareDailyTitle(String code) {
    return 'Screw Out · $code';
  }

  @override
  String shareDailyMoves(int moves, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      moves,
      locale: localeName,
      other: '$moves चालें',
      one: '1 चाल',
    );
    return '$_temp0 · $time';
  }

  @override
  String shareDailyStreak(int days) {
    return '$days दिन की स्ट्रीक';
  }

  @override
  String get signOutSheetTitle => 'साइन आउट करें?';

  @override
  String get signOutSheetBody =>
      'साइन आउट करने से इस डिवाइस से आपकी प्रगति मिट जाती है। जिसका बैकअप हो चुका है, वह दोबारा साइन इन करने पर लौट आएगा, लेकिन जो अभी सिंक नहीं हुआ (जैसे ऑफ़लाइन खेली गई शीट) वह खो जाएगा।';

  @override
  String get staySignedIn => 'साइन इन रहें';

  @override
  String get signOutConfirm => 'साइन आउट';

  @override
  String get rateApp => 'Screw Out को रेट करें';

  @override
  String get sendFeedback => 'फ़ीडबैक भेजें';

  @override
  String get replayTutorial => 'ट्यूटोरियल दोबारा देखें';

  @override
  String feedbackNoEmailApp(String email) {
    return 'कोई ईमेल ऐप नहीं मिला। हमें $email पर लिखें';
  }

  @override
  String get updateChip => 'अपडेट';

  @override
  String get updateReadyRestart =>
      'अपडेट डाउनलोड हो गया। इंस्टॉल करने के लिए रीस्टार्ट करें।';

  @override
  String get updateAvailableTitle => 'नया वर्शन तैयार है';

  @override
  String get updateOfferBody =>
      'Google Play पर नया वर्शन है। अभी अपडेट करें: Google Play इसे डाउनलोड और इंस्टॉल करके गेम फिर से खोल देगा। आपकी प्रगति बनी रहेगी।';

  @override
  String updateNoticeBody(String version) {
    return 'वर्शन $version App Store पर है, ताज़ा सुधारों के साथ। आपकी प्रगति बनी रहेगी।';
  }

  @override
  String get updateRequiredTitle => 'अपडेट ज़रूरी है';

  @override
  String get updateRequiredBody =>
      'यह वर्शन अब समर्थित नहीं है। खेलते रहने के लिए App Store से अपडेट करें। आपकी प्रगति बनी रहेगी।';

  @override
  String get updateRequiredBodyPlay =>
      'यह वर्शन अब समर्थित नहीं है। खेलते रहने के लिए Google Play से अपडेट करें। आपकी प्रगति बनी रहेगी।';

  @override
  String get updateNow => 'अभी अपडेट करें';

  @override
  String get updateLater => 'बाद में';

  @override
  String get updateOpenStoreFailed =>
      'स्टोर नहीं खुल सका। उसे खुद खोलें और वहीं से गेम अपडेट करें।';

  @override
  String get deleteSheetTitle => 'अपना अकाउंट हटाएं?';

  @override
  String get deleteSheetBody =>
      'इससे आपका अकाउंट और उसमें सेव हर चीज़ हमेशा के लिए हट जाएगी: हर शीट की प्रगति, सिक्के, थीम, डेली स्ट्रीक और लीडरबोर्ड की जगहें। इसे वापस नहीं लिया जा सकता।';

  @override
  String deleteSheetPro(String store) {
    return 'आपके पास Screw Out Pro है। अकाउंट हटाने से यह रद्द नहीं होता: $store में सब्सक्रिप्शन रद्द करें, वरना बिल बनता रहेगा।';
  }

  @override
  String get manageSubscription => 'सब्सक्रिप्शन मैनेज करें';

  @override
  String get deleteForever => 'मेरा अकाउंट हटाएं';

  @override
  String get deleting => 'हटाया जा रहा है…';

  @override
  String get keepAccount => 'मेरा अकाउंट रखें';

  @override
  String get deleteOffline =>
      'आप ऑफ़लाइन हैं। अकाउंट हटाने के लिए इंटरनेट से जुड़ें।';

  @override
  String get deleteFailed => 'अकाउंट नहीं हट पाया। कृपया फिर कोशिश करें।';

  @override
  String get restoreNothing => 'इस अकाउंट पर रीस्टोर करने को कुछ नहीं है।';

  @override
  String hintBoughtToast(int coins) {
    return '−$coins ¢ · +1 हिंट';
  }

  @override
  String get hintEarnedToast => '+1 हिंट · देखने के लिए धन्यवाद';

  @override
  String get rescueToast => 'इस शीट के लिए +1 ट्रे स्लॉट';

  @override
  String rescuePaidToast(int coins) {
    return '−$coins ¢ · +1 ट्रे स्लॉट';
  }

  @override
  String get adNotCompleted =>
      'वीडियो पूरा नहीं हुआ, इसलिए इस बार कोई इनाम नहीं।';

  @override
  String themeEquippedToast(String name) {
    return '$name लगा दी गई';
  }

  @override
  String chapterDownloadedToast(String chapter) {
    return 'अध्याय $chapter तैयार है';
  }

  @override
  String get signInFailed => 'साइन इन पूरा नहीं हुआ।';

  @override
  String get themePurchased => 'थीम अनलॉक हो गई।';

  @override
  String themeBuyStore(String price) {
    return 'या खरीदें · $price';
  }

  @override
  String get themesBundleTitle => 'सारी थीम';

  @override
  String get themesBundleBody =>
      'हर पेड थीम, हमेशा के लिए आपकी। Pro में भी ये शामिल हैं।';

  @override
  String themesBundleBuy(String price) {
    return 'खरीदें · $price';
  }

  @override
  String get dailyWeekDone => 'पूरा';

  @override
  String masteredCount(int count) {
    return '$count में महारत';
  }

  @override
  String get reminderTitle => 'आज की शीट तैयार है';

  @override
  String get reminderBody => 'एक नई ड्रॉइंग, सबके लिए एक जैसी। कोई टाइमर नहीं।';

  @override
  String get comebackReminderTitle => 'आपकी अगली शीट बेंच पर इंतज़ार कर रही है';

  @override
  String get comebackReminderBody =>
      'कुछ सुकून भरे मिनट, कुछ स्क्रू। वहीं से शुरू करें जहां छोड़ा था।';

  @override
  String get signInEmail => 'ईमेल से जारी रखें';

  @override
  String get emailSignInTitle => 'साइन इन';

  @override
  String get emailCreateTitle => 'अकाउंट बनाएं';

  @override
  String get emailTabSignIn => 'साइन इन';

  @override
  String get emailTabCreate => 'अकाउंट बनाएं';

  @override
  String get emailSheetBody => 'इस डिवाइस की आपकी प्रगति साथ चलेगी।';

  @override
  String get emailLabel => 'ईमेल';

  @override
  String get passwordLabel => 'पासवर्ड';

  @override
  String get showPassword => 'पासवर्ड दिखाएं';

  @override
  String get hidePassword => 'पासवर्ड छिपाएं';

  @override
  String passwordHint(int min) {
    return 'कम से कम $min अक्षर';
  }

  @override
  String get emailRequired => 'अपना ईमेल डालें।';

  @override
  String get emailInvalid => 'यह ईमेल पता सही नहीं लग रहा।';

  @override
  String get passwordRequired => 'अपना पासवर्ड डालें।';

  @override
  String passwordTooShort(int min) {
    return 'कम से कम $min अक्षर इस्तेमाल करें।';
  }

  @override
  String get forgotPassword => 'पासवर्ड भूल गए?';

  @override
  String get forgotNeedsEmail =>
      'ऊपर अपना ईमेल डालें, फिर पासवर्ड भूल गए? पर टैप करें।';

  @override
  String resetSent(String email) {
    return 'अगर $email का अकाउंट है, तो रीसेट लिंक भेजा जा रहा है।';
  }

  @override
  String get emailWorking => 'एक पल…';

  @override
  String get authErrWrongCredentials => 'ईमेल या पासवर्ड गलत है।';

  @override
  String get authErrEmailInUse =>
      'इस ईमेल का अकाउंट पहले से है। इसके बजाय साइन इन करें।';

  @override
  String get authErrWeakPassword => 'कोई मज़बूत पासवर्ड चुनें।';

  @override
  String get authErrDisabled => 'यह अकाउंट बंद कर दिया गया है।';

  @override
  String get authErrNotEnabled => 'ईमेल से साइन इन अभी उपलब्ध नहीं है।';

  @override
  String get authErrTooMany =>
      'बहुत ज़्यादा कोशिशें। थोड़ा रुककर फिर कोशिश करें।';

  @override
  String get authErrNetwork =>
      'कनेक्शन नहीं है। इंटरनेट जांचें और फिर कोशिश करें।';

  @override
  String get authErrGeneric => 'साइन इन नहीं हो पाया। कृपया फिर कोशिश करें।';

  @override
  String get deletePasswordBody =>
      'यह आप ही हैं, इसकी पुष्टि के लिए अपना पासवर्ड डालें।';

  @override
  String get deleteWrongPassword => 'यह पासवर्ड इस अकाउंट से मेल नहीं खाता।';

  @override
  String get purchaseSaveTitle => 'अपनी खरीदारी सुरक्षित रखें';

  @override
  String get purchaseSaveBody =>
      'वैकल्पिक: अपनी खरीदारी और प्रगति सभी डिवाइस पर रखने के लिए साइन इन करें। आपकी खरीदारी इस डिवाइस पर पहले से काम कर रही है।';

  @override
  String get purchaseNeedsConnection =>
      'सर्वर तक नहीं पहुंच पाए। कनेक्शन जांचें और फिर कोशिश करें।';

  @override
  String get languageSystemDefault => 'सिस्टम डिफ़ॉल्ट';

  @override
  String get startupFailed =>
      'शुरू करते समय कुछ गड़बड़ हो गई।\nऐप बंद करके फिर से खोलें।';

  @override
  String get notificationChannelDescription =>
      'रोज़ की शीट के रिमाइंडर और अकाउंट की सूचनाएं';

  @override
  String get storeAppStore => 'App Store';

  @override
  String get storeGooglePlay => 'Google Play';

  @override
  String a11yScrew(String plate) {
    return 'स्क्रू, प्लेट $plate';
  }

  @override
  String a11yScrewBlocked(String plate, String blocker) {
    return 'स्क्रू, प्लेट $plate, $blocker से ढका हुआ';
  }

  @override
  String a11yTray(String label, int filled, int total) {
    return '$label $total में से $filled';
  }

  @override
  String get chapterName1 => 'वर्कशॉप की बुनियाद';

  @override
  String get chapterName2 => 'परत दर परत';

  @override
  String get chapterName3 => 'जगह बनाओ';

  @override
  String get chapterName4 => 'आपस में जुड़े';

  @override
  String get chapterName5 => 'मास्टर बिल्डर';

  @override
  String get chapterName6 => 'घड़ीसाज़ी';

  @override
  String get chapterName7 => 'दर्पण वर्कशॉप';

  @override
  String get chapterName8 => 'महा असेंबली';

  @override
  String get chapterGoal1 => 'टैप करें, निकालें, छुड़ाएं';

  @override
  String get chapterGoal2 => 'ओवरलैप और खुलने का क्रम';

  @override
  String get chapterGoal3 => 'तंग ट्रे के हिसाब से योजना';

  @override
  String get chapterGoal4 => 'साझा सपोर्ट';

  @override
  String get chapterGoal5 => 'सब कुछ, निष्पक्ष ढंग से';

  @override
  String get chapterGoal6 => 'पहियों पर पहिये';

  @override
  String get chapterGoal7 => 'दो हिस्से, एक प्लान';

  @override
  String get chapterGoal8 => 'अब तक की सबसे बड़ी शीट';

  @override
  String get chapterPitch1 =>
      'स्क्रू पर टैप करें। प्लेट गिराएं। बस यही पूरा नियम है।';

  @override
  String get chapterPitch2 =>
      'प्लेटें प्लेटों को छिपाती हैं। ऊपर से नीचे की ओर चलें।';

  @override
  String get chapterPitch3 =>
      'तंग ट्रे। तय करें कि पहले कौन से स्क्रू निकालने हैं।';

  @override
  String get chapterPitch4 =>
      'एक प्लेट कई प्लेटों को थामे है। असली कुंजी खोजें।';

  @override
  String get chapterPitch5 => 'गहरी परतें, सारे आइडिया एक साथ। आराम से खेलें।';

  @override
  String get chapterPitch6 =>
      'गोल प्लेटें, गियर जैसी जमी हुईं। लंबी शीट, वही सुकून।';

  @override
  String get chapterPitch7 =>
      'बायां और दायां एक जैसे हैं। एक बार में एक तरफ़ करें।';

  @override
  String get chapterPitch8 =>
      'ऊंचे ढेर, ढेरों प्लेटें। जल्दी नहीं: एक बार में एक परत।';

  @override
  String chapterNameDrawingSet(String number) {
    return 'ड्रॉइंग सेट $number';
  }

  @override
  String get chapterGoalDownloaded => 'मास्टर लेवल की शीट';

  @override
  String get chapterPitchDownloaded => 'और शीट, वही निष्पक्ष नियम।';

  @override
  String get mechanicOverlap => 'ओवरलैप';

  @override
  String get mechanicTray => 'ट्रे';

  @override
  String get mechanicLayers => 'परतें';

  @override
  String get mechanicCircles => 'गोल प्लेटें';

  @override
  String get mechanicTraps => 'जाल';

  @override
  String get mechanicSupports => 'सपोर्ट';

  @override
  String get mechanicRoundStacks => 'गोल ढेर';

  @override
  String get mechanicMirrored => 'सममित';

  @override
  String get mechanicTallStacks => 'ऊंचे ढेर';

  @override
  String get sheetObjective004 =>
      'नीचे का स्क्रू पाने के लिए ऊपर की प्लेट हटाएं';

  @override
  String get sheetObjective006 =>
      'ट्रे में 3 जगह। प्लेट हटते ही उसके स्लॉट खाली';

  @override
  String get sheetObjective011 => 'तीन परतें। ऊपर से नीचे की ओर चलें';

  @override
  String get sheetObjective012 => 'नीचे की प्लेटों से पहले PL-04 हटाएं';

  @override
  String get sheetObjective017 => 'एक लुभावनी चाल ट्रे भर देती है';

  @override
  String get sheetObjective021 => 'गोल प्लेटें भी बाकी की तरह ढकती हैं';

  @override
  String get sheetObjective024 => 'कोने तक पहुंचने के लिए PL-04 हटाएं';

  @override
  String get sheetObjective041 => 'तंग ट्रे। भरने से पहले एक प्लेट छुड़ाएं';

  @override
  String get sheetObjective061 => 'एक प्लेट कई दूसरी प्लेटों को दबा सकती है';

  @override
  String get sheetObjective081 => 'अब तक का सब कुछ। आराम से खेलें';

  @override
  String get sheetObjective101 => 'पहियों पर पहिये। सबसे ऊपर से शुरू करें';

  @override
  String get sheetObjective121 => 'दोनों तरफ़ एक जैसी। एक बार में एक तरफ़ करें';

  @override
  String get sheetObjective141 => 'ऊंचा ढेर। एक बार में एक परत खोलें';

  @override
  String get themeNameBlueprint => 'साफ़ ब्लूप्रिंट';

  @override
  String get themeNameWalnut => 'अखरोट वर्कशॉप';

  @override
  String get themeNameOcean => 'समुद्री फ़िरोज़ी';

  @override
  String get themeNameCopper => 'गर्म तांबा';

  @override
  String get themeNameMidnight => 'आधी रात की वर्कशॉप';

  @override
  String get themeNamePastel => 'पेस्टल स्टूडियो';

  @override
  String sheetTitleNumbered(int number) {
    return 'शीट $number';
  }

  @override
  String get sheetTitle001 => 'पहला पेंच';

  @override
  String get sheetTitle002 => 'दो बिंदु';

  @override
  String get sheetTitle003 => 'अगल-बगल';

  @override
  String get sheetTitle004 => 'ढक्कन प्लेट';

  @override
  String get sheetTitle005 => 'पर्दा उठा';

  @override
  String get sheetTitle006 => 'ट्रे का दिन';

  @override
  String get sheetTitle007 => 'छोटी योजना';

  @override
  String get sheetTitle008 => 'कसी फ़िटिंग';

  @override
  String get sheetTitle009 => 'गोल छड़';

  @override
  String get sheetTitle010 => 'चेकपॉइंट';

  @override
  String get sheetTitle011 => 'तीसरी परत';

  @override
  String get sheetTitle012 => 'क्रॉस ब्रेस';

  @override
  String get sheetTitle013 => 'स्लॉट खाली करें';

  @override
  String get sheetTitle014 => 'दो कदम आगे';

  @override
  String get sheetTitle015 => 'रंगा हुआ स्टील';

  @override
  String get sheetTitle016 => 'वर्कबेंच';

  @override
  String get sheetTitle017 => 'लालच';

  @override
  String get sheetTitle018 => 'झरना';

  @override
  String get sheetTitle019 => 'वर्कशॉप मिक्स';

  @override
  String get sheetTitle020 => 'असेंबली';

  @override
  String get sheetTitle021 => 'वॉशर का ढेर';

  @override
  String get sheetTitle022 => 'गैसकेट';

  @override
  String get sheetTitle023 => 'लेंस कैप';

  @override
  String get sheetTitle024 => 'छिपा ब्रैकेट';

  @override
  String get sheetTitle025 => 'शिम सेट';

  @override
  String get sheetTitle026 => 'बेज़ल';

  @override
  String get sheetTitle027 => 'ग्रोमेट';

  @override
  String get sheetTitle028 => 'थोड़ा आराम';

  @override
  String get sheetTitle029 => 'फ़्लैंज रिंग';

  @override
  String get sheetTitle030 => 'पोर्टहोल';

  @override
  String get sheetTitle031 => 'स्पेसर';

  @override
  String get sheetTitle032 => 'कॉलर';

  @override
  String get sheetTitle033 => 'एंड कैप';

  @override
  String get sheetTitle034 => 'शांत शिफ़्ट';

  @override
  String get sheetTitle035 => 'बल्कहेड';

  @override
  String get sheetTitle036 => 'जांच खिड़की';

  @override
  String get sheetTitle037 => 'फ़ेसप्लेट';

  @override
  String get sheetTitle038 => 'हल्का काम';

  @override
  String get sheetTitle039 => 'रोज़ेट';

  @override
  String get sheetTitle040 => 'परतदार केक';

  @override
  String get sheetTitle041 => 'जगह बनाओ';

  @override
  String get sheetTitle042 => 'डिब्बे में जगह';

  @override
  String get sheetTitle043 => 'ओवरफ़्लो';

  @override
  String get sheetTitle044 => 'छोटा खाना';

  @override
  String get sheetTitle045 => 'पुर्ज़ों का डिब्बा';

  @override
  String get sheetTitle046 => 'कम स्टॉक';

  @override
  String get sheetTitle047 => 'कबूतरखाना';

  @override
  String get sheetTitle048 => 'आसान रास्ता';

  @override
  String get sheetTitle049 => 'स्लॉट मशीन';

  @override
  String get sheetTitle050 => 'हाउसफ़ुल';

  @override
  String get sheetTitle051 => 'बकाया काम';

  @override
  String get sheetTitle052 => 'अतिरिक्त स्लॉट';

  @override
  String get sheetTitle053 => 'खाली जगह';

  @override
  String get sheetTitle054 => 'ढीली फ़िटिंग';

  @override
  String get sheetTitle055 => 'इन्वेंटरी';

  @override
  String get sheetTitle056 => 'गुंजाइश';

  @override
  String get sheetTitle057 => 'टॉलरेंस';

  @override
  String get sheetTitle058 => 'छुट्टी का दिन';

  @override
  String get sheetTitle059 => 'ऊपर की जगह';

  @override
  String get sheetTitle060 => 'गोदाम';

  @override
  String get sheetTitle061 => 'इंटरलॉक';

  @override
  String get sheetTitle062 => 'गसेट';

  @override
  String get sheetTitle063 => 'मुख्य पत्थर';

  @override
  String get sheetTitle064 => 'लैप जोड़';

  @override
  String get sheetTitle065 => 'जोड़ प्लेट';

  @override
  String get sheetTitle066 => 'डवटेल';

  @override
  String get sheetTitle067 => 'चौखट';

  @override
  String get sheetTitle068 => 'कतरन';

  @override
  String get sheetTitle069 => 'स्ट्रट';

  @override
  String get sheetTitle070 => 'ट्रस';

  @override
  String get sheetTitle071 => 'क्लेविस';

  @override
  String get sheetTitle072 => 'जुआ';

  @override
  String get sheetTitle073 => 'काठी';

  @override
  String get sheetTitle074 => 'नींव';

  @override
  String get sheetTitle075 => 'ब्रैकेट जोड़ी';

  @override
  String get sheetTitle076 => 'क्लैंप बार';

  @override
  String get sheetTitle077 => 'टाई प्लेट';

  @override
  String get sheetTitle078 => 'सादा पैनल';

  @override
  String get sheetTitle079 => 'कैंटिलीवर';

  @override
  String get sheetTitle080 => 'मज़बूत फ़्रेम';

  @override
  String get sheetTitle081 => 'मास्टर प्लान';

  @override
  String get sheetTitle082 => 'सब-असेंबली';

  @override
  String get sheetTitle083 => 'खुला दृश्य';

  @override
  String get sheetTitle084 => 'फ़िट चेक';

  @override
  String get sheetTitle085 => 'टॉर्क स्पेक';

  @override
  String get sheetTitle086 => 'जिग';

  @override
  String get sheetTitle087 => 'फ़िक्स्चर';

  @override
  String get sheetTitle088 => 'शांत बेंच';

  @override
  String get sheetTitle089 => 'गियरबॉक्स';

  @override
  String get sheetTitle090 => 'हाउसिंग';

  @override
  String get sheetTitle091 => 'चेसिस';

  @override
  String get sheetTitle092 => 'पैनल बे';

  @override
  String get sheetTitle093 => 'कवर सेट';

  @override
  String get sheetTitle094 => 'हल्का टॉर्क';

  @override
  String get sheetTitle095 => 'इंजन माउंट';

  @override
  String get sheetTitle096 => 'स्विचगियर';

  @override
  String get sheetTitle097 => 'कंट्रोल बॉक्स';

  @override
  String get sheetTitle098 => 'ड्रॉइंग टेबल';

  @override
  String get sheetTitle099 => 'अंतिम जांच';

  @override
  String get sheetTitle100 => 'मंज़ूरी';

  @override
  String get sheetTitle101 => 'मेनस्प्रिंग';

  @override
  String get sheetTitle102 => 'पिनियन';

  @override
  String get sheetTitle103 => 'रैचेट';

  @override
  String get sheetTitle104 => 'धीमी टिक-टिक';

  @override
  String get sheetTitle105 => 'गियर की कतार';

  @override
  String get sheetTitle106 => 'फ़्लाईव्हील';

  @override
  String get sheetTitle107 => 'आइडलर गियर';

  @override
  String get sheetTitle108 => 'बैलेंस व्हील';

  @override
  String get sheetTitle109 => 'फ़ुर्सत का घंटा';

  @override
  String get sheetTitle110 => 'एस्केपमेंट';

  @override
  String get sheetTitle111 => 'बॉल बेयरिंग';

  @override
  String get sheetTitle112 => 'कैम का उभार';

  @override
  String get sheetTitle113 => 'स्प्रोकेट';

  @override
  String get sheetTitle114 => 'चाय का ब्रेक';

  @override
  String get sheetTitle115 => 'ग्रह गियर';

  @override
  String get sheetTitle116 => 'डायल प्लेट';

  @override
  String get sheetTitle117 => 'घिरनी';

  @override
  String get sheetTitle118 => 'क्राउन व्हील';

  @override
  String get sheetTitle119 => 'आसान चाबी';

  @override
  String get sheetTitle120 => 'महा चाल';

  @override
  String get sheetTitle121 => 'मध्य रेखा';

  @override
  String get sheetTitle122 => 'बायां और दायां';

  @override
  String get sheetTitle123 => 'मिलती जोड़ी';

  @override
  String get sheetTitle124 => 'शांत पानी';

  @override
  String get sheetTitle125 => 'खुली किताब';

  @override
  String get sheetTitle126 => 'जुड़वां बीम';

  @override
  String get sheetTitle127 => 'तितली कब्ज़ा';

  @override
  String get sheetTitle128 => 'दोहरे दरवाज़े';

  @override
  String get sheetTitle129 => 'शांत गूंज';

  @override
  String get sheetTitle130 => 'बैलेंस बीम';

  @override
  String get sheetTitle131 => 'प्रतिरूप';

  @override
  String get sheetTitle132 => 'विभाजित शाफ़्ट';

  @override
  String get sheetTitle133 => 'फ़ोल्डिंग स्केल';

  @override
  String get sheetTitle134 => 'आधा दिन';

  @override
  String get sheetTitle135 => 'मेहराब';

  @override
  String get sheetTitle136 => 'जोड़ीदार खंभे';

  @override
  String get sheetTitle137 => 'आरी स्टैंड';

  @override
  String get sheetTitle138 => 'प्रतिबिंब';

  @override
  String get sheetTitle139 => 'हल्का मोड़';

  @override
  String get sheetTitle140 => 'सच्ची समरूपता';

  @override
  String get sheetTitle141 => 'पहला पत्थर';

  @override
  String get sheetTitle142 => 'मचान';

  @override
  String get sheetTitle143 => 'क्रेन की बांह';

  @override
  String get sheetTitle144 => 'समतल ज़मीन';

  @override
  String get sheetTitle145 => 'मुख्य गर्डर';

  @override
  String get sheetTitle146 => 'बॉयलर प्लेट';

  @override
  String get sheetTitle147 => 'टरबाइन';

  @override
  String get sheetTitle148 => 'उठाऊ पुल';

  @override
  String get sheetTitle149 => 'लंच की सीटी';

  @override
  String get sheetTitle150 => 'लॉक गेट';

  @override
  String get sheetTitle151 => 'सूखी गोदी';

  @override
  String get sheetTitle152 => 'जहाज़ का ढांचा';

  @override
  String get sheetTitle153 => 'प्रकाशस्तंभ';

  @override
  String get sheetTitle154 => 'लंबी छुट्टी';

  @override
  String get sheetTitle155 => 'वेधशाला';

  @override
  String get sheetTitle156 => 'रेल इंजन';

  @override
  String get sheetTitle157 => 'इंजन शेड';

  @override
  String get sheetTitle158 => 'घंटाघर';

  @override
  String get sheetTitle159 => 'आख़िरी पॉलिश';

  @override
  String get sheetTitle160 => 'भव्य उद्घाटन';

  @override
  String get archiveTitle => 'पुरानी शीट';

  @override
  String archiveNote(int days) {
    return 'पिछले $days दिन मुफ़्त हैं। Pro जनवरी 2026 से हर शीट खोलता है। पुरानी शीट आपकी स्ट्रीक कभी नहीं बदलतीं।';
  }

  @override
  String get archiveNotePro =>
      'जनवरी 2026 से हर रोज़ की शीट। पुरानी शीट आपकी स्ट्रीक कभी नहीं बदलतीं।';

  @override
  String archiveDone(int done, int total) {
    return '$done/$total पूरी';
  }

  @override
  String get archiveLocked => 'Pro चाहिए';

  @override
  String get previousMonth => 'पिछला महीना';

  @override
  String get nextMonth => 'अगला महीना';

  @override
  String get seePro => 'PRO देखें';

  @override
  String streakSaverTitle(int days) {
    return '$days दिन की स्ट्रीक बचाएँ?';
  }

  @override
  String get streakSaverBody =>
      'कल छूट गया। स्ट्रीक सेवर उस एक दिन को संभाल लेता है: स्ट्रीक चलती रहती है, पर वह दिन गिना नहीं जाता।';

  @override
  String streakSaverBuy(int coins) {
    return 'बचाएँ · $coins ¢';
  }

  @override
  String get streakSaverFree => 'बचाएँ · PRO में मुफ़्त';

  @override
  String get streakSavedToast => 'स्ट्रीक बच गई।';

  @override
  String get weekendTitle => 'वीकेंड जॉब';

  @override
  String get weekendCaption => 'शुक्रवार से रविवार';

  @override
  String weekendBody(int coins) {
    return 'पाँच बड़ी शीट, सबके लिए एक जैसी। रविवार रात तक पाँचों पूरी करें और $coins ¢ बोनस पाएँ।';
  }

  @override
  String weekendStart(int n, int total) {
    return 'शीट $n/$total शुरू करें';
  }

  @override
  String get weekendDone => 'पाँचों पूरी। अगला जॉब शुक्रवार को खुलेगा।';

  @override
  String get weekendClosed => 'अगला वीकेंड जॉब शुक्रवार को खुलेगा।';

  @override
  String weekendThemeGoal(int done, int target) {
    return 'वीकेंड पूरे $done/$target';
  }

  @override
  String get themeFromWeekend => 'वीकेंड जॉब';

  @override
  String themeWeekendHow(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'यह थीम पाने के लिए $n वीकेंड जॉब पूरे करें।',
      one: 'यह थीम पाने के लिए 1 वीकेंड जॉब पूरा करें।',
    );
    return '$_temp0';
  }

  @override
  String get themeNameGraphite => 'ग्रेफ़ाइट पेंसिल';

  @override
  String get themeNameBrass => 'पीतल वर्कशॉप';

  @override
  String get proHeadline => 'हर रोज़ की शीट, जिस दिन चाहें।';

  @override
  String get proPerkArchive => 'रोज़ की सारी पुरानी शीट';

  @override
  String get proPerkSaver => 'हर महीने एक मुफ़्त स्ट्रीक सेवर';

  @override
  String get proPerkThemes => 'सारी थीम, वीकेंड वाली भी';

  @override
  String get proPerkAds => 'विज्ञापन नहीं';

  @override
  String get proPerkHelp => 'अनलिमिटेड हिंट और मुफ़्त रेस्क्यू';

  @override
  String proPerkCoins(int coins) {
    return 'हर महीने $coins ¢';
  }

  @override
  String proPerMonth(String price) {
    return '$price हर महीने';
  }

  @override
  String get proBestValue => 'सबसे किफ़ायती';

  @override
  String get proGet => 'PRO लें';

  @override
  String proStartTrial(int days) {
    return '$days दिन मुफ़्त शुरू करें';
  }

  @override
  String proCancelAnytime(String store) {
    return 'रद्द करने तक दिखाई गई क़ीमत पर अपने आप रिन्यू होता है। $store में कभी भी रद्द करें।';
  }

  @override
  String get starterTitle => 'स्टार्टर पैक';

  @override
  String starterBody(int coins, String theme) {
    return '$coins ¢ और $theme थीम। सिर्फ़ एक बार।';
  }

  @override
  String get giftTomorrow => 'कल';

  @override
  String giftTitle(int coins) {
    return 'बेंच पर $coins सिक्के';
  }

  @override
  String get giftRemind => 'एक शांत रिमाइंडर के लिए टैप करें।';

  @override
  String get giftReminderSet => 'रिमाइंडर सेट हो गया।';

  @override
  String get giftAnyDay => 'इन्हें लेने के लिए इस हफ़्ते किसी भी दिन वापस आएं।';

  @override
  String giftCollected(int coins, String code) {
    return '+$coins सिक्के। अब $code।';
  }

  @override
  String comebackReminderSheetTitle(String code) {
    return '$code बेंच पर इंतज़ार कर रही है';
  }

  @override
  String comebackReminderGiftBody(int coins) {
    return '$coins सिक्के भी इंतज़ार कर रहे हैं। वहीं से शुरू करें जहां छोड़ा था।';
  }
}
