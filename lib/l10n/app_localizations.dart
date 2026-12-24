import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bn.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bn'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In bn, this message translates to:
  /// **'Shongjog'**
  String get appTitle;

  /// No description provided for @splashTitle.
  ///
  /// In bn, this message translates to:
  /// **'সংযোগ'**
  String get splashTitle;

  /// No description provided for @pageNotFound.
  ///
  /// In bn, this message translates to:
  /// **'পাওয়া যায়নি'**
  String get pageNotFound;

  /// No description provided for @pageNotFoundDesc.
  ///
  /// In bn, this message translates to:
  /// **'এই পৃষ্ঠাটি পাওয়া যায়নি।'**
  String get pageNotFoundDesc;

  /// No description provided for @navHome.
  ///
  /// In bn, this message translates to:
  /// **'হোম'**
  String get navHome;

  /// No description provided for @navShelter.
  ///
  /// In bn, this message translates to:
  /// **'আশ্রয়'**
  String get navShelter;

  /// No description provided for @onboardingWelcome.
  ///
  /// In bn, this message translates to:
  /// **'সংযোগে স্বাগতম'**
  String get onboardingWelcome;

  /// No description provided for @onboardingDesc.
  ///
  /// In bn, this message translates to:
  /// **'বন্যা, ঘুর্ণিঝড় বা জরুরি পরিস্থিতিতে অফলাইনে সাহায্য পান। ভয়েস চ্যাট, দ্রুত নির্দেশিকা কার্ড, এবং আশ্রয়কেন্দ্রের তথ্য — সবকিছু আপনার হাতে।'**
  String get onboardingDesc;

  /// No description provided for @onboardingNotify.
  ///
  /// In bn, this message translates to:
  /// **'নোটিফিকেশন'**
  String get onboardingNotify;

  /// No description provided for @onboardingNotifyDesc.
  ///
  /// In bn, this message translates to:
  /// **'বিপদের সতর্কতা সাথে সাথে জানাতে'**
  String get onboardingNotifyDesc;

  /// No description provided for @onboardingMic.
  ///
  /// In bn, this message translates to:
  /// **'মাইক্রোফোন'**
  String get onboardingMic;

  /// No description provided for @onboardingMicDesc.
  ///
  /// In bn, this message translates to:
  /// **'ভয়েসে প্রশ্ন করার জন্য'**
  String get onboardingMicDesc;

  /// No description provided for @onboardingGps.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান (GPS)'**
  String get onboardingGps;

  /// No description provided for @onboardingGpsDesc.
  ///
  /// In bn, this message translates to:
  /// **'বিপদে আপনার অবস্থান পরিবারকে জানাতে'**
  String get onboardingGpsDesc;

  /// No description provided for @onboardingPhone.
  ///
  /// In bn, this message translates to:
  /// **'SOS মেসেজ (SMS)'**
  String get onboardingPhone;

  /// No description provided for @onboardingModelTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI মডেল ডাউনলোড'**
  String get onboardingModelTitle;

  /// No description provided for @onboardingModelHint.
  ///
  /// In bn, this message translates to:
  /// **'মডেল ডাউনলোড করতে সেটিংস → AI মডেল এ যান।'**
  String get onboardingModelHint;

  /// No description provided for @skip.
  ///
  /// In bn, this message translates to:
  /// **'স্কিপ'**
  String get skip;

  /// No description provided for @back.
  ///
  /// In bn, this message translates to:
  /// **'পূর্ববর্তী'**
  String get back;

  /// No description provided for @next.
  ///
  /// In bn, this message translates to:
  /// **'পরবর্তী'**
  String get next;

  /// No description provided for @goToHome.
  ///
  /// In bn, this message translates to:
  /// **'হোমে যান'**
  String get goToHome;

  /// No description provided for @settingsTitle.
  ///
  /// In bn, this message translates to:
  /// **'সেটিংস'**
  String get settingsTitle;

  /// No description provided for @privacyCloudHousehold.
  ///
  /// In bn, this message translates to:
  /// **'ক্লাউড সহায়ককে পরিবারের তথ্য দিন'**
  String get privacyCloudHousehold;

  /// No description provided for @privacyCloudHouseholdDesc.
  ///
  /// In bn, this message translates to:
  /// **'চালু করলে পরিবারের সদস্যদের বয়স ও স্বাস্থ্যের তথ্য ইন্টারনেটে অনলাইন AI-এর কাছে যায়। বন্ধ থাকলে তা ফোনেই থাকে।'**
  String get privacyCloudHouseholdDesc;

  /// No description provided for @sectionAppearance.
  ///
  /// In bn, this message translates to:
  /// **'উপস্থিতি'**
  String get sectionAppearance;

  /// No description provided for @themeLabel.
  ///
  /// In bn, this message translates to:
  /// **'থিম'**
  String get themeLabel;

  /// No description provided for @themeDesc.
  ///
  /// In bn, this message translates to:
  /// **'লাইট, ডার্ক, বা সিস্টেম অনুসরণ'**
  String get themeDesc;

  /// No description provided for @themeLight.
  ///
  /// In bn, this message translates to:
  /// **'লাইট'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In bn, this message translates to:
  /// **'ডার্ক'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In bn, this message translates to:
  /// **'সিস্টেম'**
  String get themeSystem;

  /// No description provided for @sectionLanguage.
  ///
  /// In bn, this message translates to:
  /// **'ভাষা'**
  String get sectionLanguage;

  /// No description provided for @languageLabel.
  ///
  /// In bn, this message translates to:
  /// **'ভাষা'**
  String get languageLabel;

  /// No description provided for @languageDesc.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপের ভাষা পরিবর্তন করুন'**
  String get languageDesc;

  /// No description provided for @langBn.
  ///
  /// In bn, this message translates to:
  /// **'বাংলা'**
  String get langBn;

  /// No description provided for @langEn.
  ///
  /// In bn, this message translates to:
  /// **'English'**
  String get langEn;

  /// No description provided for @sectionVoice.
  ///
  /// In bn, this message translates to:
  /// **'ভয়েস'**
  String get sectionVoice;

  /// No description provided for @autoRead.
  ///
  /// In bn, this message translates to:
  /// **'স্বয়ংক্রিয় পঠন'**
  String get autoRead;

  /// No description provided for @autoReadDesc.
  ///
  /// In bn, this message translates to:
  /// **'AI উত্তর স্বয়ংক্রিয়ভাবে পড়ে শোনাবে'**
  String get autoReadDesc;

  /// No description provided for @voiceInput.
  ///
  /// In bn, this message translates to:
  /// **'ভয়েস ইনপুট'**
  String get voiceInput;

  /// No description provided for @voiceInputDesc.
  ///
  /// In bn, this message translates to:
  /// **'কথা বলে প্রশ্ন করুন'**
  String get voiceInputDesc;

  /// No description provided for @soundHint.
  ///
  /// In bn, this message translates to:
  /// **'শব্দ ইঙ্গিত'**
  String get soundHint;

  /// No description provided for @soundHintDesc.
  ///
  /// In bn, this message translates to:
  /// **'AI উত্তর প্রস্তুত হলে চিম বাজবে'**
  String get soundHintDesc;

  /// Mesh media auto-save consent toggle
  ///
  /// In bn, this message translates to:
  /// **'মেশ মিডিয়া গ্যালারিতে সেভ করুন'**
  String get meshAutoSaveMedia;

  /// Mesh media auto-save consent toggle
  ///
  /// In bn, this message translates to:
  /// **'কাছের ব্যবহারকারীদের পাঠানো ছবি ও ভিডিও স্বয়ংক্রিয়ভাবে গ্যালারিতে জমা হবে'**
  String get meshAutoSaveMediaDesc;

  /// No description provided for @sectionEmergency.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি'**
  String get sectionEmergency;

  /// No description provided for @emergencyContacts.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি পরিচিতি'**
  String get emergencyContacts;

  /// No description provided for @emergencyContactsDesc.
  ///
  /// In bn, this message translates to:
  /// **'জাতীয় নম্বর ও নিজের পরিচিতি'**
  String get emergencyContactsDesc;

  /// No description provided for @sectionCampaign.
  ///
  /// In bn, this message translates to:
  /// **'অভিযান অনুরোধ'**
  String get sectionCampaign;

  /// No description provided for @campaignRequest.
  ///
  /// In bn, this message translates to:
  /// **'দান/উদ্ধার অভিযান অনুরোধ করুন'**
  String get campaignRequest;

  /// No description provided for @campaignRequestDesc.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন অনুমোদনে মানচিত্রে দেখাবে'**
  String get campaignRequestDesc;

  /// No description provided for @sectionAiModel.
  ///
  /// In bn, this message translates to:
  /// **'AI মডেল'**
  String get sectionAiModel;

  /// No description provided for @sectionDiagnostics.
  ///
  /// In bn, this message translates to:
  /// **'ডায়াগনস্টিকস'**
  String get sectionDiagnostics;

  /// No description provided for @kbVersion.
  ///
  /// In bn, this message translates to:
  /// **'তথ্যকোষ সংস্করণ'**
  String get kbVersion;

  /// No description provided for @offlineAiFailed.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন AI চালু হয়নি'**
  String get offlineAiFailed;

  /// No description provided for @offlineAiError.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন AI ত্রুটি'**
  String get offlineAiError;

  /// No description provided for @close.
  ///
  /// In bn, this message translates to:
  /// **'বন্ধ করুন'**
  String get close;

  /// No description provided for @sectionInfo.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য'**
  String get sectionInfo;

  /// No description provided for @clearCache.
  ///
  /// In bn, this message translates to:
  /// **'ক্যাশ মুছুন'**
  String get clearCache;

  /// No description provided for @clearCacheDesc.
  ///
  /// In bn, this message translates to:
  /// **'চ্যাট ইতিহাস মুছে ফেলুন'**
  String get clearCacheDesc;

  /// No description provided for @aboutApp.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপ সম্পর্কে'**
  String get aboutApp;

  /// No description provided for @aboutAppDesc.
  ///
  /// In bn, this message translates to:
  /// **'তথ্যসূত্র, লাইসেন্স, সংস্করণ'**
  String get aboutAppDesc;

  /// No description provided for @clearCacheConfirmTitle.
  ///
  /// In bn, this message translates to:
  /// **'ক্যাশ মুছুন?'**
  String get clearCacheConfirmTitle;

  /// No description provided for @clearCacheConfirmDesc.
  ///
  /// In bn, this message translates to:
  /// **'সব চ্যাট ইতিহাস মুছে যাবে। এটি পূর্বাবস্থায় ফেরানো যাবে না।'**
  String get clearCacheConfirmDesc;

  /// No description provided for @cancel.
  ///
  /// In bn, this message translates to:
  /// **'বাতিল'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In bn, this message translates to:
  /// **'মুছুন'**
  String get delete;

  /// No description provided for @cacheCleared.
  ///
  /// In bn, this message translates to:
  /// **'ক্যাশ মুছে ফেলা হয়েছে'**
  String get cacheCleared;

  /// No description provided for @campaignDialogTitle.
  ///
  /// In bn, this message translates to:
  /// **'অভিযান অনুরোধ জমা দিন'**
  String get campaignDialogTitle;

  /// No description provided for @campaignTypeLabel.
  ///
  /// In bn, this message translates to:
  /// **'অভিযানের ধরন'**
  String get campaignTypeLabel;

  /// No description provided for @campaignTypeValidator.
  ///
  /// In bn, this message translates to:
  /// **'ধরন বেছে নিন'**
  String get campaignTypeValidator;

  /// No description provided for @campaignLocationSelected.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান নির্বাচিত'**
  String get campaignLocationSelected;

  /// No description provided for @campaignLocationPrompt.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্র থেকে অবস্থান নির্বাচন করুন'**
  String get campaignLocationPrompt;

  /// No description provided for @campaignLocationTap.
  ///
  /// In bn, this message translates to:
  /// **'ট্যাপ করে মানচিত্রে পিন দিন'**
  String get campaignLocationTap;

  /// No description provided for @campaignAddress.
  ///
  /// In bn, this message translates to:
  /// **'ঠিকানা/স্থান'**
  String get campaignAddress;

  /// No description provided for @campaignAddressHint.
  ///
  /// In bn, this message translates to:
  /// **'যেমন: ঢাকা মেডিকেল কলেজ হাসপাতাল'**
  String get campaignAddressHint;

  /// No description provided for @campaignAddressValidator.
  ///
  /// In bn, this message translates to:
  /// **'ঠিকানা লিখুন'**
  String get campaignAddressValidator;

  /// No description provided for @campaignLandmark.
  ///
  /// In bn, this message translates to:
  /// **'স্পষ্ট ঠিকানা/ল্যান্ডমার্ক'**
  String get campaignLandmark;

  /// No description provided for @campaignLandmarkHint.
  ///
  /// In bn, this message translates to:
  /// **'যেমন: মসজিদের পাশে, দোকান নম্বর ১২'**
  String get campaignLandmarkHint;

  /// No description provided for @campaignDescLabel.
  ///
  /// In bn, this message translates to:
  /// **'বিবরণ (ঐচ্ছিক)'**
  String get campaignDescLabel;

  /// No description provided for @campaignDescHint.
  ///
  /// In bn, this message translates to:
  /// **'অভিযানের লক্ষ্য, সময়, যোগাযোগ নম্বর ইত্যাদি'**
  String get campaignDescHint;

  /// No description provided for @campaignLocationRequired.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্র থেকে অবস্থান নির্বাচন করুন'**
  String get campaignLocationRequired;

  /// No description provided for @campaignSubmitted.
  ///
  /// In bn, this message translates to:
  /// **'অভিযান অনুরোধ জমা দেওয়া হয়েছে'**
  String get campaignSubmitted;

  /// No description provided for @campaignSubmit.
  ///
  /// In bn, this message translates to:
  /// **'জমা দিন'**
  String get campaignSubmit;

  /// No description provided for @profileSet.
  ///
  /// In bn, this message translates to:
  /// **'প্রোফাইল সেট করুন'**
  String get profileSet;

  /// No description provided for @emergencyCall.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি কল'**
  String get emergencyCall;

  /// No description provided for @notificationsTooltip.
  ///
  /// In bn, this message translates to:
  /// **'বিজ্ঞপ্তি'**
  String get notificationsTooltip;

  /// No description provided for @statusOnline.
  ///
  /// In bn, this message translates to:
  /// **'অনলাইনে চলছে'**
  String get statusOnline;

  /// No description provided for @statusOffline.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইনে চলে'**
  String get statusOffline;

  /// No description provided for @emergencyCards.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি কার্ড'**
  String get emergencyCards;

  /// No description provided for @emergencyCardsCount.
  ///
  /// In bn, this message translates to:
  /// **'{count}টি দ্রুত নির্দেশিকা'**
  String emergencyCardsCount(Object count);

  /// No description provided for @nearbyShelter.
  ///
  /// In bn, this message translates to:
  /// **'নিকটস্থ আশ্রয়'**
  String get nearbyShelter;

  /// No description provided for @shelterFromGps.
  ///
  /// In bn, this message translates to:
  /// **'GPS থেকে শেল্টার'**
  String get shelterFromGps;

  /// No description provided for @emergencyNumbers.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি নম্বর'**
  String get emergencyNumbers;

  /// No description provided for @emergencyDirectoryDesc.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন ডিরেক্টরি — জাতীয় ও বিভাগীয় হটলাইন'**
  String get emergencyDirectoryDesc;

  /// No description provided for @imSafe.
  ///
  /// In bn, this message translates to:
  /// **'আমার অবস্থা জানান'**
  String get imSafe;

  /// No description provided for @imSafeDesc.
  ///
  /// In bn, this message translates to:
  /// **'নিরাপদ বা বিপদে'**
  String get imSafeDesc;

  /// No description provided for @firstAid.
  ///
  /// In bn, this message translates to:
  /// **'প্রাথমিক চিকিৎসা'**
  String get firstAid;

  /// No description provided for @todaysTip.
  ///
  /// In bn, this message translates to:
  /// **'আজকের পরামর্শ'**
  String get todaysTip;

  /// Rotating home-screen preparedness tip #1
  ///
  /// In bn, this message translates to:
  /// **'বন্যা মৌসুমে পানি অন্তত ১ মিনিট ফুটিয়ে পান। ডায়রিয়া হলে খাওয়ানোর জন্য ORS মজুত রাখুন।'**
  String get homeTip1;

  /// Rotating home-screen preparedness tip #2
  ///
  /// In bn, this message translates to:
  /// **'ঝড় আসার আগে জানালা-দরজা বন্ধ করুন। ভাঙা কাচের ক্ষতি থেকে বাঁচতে মোটা কাপড় দিয়ে ঢাকুন।'**
  String get homeTip2;

  /// Rotating home-screen preparedness tip #3
  ///
  /// In bn, this message translates to:
  /// **'ভূমিকম্পে টেবিলের নিচে ঢুকুন, দেয়াল থেকে দূরে সরে যান। লিফট ব্যবহার করবেন না।'**
  String get homeTip3;

  /// Rotating home-screen preparedness tip #4
  ///
  /// In bn, this message translates to:
  /// **'অগ্নিকাণ্ডে ধোঁয়া থেকে বাঁচতে মাটি পর্যন্ত নিচু হয়ে যান। ধোঁয়া সবসময় উপরে ওঠে।'**
  String get homeTip4;

  /// Rotating home-screen preparedness tip #5
  ///
  /// In bn, this message translates to:
  /// **'গ্রীষ্মে প্রতি ৩০ মিনিটে পানি পান করুন। হিটস্ট্রোক থেকে বাঁচতে হালকা রঙের কাপড় পরুন।'**
  String get homeTip5;

  /// Rotating home-screen preparedness tip #6
  ///
  /// In bn, this message translates to:
  /// **'ডায়রিয়ায় ORS ঘরে তৈরি করুন: ১ লিটার ফুটিয়ে ঠান্ডা করা পানিতে ৬ চা-চামচ চিনি ও আধা চা-চামচ লবণ মেশান। চামচ সমান করে মাপুন।'**
  String get homeTip6;

  /// Rotating home-screen preparedness tip #7
  ///
  /// In bn, this message translates to:
  /// **'সাপে কামড়ালে কামড়ানো জায়গাটি হৃদপিণ্ডের নিচে রাখুন। কাঁচি বা ছুরি দিয়ে কাটবেন না।'**
  String get homeTip7;

  /// Rotating home-screen preparedness tip #8
  ///
  /// In bn, this message translates to:
  /// **'বন্যায় পানিতে নামার আগে বৈদ্যুতিক সরঞ্জামের সংযোগ বিচ্ছিন্ন করুন। গ্যাস সিলিন্ডার ও লাইটার দূরে সরিয়ে রাখুন।'**
  String get homeTip8;

  /// Rotating home-screen preparedness tip #9
  ///
  /// In bn, this message translates to:
  /// **'মাঠে বা খোলা জায়গায় ভূমিকম্প অনুভব করলে খোলা জায়গাতেই থাকুন, গাছ বা বিদ্যুতের খুঁটির পাশে যাবেন না।'**
  String get homeTip9;

  /// Rotating home-screen preparedness tip #10
  ///
  /// In bn, this message translates to:
  /// **'ঘরের ভেতরে আগুন লাগলে সারিবদ্ধভাবে শান্তভাবে বাইরে যান। ধোঁয়া বেশি হলে ভেজা কাপড় মুখে চেপে ধরুন।'**
  String get homeTip10;

  /// Rotating home-screen preparedness tip #11
  ///
  /// In bn, this message translates to:
  /// **'গরমে শিশুদের দ্রুত পানিশূন্যতা হতে পারে। সবার আগে তাদের পানি খাইয়ে ছায়ায় বসান।'**
  String get homeTip11;

  /// Rotating home-screen preparedness tip #12
  ///
  /// In bn, this message translates to:
  /// **'ঝড়ে বাইরে থাকলে দ্রুত আশ্রয়কেন্দ্রে বা পাকা দালানের উঁচু তলায় যান। নিচু জায়গায় থাকবেন না, জলোচ্ছ্বাসে ডুবে যেতে পারেন। গাছ ও বিদ্যুতের খুঁটি থেকে দূরে থাকুন।'**
  String get homeTip12;

  /// Rotating home-screen preparedness tip #13
  ///
  /// In bn, this message translates to:
  /// **'প্রতি পরিবারে অন্তত ৩ দিনের খাবার পানি ও শুকনো খাবার মজুত রাখুন। পরিষ্কারের জন্য আলাদা পানি রাখুন।'**
  String get homeTip13;

  /// Rotating home-screen preparedness tip #14
  ///
  /// In bn, this message translates to:
  /// **'বাড়িতে প্রাথমিক চিকিৎসা বাক্স রাখুন: ব্যান্ডেজ, অ্যান্টিসেপটিক, প্যারাসিটামল, ORS প্যাকেট।'**
  String get homeTip14;

  /// Rotating home-screen preparedness tip #15
  ///
  /// In bn, this message translates to:
  /// **'বন্যার পর পুকুরের পানি সরাসরি ব্যবহার করবেন না। ফুটিয়ে বা ক্লোরিন ট্যাবলেট দিয়ে বিশুদ্ধ করুন।'**
  String get homeTip15;

  /// Rotating home-screen preparedness tip #16
  ///
  /// In bn, this message translates to:
  /// **'ভূমিকম্পের পর ভবনের ক্ষতিগ্রস্ত অংশ পরীক্ষা না করে ভেতরে ঢুকবেন না।'**
  String get homeTip16;

  /// Rotating home-screen preparedness tip #17
  ///
  /// In bn, this message translates to:
  /// **'জ্বর হলে ভেজা কাপড়ে শরীর মুছুন, প্রচুর পানি ও শুধু প্যারাসিটামল খান। ডেঙ্গু হতে পারে, তাই আইবুপ্রোফেন বা অ্যাসপিরিন খাবেন না। জ্বর ১০২° ফারেনহাইটের বেশি বা ৩ দিনের বেশি হলে ডাক্তার দেখান।'**
  String get homeTip17;

  /// Rotating home-screen preparedness tip #18
  ///
  /// In bn, this message translates to:
  /// **'সামুদ্রিক ঝড়ের সংকেত পেলে সমুদ্র থেকে দূরে সরে আশ্রয়কেন্দ্রে বা উঁচু জায়গায় যান। ঢেউ বাড়ার অপেক্ষা করবেন না।'**
  String get homeTip18;

  /// Rotating home-screen preparedness tip #19
  ///
  /// In bn, this message translates to:
  /// **'বিদ্যুতের বিপদে হাত ভেজা অবস্থায় সুইচে হাত দেবেন না। রাবারের জুতা পরে থাকুন।'**
  String get homeTip19;

  /// No description provided for @offlineMessage.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন মেসেজ'**
  String get offlineMessage;

  /// No description provided for @offlineMessageDesc.
  ///
  /// In bn, this message translates to:
  /// **'Wi-Fi চালু রেখে কাছের মানুষদের সাথে কথা বলুন'**
  String get offlineMessageDesc;

  /// No description provided for @modelDownloadProgress.
  ///
  /// In bn, this message translates to:
  /// **'মডেল ডাউনলোড {progress}'**
  String modelDownloadProgress(Object progress);

  /// No description provided for @modelDownloading.
  ///
  /// In bn, this message translates to:
  /// **'পটভূমিতে চলছে'**
  String get modelDownloading;

  /// No description provided for @modelReady.
  ///
  /// In bn, this message translates to:
  /// **'মডেল প্রস্তুত — এখন অফলাইন এআই চালু।'**
  String get modelReady;

  /// No description provided for @downloadFailed.
  ///
  /// In bn, this message translates to:
  /// **'ডাউনলোড ব্যর্থ — সেটিংস থেকে আবার চেষ্টা করুন।'**
  String get downloadFailed;

  /// No description provided for @aboutTitle.
  ///
  /// In bn, this message translates to:
  /// **'তথ্যসূত্র'**
  String get aboutTitle;

  /// No description provided for @aboutBrand.
  ///
  /// In bn, this message translates to:
  /// **'সংযোগ'**
  String get aboutBrand;

  /// No description provided for @aboutTagline.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন জরুরি সহায়তা — বাংলায়'**
  String get aboutTagline;

  /// No description provided for @aboutDescription.
  ///
  /// In bn, this message translates to:
  /// **'সংযোগ-এর নির্দেশিকা নিচের উৎস থেকে নেওয়া। কোনো স্বাস্থ্য পেশাদার এখনো এটি যাচাই করেননি। অ্যাপ রোগ নির্ণয় করে না, ওষুধও দেয় না। শুধু সাধারণ সহায়তা দেয়।'**
  String get aboutDescription;

  /// No description provided for @aboutEmergencyNote.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি হলে সর্বদা ৯৯৯ নম্বরে কল করুন বা নিকটস্থ হাসপাতালে যান।'**
  String get aboutEmergencyNote;

  /// No description provided for @contactsTitle.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি পরিচিতি'**
  String get contactsTitle;

  /// No description provided for @panicHeroTitle.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি কল করুন (৯৯৯)'**
  String get panicHeroTitle;

  /// No description provided for @panicHeroSubtitle.
  ///
  /// In bn, this message translates to:
  /// **'স্লাইড করে নিশ্চিত করুন'**
  String get panicHeroSubtitle;

  /// No description provided for @nationalNumbers.
  ///
  /// In bn, this message translates to:
  /// **'জাতীয় জরুরি নম্বর'**
  String get nationalNumbers;

  /// No description provided for @myContacts.
  ///
  /// In bn, this message translates to:
  /// **'আমার পরিচিতি'**
  String get myContacts;

  /// No description provided for @addCustomContact.
  ///
  /// In bn, this message translates to:
  /// **'নিজের জরুরি পরিচিতি যোগ করুন'**
  String get addCustomContact;

  /// No description provided for @addContact.
  ///
  /// In bn, this message translates to:
  /// **'যোগ করুন'**
  String get addContact;

  /// No description provided for @nameAndNumberRequired.
  ///
  /// In bn, this message translates to:
  /// **'নাম ও নম্বর দিন'**
  String get nameAndNumberRequired;

  /// No description provided for @newContact.
  ///
  /// In bn, this message translates to:
  /// **'নতুন পরিচিতি'**
  String get newContact;

  /// No description provided for @nameLabel.
  ///
  /// In bn, this message translates to:
  /// **'নাম'**
  String get nameLabel;

  /// No description provided for @nameHint.
  ///
  /// In bn, this message translates to:
  /// **'যেমন: ডাক্তার সাহেব'**
  String get nameHint;

  /// No description provided for @phoneLabel.
  ///
  /// In bn, this message translates to:
  /// **'ফোন নম্বর'**
  String get phoneLabel;

  /// No description provided for @phoneHint.
  ///
  /// In bn, this message translates to:
  /// **'০১XXXXXXXXX'**
  String get phoneHint;

  /// No description provided for @phonePrefix.
  ///
  /// In bn, this message translates to:
  /// **'+৮৮ '**
  String get phonePrefix;

  /// No description provided for @categoryLabel.
  ///
  /// In bn, this message translates to:
  /// **'শ্রেণি'**
  String get categoryLabel;

  /// No description provided for @save.
  ///
  /// In bn, this message translates to:
  /// **'সংরক্ষণ করুন'**
  String get save;

  /// No description provided for @notificationsTitle.
  ///
  /// In bn, this message translates to:
  /// **'বিজ্ঞপ্তি'**
  String get notificationsTitle;

  /// No description provided for @noNewMessages.
  ///
  /// In bn, this message translates to:
  /// **'কোন নতুন বার্তা নেই'**
  String get noNewMessages;

  /// No description provided for @justNow.
  ///
  /// In bn, this message translates to:
  /// **'এইমাত্র'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} মিনিট আগে'**
  String minutesAgo(Object count);

  /// No description provided for @hoursAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} ঘণ্টা আগে'**
  String hoursAgo(Object count);

  /// No description provided for @allDivisions.
  ///
  /// In bn, this message translates to:
  /// **'সব'**
  String get allDivisions;

  /// No description provided for @noNumbersInDivision.
  ///
  /// In bn, this message translates to:
  /// **'এই বিভাগে কোনো নম্বর পাওয়া যায়নি'**
  String get noNumbersInDivision;

  /// No description provided for @callTooltip.
  ///
  /// In bn, this message translates to:
  /// **'কল করুন'**
  String get callTooltip;

  /// No description provided for @beaconSentPending.
  ///
  /// In bn, this message translates to:
  /// **'বীকন পাঠানো হয়েছে। {count}টি অপেক্ষমান।'**
  String beaconSentPending(Object count);

  /// No description provided for @willNotifyOnReconnect.
  ///
  /// In bn, this message translates to:
  /// **'{count} জনকে এখনো জানানো যায়নি। অ্যাপ খোলা রাখুন, সিগন্যাল পেলে আবার চেষ্টা হবে।'**
  String willNotifyOnReconnect(Object count);

  /// No description provided for @chatTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI সহায়ক'**
  String get chatTitle;

  /// No description provided for @chatStatusCorpus.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন (তথ্যকোষ)'**
  String get chatStatusCorpus;

  /// No description provided for @chatStatusCloud.
  ///
  /// In bn, this message translates to:
  /// **'ক্লাউড এআই (Gemma 4)'**
  String get chatStatusCloud;

  /// No description provided for @chatStatusLocal.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন এআই (Gemma 4)'**
  String get chatStatusLocal;

  /// No description provided for @chatEmergencyCall.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি কল'**
  String get chatEmergencyCall;

  /// No description provided for @chatLoading.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য প্রস্তুত হচ্ছে...'**
  String get chatLoading;

  /// No description provided for @chatError.
  ///
  /// In bn, this message translates to:
  /// **'ত্রুটি হয়েছে। অনুগ্রহ করে ৯৯৯ এ কল করুন।'**
  String get chatError;

  /// No description provided for @chatThinking.
  ///
  /// In bn, this message translates to:
  /// **'ভাবছি...'**
  String get chatThinking;

  /// No description provided for @chatListening.
  ///
  /// In bn, this message translates to:
  /// **'শুনছি...'**
  String get chatListening;

  /// No description provided for @chatEmptyPrompt.
  ///
  /// In bn, this message translates to:
  /// **'আপনার জরুরি প্রশ্ন বলুন বা লিখুন'**
  String get chatEmptyPrompt;

  /// No description provided for @chatRetry.
  ///
  /// In bn, this message translates to:
  /// **'আবার চেষ্টা করুন'**
  String get chatRetry;

  /// No description provided for @chatCall999.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ কল'**
  String get chatCall999;

  /// No description provided for @chatQuickCards.
  ///
  /// In bn, this message translates to:
  /// **'দ্রুত নির্দেশিকা কার্ড দেখুন'**
  String get chatQuickCards;

  /// No description provided for @chatVoiceInputDisabled.
  ///
  /// In bn, this message translates to:
  /// **'সেটিংসে ভয়েস ইনপুট চালু করুন'**
  String get chatVoiceInputDisabled;

  /// No description provided for @chatTryAgain.
  ///
  /// In bn, this message translates to:
  /// **'আবার চেষ্টা করুন'**
  String get chatTryAgain;

  /// No description provided for @chatSttNoBangla.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোনে বাংলা ভয়েস প্যাক নেই। Google অ্যাপ → সেটিংস → ভয়েস থেকে বাংলা যোগ করুন, অথবা টাইপ করে পাঠান।'**
  String get chatSttNoBangla;

  /// No description provided for @chatSttNetwork.
  ///
  /// In bn, this message translates to:
  /// **'ভয়েস শনাক্তকরণের জন্য ইন্টারনেট দরকার। টাইপ করে পাঠান।'**
  String get chatSttNetwork;

  /// No description provided for @chatSttNoSpeech.
  ///
  /// In bn, this message translates to:
  /// **'কিছু শোনা যায়নি। আবার চেষ্টা করুন।'**
  String get chatSttNoSpeech;

  /// No description provided for @chatSttUnavailable.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোনে ভয়েস শনাক্তকরণ নেই। টাইপ করে পাঠান।'**
  String get chatSttUnavailable;

  /// No description provided for @chatMicPermission.
  ///
  /// In bn, this message translates to:
  /// **'মাইক্রোফোন অনুমতি নেই। সেটিংসে যেতে চাপুন।'**
  String get chatMicPermission;

  /// No description provided for @meshTitle.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন যোগাযোগ'**
  String get meshTitle;

  /// No description provided for @meshDeviceCount.
  ///
  /// In bn, this message translates to:
  /// **'{count} ডিভাইস'**
  String meshDeviceCount(Object count);

  /// No description provided for @meshConnecting.
  ///
  /// In bn, this message translates to:
  /// **'Wi-Fi সংযোগ চালু হচ্ছে...'**
  String get meshConnecting;

  /// No description provided for @meshSearching.
  ///
  /// In bn, this message translates to:
  /// **'কাছের ডিভাইস খোঁজা হচ্ছে...\nWi-Fi চালু রাখুন এবং Shongjog\nব্যবহারকারী কাছে থাকলে এখানে দেখা যাবে।'**
  String get meshSearching;

  /// No description provided for @meshDangerTitle.
  ///
  /// In bn, this message translates to:
  /// **'{name} বিপদে আছেন'**
  String meshDangerTitle(String name);

  /// No description provided for @meshDangerBody.
  ///
  /// In bn, this message translates to:
  /// **'{danger} · {phone}\nঅফলাইন মেশ থেকে পাওয়া, যাচাই করা হয়নি'**
  String meshDangerBody(String danger, String phone);

  /// No description provided for @meshPermissions.
  ///
  /// In bn, this message translates to:
  /// **'Wi-Fi ও অনুমতি প্রয়োজন — সেটিংসে অনুমতি দিন'**
  String get meshPermissions;

  /// No description provided for @meshStartFailed.
  ///
  /// In bn, this message translates to:
  /// **'মেশ সংযোগ শুরু করা যায়নি — Wi-Fi চালু আছে কিনা দেখুন'**
  String get meshStartFailed;

  /// No description provided for @meshRecordingFailed.
  ///
  /// In bn, this message translates to:
  /// **'রেকর্ডিং শুরু করা যায়নি — মাইক্রোফোন অনুমতি দিন'**
  String get meshRecordingFailed;

  /// No description provided for @meshBroadcastAll.
  ///
  /// In bn, this message translates to:
  /// **'সবাইকে পাঠানো হবে'**
  String get meshBroadcastAll;

  /// No description provided for @meshHint.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ লিখুন...'**
  String get meshHint;

  /// No description provided for @meshNoDevice.
  ///
  /// In bn, this message translates to:
  /// **'কোনো ডিভাইস সংযুক্ত নেই — মেসেজ পাঠানো যায়নি'**
  String get meshNoDevice;

  /// No description provided for @meshConnected.
  ///
  /// In bn, this message translates to:
  /// **'সংযুক্ত'**
  String get meshConnected;

  /// No description provided for @meshReconnecting.
  ///
  /// In bn, this message translates to:
  /// **'পুনঃসংযোগ হচ্ছে...'**
  String get meshReconnecting;

  /// No description provided for @meshDisconnected.
  ///
  /// In bn, this message translates to:
  /// **'বিচ্ছিন্ন'**
  String get meshDisconnected;

  /// No description provided for @weatherNoLocation.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান নেই — ডিফল্ট ঢাকা'**
  String get weatherNoLocation;

  /// No description provided for @weatherFallbackLabel.
  ///
  /// In bn, this message translates to:
  /// **'📍 ঢাকা (ডিফল্ট)'**
  String get weatherFallbackLabel;

  /// No description provided for @weatherLocationRetry.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান আবার চেষ্টা করুন'**
  String get weatherLocationRetry;

  /// No description provided for @meshConnectionRequest.
  ///
  /// In bn, this message translates to:
  /// **'নতুন সংযোগের অনুরোধ'**
  String get meshConnectionRequest;

  /// No description provided for @meshWantsToConnect.
  ///
  /// In bn, this message translates to:
  /// **'{name} আপনার সাথে কানেক্ট হতে চাচ্ছে।'**
  String meshWantsToConnect(String name);

  /// No description provided for @meshReject.
  ///
  /// In bn, this message translates to:
  /// **'প্রত্যাখ্যান'**
  String get meshReject;

  /// No description provided for @meshAccept.
  ///
  /// In bn, this message translates to:
  /// **'গ্রহণ করুন'**
  String get meshAccept;

  /// No description provided for @airQualityTitle.
  ///
  /// In bn, this message translates to:
  /// **'বায়ুর গুণমান'**
  String get airQualityTitle;

  /// No description provided for @fetchingData.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য আনা হচ্ছে…'**
  String get fetchingData;

  /// No description provided for @failedToFetchTryAgain.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য আনা যায়নি। আবার চেষ্টা করুন।'**
  String get failedToFetchTryAgain;

  /// No description provided for @airGood.
  ///
  /// In bn, this message translates to:
  /// **'ভালো'**
  String get airGood;

  /// No description provided for @airModerate.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি'**
  String get airModerate;

  /// No description provided for @airUnhealthySensitive.
  ///
  /// In bn, this message translates to:
  /// **'সংবেদনশীলদের জন্য ক্ষতিকর'**
  String get airUnhealthySensitive;

  /// No description provided for @airUnhealthy.
  ///
  /// In bn, this message translates to:
  /// **'ক্ষতিকর'**
  String get airUnhealthy;

  /// No description provided for @airVeryUnhealthy.
  ///
  /// In bn, this message translates to:
  /// **'অত্যন্ত ক্ষতিকর'**
  String get airVeryUnhealthy;

  /// No description provided for @marineTitle.
  ///
  /// In bn, this message translates to:
  /// **'সমুদ্রের উত্তালতা'**
  String get marineTitle;

  /// No description provided for @meter.
  ///
  /// In bn, this message translates to:
  /// **'মিটার'**
  String get meter;

  /// No description provided for @waveCalm.
  ///
  /// In bn, this message translates to:
  /// **'শান্ত'**
  String get waveCalm;

  /// No description provided for @waveModerate.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি'**
  String get waveModerate;

  /// No description provided for @waveRough.
  ///
  /// In bn, this message translates to:
  /// **'অস্থির'**
  String get waveRough;

  /// No description provided for @waveVeryRough.
  ///
  /// In bn, this message translates to:
  /// **'অত্যন্ত অস্থির'**
  String get waveVeryRough;

  /// No description provided for @locCoxsBazar.
  ///
  /// In bn, this message translates to:
  /// **'কক্সবাজার'**
  String get locCoxsBazar;

  /// No description provided for @locChattogram.
  ///
  /// In bn, this message translates to:
  /// **'চট্টগ্রাম'**
  String get locChattogram;

  /// No description provided for @locBhola.
  ///
  /// In bn, this message translates to:
  /// **'ভোলা'**
  String get locBhola;

  /// No description provided for @locPatuakhali.
  ///
  /// In bn, this message translates to:
  /// **'পটুয়াখালী'**
  String get locPatuakhali;

  /// No description provided for @locSundarbans.
  ///
  /// In bn, this message translates to:
  /// **'সুন্দরবন'**
  String get locSundarbans;

  /// No description provided for @locTeknaf.
  ///
  /// In bn, this message translates to:
  /// **'টেকনাফ'**
  String get locTeknaf;

  /// No description provided for @dayMon.
  ///
  /// In bn, this message translates to:
  /// **'সোম'**
  String get dayMon;

  /// No description provided for @dayTue.
  ///
  /// In bn, this message translates to:
  /// **'মঙ্গল'**
  String get dayTue;

  /// No description provided for @dayWed.
  ///
  /// In bn, this message translates to:
  /// **'বুধ'**
  String get dayWed;

  /// No description provided for @dayThu.
  ///
  /// In bn, this message translates to:
  /// **'বৃহ'**
  String get dayThu;

  /// No description provided for @dayFri.
  ///
  /// In bn, this message translates to:
  /// **'শুক্র'**
  String get dayFri;

  /// No description provided for @daySat.
  ///
  /// In bn, this message translates to:
  /// **'শনি'**
  String get daySat;

  /// No description provided for @daySun.
  ///
  /// In bn, this message translates to:
  /// **'রবি'**
  String get daySun;

  /// No description provided for @splashTagline1.
  ///
  /// In bn, this message translates to:
  /// **'সঙ্গী — Food · Rescue · Community'**
  String get splashTagline1;

  /// No description provided for @splashTagline2.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সঙ্গী'**
  String get splashTagline2;

  /// No description provided for @meshIncomingCall.
  ///
  /// In bn, this message translates to:
  /// **'ইনকামিং কল...'**
  String get meshIncomingCall;

  /// No description provided for @meshCalling.
  ///
  /// In bn, this message translates to:
  /// **'কল করা হচ্ছে...'**
  String get meshCalling;

  /// No description provided for @meshRejectCall.
  ///
  /// In bn, this message translates to:
  /// **'প্রত্যাখ্যান'**
  String get meshRejectCall;

  /// No description provided for @meshAcceptCall.
  ///
  /// In bn, this message translates to:
  /// **'গ্রহণ'**
  String get meshAcceptCall;

  /// No description provided for @meshMute.
  ///
  /// In bn, this message translates to:
  /// **'মিউট'**
  String get meshMute;

  /// No description provided for @meshMuted.
  ///
  /// In bn, this message translates to:
  /// **'মিউটেড'**
  String get meshMuted;

  /// No description provided for @meshEndCall.
  ///
  /// In bn, this message translates to:
  /// **'শেষ করুন'**
  String get meshEndCall;

  /// No description provided for @meshSpeaker.
  ///
  /// In bn, this message translates to:
  /// **'স্পিকার'**
  String get meshSpeaker;

  /// No description provided for @meshEarpiece.
  ///
  /// In bn, this message translates to:
  /// **'ইয়ারপিস'**
  String get meshEarpiece;

  /// No description provided for @triageRestart.
  ///
  /// In bn, this message translates to:
  /// **'পুনরায় শুরু'**
  String get triageRestart;

  /// No description provided for @triageQuestion.
  ///
  /// In bn, this message translates to:
  /// **'প্রশ্ন {num} / {total}'**
  String triageQuestion(String num, String total);

  /// No description provided for @triageYes.
  ///
  /// In bn, this message translates to:
  /// **'হ্যাঁ'**
  String get triageYes;

  /// No description provided for @triageNo.
  ///
  /// In bn, this message translates to:
  /// **'না'**
  String get triageNo;

  /// No description provided for @triageCall999.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ কল করুন'**
  String get triageCall999;

  /// No description provided for @triageCalling999.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ কল করুন — ফোন অ্যাপে ডায়াল করুন'**
  String get triageCalling999;

  /// No description provided for @shelterTitle.
  ///
  /// In bn, this message translates to:
  /// **'আশ্রয় ও মানচিত্র'**
  String get shelterTitle;

  /// No description provided for @shelterSearchTooltip.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্রে খুঁজুন'**
  String get shelterSearchTooltip;

  /// No description provided for @shelterClearRoute.
  ///
  /// In bn, this message translates to:
  /// **'রুট মুছুন'**
  String get shelterClearRoute;

  /// No description provided for @shelterOfflineBanner.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন'**
  String get shelterOfflineBanner;

  /// No description provided for @shelterMapView.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্র'**
  String get shelterMapView;

  /// No description provided for @shelterListView.
  ///
  /// In bn, this message translates to:
  /// **'তালিকা'**
  String get shelterListView;

  /// No description provided for @shelterZoomIn.
  ///
  /// In bn, this message translates to:
  /// **'জুম ইন'**
  String get shelterZoomIn;

  /// No description provided for @shelterZoomOut.
  ///
  /// In bn, this message translates to:
  /// **'জুম আউট'**
  String get shelterZoomOut;

  /// No description provided for @shelterDistLabel.
  ///
  /// In bn, this message translates to:
  /// **'দূরত্ব'**
  String get shelterDistLabel;

  /// No description provided for @shelterCapacityLabel.
  ///
  /// In bn, this message translates to:
  /// **'ধারণক্ষমতা'**
  String get shelterCapacityLabel;

  /// No description provided for @shelterPeopleUnit.
  ///
  /// In bn, this message translates to:
  /// **'জন'**
  String get shelterPeopleUnit;

  /// No description provided for @shelterSource.
  ///
  /// In bn, this message translates to:
  /// **'উৎস'**
  String get shelterSource;

  /// No description provided for @shelterApproved.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদিত'**
  String get shelterApproved;

  /// No description provided for @shelterAddress.
  ///
  /// In bn, this message translates to:
  /// **'ঠিকানা'**
  String get shelterAddress;

  /// No description provided for @shelterLandmark.
  ///
  /// In bn, this message translates to:
  /// **'ল্যান্ডমার্ক'**
  String get shelterLandmark;

  /// No description provided for @shelterDesc.
  ///
  /// In bn, this message translates to:
  /// **'বিবরণ'**
  String get shelterDesc;

  /// No description provided for @shelterCapacityCount.
  ///
  /// In bn, this message translates to:
  /// **'ধারণক্ষমতা: {count} জন'**
  String shelterCapacityCount(String count);

  /// No description provided for @shelterFindingRoute.
  ///
  /// In bn, this message translates to:
  /// **'রুট খুঁজছি...'**
  String get shelterFindingRoute;

  /// No description provided for @shelterDetails.
  ///
  /// In bn, this message translates to:
  /// **'বিস্তারিত'**
  String get shelterDetails;

  /// No description provided for @shelterNoData.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোনে এখনো যাচাই করা আশ্রয়কেন্দ্রের তালিকা নেই।'**
  String get shelterNoData;

  /// No description provided for @shelterAskLocal.
  ///
  /// In bn, this message translates to:
  /// **'কোথায় যাবেন, তা আপনার ইউনিয়ন পরিষদ বা সিপিপি স্বেচ্ছাসেবকের কাছে জেনে নিন। তাদের না পেলে ৯৯৯ বা ৩৩৩ নম্বরে ফোন করুন।'**
  String get shelterAskLocal;

  /// No description provided for @shelterSearchMap.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্রে জায়গা খুঁজুন'**
  String get shelterSearchMap;

  /// No description provided for @shelterMapResultsNote.
  ///
  /// In bn, this message translates to:
  /// **'এগুলো ওপেনস্ট্রিটম্যাপের খোঁজের ফল, সরকারি আশ্রয়কেন্দ্রের তালিকা নয়।'**
  String get shelterMapResultsNote;

  /// No description provided for @summaryEmpty.
  ///
  /// In bn, this message translates to:
  /// **'সারাংশ করার মতো কোনো তথ্য এখনো নেই। এআই-কে প্রশ্ন করলে বা নিজের অবস্থা জানালে এখানে সারাংশ তৈরি করা যাবে।'**
  String get summaryEmpty;

  /// No description provided for @shelterBriefLoading.
  ///
  /// In bn, this message translates to:
  /// **'এই শেল্টারের তথ্য লোড হচ্ছে।'**
  String get shelterBriefLoading;

  /// No description provided for @shelterBriefDistance.
  ///
  /// In bn, this message translates to:
  /// **'{name} আপনার অবস্থান থেকে {dist} কিমি দূরে।'**
  String shelterBriefDistance(Object dist, Object name);

  /// No description provided for @shelterBriefCapacity.
  ///
  /// In bn, this message translates to:
  /// **' ধারণক্ষমতা {count} জন।'**
  String shelterBriefCapacity(Object count);

  /// No description provided for @shelterKm.
  ///
  /// In bn, this message translates to:
  /// **'কিমি'**
  String get shelterKm;

  /// No description provided for @shelterSearchHint.
  ///
  /// In bn, this message translates to:
  /// **'এলাকা, হাসপাতাল বা থানা খুঁজুন'**
  String get shelterSearchHint;

  /// No description provided for @shelterSelectDistrict.
  ///
  /// In bn, this message translates to:
  /// **'জেলা নির্বাচন করুন'**
  String get shelterSelectDistrict;

  /// No description provided for @shelterAllDistricts.
  ///
  /// In bn, this message translates to:
  /// **'সব জেলা'**
  String get shelterAllDistricts;

  /// No description provided for @shelterMyLocation.
  ///
  /// In bn, this message translates to:
  /// **'আমার অবস্থান'**
  String get shelterMyLocation;

  /// No description provided for @shelterLocationUnavailable.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান পাওয়া যায়নি। জিপিএস চালু করুন।'**
  String get shelterLocationUnavailable;

  /// No description provided for @shelterSearchEmpty.
  ///
  /// In bn, this message translates to:
  /// **'কোনো আশ্রয়কেন্দ্র পাওয়া যায়নি'**
  String get shelterSearchEmpty;

  /// No description provided for @shelterNearest3.
  ///
  /// In bn, this message translates to:
  /// **'নিকটতম ৩টি'**
  String get shelterNearest3;

  /// No description provided for @chatReadAloud.
  ///
  /// In bn, this message translates to:
  /// **'পড়ুন'**
  String get chatReadAloud;

  /// No description provided for @chatPathCloud.
  ///
  /// In bn, this message translates to:
  /// **'ক্লাউড'**
  String get chatPathCloud;

  /// No description provided for @chatPathDevice.
  ///
  /// In bn, this message translates to:
  /// **'ডিভাইস'**
  String get chatPathDevice;

  /// No description provided for @chatPathCorpus.
  ///
  /// In bn, this message translates to:
  /// **'উৎস থেকে নেওয়া তথ্য'**
  String get chatPathCorpus;

  /// No description provided for @chatPathCanned.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯'**
  String get chatPathCanned;

  /// No description provided for @meshDeleteChatHistory.
  ///
  /// In bn, this message translates to:
  /// **'চ্যাট ইতিহাস মুছুন?'**
  String get meshDeleteChatHistory;

  /// No description provided for @meshDeleteChatBody.
  ///
  /// In bn, this message translates to:
  /// **'\"{peer}\" এর সাথে সব মেসেজ মুছে ফেলা হবে। এই কাজ পূর্বাবস্থায় ফেরানো যাবে না।'**
  String meshDeleteChatBody(String peer);

  /// No description provided for @meshDeleteChatDone.
  ///
  /// In bn, this message translates to:
  /// **'চ্যাট ইতিহাস মুছে ফেলা হয়েছে'**
  String get meshDeleteChatDone;

  /// No description provided for @meshDeleteChatButton.
  ///
  /// In bn, this message translates to:
  /// **'মুছুন'**
  String get meshDeleteChatButton;

  /// No description provided for @meshSendMessageFailed.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ পাঠানো যায়নি। অন্য ফোনটি এখনো যুক্ত আছে কি না দেখুন।'**
  String get meshSendMessageFailed;

  /// No description provided for @meshSendMediaFailed.
  ///
  /// In bn, this message translates to:
  /// **'ছবি বা রেকর্ডিং পাঠানো যায়নি। অন্য ফোনটি এখনো যুক্ত আছে কি না দেখুন।'**
  String get meshSendMediaFailed;

  /// No description provided for @meshCallTooltip.
  ///
  /// In bn, this message translates to:
  /// **'ভয়েস কল'**
  String get meshCallTooltip;

  /// No description provided for @meshDeleteChatMenu.
  ///
  /// In bn, this message translates to:
  /// **'চ্যাট ইতিহাস মুছুন'**
  String get meshDeleteChatMenu;

  /// No description provided for @meshEmptyChat.
  ///
  /// In bn, this message translates to:
  /// **'কোনো মেসেজ নেই\n\"{peer}\" এর সাথে কথা বলুন'**
  String meshEmptyChat(String peer);

  /// No description provided for @meshInputHint.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ লিখুন...'**
  String get meshInputHint;

  /// No description provided for @meshHopCount.
  ///
  /// In bn, this message translates to:
  /// **'↻ {count} হপ'**
  String meshHopCount(String count);

  /// No description provided for @meshSendImage.
  ///
  /// In bn, this message translates to:
  /// **'ছবি পাঠান'**
  String get meshSendImage;

  /// No description provided for @meshSendVideo.
  ///
  /// In bn, this message translates to:
  /// **'ভিডিও পাঠান'**
  String get meshSendVideo;

  /// No description provided for @meshImageMissing.
  ///
  /// In bn, this message translates to:
  /// **'ছবি পাওয়া যায়নি'**
  String get meshImageMissing;

  /// No description provided for @meshImageLoadError.
  ///
  /// In bn, this message translates to:
  /// **'ছবি লোড হয়নি'**
  String get meshImageLoadError;

  /// No description provided for @meshVideoMissing.
  ///
  /// In bn, this message translates to:
  /// **'ভিডিও পাওয়া যায়নি'**
  String get meshVideoMissing;

  /// No description provided for @meshVideoBadge.
  ///
  /// In bn, this message translates to:
  /// **'ভিডিও'**
  String get meshVideoBadge;

  /// No description provided for @meshVideoLoadError.
  ///
  /// In bn, this message translates to:
  /// **'ভিডিও লোড হয়নি'**
  String get meshVideoLoadError;

  /// No description provided for @meshRescanTooltip.
  ///
  /// In bn, this message translates to:
  /// **'পুনরায় স্ক্যান করুন'**
  String get meshRescanTooltip;

  /// No description provided for @meshRescanning.
  ///
  /// In bn, this message translates to:
  /// **'আবার স্ক্যান করা হচ্ছে...'**
  String get meshRescanning;

  /// No description provided for @meshConnectingStatus.
  ///
  /// In bn, this message translates to:
  /// **'সংযোগ করা হচ্ছে...'**
  String get meshConnectingStatus;

  /// No description provided for @meshConnectFailed.
  ///
  /// In bn, this message translates to:
  /// **'সংযোগ ব্যর্থ হয়েছে'**
  String get meshConnectFailed;

  /// No description provided for @meshOfflineContact.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন'**
  String get meshOfflineContact;

  /// No description provided for @emergencyCloseTooltip.
  ///
  /// In bn, this message translates to:
  /// **'বাতিল'**
  String get emergencyCloseTooltip;

  /// No description provided for @emergencyCallTitle.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি কল'**
  String get emergencyCallTitle;

  /// No description provided for @emergencyCallNumber.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯'**
  String get emergencyCallNumber;

  /// No description provided for @emergencySlideInstruction.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সেবায় কল করতে ডানে স্লাইড করুন'**
  String get emergencySlideInstruction;

  /// No description provided for @emergencySendSos.
  ///
  /// In bn, this message translates to:
  /// **'পরিবর্তে SOS পাঠান'**
  String get emergencySendSos;

  /// No description provided for @emergencySlideRelease.
  ///
  /// In bn, this message translates to:
  /// **'ছেড়ে দিন'**
  String get emergencySlideRelease;

  /// No description provided for @emergencySlideHint.
  ///
  /// In bn, this message translates to:
  /// **'ডানে স্লাইড করুন'**
  String get emergencySlideHint;

  /// No description provided for @emergencyCallButton.
  ///
  /// In bn, this message translates to:
  /// **'কল করুন'**
  String get emergencyCallButton;

  /// No description provided for @emergencyCallFallback.
  ///
  /// In bn, this message translates to:
  /// **'কে কল করুন বা ৯৯৯।'**
  String get emergencyCallFallback;

  /// No description provided for @sosReportTitle.
  ///
  /// In bn, this message translates to:
  /// **'SOS রিপোর্ট'**
  String get sosReportTitle;

  /// No description provided for @sosDescribeHeading.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি অবস্থা বর্ণনা করুন'**
  String get sosDescribeHeading;

  /// No description provided for @sosDescribeHint.
  ///
  /// In bn, this message translates to:
  /// **'কী হয়েছে, কোথায়, কে আহত...'**
  String get sosDescribeHint;

  /// No description provided for @sosAiTooltip.
  ///
  /// In bn, this message translates to:
  /// **'AI দিয়ে গঠন করুন'**
  String get sosAiTooltip;

  /// No description provided for @sosStructuredHeading.
  ///
  /// In bn, this message translates to:
  /// **'গঠিত রিপোর্ট'**
  String get sosStructuredHeading;

  /// No description provided for @sosFieldLocation.
  ///
  /// In bn, this message translates to:
  /// **'স্থান (Location)'**
  String get sosFieldLocation;

  /// No description provided for @sosFieldLocationHint.
  ///
  /// In bn, this message translates to:
  /// **'এলাকা/ঠিকানা'**
  String get sosFieldLocationHint;

  /// No description provided for @sosFieldHazard.
  ///
  /// In bn, this message translates to:
  /// **'ধরন (Hazard)'**
  String get sosFieldHazard;

  /// No description provided for @sosFieldHazardHint.
  ///
  /// In bn, this message translates to:
  /// **'বন্যা/অগ্নিকাণ্ড/সাপ/...'**
  String get sosFieldHazardHint;

  /// No description provided for @sosFieldInjured.
  ///
  /// In bn, this message translates to:
  /// **'আহতের সংখ্যা'**
  String get sosFieldInjured;

  /// No description provided for @sosFieldInjuredHint.
  ///
  /// In bn, this message translates to:
  /// **'০'**
  String get sosFieldInjuredHint;

  /// No description provided for @sosFieldInjury.
  ///
  /// In bn, this message translates to:
  /// **'আঘাতের বিবরণ'**
  String get sosFieldInjury;

  /// No description provided for @sosFieldInjuryHint.
  ///
  /// In bn, this message translates to:
  /// **'কী ধরনের আঘাত'**
  String get sosFieldInjuryHint;

  /// No description provided for @sosFieldUrgent.
  ///
  /// In bn, this message translates to:
  /// **'তাৎক্ষণিক প্রয়োজন'**
  String get sosFieldUrgent;

  /// No description provided for @sosFieldUrgentHint.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাম্বুলেন্স/উদ্ধার/চিকিৎসা'**
  String get sosFieldUrgentHint;

  /// No description provided for @sosFieldAccess.
  ///
  /// In bn, this message translates to:
  /// **'প্রবেশপথ তথ্য'**
  String get sosFieldAccess;

  /// No description provided for @sosFieldAccessHint.
  ///
  /// In bn, this message translates to:
  /// **'রাস্তা/ল্যান্ডমার্ক/বাধা'**
  String get sosFieldAccessHint;

  /// No description provided for @sosSmsPreview.
  ///
  /// In bn, this message translates to:
  /// **'SMS প্রিভিউ'**
  String get sosSmsPreview;

  /// No description provided for @sosCall999Button.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ কল করুন'**
  String get sosCall999Button;

  /// No description provided for @sosEmptyInputError.
  ///
  /// In bn, this message translates to:
  /// **'আগে অবস্থা বর্ণনা লিখুন।'**
  String get sosEmptyInputError;

  /// No description provided for @sosModelNotReady.
  ///
  /// In bn, this message translates to:
  /// **'মডেল লোড করা নেই — নিজে পূরণ করুন।'**
  String get sosModelNotReady;

  /// No description provided for @sosAiFailed.
  ///
  /// In bn, this message translates to:
  /// **'AI গঠন করতে পারেনি — নিজে পূরণ করুন।'**
  String get sosAiFailed;

  /// No description provided for @sosAiSuccess.
  ///
  /// In bn, this message translates to:
  /// **'AI দিয়ে গঠন সম্পন্ন — যাচাই করুন।'**
  String get sosAiSuccess;

  /// No description provided for @sosSentOk.
  ///
  /// In bn, this message translates to:
  /// **'SOS মেসেজ পাঠানো হয়েছে ({count}টি নম্বরে)। ৯৯৯ মেসেজ না-ও দেখতে পারে — এখনই কল করুন।'**
  String sosSentOk(String count);

  /// No description provided for @smsHandedOff.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ লেখা আছে। এখন \"পাঠান\" চাপুন।'**
  String get smsHandedOff;

  /// No description provided for @emergencyDialFailed.
  ///
  /// In bn, this message translates to:
  /// **'কল করা গেল না। ফোনের কল অ্যাপ খুলে ৯৯৯ চাপুন।'**
  String get emergencyDialFailed;

  /// No description provided for @permissionAllow.
  ///
  /// In bn, this message translates to:
  /// **'অনুমতি দিন'**
  String get permissionAllow;

  /// No description provided for @sosSendFailed.
  ///
  /// In bn, this message translates to:
  /// **'SOS পাঠানো যায়নি — এখনই ৯৯৯ কল করুন।'**
  String get sosSendFailed;

  /// No description provided for @quickCardsTitle.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সহায়তা কার্ড'**
  String get quickCardsTitle;

  /// No description provided for @quickCardsSearchHint.
  ///
  /// In bn, this message translates to:
  /// **'খুঁজুন: অরএস, সাপের কামড়, বন্যা...'**
  String get quickCardsSearchHint;

  /// No description provided for @adminLogoutTitle.
  ///
  /// In bn, this message translates to:
  /// **'লগআউট করবেন?'**
  String get adminLogoutTitle;

  /// No description provided for @adminLogoutBody.
  ///
  /// In bn, this message translates to:
  /// **'আপনি কি অ্যাডমিন প্যানেল থেকে বের হতে চান?'**
  String get adminLogoutBody;

  /// No description provided for @adminLogoutButton.
  ///
  /// In bn, this message translates to:
  /// **'লগআউট'**
  String get adminLogoutButton;

  /// No description provided for @adminTileOpen.
  ///
  /// In bn, this message translates to:
  /// **'বিস্তারিত'**
  String get adminTileOpen;

  /// No description provided for @adminPanelTitle.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন প্যানেল'**
  String get adminPanelTitle;

  /// No description provided for @adminTabDashboard.
  ///
  /// In bn, this message translates to:
  /// **'ড্যাশবোর্ড'**
  String get adminTabDashboard;

  /// No description provided for @adminTabUsers.
  ///
  /// In bn, this message translates to:
  /// **'ব্যবহারকারী'**
  String get adminTabUsers;

  /// No description provided for @adminTabCampaigns.
  ///
  /// In bn, this message translates to:
  /// **'অভিযান অনুরোধ'**
  String get adminTabCampaigns;

  /// No description provided for @adminTabBroadcast.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা ব্রডকাস্ট'**
  String get adminTabBroadcast;

  /// No description provided for @adminStatUsers.
  ///
  /// In bn, this message translates to:
  /// **'মোট ব্যবহারকারী'**
  String get adminStatUsers;

  /// No description provided for @adminStatOffline.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন সেশন'**
  String get adminStatOffline;

  /// No description provided for @adminStatMesh.
  ///
  /// In bn, this message translates to:
  /// **'কাছের ফোন'**
  String get adminStatMesh;

  /// No description provided for @adminNoDevices.
  ///
  /// In bn, this message translates to:
  /// **'কোনো সংযুক্ত ডিভাইস নেই'**
  String get adminNoDevices;

  /// No description provided for @adminUnknownDevice.
  ///
  /// In bn, this message translates to:
  /// **'অজ্ঞাত ডিভাইস'**
  String get adminUnknownDevice;

  /// No description provided for @adminDeviceOnline.
  ///
  /// In bn, this message translates to:
  /// **'অনলাইন'**
  String get adminDeviceOnline;

  /// No description provided for @adminDeviceOffline.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন'**
  String get adminDeviceOffline;

  /// No description provided for @adminDeviceNearby.
  ///
  /// In bn, this message translates to:
  /// **'কাছাকাছি'**
  String get adminDeviceNearby;

  /// No description provided for @adminDeviceAdmin.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন'**
  String get adminDeviceAdmin;

  /// No description provided for @adminDeviceNeverSeen.
  ///
  /// In bn, this message translates to:
  /// **'কখনো যুক্ত হয়নি'**
  String get adminDeviceNeverSeen;

  /// No description provided for @adminNoCampaigns.
  ///
  /// In bn, this message translates to:
  /// **'কোনো অভিযান অনুরোধ নেই'**
  String get adminNoCampaigns;

  /// No description provided for @adminDetailUser.
  ///
  /// In bn, this message translates to:
  /// **'ব্যবহারকারী'**
  String get adminDetailUser;

  /// No description provided for @adminDetailPhone.
  ///
  /// In bn, this message translates to:
  /// **'ফোন'**
  String get adminDetailPhone;

  /// No description provided for @adminDetailAddress.
  ///
  /// In bn, this message translates to:
  /// **'ঠিকানা'**
  String get adminDetailAddress;

  /// No description provided for @adminDetailLandmark.
  ///
  /// In bn, this message translates to:
  /// **'ল্যান্ডমার্ক'**
  String get adminDetailLandmark;

  /// No description provided for @adminDetailCoords.
  ///
  /// In bn, this message translates to:
  /// **'স্থানাঙ্ক'**
  String get adminDetailCoords;

  /// No description provided for @adminDetailTime.
  ///
  /// In bn, this message translates to:
  /// **'সময়'**
  String get adminDetailTime;

  /// No description provided for @adminDetailDesc.
  ///
  /// In bn, this message translates to:
  /// **'বিবরণ'**
  String get adminDetailDesc;

  /// No description provided for @adminDetailNotes.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন নোট'**
  String get adminDetailNotes;

  /// No description provided for @adminRejectLabel.
  ///
  /// In bn, this message translates to:
  /// **'প্রত্যাখ্যাত'**
  String get adminRejectLabel;

  /// No description provided for @adminApproveLabel.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদন'**
  String get adminApproveLabel;

  /// No description provided for @adminApproveSuccess.
  ///
  /// In bn, this message translates to:
  /// **'{type} অনুমোদিত — মানচিত্রে যোগ করা হয়েছে'**
  String adminApproveSuccess(String type);

  /// No description provided for @adminCloseButton.
  ///
  /// In bn, this message translates to:
  /// **'বন্ধ করুন'**
  String get adminCloseButton;

  /// No description provided for @adminProximityNotified.
  ///
  /// In bn, this message translates to:
  /// **'নিকটস্থ ব্যবহারকারীদের বিজ্ঞপ্তি পাঠানো হয়েছে'**
  String get adminProximityNotified;

  /// No description provided for @adminNotesHint.
  ///
  /// In bn, this message translates to:
  /// **'নোট লিখুন...'**
  String get adminNotesHint;

  /// No description provided for @adminBroadcastSuccess.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা পাঠানো হয়েছে'**
  String get adminBroadcastSuccess;

  /// No description provided for @adminBroadcastQueued.
  ///
  /// In bn, this message translates to:
  /// **'এখনো পৌঁছায়নি। ইন্টারনেট ফিরলে বার্তাটি পাঠানো হবে।'**
  String get adminBroadcastQueued;

  /// No description provided for @adminBroadcastFailed.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা পাঠানো যায়নি। কেউ এটি পায়নি।'**
  String get adminBroadcastFailed;

  /// No description provided for @adminBroadcastSection.
  ///
  /// In bn, this message translates to:
  /// **'গ্লোবাল ব্রডকাস্ট'**
  String get adminBroadcastSection;

  /// No description provided for @adminBroadcastSubtitle.
  ///
  /// In bn, this message translates to:
  /// **'সব ব্যবহারকারীকে একটি বার্তা পাঠান'**
  String get adminBroadcastSubtitle;

  /// No description provided for @adminBroadcastHint.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা লিখুন…'**
  String get adminBroadcastHint;

  /// No description provided for @adminBroadcastButton.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা পাঠান'**
  String get adminBroadcastButton;

  /// No description provided for @adminLoginError.
  ///
  /// In bn, this message translates to:
  /// **'ভুল ইমেইল অথবা পাসওয়ার্ড।'**
  String get adminLoginError;

  /// No description provided for @adminLoginNotAdmin.
  ///
  /// In bn, this message translates to:
  /// **'এই অ্যাকাউন্টের অ্যাডমিন অনুমতি নেই।'**
  String get adminLoginNotAdmin;

  /// No description provided for @adminLoginOffline.
  ///
  /// In bn, this message translates to:
  /// **'সার্ভারে পৌঁছানো যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।'**
  String get adminLoginOffline;

  /// No description provided for @adminLoginTitle.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন লগইন'**
  String get adminLoginTitle;

  /// No description provided for @adminLoginHeading.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন প্যানেল প্রবেশাধিকার'**
  String get adminLoginHeading;

  /// No description provided for @adminLoginSubtitle.
  ///
  /// In bn, this message translates to:
  /// **'অনুগ্রহ করে আপনার সঠিক পরিচয় পত্র প্রদান করুন।'**
  String get adminLoginSubtitle;

  /// No description provided for @adminUsernameLabel.
  ///
  /// In bn, this message translates to:
  /// **'ইমেইল'**
  String get adminUsernameLabel;

  /// No description provided for @adminUsernameValidator.
  ///
  /// In bn, this message translates to:
  /// **'ইমেইল লিখুন'**
  String get adminUsernameValidator;

  /// No description provided for @adminPasswordLabel.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড'**
  String get adminPasswordLabel;

  /// No description provided for @adminPasswordValidator.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড লিখুন'**
  String get adminPasswordValidator;

  /// No description provided for @adminLoginButton.
  ///
  /// In bn, this message translates to:
  /// **'প্রবেশ করুন'**
  String get adminLoginButton;

  /// No description provided for @mapPickerTitle.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্রে অবস্থান নির্বাচন'**
  String get mapPickerTitle;

  /// No description provided for @mapPickerSearchHint.
  ///
  /// In bn, this message translates to:
  /// **'এলাকা খুঁজুন (যেমন: ঢাকা, চট্টগ্রাম)'**
  String get mapPickerSearchHint;

  /// No description provided for @mapPickerZoomIn.
  ///
  /// In bn, this message translates to:
  /// **'জুম ইন'**
  String get mapPickerZoomIn;

  /// No description provided for @mapPickerZoomOut.
  ///
  /// In bn, this message translates to:
  /// **'জুম আউট'**
  String get mapPickerZoomOut;

  /// No description provided for @mapPickerMyLocation.
  ///
  /// In bn, this message translates to:
  /// **'আমার অবস্থান'**
  String get mapPickerMyLocation;

  /// No description provided for @mapPickerInstruction.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্রে যেকোনো স্থানে ট্যাপ করে পিন দিন'**
  String get mapPickerInstruction;

  /// No description provided for @mapPickerConfirm.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান নিশ্চিত করুন'**
  String get mapPickerConfirm;

  /// No description provided for @profileGenderLabel.
  ///
  /// In bn, this message translates to:
  /// **'লিঙ্গ'**
  String get profileGenderLabel;

  /// No description provided for @profileGenderMale.
  ///
  /// In bn, this message translates to:
  /// **'পুরুষ'**
  String get profileGenderMale;

  /// No description provided for @profileGenderFemale.
  ///
  /// In bn, this message translates to:
  /// **'মহিলা'**
  String get profileGenderFemale;

  /// No description provided for @profileHealthConditions.
  ///
  /// In bn, this message translates to:
  /// **'স্বাস্থ্যগত অবস্থা'**
  String get profileHealthConditions;

  /// No description provided for @profilePregnant.
  ///
  /// In bn, this message translates to:
  /// **'গর্ভবতী'**
  String get profilePregnant;

  /// No description provided for @profileDisabled.
  ///
  /// In bn, this message translates to:
  /// **'প্রতিবন্ধী'**
  String get profileDisabled;

  /// No description provided for @profileElderly.
  ///
  /// In bn, this message translates to:
  /// **'বয়স্ক'**
  String get profileElderly;

  /// No description provided for @profileChildrenPresent.
  ///
  /// In bn, this message translates to:
  /// **'শিশু আছে'**
  String get profileChildrenPresent;

  /// No description provided for @profileDisasterProne.
  ///
  /// In bn, this message translates to:
  /// **'দুর্যোগ-প্রবণ এলাকা'**
  String get profileDisasterProne;

  /// No description provided for @profileSaveSuccess.
  ///
  /// In bn, this message translates to:
  /// **'প্রোফাইল সংরক্ষিত হয়েছে'**
  String get profileSaveSuccess;

  /// No description provided for @profileDefaultName.
  ///
  /// In bn, this message translates to:
  /// **'ব্যবহারকারী'**
  String get profileDefaultName;

  /// No description provided for @profileNoLocation.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান নেই'**
  String get profileNoLocation;

  /// No description provided for @profileLocationLoading.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান লোড হচ্ছে...'**
  String get profileLocationLoading;

  /// No description provided for @profileTitle.
  ///
  /// In bn, this message translates to:
  /// **'প্রোফাইল'**
  String get profileTitle;

  /// No description provided for @profileGallery.
  ///
  /// In bn, this message translates to:
  /// **'গ্যালারি'**
  String get profileGallery;

  /// No description provided for @profileCamera.
  ///
  /// In bn, this message translates to:
  /// **'ক্যামেরা'**
  String get profileCamera;

  /// No description provided for @profileDeletePhotoTitle.
  ///
  /// In bn, this message translates to:
  /// **'ছবি মুছুন?'**
  String get profileDeletePhotoTitle;

  /// No description provided for @profileDeletePhotoBody.
  ///
  /// In bn, this message translates to:
  /// **'প্রোফাইল থেকে ছবি সরিয়ে ফেলবে।'**
  String get profileDeletePhotoBody;

  /// No description provided for @profileRemovePhoto.
  ///
  /// In bn, this message translates to:
  /// **'ছবি মুছুন'**
  String get profileRemovePhoto;

  /// No description provided for @profileDistrict.
  ///
  /// In bn, this message translates to:
  /// **'জেলা'**
  String get profileDistrict;

  /// No description provided for @profileDistrictHint.
  ///
  /// In bn, this message translates to:
  /// **'বিভাগ ও জেলা নির্বাচন করুন'**
  String get profileDistrictHint;

  /// No description provided for @profileEnterName.
  ///
  /// In bn, this message translates to:
  /// **'নাম লিখুন'**
  String get profileEnterName;

  /// No description provided for @modelStatusNotDownloaded.
  ///
  /// In bn, this message translates to:
  /// **'ডাউনলোড প্রয়োজন'**
  String get modelStatusNotDownloaded;

  /// No description provided for @modelStatusDownloading.
  ///
  /// In bn, this message translates to:
  /// **'ডাউনলোড হচ্ছে {progress}'**
  String modelStatusDownloading(String progress);

  /// No description provided for @modelStatusReady.
  ///
  /// In bn, this message translates to:
  /// **'প্রস্তুত'**
  String get modelStatusReady;

  /// No description provided for @modelStatusLoading.
  ///
  /// In bn, this message translates to:
  /// **'প্রস্তুত হচ্ছে...'**
  String get modelStatusLoading;

  /// No description provided for @modelStatusFailed.
  ///
  /// In bn, this message translates to:
  /// **'ব্যর্থ'**
  String get modelStatusFailed;

  /// No description provided for @modelE2bSize.
  ///
  /// In bn, this message translates to:
  /// **'~২.৫ GB'**
  String get modelE2bSize;

  /// No description provided for @modelE2bDesc.
  ///
  /// In bn, this message translates to:
  /// **'হালকা ও দ্রুত। সব ডিভাইসে কাজ করবে।'**
  String get modelE2bDesc;

  /// No description provided for @modelE4bSize.
  ///
  /// In bn, this message translates to:
  /// **'~৩.৫ GB'**
  String get modelE4bSize;

  /// No description provided for @modelE4bDesc.
  ///
  /// In bn, this message translates to:
  /// **'ভালো মানের উত্তর। ৬GB+ র‍্যাম প্রয়োজন।'**
  String get modelE4bDesc;

  /// No description provided for @model12bSize.
  ///
  /// In bn, this message translates to:
  /// **'~৭-১০ GB'**
  String get model12bSize;

  /// No description provided for @model12bDesc.
  ///
  /// In bn, this message translates to:
  /// **'সেরা মানের উত্তর। ১২GB+ র‍্যাম প্রয়োজন।'**
  String get model12bDesc;

  /// No description provided for @modelLightLabel.
  ///
  /// In bn, this message translates to:
  /// **'হালকা'**
  String get modelLightLabel;

  /// No description provided for @modelPowerfulLabel.
  ///
  /// In bn, this message translates to:
  /// **'শক্তিশালী'**
  String get modelPowerfulLabel;

  /// No description provided for @modelInfoTooltip.
  ///
  /// In bn, this message translates to:
  /// **'মডেল সম্পর্কে জানুন'**
  String get modelInfoTooltip;

  /// No description provided for @modelInfoDialogTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI মডেল সম্পর্কে'**
  String get modelInfoDialogTitle;

  /// No description provided for @modelInfoVariant.
  ///
  /// In bn, this message translates to:
  /// **'মডেল'**
  String get modelInfoVariant;

  /// No description provided for @modelInfoParams.
  ///
  /// In bn, this message translates to:
  /// **'প্যারামিটার'**
  String get modelInfoParams;

  /// No description provided for @modelInfoSize.
  ///
  /// In bn, this message translates to:
  /// **'সাইজ'**
  String get modelInfoSize;

  /// No description provided for @modelInfoRam.
  ///
  /// In bn, this message translates to:
  /// **'র‍্যাম ব্যবহার'**
  String get modelInfoRam;

  /// No description provided for @hazardCyclone.
  ///
  /// In bn, this message translates to:
  /// **'ঘূর্ণিঝড়'**
  String get hazardCyclone;

  /// No description provided for @hazardFlood.
  ///
  /// In bn, this message translates to:
  /// **'বন্যা'**
  String get hazardFlood;

  /// No description provided for @hazardEarthquake.
  ///
  /// In bn, this message translates to:
  /// **'ভূমিকম্প'**
  String get hazardEarthquake;

  /// No description provided for @hazardEarthquakeMag.
  ///
  /// In bn, this message translates to:
  /// **'ভূমিকম্প M{mag}'**
  String hazardEarthquakeMag(Object mag);

  /// No description provided for @damageTypeFlood.
  ///
  /// In bn, this message translates to:
  /// **'বন্যা'**
  String get damageTypeFlood;

  /// No description provided for @damageTypeFire.
  ///
  /// In bn, this message translates to:
  /// **'আগুন'**
  String get damageTypeFire;

  /// No description provided for @damageTypeCollapsedBuilding.
  ///
  /// In bn, this message translates to:
  /// **'ধসে পড়া ভবন'**
  String get damageTypeCollapsedBuilding;

  /// No description provided for @damageTypeFallenTree.
  ///
  /// In bn, this message translates to:
  /// **'পড়ে যাওয়া গাছ'**
  String get damageTypeFallenTree;

  /// No description provided for @damageTypeBlockedRoad.
  ///
  /// In bn, this message translates to:
  /// **'অবরুদ্ধ রাস্তা'**
  String get damageTypeBlockedRoad;

  /// No description provided for @damageTypeElectricHazard.
  ///
  /// In bn, this message translates to:
  /// **'বৈদ্যুতিক বিপদ'**
  String get damageTypeElectricHazard;

  /// No description provided for @damageTypeSmoke.
  ///
  /// In bn, this message translates to:
  /// **'ধোঁয়া'**
  String get damageTypeSmoke;

  /// No description provided for @damageTypeOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্যান্য'**
  String get damageTypeOther;

  /// No description provided for @damageTypeUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অজানা'**
  String get damageTypeUnknown;

  /// No description provided for @damageSeverityLow.
  ///
  /// In bn, this message translates to:
  /// **'নিম্ন'**
  String get damageSeverityLow;

  /// No description provided for @damageSeverityMedium.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি'**
  String get damageSeverityMedium;

  /// No description provided for @damageSeverityHigh.
  ///
  /// In bn, this message translates to:
  /// **'উচ্চ'**
  String get damageSeverityHigh;

  /// No description provided for @damageSeverityCritical.
  ///
  /// In bn, this message translates to:
  /// **'অত্যন্ত উচ্চ'**
  String get damageSeverityCritical;

  /// No description provided for @damageSeverityUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অজানা'**
  String get damageSeverityUnknown;

  /// No description provided for @meshCallTitle.
  ///
  /// In bn, this message translates to:
  /// **'মেশ কল'**
  String get meshCallTitle;

  /// No description provided for @meshCallIncoming.
  ///
  /// In bn, this message translates to:
  /// **'{name} আপনাকে কল করছে'**
  String meshCallIncoming(Object name);

  /// No description provided for @homePromoCardsSubtitle.
  ///
  /// In bn, this message translates to:
  /// **'ধাপে ধাপে প্রাথমিক চিকিৎসা, ইন্টারনেট ছাড়াই'**
  String get homePromoCardsSubtitle;

  /// No description provided for @hazardWildfire.
  ///
  /// In bn, this message translates to:
  /// **'দাবানল'**
  String get hazardWildfire;

  /// No description provided for @hazardVolcano.
  ///
  /// In bn, this message translates to:
  /// **'আগ্নেয়গিরি'**
  String get hazardVolcano;

  /// No description provided for @hazardLandslide.
  ///
  /// In bn, this message translates to:
  /// **'ভূমিধস'**
  String get hazardLandslide;

  /// No description provided for @hazardExtremeHeat.
  ///
  /// In bn, this message translates to:
  /// **'তীব্র তাপ'**
  String get hazardExtremeHeat;

  /// No description provided for @hazardDrought.
  ///
  /// In bn, this message translates to:
  /// **'খরা'**
  String get hazardDrought;

  /// No description provided for @hazardSeaIce.
  ///
  /// In bn, this message translates to:
  /// **'সমুদ্রের বরফ'**
  String get hazardSeaIce;

  /// No description provided for @hazardManmade.
  ///
  /// In bn, this message translates to:
  /// **'মানবসৃষ্ট'**
  String get hazardManmade;

  /// No description provided for @hazardOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্যান্য'**
  String get hazardOther;

  /// No description provided for @severityGreen.
  ///
  /// In bn, this message translates to:
  /// **'সবুজ'**
  String get severityGreen;

  /// No description provided for @severityOrange.
  ///
  /// In bn, this message translates to:
  /// **'কমলা'**
  String get severityOrange;

  /// No description provided for @severityRed.
  ///
  /// In bn, this message translates to:
  /// **'লাল'**
  String get severityRed;

  /// No description provided for @severityUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অজানা'**
  String get severityUnknown;

  /// No description provided for @earthquakeLight.
  ///
  /// In bn, this message translates to:
  /// **'হালকা'**
  String get earthquakeLight;

  /// No description provided for @earthquakeModerate.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি'**
  String get earthquakeModerate;

  /// No description provided for @earthquakeStrong.
  ///
  /// In bn, this message translates to:
  /// **'শক্তিশালী'**
  String get earthquakeStrong;

  /// No description provided for @urgencyCritical.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি'**
  String get urgencyCritical;

  /// No description provided for @urgencyUrgent.
  ///
  /// In bn, this message translates to:
  /// **'তাগিদপূর্ণ'**
  String get urgencyUrgent;

  /// No description provided for @urgencyNormal.
  ///
  /// In bn, this message translates to:
  /// **'সাধারণ'**
  String get urgencyNormal;

  /// No description provided for @contactPolice.
  ///
  /// In bn, this message translates to:
  /// **'পুলিশ'**
  String get contactPolice;

  /// No description provided for @contactFire.
  ///
  /// In bn, this message translates to:
  /// **'ফায়ার'**
  String get contactFire;

  /// No description provided for @contactAmbulance.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাম্বুলেন্স'**
  String get contactAmbulance;

  /// No description provided for @contactDisaster.
  ///
  /// In bn, this message translates to:
  /// **'দুর্যোগ'**
  String get contactDisaster;

  /// No description provided for @contactRedCrescent.
  ///
  /// In bn, this message translates to:
  /// **'রেড ক্রিসেন্ট'**
  String get contactRedCrescent;

  /// No description provided for @contactHealth.
  ///
  /// In bn, this message translates to:
  /// **'স্বাস্থ্য'**
  String get contactHealth;

  /// No description provided for @contactOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্যান্য'**
  String get contactOther;

  /// No description provided for @campaignTypeFoodDonation.
  ///
  /// In bn, this message translates to:
  /// **'খাদ্য দান'**
  String get campaignTypeFoodDonation;

  /// No description provided for @campaignTypeRescue.
  ///
  /// In bn, this message translates to:
  /// **'উদ্ধার আপারেশন'**
  String get campaignTypeRescue;

  /// No description provided for @campaignTypeMedical.
  ///
  /// In bn, this message translates to:
  /// **'চিকিৎসা শিবির'**
  String get campaignTypeMedical;

  /// No description provided for @campaignTypeShelter.
  ///
  /// In bn, this message translates to:
  /// **'আশ্রয় সহায়তা'**
  String get campaignTypeShelter;

  /// No description provided for @campaignTypeClothing.
  ///
  /// In bn, this message translates to:
  /// **'পোশাক দান'**
  String get campaignTypeClothing;

  /// No description provided for @campaignTypeWater.
  ///
  /// In bn, this message translates to:
  /// **'পানি সরবরাহ'**
  String get campaignTypeWater;

  /// No description provided for @campaignStatusPending.
  ///
  /// In bn, this message translates to:
  /// **'অপেক্ষমান'**
  String get campaignStatusPending;

  /// No description provided for @campaignStatusApproved.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদিত'**
  String get campaignStatusApproved;

  /// No description provided for @campaignStatusRejected.
  ///
  /// In bn, this message translates to:
  /// **'প্রত্যাখ্যান'**
  String get campaignStatusRejected;

  /// No description provided for @chatSend.
  ///
  /// In bn, this message translates to:
  /// **'পাঠান'**
  String get chatSend;

  /// No description provided for @adminDashboardTitle.
  ///
  /// In bn, this message translates to:
  /// **'সিস্টেম সারসংক্ষেপ'**
  String get adminDashboardTitle;

  /// No description provided for @adminDashboardSubtitle.
  ///
  /// In bn, this message translates to:
  /// **'কাছের ফোন ও অভিযানের এখনকার অবস্থা'**
  String get adminDashboardSubtitle;

  /// No description provided for @adminQuickActions.
  ///
  /// In bn, this message translates to:
  /// **'দ্রুত অ্যাকশন'**
  String get adminQuickActions;

  /// No description provided for @adminReviewCampaigns.
  ///
  /// In bn, this message translates to:
  /// **'অভিযান পর্যালোচনা'**
  String get adminReviewCampaigns;

  /// No description provided for @adminApprove.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদন'**
  String get adminApprove;

  /// No description provided for @adminApproved.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদিত'**
  String get adminApproved;

  /// No description provided for @adminBroadcastSend.
  ///
  /// In bn, this message translates to:
  /// **'পাঠান'**
  String get adminBroadcastSend;

  /// No description provided for @adminPageBackTooltip.
  ///
  /// In bn, this message translates to:
  /// **'পিছনে'**
  String get adminPageBackTooltip;

  /// No description provided for @safetyStatusTitle.
  ///
  /// In bn, this message translates to:
  /// **'আমার অবস্থা'**
  String get safetyStatusTitle;

  /// No description provided for @safetyStatusDesc.
  ///
  /// In bn, this message translates to:
  /// **'আপনার অবস্থা পরিবার ও জরুরি পরিচিতিদের SMS-এ জানান। জরুরি সেবার জন্য ৯৯৯ নম্বরে কল করুন।'**
  String get safetyStatusDesc;

  /// No description provided for @safetySafeButton.
  ///
  /// In bn, this message translates to:
  /// **'আমি নিরাপদ'**
  String get safetySafeButton;

  /// No description provided for @safetyDangerButton.
  ///
  /// In bn, this message translates to:
  /// **'আমি বিপদে আছি'**
  String get safetyDangerButton;

  /// No description provided for @safetyNoContacts.
  ///
  /// In bn, this message translates to:
  /// **'কোনো জরুরি যোগাযোগ সেট করা নেই। সেটিংস → জরুরি নম্বর থেকে যোগ করুন।'**
  String get safetyNoContacts;

  /// No description provided for @dangerSmsSummary.
  ///
  /// In bn, this message translates to:
  /// **'{sent} জনকে জানানো হয়েছে, {pending} জনকে এখনো যায়নি। অ্যাপ খোলা রাখুন, আবার চেষ্টা হবে।'**
  String dangerSmsSummary(Object pending, Object sent);

  /// No description provided for @safetyStatusSent.
  ///
  /// In bn, this message translates to:
  /// **'নিরাপদ বার্তা পাঠানো হয়েছে'**
  String get safetyStatusSent;

  /// No description provided for @safetyStatusNone.
  ///
  /// In bn, this message translates to:
  /// **'কোনো অবস্থা জানানো হয়নি'**
  String get safetyStatusNone;

  /// No description provided for @safetyCurrentSafe.
  ///
  /// In bn, this message translates to:
  /// **'বর্তমান অবস্থা: নিরাপদ'**
  String get safetyCurrentSafe;

  /// No description provided for @safetyCurrentDanger.
  ///
  /// In bn, this message translates to:
  /// **'বর্তমান অবস্থা'**
  String get safetyCurrentDanger;

  /// No description provided for @dangerTypePickerTitle.
  ///
  /// In bn, this message translates to:
  /// **'কোন ধরনের বিপদে আছেন?'**
  String get dangerTypePickerTitle;

  /// No description provided for @dangerTypePickerSubtitle.
  ///
  /// In bn, this message translates to:
  /// **'আপনার অবস্থা নির্বাচন করুন'**
  String get dangerTypePickerSubtitle;

  /// No description provided for @adminSafetyTotal.
  ///
  /// In bn, this message translates to:
  /// **'মোট ব্যবহারকারী'**
  String get adminSafetyTotal;

  /// No description provided for @adminSafetySafe.
  ///
  /// In bn, this message translates to:
  /// **'নিরাপদ'**
  String get adminSafetySafe;

  /// No description provided for @adminSafetyDanger.
  ///
  /// In bn, this message translates to:
  /// **'বিপদে'**
  String get adminSafetyDanger;

  /// No description provided for @adminDangerListTitle.
  ///
  /// In bn, this message translates to:
  /// **'বিপদে থাকা ব্যবহারকারী'**
  String get adminDangerListTitle;

  /// No description provided for @adminDangerListEmpty.
  ///
  /// In bn, this message translates to:
  /// **'কেউ বিপদে নেই'**
  String get adminDangerListEmpty;

  /// No description provided for @adminDangerOpenMap.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্রে দেখুন'**
  String get adminDangerOpenMap;

  /// No description provided for @triageQConscious.
  ///
  /// In bn, this message translates to:
  /// **'ব্যক্তি কি সচেতন?'**
  String get triageQConscious;

  /// No description provided for @triageQBreathing.
  ///
  /// In bn, this message translates to:
  /// **'শ্বাস নিচ্ছে?'**
  String get triageQBreathing;

  /// No description provided for @triageQBleeding.
  ///
  /// In bn, this message translates to:
  /// **'গুরুতর রক্তপাত হচ্ছে?'**
  String get triageQBleeding;

  /// No description provided for @triageQWater.
  ///
  /// In bn, this message translates to:
  /// **'পানিতে ছিল বা ডুবেছে?'**
  String get triageQWater;

  /// No description provided for @triageQSnakebite.
  ///
  /// In bn, this message translates to:
  /// **'সাপে কামড়েছে?'**
  String get triageQSnakebite;

  /// No description provided for @triageQBurn.
  ///
  /// In bn, this message translates to:
  /// **'গুরুতর পোড়া?'**
  String get triageQBurn;

  /// No description provided for @triageQChoking.
  ///
  /// In bn, this message translates to:
  /// **'কথা বলতে বা কাশি দিতে পারছে?'**
  String get triageQChoking;

  /// No description provided for @triageNotify999.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ কে জানান'**
  String get triageNotify999;

  /// No description provided for @triageDoNow.
  ///
  /// In bn, this message translates to:
  /// **'এখনই যা করবেন'**
  String get triageDoNow;

  /// No description provided for @triageCardNotFound.
  ///
  /// In bn, this message translates to:
  /// **'কার্ড পাওয়া যায়নি'**
  String get triageCardNotFound;

  /// No description provided for @triageRouteCpr.
  ///
  /// In bn, this message translates to:
  /// **'সিপিআর শুরু করুন'**
  String get triageRouteCpr;

  /// No description provided for @triageRouteBleeding.
  ///
  /// In bn, this message translates to:
  /// **'রক্তপাত বন্ধ করুন'**
  String get triageRouteBleeding;

  /// No description provided for @triageRouteDrowning.
  ///
  /// In bn, this message translates to:
  /// **'ডুবে যাওয়া — পানি থেকে তুলে শ্বাস দেখুন'**
  String get triageRouteDrowning;

  /// No description provided for @triageRouteSnakebite.
  ///
  /// In bn, this message translates to:
  /// **'সাপে কামড় — চিকিৎসা সহায়তা নিন'**
  String get triageRouteSnakebite;

  /// No description provided for @triageRouteRecovery.
  ///
  /// In bn, this message translates to:
  /// **'রিকভারি পজিশনে রাখুন'**
  String get triageRouteRecovery;

  /// No description provided for @triageRouteBurn.
  ///
  /// In bn, this message translates to:
  /// **'গুরুতর পোড়া — ঠাণ্ডা পানি দিন'**
  String get triageRouteBurn;

  /// No description provided for @triageRouteChoking.
  ///
  /// In bn, this message translates to:
  /// **'গলায় কিছু আটকেছে — আগে পিঠে ৫ বার আঘাত করুন'**
  String get triageRouteChoking;

  /// No description provided for @triageRouteEscalation.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সহায়তা প্রয়োজন'**
  String get triageRouteEscalation;

  /// No description provided for @triageStepCpr.
  ///
  /// In bn, this message translates to:
  /// **'বুকের মাঝখানে মিনিটে ১০০–১২০ বার জোরে চাপ দিন। ৩০ বার চাপ, তারপর ২ বার ফুঁ।'**
  String get triageStepCpr;

  /// No description provided for @triageStepBleeding.
  ///
  /// In bn, this message translates to:
  /// **'পরিষ্কার কাপড় দিয়ে জোরে চেপে ধরুন। চাপ ছাড়বেন না।'**
  String get triageStepBleeding;

  /// No description provided for @triageStepDrowning.
  ///
  /// In bn, this message translates to:
  /// **'শ্বাস নিচ্ছে কিনা দেখুন। না নিলে আগে মুখে ৫ বার ফুঁ দিন, তারপর সিপিআর।'**
  String get triageStepDrowning;

  /// No description provided for @triageStepSnakebite.
  ///
  /// In bn, this message translates to:
  /// **'শান্ত ও স্থির রাখুন। কাটবেন না, চুষবেন না, শক্ত করে বাঁধবেন না। এখনই হাসপাতালে নিন।'**
  String get triageStepSnakebite;

  /// No description provided for @triageStepRecovery.
  ///
  /// In bn, this message translates to:
  /// **'পাশ ফিরিয়ে শুইয়ে দিন। শ্বাস পরীক্ষা করুন।'**
  String get triageStepRecovery;

  /// No description provided for @triageStepBurn.
  ///
  /// In bn, this message translates to:
  /// **'চলমান ঠাণ্ডা পানি ২০ মিনিট ঢালুন। বরফ দেবেন না।'**
  String get triageStepBurn;

  /// No description provided for @triageStepChoking.
  ///
  /// In bn, this message translates to:
  /// **'দুই কাঁধের মাঝে ৫ বার জোরে আঘাত করুন, তারপর পেটে ৫ বার জোরে ধাক্কা দিন। ১ বছরের কম শিশুর পেটে নয়, বুকে।'**
  String get triageStepChoking;

  /// No description provided for @triageStepEscalation.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ কল করুন বা পরিবার/প্রতিবেশীদের সাহায্য নিন।'**
  String get triageStepEscalation;

  /// No description provided for @triageStateOngoing.
  ///
  /// In bn, this message translates to:
  /// **'চলমান'**
  String get triageStateOngoing;

  /// No description provided for @triageStateUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অজানা'**
  String get triageStateUnknown;

  /// No description provided for @triageSummaryPrefix.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সহায়ক:'**
  String get triageSummaryPrefix;

  /// No description provided for @triageSummaryTime.
  ///
  /// In bn, this message translates to:
  /// **'সময়:'**
  String get triageSummaryTime;

  /// No description provided for @triageSummaryQuestions.
  ///
  /// In bn, this message translates to:
  /// **'প্রশ্ন:'**
  String get triageSummaryQuestions;

  /// No description provided for @triageSummaryYes.
  ///
  /// In bn, this message translates to:
  /// **'হ্যাঁ'**
  String get triageSummaryYes;

  /// No description provided for @triageSummaryNo.
  ///
  /// In bn, this message translates to:
  /// **'না'**
  String get triageSummaryNo;

  /// No description provided for @triageSummaryStatus.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থা:'**
  String get triageSummaryStatus;

  /// No description provided for @triageRouteNameCpr.
  ///
  /// In bn, this message translates to:
  /// **'সিপিআর'**
  String get triageRouteNameCpr;

  /// No description provided for @triageRouteNameBleeding.
  ///
  /// In bn, this message translates to:
  /// **'রক্তপাত'**
  String get triageRouteNameBleeding;

  /// No description provided for @triageRouteNameDrowning.
  ///
  /// In bn, this message translates to:
  /// **'ডুবে যাওয়া'**
  String get triageRouteNameDrowning;

  /// No description provided for @triageRouteNameSnakebite.
  ///
  /// In bn, this message translates to:
  /// **'সাপে কামড়'**
  String get triageRouteNameSnakebite;

  /// No description provided for @triageRouteNameRecovery.
  ///
  /// In bn, this message translates to:
  /// **'রিকভারি পজিশন (পাশ ফিরিয়ে শুইয়ে দিন)'**
  String get triageRouteNameRecovery;

  /// No description provided for @triageRouteNameBurn.
  ///
  /// In bn, this message translates to:
  /// **'গুরুতর পোড়া'**
  String get triageRouteNameBurn;

  /// No description provided for @triageRouteNameChoking.
  ///
  /// In bn, this message translates to:
  /// **'শ্বাসরোধ'**
  String get triageRouteNameChoking;

  /// No description provided for @triageRouteNameEscalation.
  ///
  /// In bn, this message translates to:
  /// **'সাধারণ জরুরি'**
  String get triageRouteNameEscalation;

  /// No description provided for @triageSummarySos.
  ///
  /// In bn, this message translates to:
  /// **'কী হয়েছে: {route}\nসময়: {time}\nপ্রশ্ন: {count} (হ্যাঁ {yes} / না {no})'**
  String triageSummarySos(
    String route,
    String time,
    String count,
    String yes,
    String no,
  );

  /// No description provided for @triageShareableSos.
  ///
  /// In bn, this message translates to:
  /// **'কী হয়েছে: {route}\nসময়: {time}\nপ্রশ্ন: {count} (হ্যাঁ {yes} / না {no})'**
  String triageShareableSos(
    String route,
    String time,
    String count,
    String yes,
    String no,
  );

  /// No description provided for @modelRamLabel.
  ///
  /// In bn, this message translates to:
  /// **'আপনার RAM: {ram}'**
  String modelRamLabel(String ram);

  /// No description provided for @modelRamLow.
  ///
  /// In bn, this message translates to:
  /// **'৪GB বা কম'**
  String get modelRamLow;

  /// No description provided for @modelRamMid.
  ///
  /// In bn, this message translates to:
  /// **'৬-৮GB'**
  String get modelRamMid;

  /// No description provided for @modelRamHigh.
  ///
  /// In bn, this message translates to:
  /// **'১২GB+'**
  String get modelRamHigh;

  /// No description provided for @modelTierLight.
  ///
  /// In bn, this message translates to:
  /// **'হালকা'**
  String get modelTierLight;

  /// No description provided for @modelTierMedium.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি'**
  String get modelTierMedium;

  /// No description provided for @modelTierPowerful.
  ///
  /// In bn, this message translates to:
  /// **'শক্তিশালী'**
  String get modelTierPowerful;

  /// No description provided for @modelStorageUsed.
  ///
  /// In bn, this message translates to:
  /// **'ডাউনলোড করা: {size}'**
  String modelStorageUsed(String size);

  /// No description provided for @modelSemanticTitle.
  ///
  /// In bn, this message translates to:
  /// **'অর্থ বুঝে খোঁজা (EmbeddingGemma)'**
  String get modelSemanticTitle;

  /// No description provided for @modelSemanticActive.
  ///
  /// In bn, this message translates to:
  /// **'চালু'**
  String get modelSemanticActive;

  /// No description provided for @modelSemanticAbsent.
  ///
  /// In bn, this message translates to:
  /// **'বন্ধ — কীওয়ার্ড সার্চ চলছে'**
  String get modelSemanticAbsent;

  /// No description provided for @embedderInstallButton.
  ///
  /// In bn, this message translates to:
  /// **'ইনস্টল'**
  String get embedderInstallButton;

  /// No description provided for @embedderInstallTitle.
  ///
  /// In bn, this message translates to:
  /// **'অর্থ বুঝে খোঁজা ইনস্টল করুন'**
  String get embedderInstallTitle;

  /// No description provided for @embedderInstallBody.
  ///
  /// In bn, this message translates to:
  /// **'EmbeddingGemma-এর HuggingFace রিপোজিটরি লাইসেন্স-গেটেড। google/embeddinggemma-300m অ্যাক্সেস দেওয়া একটি HF টোকেন পেস্ট করুন — তাহলে স্মার্ট মাল্টিলিংগুয়াল সার্চ চালু হবে।'**
  String get embedderInstallBody;

  /// No description provided for @embedderTokenLabel.
  ///
  /// In bn, this message translates to:
  /// **'HF অ্যাক্সেস টোকেন'**
  String get embedderTokenLabel;

  /// No description provided for @embedderTokenHint.
  ///
  /// In bn, this message translates to:
  /// **'hf_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'**
  String get embedderTokenHint;

  /// No description provided for @embedderInstallCancel.
  ///
  /// In bn, this message translates to:
  /// **'বাতিল'**
  String get embedderInstallCancel;

  /// No description provided for @embedderInstallProgress.
  ///
  /// In bn, this message translates to:
  /// **'এমবেডার মডেল ডাউনলোড হচ্ছে…'**
  String get embedderInstallProgress;

  /// No description provided for @embedderInstallSuccess.
  ///
  /// In bn, this message translates to:
  /// **'অর্থ বুঝে খোঁজা এখন চালু।'**
  String get embedderInstallSuccess;

  /// No description provided for @embedderInstallFailed.
  ///
  /// In bn, this message translates to:
  /// **'ইনস্টল ব্যর্থ: {error}'**
  String embedderInstallFailed(String error);

  /// No description provided for @modelBadgeExpected.
  ///
  /// In bn, this message translates to:
  /// **'✅ প্রত্যাশিত'**
  String get modelBadgeExpected;

  /// No description provided for @modelBadgeAdvanced.
  ///
  /// In bn, this message translates to:
  /// **'⚠️ উন্নত'**
  String get modelBadgeAdvanced;

  /// No description provided for @modelBadgeHeavy.
  ///
  /// In bn, this message translates to:
  /// **'⚠️ ভারী'**
  String get modelBadgeHeavy;

  /// No description provided for @modelRetry.
  ///
  /// In bn, this message translates to:
  /// **'আবার চেষ্টা করুন'**
  String get modelRetry;

  /// No description provided for @modelDownload.
  ///
  /// In bn, this message translates to:
  /// **'ডাউনলোড'**
  String get modelDownload;

  /// No description provided for @modelActivate.
  ///
  /// In bn, this message translates to:
  /// **'সক্রিয় করুন'**
  String get modelActivate;

  /// No description provided for @modelActiveStatus.
  ///
  /// In bn, this message translates to:
  /// **'মডেল সক্রিয় আছে'**
  String get modelActiveStatus;

  /// No description provided for @modelDelete.
  ///
  /// In bn, this message translates to:
  /// **'মুছুন'**
  String get modelDelete;

  /// No description provided for @modelDownloadStarted.
  ///
  /// In bn, this message translates to:
  /// **'{label} ডাউনলোড শুরু হয়েছে — পটভূমিতে চলবে।'**
  String modelDownloadStarted(String label);

  /// No description provided for @modelDeleteTitle.
  ///
  /// In bn, this message translates to:
  /// **'মডেল মুছে ফেলবেন?'**
  String get modelDeleteTitle;

  /// No description provided for @modelDeleteBody.
  ///
  /// In bn, this message translates to:
  /// **'{label} ({size}) মুছে যাবে।'**
  String modelDeleteBody(String label, String size);

  /// No description provided for @modelCancel.
  ///
  /// In bn, this message translates to:
  /// **'বাতিল'**
  String get modelCancel;

  /// No description provided for @modelDeleted.
  ///
  /// In bn, this message translates to:
  /// **'মডেল মুছে ফেলা হয়েছে'**
  String get modelDeleted;

  /// No description provided for @homeAiTools.
  ///
  /// In bn, this message translates to:
  /// **'AI টুলস'**
  String get homeAiTools;

  /// No description provided for @homeToolPlan.
  ///
  /// In bn, this message translates to:
  /// **'পরিকল্পনা'**
  String get homeToolPlan;

  /// No description provided for @homeToolKit.
  ///
  /// In bn, this message translates to:
  /// **'কিট'**
  String get homeToolKit;

  /// No description provided for @homeToolRisk.
  ///
  /// In bn, this message translates to:
  /// **'ঝুঁকি'**
  String get homeToolRisk;

  /// No description provided for @homeToolDamageScan.
  ///
  /// In bn, this message translates to:
  /// **'ড্যামেজ স্ক্যান'**
  String get homeToolDamageScan;

  /// No description provided for @homeTipTitle.
  ///
  /// In bn, this message translates to:
  /// **'আজকের পরামর্শ'**
  String get homeTipTitle;

  /// No description provided for @hazardsLoadError.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য আনা যায়নি। আবার চেষ্টা করুন।'**
  String get hazardsLoadError;

  /// No description provided for @hazardsNoAlerts.
  ///
  /// In bn, this message translates to:
  /// **'এখন কোনো আন্তর্জাতিক সতর্কতা নেই'**
  String get hazardsNoAlerts;

  /// No description provided for @hazardsNearbyBadge.
  ///
  /// In bn, this message translates to:
  /// **'সীমান্তের ওপারে'**
  String get hazardsNearbyBadge;

  /// No description provided for @hazardsShowMore.
  ///
  /// In bn, this message translates to:
  /// **'আরও {count}টি দেখুন'**
  String hazardsShowMore(String count);

  /// No description provided for @shelterAiRiskAssessment.
  ///
  /// In bn, this message translates to:
  /// **'AI ঝুঁকি মূল্যায়ন'**
  String get shelterAiRiskAssessment;

  /// No description provided for @shelterGpsPermissionDenied.
  ///
  /// In bn, this message translates to:
  /// **'GPS অনুমতি দেওয়া হয়নি'**
  String get shelterGpsPermissionDenied;

  /// No description provided for @shelterGpsServiceDisabled.
  ///
  /// In bn, this message translates to:
  /// **'ডিভাইসের লোকেশন সার্ভিস বন্ধ আছে — চালু করুন'**
  String get shelterGpsServiceDisabled;

  /// No description provided for @shelterGpsNotFound.
  ///
  /// In bn, this message translates to:
  /// **'GPS পাওয়া যায়নি'**
  String get shelterGpsNotFound;

  /// No description provided for @shelterGpsUnavailable.
  ///
  /// In bn, this message translates to:
  /// **'সমগ্র বাংলাদেশ দেখানো হচ্ছে — GPS থেকে দূরত্ব নির্ণয় করা যাবে না'**
  String get shelterGpsUnavailable;

  /// No description provided for @shelterOfflineTiles.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন — মানচিত্রের টাইলস লোড হবে না, শুধু আগে দেখা অংশ দেখা যাবে'**
  String get shelterOfflineTiles;

  /// No description provided for @shelterNoResults.
  ///
  /// In bn, this message translates to:
  /// **'কোনো আশ্রয়কেন্দ্র পাওয়া যায়নি'**
  String get shelterNoResults;

  /// No description provided for @shelterUnitKm.
  ///
  /// In bn, this message translates to:
  /// **'কিমি'**
  String get shelterUnitKm;

  /// No description provided for @shelterUnitPeople.
  ///
  /// In bn, this message translates to:
  /// **'জন'**
  String get shelterUnitPeople;

  /// No description provided for @shelterNoSearchResults.
  ///
  /// In bn, this message translates to:
  /// **'কোনো ফলাফল পাওয়া যায়নি'**
  String get shelterNoSearchResults;

  /// No description provided for @shelterTryDifferentWords.
  ///
  /// In bn, this message translates to:
  /// **'অন্য শব্দ দিয়ে চেষ্টা করুন'**
  String get shelterTryDifferentWords;

  /// No description provided for @weatherClear.
  ///
  /// In bn, this message translates to:
  /// **'পরিষ্কার'**
  String get weatherClear;

  /// No description provided for @weatherPartlyCloudy.
  ///
  /// In bn, this message translates to:
  /// **'হালকা মেঘলা'**
  String get weatherPartlyCloudy;

  /// No description provided for @weatherCloudy.
  ///
  /// In bn, this message translates to:
  /// **'মেঘাচ্ছন্ন'**
  String get weatherCloudy;

  /// No description provided for @weatherFog.
  ///
  /// In bn, this message translates to:
  /// **'কুয়াশা'**
  String get weatherFog;

  /// No description provided for @weatherDrizzle.
  ///
  /// In bn, this message translates to:
  /// **'গুঁড়ি গুঁড়ি বৃষ্টি'**
  String get weatherDrizzle;

  /// No description provided for @weatherRain.
  ///
  /// In bn, this message translates to:
  /// **'বৃষ্টি'**
  String get weatherRain;

  /// No description provided for @weatherHeavyRain.
  ///
  /// In bn, this message translates to:
  /// **'ভারী বৃষ্টি'**
  String get weatherHeavyRain;

  /// No description provided for @weatherSnow.
  ///
  /// In bn, this message translates to:
  /// **'তুষারপাত'**
  String get weatherSnow;

  /// No description provided for @weatherShowers.
  ///
  /// In bn, this message translates to:
  /// **'বৃষ্টির ঝাপটা'**
  String get weatherShowers;

  /// No description provided for @weatherHeavyShowers.
  ///
  /// In bn, this message translates to:
  /// **'ভারী বর্ষণ'**
  String get weatherHeavyShowers;

  /// No description provided for @weatherStormy.
  ///
  /// In bn, this message translates to:
  /// **'ঝড়ো হাওয়া'**
  String get weatherStormy;

  /// No description provided for @weatherThunderstorm.
  ///
  /// In bn, this message translates to:
  /// **'বজ্রসহ ঝড়'**
  String get weatherThunderstorm;

  /// No description provided for @weatherUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অজানা'**
  String get weatherUnknown;

  /// No description provided for @chatSuggestionOrs.
  ///
  /// In bn, this message translates to:
  /// **'ORS কীভাবে বানাবো?'**
  String get chatSuggestionOrs;

  /// No description provided for @chatSuggestionShelter.
  ///
  /// In bn, this message translates to:
  /// **'নিকটস্থ আশ্রয়কেন্দ্র'**
  String get chatSuggestionShelter;

  /// No description provided for @chatSuggestionSnakebite.
  ///
  /// In bn, this message translates to:
  /// **'সাপে কামড়ালে কী করবো?'**
  String get chatSuggestionSnakebite;

  /// No description provided for @chatSuggestionRumorSnakebite.
  ///
  /// In bn, this message translates to:
  /// **'গুজব: সাপে কামড়ালে কেটে ফেলা ঠিক?'**
  String get chatSuggestionRumorSnakebite;

  /// No description provided for @cardDetailBack.
  ///
  /// In bn, this message translates to:
  /// **'ফিরে যান'**
  String get cardDetailBack;

  /// No description provided for @cardDetailNoSteps.
  ///
  /// In bn, this message translates to:
  /// **'এই কার্ডের জন্য কোনো পদক্ষেপ নেই'**
  String get cardDetailNoSteps;

  /// No description provided for @cardDetailNotFound.
  ///
  /// In bn, this message translates to:
  /// **'কার্ড পাওয়া যায়নি'**
  String get cardDetailNotFound;

  /// No description provided for @emergencyDirDhaka.
  ///
  /// In bn, this message translates to:
  /// **'ঢাকা'**
  String get emergencyDirDhaka;

  /// No description provided for @emergencyDirChattogram.
  ///
  /// In bn, this message translates to:
  /// **'চট্টগ্রাম'**
  String get emergencyDirChattogram;

  /// No description provided for @emergencyDirRajshahi.
  ///
  /// In bn, this message translates to:
  /// **'রাজশাহী'**
  String get emergencyDirRajshahi;

  /// No description provided for @emergencyDirKhulna.
  ///
  /// In bn, this message translates to:
  /// **'খুলনা'**
  String get emergencyDirKhulna;

  /// No description provided for @emergencyDirBarishal.
  ///
  /// In bn, this message translates to:
  /// **'বরিশাল'**
  String get emergencyDirBarishal;

  /// No description provided for @emergencyDirSylhet.
  ///
  /// In bn, this message translates to:
  /// **'সিলেট'**
  String get emergencyDirSylhet;

  /// No description provided for @emergencyDirRangpur.
  ///
  /// In bn, this message translates to:
  /// **'রংপুর'**
  String get emergencyDirRangpur;

  /// No description provided for @emergencyDirMymensingh.
  ///
  /// In bn, this message translates to:
  /// **'ময়মনসিংহ'**
  String get emergencyDirMymensingh;

  /// No description provided for @nationalContactPolice.
  ///
  /// In bn, this message translates to:
  /// **'পুলিশ'**
  String get nationalContactPolice;

  /// No description provided for @nationalContactFireService.
  ///
  /// In bn, this message translates to:
  /// **'ফায়ার সার্ভিস'**
  String get nationalContactFireService;

  /// No description provided for @nationalContactAmbulance.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাম্বুলেন্স'**
  String get nationalContactAmbulance;

  /// No description provided for @nationalContactDisasterMgmt.
  ///
  /// In bn, this message translates to:
  /// **'দুর্যোগ ব্যবস্থাপনা'**
  String get nationalContactDisasterMgmt;

  /// No description provided for @nationalContactRedCrescent.
  ///
  /// In bn, this message translates to:
  /// **'রেড ক্রিসেন্ট'**
  String get nationalContactRedCrescent;

  /// No description provided for @nationalContactHealthHotline.
  ///
  /// In bn, this message translates to:
  /// **'স্বাস্থ্য হটলাইন'**
  String get nationalContactHealthHotline;

  /// No description provided for @safetyDangerFlood.
  ///
  /// In bn, this message translates to:
  /// **'বন্যা'**
  String get safetyDangerFlood;

  /// No description provided for @safetyDangerFire.
  ///
  /// In bn, this message translates to:
  /// **'আগুন'**
  String get safetyDangerFire;

  /// No description provided for @safetyDangerEarthquake.
  ///
  /// In bn, this message translates to:
  /// **'ভূমিকম্প'**
  String get safetyDangerEarthquake;

  /// No description provided for @safetyDangerCyclone.
  ///
  /// In bn, this message translates to:
  /// **'ঘূর্ণিঝড়'**
  String get safetyDangerCyclone;

  /// No description provided for @safetyDangerLandslide.
  ///
  /// In bn, this message translates to:
  /// **'ভূমিধস'**
  String get safetyDangerLandslide;

  /// No description provided for @safetyDangerTrapped.
  ///
  /// In bn, this message translates to:
  /// **'আটকা পড়েছি'**
  String get safetyDangerTrapped;

  /// No description provided for @safetyDangerMedical.
  ///
  /// In bn, this message translates to:
  /// **'চিকিৎসা জরুরি'**
  String get safetyDangerMedical;

  /// No description provided for @safetyDangerViolence.
  ///
  /// In bn, this message translates to:
  /// **'সহিংসতা / অস্থিরতা'**
  String get safetyDangerViolence;

  /// No description provided for @safetyDangerOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্যান্য'**
  String get safetyDangerOther;

  /// No description provided for @damageTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI ড্যামেজ স্ক্যান'**
  String get damageTitle;

  /// No description provided for @damagePhotoError.
  ///
  /// In bn, this message translates to:
  /// **'ছবি নেওয়া যায়নি: {error}'**
  String damagePhotoError(String error);

  /// No description provided for @damageInternetRequired.
  ///
  /// In bn, this message translates to:
  /// **'ড্যামেজ স্ক্যানের জন্য ইন্টারনেট প্রয়োজন।'**
  String get damageInternetRequired;

  /// No description provided for @damageApiKeyRequired.
  ///
  /// In bn, this message translates to:
  /// **'AI ড্যামেজ স্ক্যানের জন্য GEMINI_API_KEY প্রয়োজন।'**
  String get damageApiKeyRequired;

  /// No description provided for @damageAnalyzeError.
  ///
  /// In bn, this message translates to:
  /// **'বিশ্লেষণ করা যায়নি: {error}'**
  String damageAnalyzeError(String error);

  /// No description provided for @damageAiAnalyzing.
  ///
  /// In bn, this message translates to:
  /// **'AI ছবি বিশ্লেষণ করছে…'**
  String get damageAiAnalyzing;

  /// No description provided for @damageIntroBody.
  ///
  /// In bn, this message translates to:
  /// **'একটি ক্ষয়ক্ষতির ছবি তুলুন বা গ্যালারি থেকে নিন।\nAI ছবি দেখে ক্ষয়ক্ষতির ধরন ও তীব্রতা বলবে।'**
  String get damageIntroBody;

  /// No description provided for @damageCamera.
  ///
  /// In bn, this message translates to:
  /// **'ক্যামেরা'**
  String get damageCamera;

  /// No description provided for @damageGallery.
  ///
  /// In bn, this message translates to:
  /// **'গ্যালারি'**
  String get damageGallery;

  /// No description provided for @damageFeatureInfo.
  ///
  /// In bn, this message translates to:
  /// **'এই ফিচারের জন্য ইন্টারনেট ও GEMINI_API_KEY প্রয়োজন।'**
  String get damageFeatureInfo;

  /// No description provided for @damageTypeLabel.
  ///
  /// In bn, this message translates to:
  /// **'ক্ষয়ক্ষতির ধরন'**
  String get damageTypeLabel;

  /// No description provided for @damageDescLabel.
  ///
  /// In bn, this message translates to:
  /// **'বিবরণ'**
  String get damageDescLabel;

  /// No description provided for @damageRecommendLabel.
  ///
  /// In bn, this message translates to:
  /// **'সুপারিশ'**
  String get damageRecommendLabel;

  /// No description provided for @damageScanAnother.
  ///
  /// In bn, this message translates to:
  /// **'আরেকটি ছবি স্ক্যান করুন'**
  String get damageScanAnother;

  /// No description provided for @damageTryAgain.
  ///
  /// In bn, this message translates to:
  /// **'আবার চেষ্টা করুন'**
  String get damageTryAgain;

  /// No description provided for @damageTypeBuildingCollapse.
  ///
  /// In bn, this message translates to:
  /// **'ধসে পড়া ভবন'**
  String get damageTypeBuildingCollapse;

  /// No description provided for @damageTypeElectricalHazard.
  ///
  /// In bn, this message translates to:
  /// **'বৈদ্যুতিক বিপদ'**
  String get damageTypeElectricalHazard;

  /// No description provided for @damageSeverityVeryHigh.
  ///
  /// In bn, this message translates to:
  /// **'অত্যন্ত উচ্চ'**
  String get damageSeverityVeryHigh;

  /// No description provided for @damageDefaultRecommendation.
  ///
  /// In bn, this message translates to:
  /// **'অতিরিক্ত তথ্যের জন্য আশ্রয় ট্যাব ব্যবহার করুন।'**
  String get damageDefaultRecommendation;

  /// No description provided for @damageParseFailure.
  ///
  /// In bn, this message translates to:
  /// **'ছবি বিশ্লেষণ করা যায়নি।'**
  String get damageParseFailure;

  /// No description provided for @plannerTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI দুর্যোগ পরিকল্পনা'**
  String get plannerTitle;

  /// No description provided for @plannerFamilyInfo.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের তথ্য'**
  String get plannerFamilyInfo;

  /// No description provided for @plannerTotalMembers.
  ///
  /// In bn, this message translates to:
  /// **'মোট সদস্য'**
  String get plannerTotalMembers;

  /// No description provided for @plannerChildren.
  ///
  /// In bn, this message translates to:
  /// **'শিশু'**
  String get plannerChildren;

  /// No description provided for @plannerElderly.
  ///
  /// In bn, this message translates to:
  /// **'প্রবীণ'**
  String get plannerElderly;

  /// No description provided for @plannerHomeType.
  ///
  /// In bn, this message translates to:
  /// **'ঘরের ধরন'**
  String get plannerHomeType;

  /// No description provided for @plannerFloorNumber.
  ///
  /// In bn, this message translates to:
  /// **'তলা নম্বর'**
  String get plannerFloorNumber;

  /// No description provided for @plannerMedicalConditions.
  ///
  /// In bn, this message translates to:
  /// **'চিকিৎসা অবস্থা (কমা দিয়ে আলাদা করুন)'**
  String get plannerMedicalConditions;

  /// No description provided for @plannerMedicalHint.
  ///
  /// In bn, this message translates to:
  /// **'যেমন: ডায়াবেটিস, হাঁপানি'**
  String get plannerMedicalHint;

  /// No description provided for @plannerOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্যান্য'**
  String get plannerOther;

  /// No description provided for @plannerHasPets.
  ///
  /// In bn, this message translates to:
  /// **'পোষা প্রাণী আছে'**
  String get plannerHasPets;

  /// No description provided for @plannerNearbyRiver.
  ///
  /// In bn, this message translates to:
  /// **'নিকটবর্তী নদী'**
  String get plannerNearbyRiver;

  /// No description provided for @plannerNearCoast.
  ///
  /// In bn, this message translates to:
  /// **'সমুদ্রতীরের কাছে'**
  String get plannerNearCoast;

  /// No description provided for @plannerGenerate.
  ///
  /// In bn, this message translates to:
  /// **'পরিকল্পনা তৈরি করুন'**
  String get plannerGenerate;

  /// No description provided for @plannerAiPlan.
  ///
  /// In bn, this message translates to:
  /// **'AI পরিকল্পনা'**
  String get plannerAiPlan;

  /// No description provided for @plannerNewPlan.
  ///
  /// In bn, this message translates to:
  /// **'নতুন পরিকল্পনা'**
  String get plannerNewPlan;

  /// No description provided for @plannerDone.
  ///
  /// In bn, this message translates to:
  /// **'সম্পন্ন'**
  String get plannerDone;

  /// No description provided for @plannerHomeTinShed.
  ///
  /// In bn, this message translates to:
  /// **'টিনের ঘর'**
  String get plannerHomeTinShed;

  /// No description provided for @plannerHomePucca.
  ///
  /// In bn, this message translates to:
  /// **'পাকা বাড়ি'**
  String get plannerHomePucca;

  /// No description provided for @plannerHomeFlat.
  ///
  /// In bn, this message translates to:
  /// **'ফ্ল্যাট'**
  String get plannerHomeFlat;

  /// No description provided for @plannerHomeUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অজানা'**
  String get plannerHomeUnknown;

  /// No description provided for @riskTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI ঝুঁকি মূল্যায়ন'**
  String get riskTitle;

  /// No description provided for @riskHomeType.
  ///
  /// In bn, this message translates to:
  /// **'ঘরের ধরন'**
  String get riskHomeType;

  /// No description provided for @riskFloodHistory.
  ///
  /// In bn, this message translates to:
  /// **'পূর্ববর্তী বন্যার ইতিহাস'**
  String get riskFloodHistory;

  /// No description provided for @riskElevation.
  ///
  /// In bn, this message translates to:
  /// **'এলাকার উচ্চতা'**
  String get riskElevation;

  /// No description provided for @riskOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্যান্য'**
  String get riskOther;

  /// No description provided for @riskNearbyRiver.
  ///
  /// In bn, this message translates to:
  /// **'নিকটবর্তী নদী'**
  String get riskNearbyRiver;

  /// No description provided for @riskNearCoast.
  ///
  /// In bn, this message translates to:
  /// **'সমুদ্রতীরের কাছে'**
  String get riskNearCoast;

  /// No description provided for @riskHasElderly.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারে প্রবীণ আছে'**
  String get riskHasElderly;

  /// No description provided for @riskHasChildren.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারে শিশু আছে'**
  String get riskHasChildren;

  /// No description provided for @riskAssessButton.
  ///
  /// In bn, this message translates to:
  /// **'ঝুঁকি মূল্যায়ন করুন'**
  String get riskAssessButton;

  /// No description provided for @riskScoreDenominator.
  ///
  /// In bn, this message translates to:
  /// **'/ ১০'**
  String get riskScoreDenominator;

  /// No description provided for @riskLevelHigh.
  ///
  /// In bn, this message translates to:
  /// **'উচ্চ ঝুঁকি'**
  String get riskLevelHigh;

  /// No description provided for @riskLevelMedium.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি ঝুঁকি'**
  String get riskLevelMedium;

  /// No description provided for @riskLevelLow.
  ///
  /// In bn, this message translates to:
  /// **'কম ঝুঁকি'**
  String get riskLevelLow;

  /// No description provided for @riskScoreLabel.
  ///
  /// In bn, this message translates to:
  /// **'ঝুঁকি স্কোর'**
  String get riskScoreLabel;

  /// No description provided for @riskRetry.
  ///
  /// In bn, this message translates to:
  /// **'পুনরায়'**
  String get riskRetry;

  /// No description provided for @riskDone.
  ///
  /// In bn, this message translates to:
  /// **'সম্পন্ন'**
  String get riskDone;

  /// No description provided for @riskTimeJustNow.
  ///
  /// In bn, this message translates to:
  /// **'এইমাত্র'**
  String get riskTimeJustNow;

  /// No description provided for @riskTimeMinutesAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} মিনিট আগে'**
  String riskTimeMinutesAgo(String count);

  /// No description provided for @riskTimeHoursAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} ঘণ্টা আগে'**
  String riskTimeHoursAgo(String count);

  /// No description provided for @riskTimeDaysAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} দিন আগে'**
  String riskTimeDaysAgo(String count);

  /// No description provided for @kitTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI জরুরি কিট'**
  String get kitTitle;

  /// No description provided for @kitGenerateButton.
  ///
  /// In bn, this message translates to:
  /// **'কিট তৈরি করুন'**
  String get kitGenerateButton;

  /// No description provided for @kitAiKit.
  ///
  /// In bn, this message translates to:
  /// **'AI কিট'**
  String get kitAiKit;

  /// No description provided for @kitRetry.
  ///
  /// In bn, this message translates to:
  /// **'পুনরায়'**
  String get kitRetry;

  /// No description provided for @kitDone.
  ///
  /// In bn, this message translates to:
  /// **'সম্পন্ন'**
  String get kitDone;

  /// No description provided for @kitEditFamily.
  ///
  /// In bn, this message translates to:
  /// **'সম্পাদনা'**
  String get kitEditFamily;

  /// No description provided for @kitMoreOptions.
  ///
  /// In bn, this message translates to:
  /// **'আরও অপশন'**
  String get kitMoreOptions;

  /// No description provided for @kitSummaryMembers.
  ///
  /// In bn, this message translates to:
  /// **'{size} জন'**
  String kitSummaryMembers(String size);

  /// No description provided for @kitSummaryChildren.
  ///
  /// In bn, this message translates to:
  /// **'{count} শিশু'**
  String kitSummaryChildren(String count);

  /// No description provided for @kitSummaryElderly.
  ///
  /// In bn, this message translates to:
  /// **'{count} প্রবীণ'**
  String kitSummaryElderly(String count);

  /// No description provided for @kitFamilySizeHint.
  ///
  /// In bn, this message translates to:
  /// **'আপনার পরিবারে কতজন আছেন?'**
  String get kitFamilySizeHint;

  /// No description provided for @familyHomeTypeTinShed.
  ///
  /// In bn, this message translates to:
  /// **'টিনের ঘর'**
  String get familyHomeTypeTinShed;

  /// No description provided for @familyHomeTypePucca.
  ///
  /// In bn, this message translates to:
  /// **'পাকা বাড়ি'**
  String get familyHomeTypePucca;

  /// No description provided for @familyHomeTypeFlat.
  ///
  /// In bn, this message translates to:
  /// **'ফ্ল্যাট'**
  String get familyHomeTypeFlat;

  /// No description provided for @familyHomeTypeUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অজানা'**
  String get familyHomeTypeUnknown;

  /// No description provided for @adminTimeJustNow.
  ///
  /// In bn, this message translates to:
  /// **'এইমাত্র'**
  String get adminTimeJustNow;

  /// No description provided for @adminTimeMinutesAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} মিনিট আগে'**
  String adminTimeMinutesAgo(String count);

  /// No description provided for @adminTimeHoursAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} ঘণ্টা আগে'**
  String adminTimeHoursAgo(String count);

  /// No description provided for @adminTimeDaysAgo.
  ///
  /// In bn, this message translates to:
  /// **'{count} দিন আগে'**
  String adminTimeDaysAgo(String count);

  /// No description provided for @adminBroadcastConfirmTitle.
  ///
  /// In bn, this message translates to:
  /// **'সবার কাছে পাঠাবেন?'**
  String get adminBroadcastConfirmTitle;

  /// No description provided for @adminBroadcastConfirmBody.
  ///
  /// In bn, this message translates to:
  /// **'ইন্টারনেট পেলে এই অ্যাপ থাকা সব ফোনে এটি নোটিফিকেশন হিসেবে পৌঁছাবে। পাঠানো বার্তা আর ফেরানো যাবে না।'**
  String get adminBroadcastConfirmBody;

  /// No description provided for @adminBroadcastConfirmAction.
  ///
  /// In bn, this message translates to:
  /// **'এখনই পাঠান'**
  String get adminBroadcastConfirmAction;

  /// No description provided for @adminBroadcastCounter.
  ///
  /// In bn, this message translates to:
  /// **'{used}/{max}'**
  String adminBroadcastCounter(String used, String max);

  /// No description provided for @adminBroadcastRecent.
  ///
  /// In bn, this message translates to:
  /// **'সদ্য পাঠানো'**
  String get adminBroadcastRecent;

  /// No description provided for @adminBroadcastNoneSent.
  ///
  /// In bn, this message translates to:
  /// **'এখনো কিছু পাঠানো হয়নি।'**
  String get adminBroadcastNoneSent;

  /// No description provided for @adminReject.
  ///
  /// In bn, this message translates to:
  /// **'বাতিল করুন'**
  String get adminReject;

  /// No description provided for @adminRejected.
  ///
  /// In bn, this message translates to:
  /// **'বাতিল করা হয়েছে'**
  String get adminRejected;

  /// No description provided for @adminConfirmApproveTitle.
  ///
  /// In bn, this message translates to:
  /// **'অনুরোধটি অনুমোদন করবেন?'**
  String get adminConfirmApproveTitle;

  /// No description provided for @adminConfirmApproveBody.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদিত অনুরোধ আশপাশের ব্যবহারকারীদের ম্যাপে দেখা যাবে।'**
  String get adminConfirmApproveBody;

  /// No description provided for @adminConfirmRejectTitle.
  ///
  /// In bn, this message translates to:
  /// **'অনুরোধটি বাতিল করবেন?'**
  String get adminConfirmRejectTitle;

  /// No description provided for @adminConfirmRejectBody.
  ///
  /// In bn, this message translates to:
  /// **'অনুরোধটি তালিকায় থাকবে, বাতিল হিসেবে চিহ্নিত হয়ে।'**
  String get adminConfirmRejectBody;

  /// No description provided for @adminPasswordShow.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড দেখান'**
  String get adminPasswordShow;

  /// No description provided for @adminPasswordHide.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড লুকান'**
  String get adminPasswordHide;

  /// No description provided for @adminSigningIn.
  ///
  /// In bn, this message translates to:
  /// **'সাইন ইন হচ্ছে…'**
  String get adminSigningIn;

  /// No description provided for @adminWriteMessage.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা লিখুন…'**
  String get adminWriteMessage;

  /// No description provided for @adminDetailsLink.
  ///
  /// In bn, this message translates to:
  /// **'বিস্তারিত'**
  String get adminDetailsLink;

  /// No description provided for @adminSystemSummary.
  ///
  /// In bn, this message translates to:
  /// **'সিস্টেম সারসংক্ষেপ'**
  String get adminSystemSummary;

  /// No description provided for @chatNoAnswer.
  ///
  /// In bn, this message translates to:
  /// **'আমার কাছে এই প্রশ্নের উত্তর নেই। ৯৯৯ এ কল করুন।'**
  String get chatNoAnswer;

  /// No description provided for @cloudAiNoAnswer.
  ///
  /// In bn, this message translates to:
  /// **'কোনো উত্তর পাওয়া যায়নি।'**
  String get cloudAiNoAnswer;

  /// No description provided for @settingsDefaultUsername.
  ///
  /// In bn, this message translates to:
  /// **'ব্যবহারকারী'**
  String get settingsDefaultUsername;

  /// No description provided for @cardAiButton.
  ///
  /// In bn, this message translates to:
  /// **'এআই-তে জিজ্ঞাসা করুন'**
  String get cardAiButton;

  /// No description provided for @situationTitle.
  ///
  /// In bn, this message translates to:
  /// **'AI পরিস্থিতি সারাংশ'**
  String get situationTitle;

  /// Intro line on the AI situation summary screen
  ///
  /// In bn, this message translates to:
  /// **'{count} টি সাম্প্রতিক প্রতিবেদনের ভিত্তিতে পরিস্থিতির সারাংশ তৈরি করুন।'**
  String situationIntro(String count);

  /// No description provided for @situationGenerate.
  ///
  /// In bn, this message translates to:
  /// **'সারাংশ তৈরি করুন'**
  String get situationGenerate;

  /// No description provided for @situationResultHeading.
  ///
  /// In bn, this message translates to:
  /// **'AI সারাংশ'**
  String get situationResultHeading;

  /// No description provided for @situationRetry.
  ///
  /// In bn, this message translates to:
  /// **'পুনরায়'**
  String get situationRetry;

  /// No description provided for @situationDone.
  ///
  /// In bn, this message translates to:
  /// **'সম্পন্ন'**
  String get situationDone;

  /// No description provided for @modelInfoParamsE2b.
  ///
  /// In bn, this message translates to:
  /// **'২ বিলিয়ন'**
  String get modelInfoParamsE2b;

  /// No description provided for @modelInfoParamsE4b.
  ///
  /// In bn, this message translates to:
  /// **'৪ বিলিয়ন'**
  String get modelInfoParamsE4b;

  /// No description provided for @modelInfoRamE2b.
  ///
  /// In bn, this message translates to:
  /// **'~২.৫ GB'**
  String get modelInfoRamE2b;

  /// No description provided for @modelInfoRamE4b.
  ///
  /// In bn, this message translates to:
  /// **'~৫ GB'**
  String get modelInfoRamE4b;

  /// No description provided for @insightCycloneTitle.
  ///
  /// In bn, this message translates to:
  /// **'ঘূর্ণিঝড় প্রস্তুতি'**
  String get insightCycloneTitle;

  /// No description provided for @insightCycloneBody.
  ///
  /// In bn, this message translates to:
  /// **'কোথায় আশ্রয় নেবেন, আগে থেকেই ইউনিয়ন পরিষদ বা সিপিপি স্বেচ্ছাসেবকের কাছে জেনে রাখুন।'**
  String get insightCycloneBody;

  /// No description provided for @insightFloodTitle.
  ///
  /// In bn, this message translates to:
  /// **'বন্যা সতর্কতা'**
  String get insightFloodTitle;

  /// No description provided for @insightFloodBody.
  ///
  /// In bn, this message translates to:
  /// **'পানি বিশুদ্ধ করার নিয়মগুলো জেনে নিন।'**
  String get insightFloodBody;

  /// Proactive notification when medical interest detected
  ///
  /// In bn, this message translates to:
  /// **'চিকিৎসা সহায়তা'**
  String get insightMedicalTitle;

  /// No description provided for @insightMedicalBody.
  ///
  /// In bn, this message translates to:
  /// **'ORS তৈরির নিয়ম এবং জরুরি যোগাযোগ প্রস্তুত রাখুন।'**
  String get insightMedicalBody;

  /// No description provided for @insightOfflineTitle.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন AI প্রস্তুত'**
  String get insightOfflineTitle;

  /// Default insight body for offline AI
  ///
  /// In bn, this message translates to:
  /// **'ইন্টারনেট ছাড়াই সংযোগ আপনার প্রশ্নের উত্তর দিতে পারে।'**
  String get insightOfflineBody;

  /// No description provided for @proximityAlertTitle.
  ///
  /// In bn, this message translates to:
  /// **'নিকটস্থ {type}'**
  String proximityAlertTitle(String type);

  /// No description provided for @proximityAlertBody.
  ///
  /// In bn, this message translates to:
  /// **'{type} চলছে: {address} ({distance} কিমি দূরত্বে)'**
  String proximityAlertBody(String type, String address, String distance);

  /// No description provided for @commonLoading.
  ///
  /// In bn, this message translates to:
  /// **'লোড হচ্ছে…'**
  String get commonLoading;

  /// No description provided for @riskHomeMaterial.
  ///
  /// In bn, this message translates to:
  /// **'ঘরের ধরন'**
  String get riskHomeMaterial;

  /// No description provided for @riskHomeMaterialTinShed.
  ///
  /// In bn, this message translates to:
  /// **'টিনের ঘর'**
  String get riskHomeMaterialTinShed;

  /// No description provided for @riskHomeMaterialHalfPucka.
  ///
  /// In bn, this message translates to:
  /// **'আধা পাকা'**
  String get riskHomeMaterialHalfPucka;

  /// No description provided for @riskHomeMaterialPucka.
  ///
  /// In bn, this message translates to:
  /// **'পাকা'**
  String get riskHomeMaterialPucka;

  /// No description provided for @riskHomeMaterialApartment.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপার্টমেন্ট'**
  String get riskHomeMaterialApartment;

  /// No description provided for @riskFloodHistoryNone.
  ///
  /// In bn, this message translates to:
  /// **'কখনো না'**
  String get riskFloodHistoryNone;

  /// No description provided for @riskFloodHistoryMinor.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি'**
  String get riskFloodHistoryMinor;

  /// No description provided for @riskFloodHistoryMajor.
  ///
  /// In bn, this message translates to:
  /// **'প্রধান'**
  String get riskFloodHistoryMajor;

  /// No description provided for @riskElevationLow.
  ///
  /// In bn, this message translates to:
  /// **'নিচু'**
  String get riskElevationLow;

  /// No description provided for @riskElevationMid.
  ///
  /// In bn, this message translates to:
  /// **'মাঝারি'**
  String get riskElevationMid;

  /// No description provided for @riskElevationHigh.
  ///
  /// In bn, this message translates to:
  /// **'উঁচু'**
  String get riskElevationHigh;

  /// No description provided for @damageCameraPermanentDenied.
  ///
  /// In bn, this message translates to:
  /// **'ক্যামেরার অনুমতি স্থায়ীভাবে প্রত্যাখ্যান করা হয়েছে। অনুগ্রহ করে সেটিংসে গিয়ে অনুমতি দিন।'**
  String get damageCameraPermanentDenied;

  /// No description provided for @damageCameraDenied.
  ///
  /// In bn, this message translates to:
  /// **'ক্যামেরার অনুমতি প্রত্যাখ্যান করা হয়েছে।'**
  String get damageCameraDenied;

  /// No description provided for @chatFallback999.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সাহায্যের জন্য ৯৯৯ এ কল করুন।'**
  String get chatFallback999;

  /// No description provided for @meshTransportNearby.
  ///
  /// In bn, this message translates to:
  /// **'কাছেই'**
  String get meshTransportNearby;

  /// No description provided for @beaconAnonymousReporter.
  ///
  /// In bn, this message translates to:
  /// **'একজন ব্যবহারকারী'**
  String get beaconAnonymousReporter;

  /// No description provided for @adminRequestApproved.
  ///
  /// In bn, this message translates to:
  /// **'{type} অনুমোদিত হয়েছে'**
  String adminRequestApproved(String type);

  /// No description provided for @adminRequestRejected.
  ///
  /// In bn, this message translates to:
  /// **'{type} প্রত্যাখ্যান করা হয়েছে'**
  String adminRequestRejected(String type);

  /// No description provided for @threatLevelPeace.
  ///
  /// In bn, this message translates to:
  /// **'স্বাভাবিক'**
  String get threatLevelPeace;

  /// No description provided for @threatLevelWatch.
  ///
  /// In bn, this message translates to:
  /// **'সতর্ক থাকুন'**
  String get threatLevelWatch;

  /// No description provided for @threatLevelWarning.
  ///
  /// In bn, this message translates to:
  /// **'বড় ঝুঁকি'**
  String get threatLevelWarning;

  /// No description provided for @threatLevelCrisis.
  ///
  /// In bn, this message translates to:
  /// **'চরম বিপদ'**
  String get threatLevelCrisis;

  /// No description provided for @threatBannerWatch.
  ///
  /// In bn, this message translates to:
  /// **'দুর্যোগের আভাস রয়েছে — প্রস্তুতি সম্পন্ন করুন'**
  String get threatBannerWatch;

  /// No description provided for @threatBannerWarning.
  ///
  /// In bn, this message translates to:
  /// **'বড় বিপদের আশঙ্কা — কোথায় আশ্রয় নেবেন, এখনই জেনে রাখুন'**
  String get threatBannerWarning;

  /// No description provided for @threatBannerCrisis.
  ///
  /// In bn, this message translates to:
  /// **'এখনই নিরাপদ স্থানে যান'**
  String get threatBannerCrisis;

  /// No description provided for @crisisModeTitle.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি অবস্থা'**
  String get crisisModeTitle;

  /// No description provided for @crisisActionHelp.
  ///
  /// In bn, this message translates to:
  /// **'সাহায্য চাই'**
  String get crisisActionHelp;

  /// No description provided for @crisisActionImSafe.
  ///
  /// In bn, this message translates to:
  /// **'আমি ঠিক আছি'**
  String get crisisActionImSafe;

  /// No description provided for @crisisActionShelter.
  ///
  /// In bn, this message translates to:
  /// **'আশ্রয়'**
  String get crisisActionShelter;

  /// No description provided for @crisisNearestShelter.
  ///
  /// In bn, this message translates to:
  /// **'নিকটস্থ আশ্রয়: {distance}'**
  String crisisNearestShelter(String distance);

  /// No description provided for @crisisTapToAct.
  ///
  /// In bn, this message translates to:
  /// **'বড় বোতামে চাপ দিন'**
  String get crisisTapToAct;

  /// No description provided for @householdCardTitle.
  ///
  /// In bn, this message translates to:
  /// **'আমার পরিবার'**
  String get householdCardTitle;

  /// No description provided for @householdMembersCount.
  ///
  /// In bn, this message translates to:
  /// **'{count} জন সদস্য'**
  String householdMembersCount(String count);

  /// No description provided for @householdNeedsHelpCount.
  ///
  /// In bn, this message translates to:
  /// **'{count} জনকে সাহায্য নিয়ে যেতে হবে'**
  String householdNeedsHelpCount(String count);

  /// No description provided for @householdSetupTitle.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের তথ্য দিন'**
  String get householdSetupTitle;

  /// No description provided for @householdSetupDesc.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সময়ে এক চাপে সবাইকে খবর দিন'**
  String get householdSetupDesc;

  /// No description provided for @householdCheckIn.
  ///
  /// In bn, this message translates to:
  /// **'সবাইকে জানান: আমি ঠিক আছি'**
  String get householdCheckIn;

  /// No description provided for @householdCheckInSent.
  ///
  /// In bn, this message translates to:
  /// **'{count} জনকে জানানো হয়েছে'**
  String householdCheckInSent(String count);

  /// No description provided for @householdLastCheckIn.
  ///
  /// In bn, this message translates to:
  /// **'{name} — {time} এ ঠিক আছে'**
  String householdLastCheckIn(String name, String time);

  /// No description provided for @householdEmpty.
  ///
  /// In bn, this message translates to:
  /// **'এখনো কোনো সদস্য যোগ করা হয়নি'**
  String get householdEmpty;

  /// No description provided for @householdMemberAdd.
  ///
  /// In bn, this message translates to:
  /// **'সদস্য যোগ করুন'**
  String get householdMemberAdd;

  /// No description provided for @householdMemberName.
  ///
  /// In bn, this message translates to:
  /// **'নাম'**
  String get householdMemberName;

  /// No description provided for @householdMemberRelation.
  ///
  /// In bn, this message translates to:
  /// **'সম্পর্ক'**
  String get householdMemberRelation;

  /// No description provided for @householdMemberAge.
  ///
  /// In bn, this message translates to:
  /// **'বয়স'**
  String get householdMemberAge;

  /// No description provided for @householdMemberNeedsHelp.
  ///
  /// In bn, this message translates to:
  /// **'চলাচলে সাহায্য লাগে'**
  String get householdMemberNeedsHelp;

  /// No description provided for @householdMemberBloodGroup.
  ///
  /// In bn, this message translates to:
  /// **'রক্তের গ্রুপ'**
  String get householdMemberBloodGroup;

  /// No description provided for @householdMemberMedicalNotes.
  ///
  /// In bn, this message translates to:
  /// **'চিকিৎসা সংক্রান্ত তথ্য'**
  String get householdMemberMedicalNotes;

  /// No description provided for @householdMemberSave.
  ///
  /// In bn, this message translates to:
  /// **'সংরক্ষণ করুন'**
  String get householdMemberSave;

  /// No description provided for @householdMemberRemove.
  ///
  /// In bn, this message translates to:
  /// **'সদস্য বাদ দিন'**
  String get householdMemberRemove;

  /// No description provided for @answerSourceWith.
  ///
  /// In bn, this message translates to:
  /// **'সূত্র: {source}'**
  String answerSourceWith(String source);

  /// No description provided for @answerShare.
  ///
  /// In bn, this message translates to:
  /// **'শেয়ার করুন'**
  String get answerShare;

  /// No description provided for @onboardingSpeak.
  ///
  /// In bn, this message translates to:
  /// **'কথা বলুন'**
  String get onboardingSpeak;

  /// No description provided for @onboardingAreaSaved.
  ///
  /// In bn, this message translates to:
  /// **'আপনার এলাকা সেভ হয়েছে'**
  String get onboardingAreaSaved;

  /// No description provided for @medicalCardTitle.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি তথ্য কার্ড'**
  String get medicalCardTitle;

  /// No description provided for @medicalCardBloodGroup.
  ///
  /// In bn, this message translates to:
  /// **'রক্তের গ্রুপ'**
  String get medicalCardBloodGroup;

  /// No description provided for @medicalCardAllergies.
  ///
  /// In bn, this message translates to:
  /// **'অ্যালার্জি'**
  String get medicalCardAllergies;

  /// No description provided for @medicalCardMedications.
  ///
  /// In bn, this message translates to:
  /// **'ঔষধ'**
  String get medicalCardMedications;

  /// No description provided for @medicalCardEmergencyContact.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি যোগাযোগ'**
  String get medicalCardEmergencyContact;

  /// No description provided for @medicalCardAddPrompt.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য যোগ করুন'**
  String get medicalCardAddPrompt;

  /// No description provided for @medicalCardWidgetHint.
  ///
  /// In bn, this message translates to:
  /// **'কার্ডটি হোম স্ক্রিনে রাখুন — ফোন লক থাকলেও সাহায্যকারীরা দেখতে পাবেন'**
  String get medicalCardWidgetHint;

  /// No description provided for @communityReportTitle.
  ///
  /// In bn, this message translates to:
  /// **'ক্ষতির রিপোর্ট'**
  String get communityReportTitle;

  /// No description provided for @communityReportSubmit.
  ///
  /// In bn, this message translates to:
  /// **'রিপোর্ট পাঠান'**
  String get communityReportSubmit;

  /// No description provided for @communityMyReports.
  ///
  /// In bn, this message translates to:
  /// **'আমার রিপোর্ট'**
  String get communityMyReports;

  /// No description provided for @communityReportSent.
  ///
  /// In bn, this message translates to:
  /// **'রিপোর্ট পাঠানো হয়েছে — যাচাইয়ের জন্য অপেক্ষা করুন'**
  String get communityReportSent;

  /// No description provided for @communityReportPending.
  ///
  /// In bn, this message translates to:
  /// **'যাচাইয়ের অপেক্ষায়'**
  String get communityReportPending;

  /// No description provided for @communityReportApproved.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদিত'**
  String get communityReportApproved;

  /// No description provided for @communityNeedHelp.
  ///
  /// In bn, this message translates to:
  /// **'সাহায্য দরকার'**
  String get communityNeedHelp;

  /// No description provided for @communityInjured.
  ///
  /// In bn, this message translates to:
  /// **'আহত'**
  String get communityInjured;

  /// No description provided for @communityNoReports.
  ///
  /// In bn, this message translates to:
  /// **'এখনো কোনো রিপোর্ট নেই'**
  String get communityNoReports;

  /// No description provided for @onboardingReady.
  ///
  /// In bn, this message translates to:
  /// **'আপনি প্রস্তুত'**
  String get onboardingReady;

  /// No description provided for @medicalCardSubtitle.
  ///
  /// In bn, this message translates to:
  /// **'রক্তের গ্রুপ ও চিকিৎসা তথ্য'**
  String get medicalCardSubtitle;

  /// No description provided for @sosSendButton.
  ///
  /// In bn, this message translates to:
  /// **'SOS পাঠান'**
  String get sosSendButton;

  /// No description provided for @navHelp.
  ///
  /// In bn, this message translates to:
  /// **'সাহায্য'**
  String get navHelp;

  /// No description provided for @navFamily.
  ///
  /// In bn, this message translates to:
  /// **'পরিবার'**
  String get navFamily;

  /// No description provided for @navAssistant.
  ///
  /// In bn, this message translates to:
  /// **'সহায়ক'**
  String get navAssistant;

  /// No description provided for @homeCall999.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ কল'**
  String get homeCall999;

  /// No description provided for @homeWhatToDo.
  ///
  /// In bn, this message translates to:
  /// **'কী করব?'**
  String get homeWhatToDo;

  /// No description provided for @homeSafeNeedsFamily.
  ///
  /// In bn, this message translates to:
  /// **'আগে একজনের নাম ও নম্বর দিন, যাকে জানানো হবে'**
  String get homeSafeNeedsFamily;

  /// No description provided for @todayTitle.
  ///
  /// In bn, this message translates to:
  /// **'আজ'**
  String get todayTitle;

  /// No description provided for @todayNoData.
  ///
  /// In bn, this message translates to:
  /// **'এখনো কোনো তথ্য আসেনি'**
  String get todayNoData;

  /// No description provided for @todayHazardsUnknown.
  ///
  /// In bn, this message translates to:
  /// **'সতর্কতার খবর আনা যায়নি'**
  String get todayHazardsUnknown;

  /// No description provided for @rainChance.
  ///
  /// In bn, this message translates to:
  /// **'বৃষ্টি {percent}%'**
  String rainChance(String percent);

  /// No description provided for @lastUpdated.
  ///
  /// In bn, this message translates to:
  /// **'আপডেট: {time}'**
  String lastUpdated(String time);

  /// No description provided for @helpWhatHappened.
  ///
  /// In bn, this message translates to:
  /// **'কী হয়েছে?'**
  String get helpWhatHappened;

  /// No description provided for @helpWhatHappenedDesc.
  ///
  /// In bn, this message translates to:
  /// **'কয়েকটি প্রশ্নের উত্তর দিন, ধাপে ধাপে দেখুন কী করবেন'**
  String get helpWhatHappenedDesc;

  /// No description provided for @helpAllCards.
  ///
  /// In bn, this message translates to:
  /// **'সব কার্ড দেখুন'**
  String get helpAllCards;

  /// No description provided for @helpCallSection.
  ///
  /// In bn, this message translates to:
  /// **'ফোন করুন'**
  String get helpCallSection;

  /// No description provided for @helpReportSection.
  ///
  /// In bn, this message translates to:
  /// **'এলাকার ক্ষতি জানান'**
  String get helpReportSection;

  /// No description provided for @communityReportDesc.
  ///
  /// In bn, this message translates to:
  /// **'ভাঙা রাস্তা, ডুবে যাওয়া এলাকা বা ক্ষতির খবর দিন'**
  String get communityReportDesc;

  /// No description provided for @communityMyReportsDesc.
  ///
  /// In bn, this message translates to:
  /// **'আপনার পাঠানো রিপোর্ট ও তার অবস্থা'**
  String get communityMyReportsDesc;

  /// No description provided for @damageScanDesc.
  ///
  /// In bn, this message translates to:
  /// **'ছবি তুলে ক্ষতির ধরন বুঝুন'**
  String get damageScanDesc;

  /// No description provided for @familyPrepareSection.
  ///
  /// In bn, this message translates to:
  /// **'আগে থেকে প্রস্তুতি'**
  String get familyPrepareSection;

  /// No description provided for @familyPlanDesc.
  ///
  /// In bn, this message translates to:
  /// **'বিপদে কে কী করবে, কোথায় মিলবে'**
  String get familyPlanDesc;

  /// No description provided for @familyKitDesc.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি ব্যাগে কী কী রাখবেন'**
  String get familyKitDesc;

  /// No description provided for @familyRiskDesc.
  ///
  /// In bn, this message translates to:
  /// **'আপনার বাড়ি কতটা ঝুঁকিতে'**
  String get familyRiskDesc;

  /// No description provided for @modelNeedsAndroid11.
  ///
  /// In bn, this message translates to:
  /// **'অফলাইন এআই চালাতে অ্যান্ড্রয়েড ১১ বা নতুন ফোন লাগে। কার্ড ও তথ্যকোষ এই ফোনেও চলবে।'**
  String get modelNeedsAndroid11;

  /// No description provided for @modelWifiOnly.
  ///
  /// In bn, this message translates to:
  /// **'শুধু ওয়াই-ফাইয়ে ডাউনলোড'**
  String get modelWifiOnly;

  /// No description provided for @modelWifiOnlyDesc.
  ///
  /// In bn, this message translates to:
  /// **'বন্ধ করলে প্রায় ২.৫ জিবি বা তার বেশি মোবাইল ডেটা খরচ হতে পারে'**
  String get modelWifiOnlyDesc;

  /// No description provided for @triageTitle.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি সহায়ক'**
  String get triageTitle;

  /// No description provided for @warnNotifyTitle.
  ///
  /// In bn, this message translates to:
  /// **'বিপদের বার্তা'**
  String get warnNotifyTitle;

  /// No description provided for @warnNotifyChannelDanger.
  ///
  /// In bn, this message translates to:
  /// **'বিপদের সতর্কবার্তা'**
  String get warnNotifyChannelDanger;

  /// No description provided for @warnNotifyChannelDangerDesc.
  ///
  /// In bn, this message translates to:
  /// **'আপনার এলাকায় বড় বিপদ হলে জোরে বাজে'**
  String get warnNotifyChannelDangerDesc;

  /// No description provided for @warnNotifyChannelPrepare.
  ///
  /// In bn, this message translates to:
  /// **'আবহাওয়ার সতর্কবার্তা'**
  String get warnNotifyChannelPrepare;

  /// No description provided for @warnNotifyChannelPrepareDesc.
  ///
  /// In bn, this message translates to:
  /// **'আগে থেকে প্রস্তুত হওয়ার সতর্কবার্তা'**
  String get warnNotifyChannelPrepareDesc;

  /// No description provided for @warnNotifyChannelInfo.
  ///
  /// In bn, this message translates to:
  /// **'আবহাওয়ার ছোট খবর'**
  String get warnNotifyChannelInfo;

  /// No description provided for @warnNotifyChannelInfoDesc.
  ///
  /// In bn, this message translates to:
  /// **'সপ্তাহে বড়জোর একবার, শব্দ ছাড়া'**
  String get warnNotifyChannelInfoDesc;

  /// No description provided for @warnNotifySource.
  ///
  /// In bn, this message translates to:
  /// **'সূত্র: আবহাওয়া অধিদপ্তর (BMD)। {when} পর্যন্ত কার্যকর।'**
  String warnNotifySource(String when);

  /// No description provided for @warnNotifyWhen.
  ///
  /// In bn, this message translates to:
  /// **'{day}/{month}, {period, select, late{রাত} dawn{ভোর} morning{সকাল} noon{দুপুর} afternoon{বিকাল} evening{সন্ধ্যা} other{রাত}} {time}'**
  String warnNotifyWhen(String day, String month, String period, String time);

  /// No description provided for @warnNotifyNoPlace.
  ///
  /// In bn, this message translates to:
  /// **'আপনি কোথায় আছেন তা আমরা জানি না। নিজের এলাকার সতর্কবার্তা পেতে অ্যাপে এলাকা যোগ করুন।\nসতর্কবার্তার এলাকা: {areas}'**
  String warnNotifyNoPlace(String areas);

  /// No description provided for @warnNotifyOverTitle.
  ///
  /// In bn, this message translates to:
  /// **'{why, select, cancelled{সতর্কবার্তা তুলে নেওয়া হয়েছে} changed{আপনার এলাকায় সতর্কতা কমানো হয়েছে} other{এই সতর্কবার্তার সময় শেষ}}'**
  String warnNotifyOverTitle(String why);

  /// No description provided for @warnNotifyOverOthersTitle.
  ///
  /// In bn, this message translates to:
  /// **'একটি সতর্কবার্তার সময় শেষ, আরেকটি এখনো চলছে'**
  String get warnNotifyOverOthersTitle;

  /// No description provided for @warnNotifyOverBody.
  ///
  /// In bn, this message translates to:
  /// **'{why, select, cancelled{আবহাওয়া অফিস এই সতর্কবার্তা তুলে নিয়েছে:} changed{আবহাওয়া অফিসের নতুন বার্তায় আপনার এলাকার এই সতর্কতা কমানো হয়েছে:} other{এই সতর্কবার্তায় দেওয়া সময় পার হয়েছে। বিপদ কেটে গেছে, এমন কথা আবহাওয়া অফিস বলেনি:}}\n{headlines}\n\nস্থানীয় প্রশাসনের কথা মেনে চলুন। সূত্র: আবহাওয়া অধিদপ্তর (BMD)।'**
  String warnNotifyOverBody(String why, String headlines);

  /// No description provided for @warnNotifyWeeklyTitle.
  ///
  /// In bn, this message translates to:
  /// **'এই সপ্তাহের আবহাওয়ার ছোট খবর'**
  String get warnNotifyWeeklyTitle;

  /// No description provided for @warnNotifyWeeklyBody.
  ///
  /// In bn, this message translates to:
  /// **'গত এক সপ্তাহে আপনার এলাকার জন্য BMD-র {count}টি কম ঝুঁকির সতর্কবার্তা ছিল।'**
  String warnNotifyWeeklyBody(String count);

  /// No description provided for @warnNotifyLastCheck.
  ///
  /// In bn, this message translates to:
  /// **'শেষবার খবর নেওয়া হয়েছে'**
  String get warnNotifyLastCheck;

  /// No description provided for @warnNotifyNeverChecked.
  ///
  /// In bn, this message translates to:
  /// **'এখনো একবারও খবর নেওয়া যায়নি। ইন্টারনেট চালু করে অ্যাপ খুলুন।'**
  String get warnNotifyNeverChecked;

  /// No description provided for @warnNotifyPermissionOn.
  ///
  /// In bn, this message translates to:
  /// **'নোটিফিকেশন চালু আছে'**
  String get warnNotifyPermissionOn;

  /// No description provided for @warnNotifyPermissionOff.
  ///
  /// In bn, this message translates to:
  /// **'নোটিফিকেশন বন্ধ। কোনো সতর্কবার্তা আসবে না।'**
  String get warnNotifyPermissionOff;

  /// No description provided for @warnNotifyPermissionFix.
  ///
  /// In bn, this message translates to:
  /// **'নোটিফিকেশন চালু করুন'**
  String get warnNotifyPermissionFix;

  /// No description provided for @warnNotifySpeak.
  ///
  /// In bn, this message translates to:
  /// **'বড় বিপদের বার্তা পড়ে শোনাও'**
  String get warnNotifySpeak;

  /// No description provided for @warnNotifySpeakDesc.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপ বন্ধ থাকলেও ফোন জোরে পড়ে শোনানোর চেষ্টা করবে'**
  String get warnNotifySpeakDesc;

  /// No description provided for @warnNotifyTestSection.
  ///
  /// In bn, this message translates to:
  /// **'পরীক্ষা করে দেখুন'**
  String get warnNotifyTestSection;

  /// No description provided for @warnNotifyTestSend.
  ///
  /// In bn, this message translates to:
  /// **'পরীক্ষার বার্তা পাঠান'**
  String get warnNotifyTestSend;

  /// No description provided for @warnNotifyTestLoud.
  ///
  /// In bn, this message translates to:
  /// **'জোরে বাজা বার্তা শুনুন'**
  String get warnNotifyTestLoud;

  /// No description provided for @warnNotifyTestTitle.
  ///
  /// In bn, this message translates to:
  /// **'পরীক্ষা: এটি আসল সতর্কবার্তা নয়'**
  String get warnNotifyTestTitle;

  /// No description provided for @warnNotifyTestBody.
  ///
  /// In bn, this message translates to:
  /// **'এটি শুধু পরীক্ষা। কোনো বিপদ নেই। আসল সতর্কবার্তা এভাবেই আসবে।'**
  String get warnNotifyTestBody;

  /// No description provided for @warnNotifyTestSent.
  ///
  /// In bn, this message translates to:
  /// **'পরীক্ষার বার্তা পাঠানো হয়েছে'**
  String get warnNotifyTestSent;

  /// No description provided for @warnNotifyTestFailed.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা দেখানো যায়নি। আগে নোটিফিকেশন চালু করুন।'**
  String get warnNotifyTestFailed;

  /// No description provided for @warnNotifyKeepSection.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপ বন্ধ থাকলেও যেন বার্তা আসে'**
  String get warnNotifyKeepSection;

  /// No description provided for @warnNotifyKeepDesc.
  ///
  /// In bn, this message translates to:
  /// **'অনেক ফোন চার্জ বাঁচাতে অ্যাপ বন্ধ করে দেয়। ধাপগুলো একবার করে রাখুন। ফোনভেদে নাম একটু আলাদা হতে পারে।'**
  String get warnNotifyKeepDesc;

  /// No description provided for @warnNotifyOtherPhones.
  ///
  /// In bn, this message translates to:
  /// **'অন্য ফোনের ধাপ'**
  String get warnNotifyOtherPhones;

  /// No description provided for @warnNotifyBrandOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্যান্য ফোন'**
  String get warnNotifyBrandOther;

  /// No description provided for @warnNotifyStepsXiaomi.
  ///
  /// In bn, this message translates to:
  /// **'নিচের ‘অ্যাপের সেটিংস’ বোতামে চাপুন\n‘Autostart’ চালু করুন\n‘Battery saver’ খুলে ‘No restrictions’ বেছে নিন\nসাম্প্রতিক অ্যাপের তালিকায় অ্যাপটি চেপে ধরে তালা চিহ্নে চাপুন'**
  String get warnNotifyStepsXiaomi;

  /// No description provided for @warnNotifyStepsVivo.
  ///
  /// In bn, this message translates to:
  /// **'ফোনের সেটিংসে ‘Battery’ খুলুন\n‘Background power consumption’ খুঁজে এই অ্যাপকে অনুমতি দিন\nসেটিংসে ‘Autostart’ লিখে খুঁজে এই অ্যাপ চালু করুন'**
  String get warnNotifyStepsVivo;

  /// No description provided for @warnNotifyStepsOppo.
  ///
  /// In bn, this message translates to:
  /// **'নিচের ‘অ্যাপের সেটিংস’ বোতামে চাপুন\n‘Battery usage’ খুলুন\n‘Allow background activity’ চালু করুন\n‘Allow auto launch’ চালু করুন'**
  String get warnNotifyStepsOppo;

  /// No description provided for @warnNotifyStepsSamsung.
  ///
  /// In bn, this message translates to:
  /// **'নিচের ‘অ্যাপের সেটিংস’ বোতামে চাপুন\n‘Battery’ খুলে ‘Unrestricted’ বেছে নিন\nফোনের সেটিংসে ‘Battery’, তারপর ‘Background usage limits’ খুলুন\n‘Never sleeping apps’-এ এই অ্যাপ যোগ করুন'**
  String get warnNotifyStepsSamsung;

  /// No description provided for @warnNotifyStepsOther.
  ///
  /// In bn, this message translates to:
  /// **'নিচের ‘অ্যাপের সেটিংস’ বোতামে চাপুন\n‘Battery’ খুলে ‘Unrestricted’ বেছে নিন\n‘Autostart’ বা ‘Auto launch’ থাকলে চালু করুন'**
  String get warnNotifyStepsOther;

  /// No description provided for @warnNotifyOpenBattery.
  ///
  /// In bn, this message translates to:
  /// **'ব্যাটারির বাধা তুলে দিন'**
  String get warnNotifyOpenBattery;

  /// No description provided for @warnNotifyOpenApp.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপের সেটিংস'**
  String get warnNotifyOpenApp;

  /// No description provided for @warnNotifyHonest.
  ///
  /// In bn, this message translates to:
  /// **'ফোন এই বার্তা দেরি করাতে বা আটকে দিতে পারে, তাই সতর্কবার্তা আসবেই এমন নিশ্চয়তা নেই। অ্যাপ বন্ধ থাকলে শুধু আপনার রাখা জায়গাগুলোর সতর্কতা দেখা হয়। রেডিও, টিভি ও স্থানীয় ঘোষণাও শুনুন।'**
  String get warnNotifyHonest;

  /// No description provided for @imOkAskTitle.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারকে জানাবেন যে আপনি ঠিক আছেন?'**
  String get imOkAskTitle;

  /// No description provided for @imOkAskBody.
  ///
  /// In bn, this message translates to:
  /// **'পরিবার ও জমা রাখা নম্বরে এসএমএস যাবে। ফোন আপনার জায়গা জানলে সেটাও যাবে। কাছের যেসব ফোনে এই অ্যাপ আছে তারাও পাবে। ত্রাণের সমন্বয়কারীরা পাবে শুধু আপনি অনুমতি দিয়ে থাকলে, আর ইন্টারনেট থাকলে।'**
  String get imOkAskBody;

  /// No description provided for @imOkAskSend.
  ///
  /// In bn, this message translates to:
  /// **'পাঠান'**
  String get imOkAskSend;

  /// No description provided for @placeTitle.
  ///
  /// In bn, this message translates to:
  /// **'আমার জায়গা'**
  String get placeTitle;

  /// No description provided for @placeDesc.
  ///
  /// In bn, this message translates to:
  /// **'বাড়ি, গ্রাম বা আপনজনের এলাকার সতর্কতা পান'**
  String get placeDesc;

  /// No description provided for @placePrompt.
  ///
  /// In bn, this message translates to:
  /// **'কোন জায়গার সতর্কতা চান?'**
  String get placePrompt;

  /// No description provided for @placePromptDesc.
  ///
  /// In bn, this message translates to:
  /// **'জেলা বেছে দিন, সেখানকার সতর্কতা সবার আগে দেখাব'**
  String get placePromptDesc;

  /// No description provided for @placeAddDistrict.
  ///
  /// In bn, this message translates to:
  /// **'জেলা বেছে যোগ করুন'**
  String get placeAddDistrict;

  /// No description provided for @placeAddHere.
  ///
  /// In bn, this message translates to:
  /// **'এখন যেখানে আছি, তা যোগ করুন'**
  String get placeAddHere;

  /// No description provided for @placeHereNote.
  ///
  /// In bn, this message translates to:
  /// **'একদম সঠিক অবস্থান রাখা হয় না, প্রায় ১ কিলোমিটার পর্যন্ত মোটামুটি করে রাখা হয়।'**
  String get placeHereNote;

  /// No description provided for @placeLocating.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থান খোঁজা হচ্ছে...'**
  String get placeLocating;

  /// No description provided for @placeNameLabel.
  ///
  /// In bn, this message translates to:
  /// **'এই জায়গার নাম (না দিলেও চলবে)'**
  String get placeNameLabel;

  /// No description provided for @placeNameHint.
  ///
  /// In bn, this message translates to:
  /// **'যেমন: মায়ের বাড়ি'**
  String get placeNameHint;

  /// No description provided for @placeRename.
  ///
  /// In bn, this message translates to:
  /// **'নাম বদলান'**
  String get placeRename;

  /// No description provided for @placeRemove.
  ///
  /// In bn, this message translates to:
  /// **'বাদ দিন'**
  String get placeRemove;

  /// No description provided for @placeRemoved.
  ///
  /// In bn, this message translates to:
  /// **'{name} বাদ দেওয়া হয়েছে'**
  String placeRemoved(String name);

  /// No description provided for @placeUndo.
  ///
  /// In bn, this message translates to:
  /// **'ফিরিয়ে আনুন'**
  String get placeUndo;

  /// No description provided for @placeFull.
  ///
  /// In bn, this message translates to:
  /// **'সবচেয়ে বেশি {count}টি জায়গা রাখা যায়। নতুন জায়গা দিতে একটি বাদ দিন।'**
  String placeFull(String count);

  /// No description provided for @placeExists.
  ///
  /// In bn, this message translates to:
  /// **'এই জায়গা আগে থেকেই আছে'**
  String get placeExists;

  /// No description provided for @placeNear.
  ///
  /// In bn, this message translates to:
  /// **'{district} জেলার আশেপাশে'**
  String placeNear(String district);

  /// No description provided for @placeHere.
  ///
  /// In bn, this message translates to:
  /// **'এখন যেখানে আছেন'**
  String get placeHere;

  /// No description provided for @placeStatusQuiet.
  ///
  /// In bn, this message translates to:
  /// **'কোনো সতর্কতা নেই'**
  String get placeStatusQuiet;

  /// No description provided for @placeStatusUnknown.
  ///
  /// In bn, this message translates to:
  /// **'এখনো জানা যায়নি'**
  String get placeStatusUnknown;

  /// No description provided for @placeOutdoors.
  ///
  /// In bn, this message translates to:
  /// **'বজ্রপাতের সতর্কতা জোরে জানান'**
  String get placeOutdoors;

  /// No description provided for @placeOutdoorsDesc.
  ///
  /// In bn, this message translates to:
  /// **'যারা মাঠে, নৌকায় বা ছাদে কাজ করেন, তাদের জন্য'**
  String get placeOutdoorsDesc;

  /// No description provided for @warnTitle.
  ///
  /// In bn, this message translates to:
  /// **'সরকারি সতর্কতা'**
  String get warnTitle;

  /// No description provided for @warnOfficial.
  ///
  /// In bn, this message translates to:
  /// **'আবহাওয়া অফিসের সতর্কতা'**
  String get warnOfficial;

  /// No description provided for @warnSource.
  ///
  /// In bn, this message translates to:
  /// **'বাংলাদেশ আবহাওয়া অধিদপ্তর (BMD)'**
  String get warnSource;

  /// No description provided for @warnQuiet.
  ///
  /// In bn, this message translates to:
  /// **'আপনার জায়গায় এখন আবহাওয়া অফিসের কোনো সতর্কতা নেই'**
  String get warnQuiet;

  /// No description provided for @warnUnknown.
  ///
  /// In bn, this message translates to:
  /// **'আবহাওয়া অফিসের সতর্কতা এখনো জানা যায়নি'**
  String get warnUnknown;

  /// No description provided for @warnElsewhere.
  ///
  /// In bn, this message translates to:
  /// **'দেশের অন্য জায়গায়'**
  String get warnElsewhere;

  /// No description provided for @warnInternational.
  ///
  /// In bn, this message translates to:
  /// **'আন্তর্জাতিক সূত্রের খবর'**
  String get warnInternational;

  /// No description provided for @warnDanger.
  ///
  /// In bn, this message translates to:
  /// **'বিপদ'**
  String get warnDanger;

  /// No description provided for @warnPrepare.
  ///
  /// In bn, this message translates to:
  /// **'প্রস্তুত হোন'**
  String get warnPrepare;

  /// No description provided for @warnInfo.
  ///
  /// In bn, this message translates to:
  /// **'জেনে রাখুন'**
  String get warnInfo;

  /// No description provided for @warnUntil.
  ///
  /// In bn, this message translates to:
  /// **'{time} পর্যন্ত'**
  String warnUntil(String time);

  /// No description provided for @warnFrom.
  ///
  /// In bn, this message translates to:
  /// **'{time} থেকে'**
  String warnFrom(String time);

  /// No description provided for @warnIssued.
  ///
  /// In bn, this message translates to:
  /// **'জানানো হয়েছে: {time}'**
  String warnIssued(String time);

  /// No description provided for @warnTomorrow.
  ///
  /// In bn, this message translates to:
  /// **'আগামীকাল'**
  String get warnTomorrow;

  /// No description provided for @warnClock.
  ///
  /// In bn, this message translates to:
  /// **'{part, select, dawn{ভোর} morning{সকাল} noon{দুপুর} afternoon{বিকাল} evening{সন্ধ্যা} other{রাত}} {time}'**
  String warnClock(String time, String part);

  /// No description provided for @warnYourPlaces.
  ///
  /// In bn, this message translates to:
  /// **'আপনার জায়গা: {places}'**
  String warnYourPlaces(String places);

  /// No description provided for @warnOutside.
  ///
  /// In bn, this message translates to:
  /// **'আপনার কোনো জায়গা এই সতর্কতার মধ্যে নেই'**
  String get warnOutside;

  /// No description provided for @warnInstruction.
  ///
  /// In bn, this message translates to:
  /// **'আবহাওয়া অফিসের নির্দেশ'**
  String get warnInstruction;

  /// No description provided for @warnDetails.
  ///
  /// In bn, this message translates to:
  /// **'বিস্তারিত'**
  String get warnDetails;

  /// No description provided for @warnAreas.
  ///
  /// In bn, this message translates to:
  /// **'যেসব এলাকার জন্য'**
  String get warnAreas;

  /// No description provided for @warnOtherLanguage.
  ///
  /// In bn, this message translates to:
  /// **'আবহাওয়া অফিস এটুকু শুধু ইংরেজিতে জানিয়েছে'**
  String get warnOtherLanguage;

  /// No description provided for @warnReadAloud.
  ///
  /// In bn, this message translates to:
  /// **'পড়ে শোনান'**
  String get warnReadAloud;

  /// No description provided for @warnReadFailed.
  ///
  /// In bn, this message translates to:
  /// **'পড়ে শোনানো যাচ্ছে না'**
  String get warnReadFailed;

  /// No description provided for @warnOriginal.
  ///
  /// In bn, this message translates to:
  /// **'মূল সতর্কতা দেখুন'**
  String get warnOriginal;

  /// No description provided for @warnOpen.
  ///
  /// In bn, this message translates to:
  /// **'পুরো সতর্কতা দেখুন'**
  String get warnOpen;

  /// No description provided for @warnHouse.
  ///
  /// In bn, this message translates to:
  /// **'আমার বাড়ির জন্য এর মানে'**
  String get warnHouse;

  /// No description provided for @warnEnded.
  ///
  /// In bn, this message translates to:
  /// **'এই সতর্কতা শেষ হয়ে গেছে'**
  String get warnEnded;

  /// No description provided for @warnEndedDesc.
  ///
  /// In bn, this message translates to:
  /// **'এখন কোন সতর্কতা চলছে, তা দেখে নিন'**
  String get warnEndedDesc;

  /// No description provided for @warnMissing.
  ///
  /// In bn, this message translates to:
  /// **'এই সতর্কতা এখন আনা যাচ্ছে না'**
  String get warnMissing;

  /// No description provided for @warnMissingDesc.
  ///
  /// In bn, this message translates to:
  /// **'এটি এখনো চালু থাকতে পারে। ইন্টারনেট চালু করে আবার চেষ্টা করুন।'**
  String get warnMissingDesc;

  /// No description provided for @planTitle.
  ///
  /// In bn, this message translates to:
  /// **'আমাদের পরিকল্পনা'**
  String get planTitle;

  /// No description provided for @planSteps.
  ///
  /// In bn, this message translates to:
  /// **'যা যা করব'**
  String get planSteps;

  /// No description provided for @planKit.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি ব্যাগে যা থাকবে'**
  String get planKit;

  /// No description provided for @planAiWritten.
  ///
  /// In bn, this message translates to:
  /// **'নিচের লেখাটি AI লিখেছে। এতে ভুল থাকতে পারে।'**
  String get planAiWritten;

  /// No description provided for @planAiNotCounted.
  ///
  /// In bn, this message translates to:
  /// **'AI-এর লেখা কাজগুলো প্রস্তুতির হিসাবে ধরা হয় না।'**
  String get planAiNotCounted;

  /// No description provided for @planAiWriting.
  ///
  /// In bn, this message translates to:
  /// **'AI আরও কিছু লিখছে। উপরে যা আছে তা এখনই কাজে লাগাতে পারেন।'**
  String get planAiWriting;

  /// No description provided for @planAiFailed.
  ///
  /// In bn, this message translates to:
  /// **'AI এবার লিখতে পারেনি। আপনার পরিকল্পনা ঠিক আছে।'**
  String get planAiFailed;

  /// No description provided for @planAskAi.
  ///
  /// In bn, this message translates to:
  /// **'AI থেকে আরও নিন'**
  String get planAskAi;

  /// No description provided for @planMadeAt.
  ///
  /// In bn, this message translates to:
  /// **'তৈরি: {when}'**
  String planMadeAt(String when);

  /// No description provided for @planCheckAgain.
  ///
  /// In bn, this message translates to:
  /// **'কবে আবার দেখবেন?'**
  String get planCheckAgain;

  /// No description provided for @planCheckOn.
  ///
  /// In bn, this message translates to:
  /// **'আবার দেখুন: {date}'**
  String planCheckOn(String date);

  /// No description provided for @planCheckNow.
  ///
  /// In bn, this message translates to:
  /// **'আবার দেখার সময় হয়েছে'**
  String get planCheckNow;

  /// No description provided for @planCheckClear.
  ///
  /// In bn, this message translates to:
  /// **'তারিখ মুছুন'**
  String get planCheckClear;

  /// No description provided for @planCheckDue.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি ব্যাগের {count}টি জিনিস আবার দেখার সময় হয়েছে'**
  String planCheckDue(String count);

  /// No description provided for @planShare.
  ///
  /// In bn, this message translates to:
  /// **'SMS-এ পাঠান'**
  String get planShare;

  /// No description provided for @planShareSms.
  ///
  /// In bn, this message translates to:
  /// **'SMS খুলুন'**
  String get planShareSms;

  /// No description provided for @planShareHealth.
  ///
  /// In bn, this message translates to:
  /// **'অসুখের কথাও লিখুন'**
  String get planShareHealth;

  /// No description provided for @planShareFailed.
  ///
  /// In bn, this message translates to:
  /// **'SMS অ্যাপ খোলা যাচ্ছে না'**
  String get planShareFailed;

  /// No description provided for @planNotSaved.
  ///
  /// In bn, this message translates to:
  /// **'সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।'**
  String get planNotSaved;

  /// No description provided for @planUnreadable.
  ///
  /// In bn, this message translates to:
  /// **'আপনার বাড়ির তথ্য এখন পড়া যাচ্ছে না। তথ্য মুছে যায়নি। একটু পরে আবার চেষ্টা করুন।'**
  String get planUnreadable;

  /// No description provided for @planChooseHome.
  ///
  /// In bn, this message translates to:
  /// **'ঘরের ধরন বেছে নিন'**
  String get planChooseHome;

  /// No description provided for @planNamedCounted.
  ///
  /// In bn, this message translates to:
  /// **'এই সংখ্যার মধ্যে আছেন: {names}'**
  String planNamedCounted(String names);

  /// No description provided for @planOneOfCounted.
  ///
  /// In bn, this message translates to:
  /// **'আগে গোনা {count} জনের একজন'**
  String planOneOfCounted(String count);

  /// No description provided for @pairDangerProven.
  ///
  /// In bn, this message translates to:
  /// **'{danger} · {phone}\nতার নিজের ফোন থেকে পাঠানো'**
  String pairDangerProven(String danger, String phone);

  /// No description provided for @pairSafeProven.
  ///
  /// In bn, this message translates to:
  /// **'{name} নিরাপদ আছেন'**
  String pairSafeProven(String name);

  /// No description provided for @pairSafeClaimed.
  ///
  /// In bn, this message translates to:
  /// **'{name} বলছেন, তিনি নিরাপদ'**
  String pairSafeClaimed(String name);

  /// No description provided for @pairVerified.
  ///
  /// In bn, this message translates to:
  /// **'যাচাই করা: তার নিজের ফোন থেকে'**
  String get pairVerified;

  /// No description provided for @pairNotVerified.
  ///
  /// In bn, this message translates to:
  /// **'যাচাই করা হয়নি'**
  String get pairNotVerified;

  /// No description provided for @pairOpenMap.
  ///
  /// In bn, this message translates to:
  /// **'ম্যাপে দেখুন'**
  String get pairOpenMap;

  /// No description provided for @pairTitle.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের ফোন যুক্ত করুন'**
  String get pairTitle;

  /// No description provided for @pairWhy.
  ///
  /// In bn, this message translates to:
  /// **'ফোন যুক্ত থাকলে “আমি নিরাপদ” বা “আমি বিপদে” বার্তা সত্যিই আপনার পরিবারের ফোন থেকে এসেছে কি না, অ্যাপ তা বলতে পারে। এতে ইন্টারনেট লাগে না।'**
  String get pairWhy;

  /// No description provided for @pairMine.
  ///
  /// In bn, this message translates to:
  /// **'আমার কোড'**
  String get pairMine;

  /// No description provided for @pairHow.
  ///
  /// In bn, this message translates to:
  /// **'অন্য ফোনের ক্যামেরা খুলে এই কোডের দিকে ধরতে বলুন। তাতে সংযোগ খুলবে।'**
  String get pairHow;

  /// No description provided for @pairMyNumber.
  ///
  /// In bn, this message translates to:
  /// **'আমার ছয় সংখ্যা'**
  String get pairMyNumber;

  /// No description provided for @pairCameraFails.
  ///
  /// In bn, this message translates to:
  /// **'ক্যামেরায় কিছু না খুললে কোডটি এসএমএসে পাঠান বা কপি করুন। তারা এই পাতায় সেটি পেস্ট করবেন।'**
  String get pairCameraFails;

  /// No description provided for @pairSendSms.
  ///
  /// In bn, this message translates to:
  /// **'এসএমএসে পাঠান'**
  String get pairSendSms;

  /// No description provided for @pairSmsBody.
  ///
  /// In bn, this message translates to:
  /// **'সংযোগ অ্যাপে আমাকে যুক্ত করুন। এই লিংক খুলুন, অথবা পুরো বার্তাটি কপি করে অ্যাপের “পরিবারের ফোন যুক্ত করুন” পাতায় পেস্ট করুন:\n{link}'**
  String pairSmsBody(String link);

  /// No description provided for @pairCopy.
  ///
  /// In bn, this message translates to:
  /// **'কোড কপি করুন'**
  String get pairCopy;

  /// No description provided for @pairCopied.
  ///
  /// In bn, this message translates to:
  /// **'কোড কপি হয়েছে'**
  String get pairCopied;

  /// No description provided for @pairNeedsName.
  ///
  /// In bn, this message translates to:
  /// **'আগে আপনার নাম লিখুন, যাতে পরিবার চিনতে পারে কে যুক্ত হচ্ছেন।'**
  String get pairNeedsName;

  /// No description provided for @pairNoKey.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোন এখন গোপন কোড রাখতে পারছে না। আপনার বার্তা যাবে, তবে যাচাই করা যাবে না। পরে আবার চেষ্টা করুন।'**
  String get pairNoKey;

  /// No description provided for @pairTheirs.
  ///
  /// In bn, this message translates to:
  /// **'তাদের কোড'**
  String get pairTheirs;

  /// No description provided for @pairTheirsHow.
  ///
  /// In bn, this message translates to:
  /// **'তাদের ফোনেও এই পাতা খুলুন, তারপর আপনার ক্যামেরা দিয়ে তাদের কোড দেখুন।'**
  String get pairTheirsHow;

  /// No description provided for @pairPaste.
  ///
  /// In bn, this message translates to:
  /// **'পাওয়া কোড পেস্ট করুন'**
  String get pairPaste;

  /// No description provided for @pairPasteField.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা বা লিংক এখানে পেস্ট করুন'**
  String get pairPasteField;

  /// No description provided for @pairNext.
  ///
  /// In bn, this message translates to:
  /// **'পরবর্তী'**
  String get pairNext;

  /// No description provided for @pairAsks.
  ///
  /// In bn, this message translates to:
  /// **'যুক্ত হতে চান'**
  String get pairAsks;

  /// No description provided for @pairNoPhone.
  ///
  /// In bn, this message translates to:
  /// **'ফোন নম্বর দেওয়া নেই'**
  String get pairNoPhone;

  /// No description provided for @pairTheirNumber.
  ///
  /// In bn, this message translates to:
  /// **'তাদের ছয় সংখ্যা'**
  String get pairTheirNumber;

  /// No description provided for @pairCompare.
  ///
  /// In bn, this message translates to:
  /// **'তাদের জিজ্ঞেস করুন, তাদের ফোনে “আমার ছয় সংখ্যা” কত। না মিললে যুক্ত করবেন না: কোডটি অন্য কারও হতে পারে।'**
  String get pairCompare;

  /// No description provided for @pairWho.
  ///
  /// In bn, this message translates to:
  /// **'ইনি কে?'**
  String get pairWho;

  /// No description provided for @pairNewPerson.
  ///
  /// In bn, this message translates to:
  /// **'তালিকায় নেই, নতুন যোগ করুন'**
  String get pairNewPerson;

  /// No description provided for @pairRelation.
  ///
  /// In bn, this message translates to:
  /// **'পরিবার'**
  String get pairRelation;

  /// No description provided for @pairReplaceWarning.
  ///
  /// In bn, this message translates to:
  /// **'{name} আগে থেকেই অন্য একটি ফোনে যুক্ত আছেন। নতুন ফোন নিলে বা অ্যাপ আবার বসালে এমন হয়। নিশ্চিত না হলে আগে তাকে ফোন করুন। বদলালে তার আগের ফোনের বার্তা আর যাচাই করা দেখাবে না।'**
  String pairReplaceWarning(String name);

  /// No description provided for @pairAdd.
  ///
  /// In bn, this message translates to:
  /// **'সংখ্যা মিলেছে, যুক্ত করুন'**
  String get pairAdd;

  /// No description provided for @pairReplace.
  ///
  /// In bn, this message translates to:
  /// **'সংখ্যা মিলেছে, ফোন বদলান'**
  String get pairReplace;

  /// No description provided for @pairDont.
  ///
  /// In bn, this message translates to:
  /// **'যুক্ত করবেন না'**
  String get pairDont;

  /// No description provided for @pairDone.
  ///
  /// In bn, this message translates to:
  /// **'যুক্ত হয়েছে। এবার আপনার কোড তাদের দেখান।'**
  String get pairDone;

  /// No description provided for @pairFailed.
  ///
  /// In bn, this message translates to:
  /// **'যুক্ত করা যায়নি। আবার চেষ্টা করুন।'**
  String get pairFailed;

  /// No description provided for @pairAlready.
  ///
  /// In bn, this message translates to:
  /// **'{name} আগেই যুক্ত আছেন।'**
  String pairAlready(String name);

  /// No description provided for @pairOwnLink.
  ///
  /// In bn, this message translates to:
  /// **'এটি আপনার নিজের কোড। অন্য ফোন দিয়ে এটি খুলতে হবে।'**
  String get pairOwnLink;

  /// No description provided for @pairBadLink.
  ///
  /// In bn, this message translates to:
  /// **'এই কোড ঠিক নেই'**
  String get pairBadLink;

  /// No description provided for @pairBadLinkDesc.
  ///
  /// In bn, this message translates to:
  /// **'কোডটি কেটে গেছে বা বদলে গেছে। তাদের আবার পাঠাতে বলুন, অথবা তাদের ফোন থেকে সরাসরি দেখুন।'**
  String get pairBadLinkDesc;

  /// No description provided for @pairLockTitle.
  ///
  /// In bn, this message translates to:
  /// **'লক স্ক্রিনে তথ্য কার্ড'**
  String get pairLockTitle;

  /// No description provided for @pairLockDesc.
  ///
  /// In bn, this message translates to:
  /// **'ফোন লক থাকলেও সাহায্যকারী পড়তে পারবেন'**
  String get pairLockDesc;

  /// No description provided for @pairLockWarning.
  ///
  /// In bn, this message translates to:
  /// **'যার হাতেই এই ফোন থাকবে, তিনি লক না খুলেই এই তথ্য পড়তে পারবেন।'**
  String get pairLockWarning;

  /// No description provided for @pairLockLimits.
  ///
  /// In bn, this message translates to:
  /// **'নিজে চালু না করলে এটি বন্ধ থাকে। ফোন বন্ধ করে চালু করলে কার্ডটি মুছে যায়, আর অ্যাপ একবার খুললে ফিরে আসে। চালু করার পর ফোন লক করে দেখে নিন। দেখা না গেলে ফোনের সেটিংসে লক স্ক্রিনে নোটিফিকেশন দেখানো চালু করুন।'**
  String get pairLockLimits;

  /// No description provided for @pairLockNobody.
  ///
  /// In bn, this message translates to:
  /// **'আগে পরিবারে অন্তত একজনকে যোগ করুন।'**
  String get pairLockNobody;

  /// No description provided for @pairLockPerson.
  ///
  /// In bn, this message translates to:
  /// **'কার তথ্য?'**
  String get pairLockPerson;

  /// No description provided for @pairLockFields.
  ///
  /// In bn, this message translates to:
  /// **'কী কী দেখাবে?'**
  String get pairLockFields;

  /// No description provided for @pairLockCall.
  ///
  /// In bn, this message translates to:
  /// **'কাকে ফোন করতে হবে?'**
  String get pairLockCall;

  /// No description provided for @pairLockNoCall.
  ///
  /// In bn, this message translates to:
  /// **'কোনো নম্বর দেখাবে না'**
  String get pairLockNoCall;

  /// No description provided for @pairLockPreview.
  ///
  /// In bn, this message translates to:
  /// **'লক স্ক্রিনে যা দেখা যাবে'**
  String get pairLockPreview;

  /// No description provided for @pairLockEmpty.
  ///
  /// In bn, this message translates to:
  /// **'দেখানোর মতো কোনো তথ্য নেই'**
  String get pairLockEmpty;

  /// No description provided for @pairLockOn.
  ///
  /// In bn, this message translates to:
  /// **'লক স্ক্রিনে দেখান'**
  String get pairLockOn;

  /// No description provided for @pairLockUpdate.
  ///
  /// In bn, this message translates to:
  /// **'নতুন করে দেখান'**
  String get pairLockUpdate;

  /// No description provided for @pairLockOff.
  ///
  /// In bn, this message translates to:
  /// **'লক স্ক্রিন থেকে সরান'**
  String get pairLockOff;

  /// No description provided for @pairLockDone.
  ///
  /// In bn, this message translates to:
  /// **'কার্ড চালু হয়েছে। ফোন লক করে দেখে নিন।'**
  String get pairLockDone;

  /// No description provided for @pairLockRemoved.
  ///
  /// In bn, this message translates to:
  /// **'কার্ড সরানো হয়েছে'**
  String get pairLockRemoved;

  /// No description provided for @pairLockFailed.
  ///
  /// In bn, this message translates to:
  /// **'কার্ড দেখানো যায়নি। ফোনের সেটিংসে এই অ্যাপের নোটিফিকেশন চালু আছে কি না দেখুন।'**
  String get pairLockFailed;

  /// No description provided for @myDataTitle.
  ///
  /// In bn, this message translates to:
  /// **'আমার তথ্য'**
  String get myDataTitle;

  /// No description provided for @myDataTileDesc.
  ///
  /// In bn, this message translates to:
  /// **'কপি রাখা, ফিরিয়ে আনা বা মুছে ফেলা'**
  String get myDataTileDesc;

  /// No description provided for @myDataIntro.
  ///
  /// In bn, this message translates to:
  /// **'আপনার লেখা তথ্য এই ফোনে থাকে। কিছু তথ্য ইন্টারনেটেও যেতে পারে: কী যাবে তা সেটিংসের গোপনীয়তা পাতায় আপনি ঠিক করেন। ফোন হারালে বা বদলালে তথ্য ফিরে পেতে একটি কপি রাখুন।'**
  String get myDataIntro;

  /// No description provided for @myDataBackup.
  ///
  /// In bn, this message translates to:
  /// **'কপি রাখুন'**
  String get myDataBackup;

  /// No description provided for @myDataBackupDesc.
  ///
  /// In bn, this message translates to:
  /// **'পরিবার, জায়গা, পরিচিতি, প্রস্তুতি ও সেটিংস একটি ফাইলে থাকবে। ফাইলটি পাসওয়ার্ড দিয়ে বন্ধ থাকবে।'**
  String get myDataBackupDesc;

  /// No description provided for @myDataNotInside.
  ///
  /// In bn, this message translates to:
  /// **'ফাইলে থাকবে না: ছবি, কাছের ফোনের সঙ্গে চ্যাট, এই ফোনের গোপন কোড ও এপিআই কী। নতুন ফোনে পরিবারের সঙ্গে আবার যুক্ত হতে হবে।'**
  String get myDataNotInside;

  /// No description provided for @myDataWithChat.
  ///
  /// In bn, this message translates to:
  /// **'সহায়কের সঙ্গে চ্যাটও রাখুন'**
  String get myDataWithChat;

  /// No description provided for @myDataBackupMake.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল তৈরি করুন'**
  String get myDataBackupMake;

  /// No description provided for @myDataRestore.
  ///
  /// In bn, this message translates to:
  /// **'কপি ফিরিয়ে আনুন'**
  String get myDataRestore;

  /// No description provided for @myDataRestoreDesc.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল খুলে আগে দেখাবে ভেতরে কী আছে। আপনি রাজি না হওয়া পর্যন্ত কিছু বদলাবে না।'**
  String get myDataRestoreDesc;

  /// No description provided for @myDataRestoreOpen.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল খুলুন'**
  String get myDataRestoreOpen;

  /// No description provided for @myDataDelete.
  ///
  /// In bn, this message translates to:
  /// **'আমার তথ্য মুছুন'**
  String get myDataDelete;

  /// No description provided for @myDataDeleteDesc.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোন থেকে সব মুছে নতুন করে শুরু'**
  String get myDataDeleteDesc;

  /// No description provided for @myDataSaving.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল তৈরি হচ্ছে। কিছুক্ষণ লাগতে পারে।'**
  String get myDataSaving;

  /// No description provided for @myDataSaved.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল রাখা হয়েছে। পাসওয়ার্ডটি মনে রাখুন।'**
  String get myDataSaved;

  /// No description provided for @myDataNotSaved.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল রাখা হয়নি'**
  String get myDataNotSaved;

  /// No description provided for @myDataSaveFailed.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল তৈরি করা যায়নি, তাই কোনো কপি নেই। আবার চেষ্টা করুন।'**
  String get myDataSaveFailed;

  /// No description provided for @myDataOpening.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল খোলা হচ্ছে। কিছুক্ষণ লাগতে পারে।'**
  String get myDataOpening;

  /// No description provided for @myDataNotABackup.
  ///
  /// In bn, this message translates to:
  /// **'এটি সংযোগ অ্যাপের ফাইল নয়। কিছু বদলায়নি।'**
  String get myDataNotABackup;

  /// No description provided for @myDataNewer.
  ///
  /// In bn, this message translates to:
  /// **'ফাইলটি অ্যাপের নতুন সংস্করণে তৈরি। আগে অ্যাপ হালনাগাদ করুন। কিছু বদলায়নি।'**
  String get myDataNewer;

  /// No description provided for @myDataDamaged.
  ///
  /// In bn, this message translates to:
  /// **'ফাইলটি নষ্ট হয়ে গেছে, তাই পড়া যাচ্ছে না। কিছু বদলায়নি।'**
  String get myDataDamaged;

  /// No description provided for @myDataWrongPassword.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড মেলেনি। কিছু বদলায়নি।'**
  String get myDataWrongPassword;

  /// No description provided for @myDataOpenFailed.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল খোলা যায়নি। কিছু বদলায়নি।'**
  String get myDataOpenFailed;

  /// No description provided for @myDataPassword.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড'**
  String get myDataPassword;

  /// No description provided for @myDataPasswordNew.
  ///
  /// In bn, this message translates to:
  /// **'একটি পাসওয়ার্ড দিন'**
  String get myDataPasswordNew;

  /// No description provided for @myDataPasswordAgain.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড আবার লিখুন'**
  String get myDataPasswordAgain;

  /// No description provided for @myDataPasswordShow.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড দেখান'**
  String get myDataPasswordShow;

  /// No description provided for @myDataPasswordWarning.
  ///
  /// In bn, this message translates to:
  /// **'পাসওয়ার্ড ভুলে গেলে ফাইলটি আর কেউ খুলতে পারবে না, আমরাও না।'**
  String get myDataPasswordWarning;

  /// No description provided for @myDataPasswordShort.
  ///
  /// In bn, this message translates to:
  /// **'অন্তত {count}টি অক্ষর দিন'**
  String myDataPasswordShort(String count);

  /// No description provided for @myDataPasswordDiffers.
  ///
  /// In bn, this message translates to:
  /// **'দুইবার একই পাসওয়ার্ড লেখা হয়নি'**
  String get myDataPasswordDiffers;

  /// No description provided for @myDataMade.
  ///
  /// In bn, this message translates to:
  /// **'কপি রাখার তারিখ: {date}'**
  String myDataMade(String date);

  /// No description provided for @myDataReplaceWarning.
  ///
  /// In bn, this message translates to:
  /// **'টিক দেওয়া অংশে এই ফোনে এখন যা আছে, তা মুছে ফাইলের তথ্য বসবে। যা রাখতে চান, তার টিক তুলে দিন।'**
  String get myDataReplaceWarning;

  /// No description provided for @myDataCount.
  ///
  /// In bn, this message translates to:
  /// **'ফাইলে {there}টি'**
  String myDataCount(String there);

  /// No description provided for @myDataCounts.
  ///
  /// In bn, this message translates to:
  /// **'ফাইলে {there}টি, এই ফোনে এখন {here}টি'**
  String myDataCounts(String there, String here);

  /// No description provided for @myDataAskAgain.
  ///
  /// In bn, this message translates to:
  /// **'স্বাস্থ্যের তথ্য অনলাইনে পাঠানো বা লক স্ক্রিনে দেখানোর অনুমতি ফাইল থেকে আসে না। লাগলে আবার চালু করুন।'**
  String get myDataAskAgain;

  /// No description provided for @myDataReplace.
  ///
  /// In bn, this message translates to:
  /// **'টিক দেওয়া অংশ বদলে দিন'**
  String get myDataReplace;

  /// No description provided for @myDataRestoring.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য ফিরিয়ে আনা হচ্ছে'**
  String get myDataRestoring;

  /// No description provided for @myDataRestoreFailed.
  ///
  /// In bn, this message translates to:
  /// **'ফিরিয়ে আনা যায়নি। আগের তথ্য আবার বসানো হয়েছে, একবার দেখে নিন।'**
  String get myDataRestoreFailed;

  /// No description provided for @myDataRestored.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য ফিরে এসেছে'**
  String get myDataRestored;

  /// No description provided for @myDataGroupMe.
  ///
  /// In bn, this message translates to:
  /// **'আমার নাম, নম্বর ও জেলা'**
  String get myDataGroupMe;

  /// No description provided for @myDataGroupFamily.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের সদস্য'**
  String get myDataGroupFamily;

  /// No description provided for @myDataGroupPlaces.
  ///
  /// In bn, this message translates to:
  /// **'জায়গা'**
  String get myDataGroupPlaces;

  /// No description provided for @myDataGroupContacts.
  ///
  /// In bn, this message translates to:
  /// **'জরুরি পরিচিতি'**
  String get myDataGroupContacts;

  /// No description provided for @myDataGroupPlans.
  ///
  /// In bn, this message translates to:
  /// **'প্রস্তুতি ও পরিকল্পনা'**
  String get myDataGroupPlans;

  /// No description provided for @myDataGroupSettings.
  ///
  /// In bn, this message translates to:
  /// **'সেটিংস'**
  String get myDataGroupSettings;

  /// No description provided for @myDataGroupChat.
  ///
  /// In bn, this message translates to:
  /// **'সহায়কের সঙ্গে চ্যাট'**
  String get myDataGroupChat;

  /// No description provided for @myDataSmsWaiting.
  ///
  /// In bn, this message translates to:
  /// **'{count}টি জরুরি বার্তা এখনো পাঠানো হয়নি। মুছলে সেগুলো আর যাবে না।'**
  String myDataSmsWaiting(String count);

  /// No description provided for @myDataGoes.
  ///
  /// In bn, this message translates to:
  /// **'যা মুছে যাবে'**
  String get myDataGoes;

  /// No description provided for @myDataGoesList.
  ///
  /// In bn, this message translates to:
  /// **'• নাম, নম্বর, ছবি ও জেলা\n• পরিবার ও তাদের স্বাস্থ্যের তথ্য\n• জায়গা, পরিচিতি, প্রস্তুতি ও পরিকল্পনা\n• সব চ্যাট, ভয়েস, ছবি ও ভিডিও\n• পাঠানো বাকি থাকা বার্তা ও রিপোর্ট\n• নোটিফিকেশন ও লক স্ক্রিনের কার্ড\n• সেটিংস, এপিআই কী ও এই ফোনের গোপন কোড'**
  String get myDataGoesList;

  /// No description provided for @myDataStays.
  ///
  /// In bn, this message translates to:
  /// **'যা মুছবে না'**
  String get myDataStays;

  /// No description provided for @myDataStaysList.
  ///
  /// In bn, this message translates to:
  /// **'• আগে পাঠানো এসএমএস ও বার্তা\n• অনলাইনে পাঠানো রিপোর্ট এবং অ্যাপের অনলাইন পরিচয় নম্বর\n• গ্যালারিতে রাখা ছবি\n• আপনার রাখা কপির ফাইল'**
  String get myDataStaysList;

  /// No description provided for @myDataModel.
  ///
  /// In bn, this message translates to:
  /// **'ডাউনলোড করা এআই মডেলও মুছুন'**
  String get myDataModel;

  /// No description provided for @myDataModelDesc.
  ///
  /// In bn, this message translates to:
  /// **'এটি অনেক বড় ফাইল। এতে আপনার কোনো তথ্য নেই।'**
  String get myDataModelDesc;

  /// No description provided for @myDataUnderstood.
  ///
  /// In bn, this message translates to:
  /// **'বুঝেছি, এটি আর ফেরানো যাবে না'**
  String get myDataUnderstood;

  /// No description provided for @myDataHold.
  ///
  /// In bn, this message translates to:
  /// **'মুছতে চেপে ধরে রাখুন'**
  String get myDataHold;

  /// No description provided for @myDataHoldHint.
  ///
  /// In bn, this message translates to:
  /// **'মুছতে হলে বোতামটি চেপে ধরে রাখুন'**
  String get myDataHoldHint;

  /// No description provided for @myDataDeleting.
  ///
  /// In bn, this message translates to:
  /// **'মুছে ফেলা হচ্ছে'**
  String get myDataDeleting;

  /// No description provided for @myDataDeleteFailed.
  ///
  /// In bn, this message translates to:
  /// **'সবকিছু মোছা যায়নি। আবার চেষ্টা করুন।'**
  String get myDataDeleteFailed;

  /// No description provided for @myDataDeleted.
  ///
  /// In bn, this message translates to:
  /// **'আপনার তথ্য মুছে ফেলা হয়েছে'**
  String get myDataDeleted;

  /// No description provided for @myDataReopen.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপ বন্ধ করে আবার খুলুন।'**
  String get myDataReopen;

  /// No description provided for @adminClaimedSafe.
  ///
  /// In bn, this message translates to:
  /// **'আরও {count} জন বলছেন তারা নিরাপদ, যাচাই করা হয়নি'**
  String adminClaimedSafe(String count);

  /// No description provided for @sosHoldHint.
  ///
  /// In bn, this message translates to:
  /// **'২ সেকেন্ড চেপে ধরে রাখুন'**
  String get sosHoldHint;

  /// No description provided for @sosHoldMore.
  ///
  /// In bn, this message translates to:
  /// **'এখনো কিছু যায়নি। পুরো ২ সেকেন্ড চেপে ধরে রাখুন।'**
  String get sosHoldMore;

  /// No description provided for @sosDoubleTapHint.
  ///
  /// In bn, this message translates to:
  /// **'চালু করলে ৫ সেকেন্ড গোনা হবে, তারপর মেসেজ যাবে। গোনার সময় বাতিল করা যাবে।'**
  String get sosDoubleTapHint;

  /// No description provided for @sosGoing.
  ///
  /// In bn, this message translates to:
  /// **'SOS যাচ্ছে'**
  String get sosGoing;

  /// No description provided for @sosGoingIn.
  ///
  /// In bn, this message translates to:
  /// **'{seconds} সেকেন্ড পরে SOS মেসেজ যাবে'**
  String sosGoingIn(String seconds);

  /// No description provided for @sosGoingTo.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ ও আপনার পরিবারের কাছে মেসেজ যাবে'**
  String get sosGoingTo;

  /// No description provided for @sosLocating.
  ///
  /// In bn, this message translates to:
  /// **'আপনার জায়গা খুঁজছি, তারপরই মেসেজ যাবে'**
  String get sosLocating;

  /// No description provided for @sosCancelBig.
  ///
  /// In bn, this message translates to:
  /// **'বাতিল করুন'**
  String get sosCancelBig;

  /// No description provided for @sosCancelled.
  ///
  /// In bn, this message translates to:
  /// **'SOS বাতিল হয়েছে। কোনো মেসেজ যায়নি।'**
  String get sosCancelled;

  /// No description provided for @sosTooLate.
  ///
  /// In bn, this message translates to:
  /// **'ফোন থেমে গিয়েছিল, তাই SOS যায়নি। দরকার হলে আবার চেপে ধরুন, বা ৯৯৯ কল করুন।'**
  String get sosTooLate;

  /// No description provided for @sosIsOn.
  ///
  /// In bn, this message translates to:
  /// **'SOS চালু আছে'**
  String get sosIsOn;

  /// No description provided for @sosOpen.
  ///
  /// In bn, this message translates to:
  /// **'SOS চালু আছে। দেখতে চাপুন'**
  String get sosOpen;

  /// No description provided for @sosWasStopped.
  ///
  /// In bn, this message translates to:
  /// **'আপনার SOS থেমে গিয়েছিল'**
  String get sosWasStopped;

  /// No description provided for @sosWasStoppedDesc.
  ///
  /// In bn, this message translates to:
  /// **'{time}-এ SOS পাঠিয়েছিলেন, পরে অ্যাপ বন্ধ হয়ে যায়। এখন পরিবারের কাছে নতুন অবস্থান যাচ্ছে না। আবার চালু করবেন, নাকি শেষ করবেন?'**
  String sosWasStoppedDesc(String time);

  /// No description provided for @sosResume.
  ///
  /// In bn, this message translates to:
  /// **'আবার চালু করুন'**
  String get sosResume;

  /// No description provided for @sosCallFirst.
  ///
  /// In bn, this message translates to:
  /// **'৯৯৯ মেসেজ না-ও দেখতে পারে। এখনই কল করুন।'**
  String get sosCallFirst;

  /// No description provided for @sosWho.
  ///
  /// In bn, this message translates to:
  /// **'কাদের কাছে মেসেজ গেছে'**
  String get sosWho;

  /// No description provided for @sosWhere.
  ///
  /// In bn, this message translates to:
  /// **'অবস্থানের খবর'**
  String get sosWhere;

  /// No description provided for @sosPersonSent.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোন থেকে মেসেজ গেছে'**
  String get sosPersonSent;

  /// No description provided for @sosPersonWaiting.
  ///
  /// In bn, this message translates to:
  /// **'এখনো যায়নি। অ্যাপ খোলা থাকলে আবার চেষ্টা হবে।'**
  String get sosPersonWaiting;

  /// No description provided for @sosPersonSending.
  ///
  /// In bn, this message translates to:
  /// **'পাঠানো হচ্ছে...'**
  String get sosPersonSending;

  /// No description provided for @sosPersonUnknown.
  ///
  /// In bn, this message translates to:
  /// **'গেছে কি না, অ্যাপ জানে না'**
  String get sosPersonUnknown;

  /// No description provided for @sosNoFamily.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের কারও নম্বর রাখা নেই, তাই নতুন অবস্থান কারও কাছে যাবে না।'**
  String get sosNoFamily;

  /// No description provided for @sosHandedOff.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ পাঠানোর অনুমতি নেই, তাই মেসেজ অ্যাপ খোলা হয়েছে। সেখানে \"পাঠান\" চাপুন। নতুন অবস্থান নিজে থেকে যাবে না।'**
  String get sosHandedOff;

  /// No description provided for @sosUpdatesOn.
  ///
  /// In bn, this message translates to:
  /// **'২০০ মিটার সরলে বা প্রতি ১০ মিনিটে শুধু পরিবারকে নতুন অবস্থান পাঠানো হবে, আর {count} বার। এই পাতা খোলা রাখুন: ফোন ঘুমিয়ে গেলে পাঠানো থামতে পারে।'**
  String sosUpdatesOn(String count);

  /// No description provided for @sosUpdateLast.
  ///
  /// In bn, this message translates to:
  /// **'শেষ অবস্থান গেছে {time}-এ'**
  String sosUpdateLast(String time);

  /// No description provided for @sosUpdatesDone.
  ///
  /// In bn, this message translates to:
  /// **'{count} বার অবস্থান পাঠানো হয়েছে। আর নিজে থেকে যাবে না। সাহায্য দরকার হলে কল করুন।'**
  String sosUpdatesDone(String count);

  /// No description provided for @sosUpdateFailed.
  ///
  /// In bn, this message translates to:
  /// **'নতুন অবস্থান পাঠানো যায়নি। আবার চেষ্টা হবে।'**
  String get sosUpdateFailed;

  /// No description provided for @sosUpdateGap.
  ///
  /// In bn, this message translates to:
  /// **'{from} থেকে {to} পর্যন্ত ফোন অ্যাপটিকে থামিয়ে রেখেছিল। তখন কোনো অবস্থান যায়নি।'**
  String sosUpdateGap(String from, String to);

  /// No description provided for @sosNoLocation.
  ///
  /// In bn, this message translates to:
  /// **'ফোন আপনার জায়গা খুঁজে পাচ্ছে না। লোকেশন চালু আছে কি না দেখুন।'**
  String get sosNoLocation;

  /// No description provided for @sosCount.
  ///
  /// In bn, this message translates to:
  /// **'এ পর্যন্ত {messages}টি মেসেজ গেছে। খরচ {parts}টি এসএমএসের সমান।'**
  String sosCount(String messages, String parts);

  /// No description provided for @sosSafeNow.
  ///
  /// In bn, this message translates to:
  /// **'আমি এখন নিরাপদ'**
  String get sosSafeNow;

  /// No description provided for @sosStop.
  ///
  /// In bn, this message translates to:
  /// **'থামান'**
  String get sosStop;

  /// No description provided for @sosSafeAsk.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারকে জানাবেন যে আপনি নিরাপদ?'**
  String get sosSafeAsk;

  /// No description provided for @sosSafeAskBody.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের কাছে একটি মেসেজ যাবে, আর SOS শেষ হবে।'**
  String get sosSafeAskBody;

  /// No description provided for @sosStopAsk.
  ///
  /// In bn, this message translates to:
  /// **'কাউকে না জানিয়ে থামাবেন?'**
  String get sosStopAsk;

  /// No description provided for @sosStopAskBody.
  ///
  /// In bn, this message translates to:
  /// **'পরিবার ভাববে আপনার এখনো সাহায্য দরকার।'**
  String get sosStopAskBody;

  /// No description provided for @sosKeepOn.
  ///
  /// In bn, this message translates to:
  /// **'SOS চালু থাক'**
  String get sosKeepOn;

  /// No description provided for @sosStopped.
  ///
  /// In bn, this message translates to:
  /// **'SOS থেমেছে। পরিবারকে কিছু জানানো হয়নি।'**
  String get sosStopped;

  /// No description provided for @sosOverNobody.
  ///
  /// In bn, this message translates to:
  /// **'SOS শেষ। জানানোর মতো কারও নম্বর নেই।'**
  String get sosOverNobody;

  /// No description provided for @sosStayHint.
  ///
  /// In bn, this message translates to:
  /// **'SOS চালু আছে। শেষ করতে \"আমি এখন নিরাপদ\" বা \"থামান\" চাপুন।'**
  String get sosStayHint;

  /// No description provided for @sosSteps.
  ///
  /// In bn, this message translates to:
  /// **'ধাপে ধাপে দেখুন। SOS চালু থাকবে।'**
  String get sosSteps;

  /// No description provided for @sosAwayBody.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপ খোলা না থাকলে অবস্থান পাঠানো থেমে যেতে পারে। ফিরতে চাপুন।'**
  String get sosAwayBody;

  /// No description provided for @askTitle.
  ///
  /// In bn, this message translates to:
  /// **'আপনজন ঠিক আছে তো?'**
  String get askTitle;

  /// No description provided for @askDesc.
  ///
  /// In bn, this message translates to:
  /// **'এসএমএসে জিজ্ঞাসা করুন। তারা উত্তরে ১ বা ২ লিখে পাঠাবে।'**
  String get askDesc;

  /// No description provided for @askButton.
  ///
  /// In bn, this message translates to:
  /// **'জিজ্ঞাসা করুন'**
  String get askButton;

  /// No description provided for @askChoose.
  ///
  /// In bn, this message translates to:
  /// **'কাকে জিজ্ঞাসা করবেন?'**
  String get askChoose;

  /// No description provided for @askSend.
  ///
  /// In bn, this message translates to:
  /// **'{count} জনকে এসএমএস পাঠান'**
  String askSend(String count);

  /// No description provided for @askCost.
  ///
  /// In bn, this message translates to:
  /// **'প্রত্যেকের জন্য ২টি পর্যন্ত এসএমএসের খরচ লাগবে।'**
  String get askCost;

  /// No description provided for @askTooSoon.
  ///
  /// In bn, this message translates to:
  /// **'একটু আগেই জিজ্ঞাসা করেছেন। ৫ মিনিট পরে আবার পারবেন।'**
  String get askTooSoon;

  /// No description provided for @askWaiting.
  ///
  /// In bn, this message translates to:
  /// **'{time}-এ জিজ্ঞাসা করেছেন, এখনো উত্তর নেই'**
  String askWaiting(String time);

  /// No description provided for @askNotGone.
  ///
  /// In bn, this message translates to:
  /// **'{time}-এ পাঠানোর চেষ্টা হয়েছে, এখনো যায়নি'**
  String askNotGone(String time);

  /// No description provided for @askHandedOff.
  ///
  /// In bn, this message translates to:
  /// **'{time}-এ মেসেজ অ্যাপ খোলা হয়েছে। গেছে কি না, অ্যাপ জানে না।'**
  String askHandedOff(String time);

  /// No description provided for @askSaidFine.
  ///
  /// In bn, this message translates to:
  /// **'১ বলেছে: ঠিক আছে'**
  String get askSaidFine;

  /// No description provided for @askSaidHelp.
  ///
  /// In bn, this message translates to:
  /// **'২ বলেছে: সাহায্য চাই'**
  String get askSaidHelp;

  /// No description provided for @askOpenMessages.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ খুলুন'**
  String get askOpenMessages;

  /// No description provided for @askFine.
  ///
  /// In bn, this message translates to:
  /// **'ঠিক আছে, {time}'**
  String askFine(String time);

  /// No description provided for @askHelp.
  ///
  /// In bn, this message translates to:
  /// **'সাহায্য দরকার, {time}'**
  String askHelp(String time);

  /// No description provided for @askAgain.
  ///
  /// In bn, this message translates to:
  /// **'{time}-এ আবার জিজ্ঞাসা করেছেন, নতুন উত্তর নেই'**
  String askAgain(String time);

  /// No description provided for @askFromApp.
  ///
  /// In bn, this message translates to:
  /// **'খবরটি অ্যাপ থেকে এসেছে। কল করে নিশ্চিত হোন।'**
  String get askFromApp;

  /// No description provided for @askNoPlace.
  ///
  /// In bn, this message translates to:
  /// **'কোথায় আছে, জানা নেই। কল করে জেনে নিন।'**
  String get askNoPlace;

  /// No description provided for @askMaps.
  ///
  /// In bn, this message translates to:
  /// **'ম্যাপে দেখুন'**
  String get askMaps;

  /// No description provided for @askNowFine.
  ///
  /// In bn, this message translates to:
  /// **'এখন ঠিক আছে'**
  String get askNowFine;

  /// No description provided for @askChange.
  ///
  /// In bn, this message translates to:
  /// **'উত্তর বদলান'**
  String get askChange;

  /// No description provided for @askReceived.
  ///
  /// In bn, this message translates to:
  /// **'কেউ আপনাকে জিজ্ঞাসা করলে নিজে উত্তর দিন: ১ বা ২ লিখে পাঠান, অথবা ওপরের \"আমি ঠিক আছি\" চাপুন। অ্যাপ নিজে থেকে উত্তর দেয় না।'**
  String get askReceived;

  /// No description provided for @askOpenFailed.
  ///
  /// In bn, this message translates to:
  /// **'খোলা গেল না'**
  String get askOpenFailed;

  /// No description provided for @askTellTitle.
  ///
  /// In bn, this message translates to:
  /// **'বিপদে কাকে খবর দেব?'**
  String get askTellTitle;

  /// No description provided for @askTellDesc.
  ///
  /// In bn, this message translates to:
  /// **'একজনের নাম ও ফোন নম্বর দিন। এক চাপে তাকে জানাতে পারবেন। পরে আরও যোগ করা যাবে।'**
  String get askTellDesc;

  /// No description provided for @askTellName.
  ///
  /// In bn, this message translates to:
  /// **'তার নাম'**
  String get askTellName;

  /// No description provided for @askYourName.
  ///
  /// In bn, this message translates to:
  /// **'আপনার নাম, মেসেজে লেখা থাকবে'**
  String get askYourName;

  /// No description provided for @askPhoneBad.
  ///
  /// In bn, this message translates to:
  /// **'ফোন নম্বরটি ঠিক করে দিন'**
  String get askPhoneBad;

  /// No description provided for @askNotSaved.
  ///
  /// In bn, this message translates to:
  /// **'রাখা গেল না। আবার চেষ্টা করুন।'**
  String get askNotSaved;

  /// No description provided for @askRelation.
  ///
  /// In bn, this message translates to:
  /// **'আপনজন'**
  String get askRelation;

  /// No description provided for @askPlaceMore.
  ///
  /// In bn, this message translates to:
  /// **'পরে আরও জায়গা যোগ করা যাবে।'**
  String get askPlaceMore;

  /// No description provided for @askPermTitle.
  ///
  /// In bn, this message translates to:
  /// **'কোন অনুমতি কেন লাগে'**
  String get askPermTitle;

  /// No description provided for @askPermSms.
  ///
  /// In bn, this message translates to:
  /// **'বিপদে পরিবারকে মেসেজ পাঠাতে। একটি মেসেজে একাধিক এসএমএসের খরচ লাগতে পারে।'**
  String get askPermSms;

  /// No description provided for @askPermAll.
  ///
  /// In bn, this message translates to:
  /// **'একে একে সব চালু করুন'**
  String get askPermAll;

  /// No description provided for @askPermHint.
  ///
  /// In bn, this message translates to:
  /// **'না দিলেও অ্যাপ চলবে। পরে সেটিংস থেকে চালু করতে পারবেন।'**
  String get askPermHint;

  /// No description provided for @askFinishTry.
  ///
  /// In bn, this message translates to:
  /// **'এখনই একটি কাজ করে দেখুন'**
  String get askFinishTry;

  /// No description provided for @askFinishPlan.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের পরিকল্পনা করুন'**
  String get askFinishPlan;

  /// No description provided for @pairTileDesc.
  ///
  /// In bn, this message translates to:
  /// **'বার্তাটি সত্যিই তাদের কি না, বোঝা যাবে'**
  String get pairTileDesc;

  /// No description provided for @sosFamilyUnread.
  ///
  /// In bn, this message translates to:
  /// **'পরিবারের নম্বরগুলো পড়া যায়নি। আবার চেষ্টা হচ্ছে। পারলে নিজে কল করুন।'**
  String get sosFamilyUnread;

  /// No description provided for @sosLateMessages.
  ///
  /// In bn, this message translates to:
  /// **'যে SOS মেসেজ তখন যায়নি, তা এখন যাচ্ছে। মেসেজে আগের সময় লেখা আছে।'**
  String get sosLateMessages;

  /// No description provided for @askProven.
  ///
  /// In bn, this message translates to:
  /// **'তার নিজের ফোন থেকে পাঠানো।'**
  String get askProven;

  /// No description provided for @askClaimsFine.
  ///
  /// In bn, this message translates to:
  /// **'তার নামে আসা একটি খবরে লেখা, নিরাপদ আছেন, {time}। যাচাই হয়নি, কল করে নিশ্চিত হোন।'**
  String askClaimsFine(String time);

  /// No description provided for @pairMyPhoneMissing.
  ///
  /// In bn, this message translates to:
  /// **'কোডে আপনার ফোন নম্বর নেই, তাই তারা এখান থেকে কল করতে পারবেন না। আগে নম্বর যোগ করুন।'**
  String get pairMyPhoneMissing;

  /// No description provided for @weatherCredit.
  ///
  /// In bn, this message translates to:
  /// **'আবহাওয়ার তথ্য: Open-Meteo.com'**
  String get weatherCredit;

  /// No description provided for @readyAll.
  ///
  /// In bn, this message translates to:
  /// **'{total}টি কাজের সবই শেষ।'**
  String readyAll(String total);

  /// No description provided for @guideStart.
  ///
  /// In bn, this message translates to:
  /// **'ধাপে ধাপে দেখান'**
  String get guideStart;

  /// No description provided for @guideStep.
  ///
  /// In bn, this message translates to:
  /// **'ধাপ {num} / {total}'**
  String guideStep(String num, String total);

  /// No description provided for @guideDone.
  ///
  /// In bn, this message translates to:
  /// **'হয়েছে'**
  String get guideDone;

  /// No description provided for @guideCant.
  ///
  /// In bn, this message translates to:
  /// **'পারছি না'**
  String get guideCant;

  /// No description provided for @guideStuck.
  ///
  /// In bn, this message translates to:
  /// **'এই ধাপটাই আবার চেষ্টা করুন। তবুও না পারলে এখনই ৯৯৯ এ কল করুন।'**
  String get guideStuck;

  /// No description provided for @guidePrevious.
  ///
  /// In bn, this message translates to:
  /// **'আগের ধাপ'**
  String get guidePrevious;

  /// No description provided for @guideReadAgain.
  ///
  /// In bn, this message translates to:
  /// **'আবার পড়ে শোনান'**
  String get guideReadAgain;

  /// No description provided for @guideAll.
  ///
  /// In bn, this message translates to:
  /// **'সব ধাপ একসাথে'**
  String get guideAll;

  /// No description provided for @guideSoundOn.
  ///
  /// In bn, this message translates to:
  /// **'শব্দ চালু করুন'**
  String get guideSoundOn;

  /// No description provided for @guideSoundOff.
  ///
  /// In bn, this message translates to:
  /// **'শব্দ বন্ধ করুন'**
  String get guideSoundOff;

  /// No description provided for @guideContinued.
  ///
  /// In bn, this message translates to:
  /// **'আগে যেখানে ছিলেন, সেখান থেকেই শুরু হলো।'**
  String get guideContinued;

  /// No description provided for @guideRestart.
  ///
  /// In bn, this message translates to:
  /// **'প্রথম ধাপ থেকে শুরু'**
  String get guideRestart;

  /// No description provided for @guideEnd.
  ///
  /// In bn, this message translates to:
  /// **'এই কার্ডে আর ধাপ নেই।'**
  String get guideEnd;

  /// No description provided for @guideBeatStart.
  ///
  /// In bn, this message translates to:
  /// **'তাল শুরু করুন'**
  String get guideBeatStart;

  /// No description provided for @guideBeatStop.
  ///
  /// In bn, this message translates to:
  /// **'তাল থামান'**
  String get guideBeatStop;

  /// No description provided for @guideBeatRate.
  ///
  /// In bn, this message translates to:
  /// **'কার্ডে লেখা: মিনিটে {rate} বার। এই তাল মিনিটে {beat} বার।'**
  String guideBeatRate(String rate, String beat);

  /// No description provided for @guideVoiceCheck.
  ///
  /// In bn, this message translates to:
  /// **'লেখাটা ঠিক আছে কি না দেখুন, তারপর পাঠান চাপুন।'**
  String get guideVoiceCheck;

  /// No description provided for @guideMicStop.
  ///
  /// In bn, this message translates to:
  /// **'শোনা থামান'**
  String get guideMicStop;

  /// No description provided for @guideStop.
  ///
  /// In bn, this message translates to:
  /// **'থামান'**
  String get guideStop;

  /// No description provided for @guideStopped.
  ///
  /// In bn, this message translates to:
  /// **'থামানো হয়েছে।'**
  String get guideStopped;

  /// No description provided for @guideAiWrote.
  ///
  /// In bn, this message translates to:
  /// **'এআই লিখেছে। ভুল হতে পারে।'**
  String get guideAiWrote;

  /// No description provided for @answerNotFound.
  ///
  /// In bn, this message translates to:
  /// **'এ বিষয়ে অ্যাপে উৎস থেকে নেওয়া কোনো তথ্য নেই। জরুরি হলে ৯৯৯ এ কল করুন, অথবা প্রাথমিক চিকিৎসার কার্ড দেখুন।'**
  String get answerNotFound;

  /// No description provided for @answerCardLabel.
  ///
  /// In bn, this message translates to:
  /// **'প্রাথমিক চিকিৎসার কার্ড'**
  String get answerCardLabel;

  /// No description provided for @answerCut.
  ///
  /// In bn, this message translates to:
  /// **'উত্তরের বাকি অংশ আসেনি।'**
  String get answerCut;

  /// No description provided for @answerOthers.
  ///
  /// In bn, this message translates to:
  /// **'এটা চাননি? এগুলোও কাছাকাছি:'**
  String get answerOthers;

  /// No description provided for @answerAbout.
  ///
  /// In bn, this message translates to:
  /// **'আপনার আগের প্রশ্ন নিয়ে: {question}'**
  String answerAbout(String question);

  /// No description provided for @answerNoPosition.
  ///
  /// In bn, this message translates to:
  /// **'ফোন জানে না আপনি কোথায় আছেন, তাই কোন আশ্রয়কেন্দ্র সবচেয়ে কাছে তা বলা যাচ্ছে না। লোকেশন চালু করুন, অথবা মানচিত্রে দেখুন।'**
  String get answerNoPosition;

  /// No description provided for @answerOpenMap.
  ///
  /// In bn, this message translates to:
  /// **'মানচিত্র খুলুন'**
  String get answerOpenMap;

  /// No description provided for @answerLooking.
  ///
  /// In bn, this message translates to:
  /// **'আপনি কোথায় আছেন দেখছি'**
  String get answerLooking;

  /// No description provided for @chatHint.
  ///
  /// In bn, this message translates to:
  /// **'প্রশ্ন লিখুন'**
  String get chatHint;

  /// No description provided for @trustTitle.
  ///
  /// In bn, this message translates to:
  /// **'গোপনীয়তা'**
  String get trustTitle;

  /// No description provided for @trustTileDesc.
  ///
  /// In bn, this message translates to:
  /// **'অনলাইনে কী যায়, তা মুছুন, গোপনীয়তা নীতি'**
  String get trustTileDesc;

  /// No description provided for @trustOnlineTitle.
  ///
  /// In bn, this message translates to:
  /// **'অনলাইনে কী যাবে'**
  String get trustOnlineTitle;

  /// No description provided for @trustOnlineTileDesc.
  ///
  /// In bn, this message translates to:
  /// **'কে কী দেখবে, আপনি ঠিক করুন'**
  String get trustOnlineTileDesc;

  /// No description provided for @trustOnlineIntro.
  ///
  /// In bn, this message translates to:
  /// **'এগুলো ছাড়াও অ্যাপ চলে। পরিবারকে SMS, কাছের ফোনে মেসেজ আর সতর্কতা সব সময় কাজ করে।'**
  String get trustOnlineIntro;

  /// No description provided for @trustCoordTitle.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপের সমন্বয়কারীরা আমাকে দেখুক'**
  String get trustCoordTitle;

  /// No description provided for @trustCoordDesc.
  ///
  /// In bn, this message translates to:
  /// **'“আমি নিরাপদ” বা “আমি বিপদে আছি” চাপলে আপনার নাম, ফোন নম্বর ও জায়গা ইন্টারনেটে তাদের কাছে যায়, যাতে তারা জানে কার সাহায্য দরকার। আপনার নাম আর শেষ কবে অ্যাপ খুলেছেন, তা-ও তারা দেখে।'**
  String get trustCoordDesc;

  /// No description provided for @trustCoordOff.
  ///
  /// In bn, this message translates to:
  /// **'বন্ধ রাখলে তারা আপনাকে দেখবে না, “আমি বিপদে আছি” চাপলেও না। পরিবার তবু SMS পাবে।'**
  String get trustCoordOff;

  /// No description provided for @trustCoordUnasked.
  ///
  /// In bn, this message translates to:
  /// **'এখানে কিছু ঠিক না করা পর্যন্ত শুধু “আমি বিপদে আছি” তাদের কাছে যায়, যাতে সাহায্য আটকে না থাকে।'**
  String get trustCoordUnasked;

  /// No description provided for @trustAiTitle.
  ///
  /// In bn, this message translates to:
  /// **'অনলাইন AI উত্তর দিক'**
  String get trustAiTitle;

  /// No description provided for @trustAiDesc.
  ///
  /// In bn, this message translates to:
  /// **'আপনার প্রশ্ন, তার আগের কথাবার্তা আর ক্ষয়ক্ষতির ছবি Google-এর কাছে যায়। Google সেগুলো রেখে দিতে পারে, সেখানকার মানুষ পড়তেও পারে। নাম বা নম্বর লিখবেন না।'**
  String get trustAiDesc;

  /// No description provided for @trustAiOff.
  ///
  /// In bn, this message translates to:
  /// **'বন্ধ রাখলে ফোন নিজেই উত্তর দেয়। তখন ক্ষয়ক্ষতির ছবি দেখা যায় না।'**
  String get trustAiOff;

  /// No description provided for @trustAlways.
  ///
  /// In bn, this message translates to:
  /// **'যা সব সময় যায়'**
  String get trustAlways;

  /// No description provided for @trustAlwaysList.
  ///
  /// In bn, this message translates to:
  /// **'• আবহাওয়া জানতে আপনার এলাকা, প্রায় ১ কিমি পর্যন্ত। নাম যায় না।\n• মানচিত্রের যে অংশ খোলেন, যে জায়গা খোঁজেন, আর পথ জানতে চাইলে আপনি কোথায় আছেন\n• এই অ্যাপের একটি এলোমেলো নম্বর, যাতে ঘোষণা আপনার কাছে পৌঁছায়\n• ক্ষয়ক্ষতির রিপোর্ট বা ত্রাণের অনুরোধ, যখন আপনি নিজে পাঠান\n• AI উত্তর নিয়ে অভিযোগ ও আপনার প্রশ্ন, যখন আপনি নিজে পাঠান\n• কোনো কোনো ঘোষণা ফোনে এসেছে বা পড়া হয়েছে, সেই খবর। নাম যায় না।\n• মাইকে যা বলেন, যেসব ফোনে কথা বোঝার সেবা অনলাইনে চলে'**
  String get trustAlwaysList;

  /// No description provided for @trustSave.
  ///
  /// In bn, this message translates to:
  /// **'আমার পছন্দ সেভ করুন'**
  String get trustSave;

  /// No description provided for @trustSaved.
  ///
  /// In bn, this message translates to:
  /// **'সেভ হয়েছে'**
  String get trustSaved;

  /// No description provided for @trustSaveFailed.
  ///
  /// In bn, this message translates to:
  /// **'সেভ করা যায়নি। আবার চেষ্টা করুন।'**
  String get trustSaveFailed;

  /// No description provided for @trustAskTitle.
  ///
  /// In bn, this message translates to:
  /// **'অনলাইনে কী যাবে, ঠিক করুন'**
  String get trustAskTitle;

  /// No description provided for @trustAskDesc.
  ///
  /// In bn, this message translates to:
  /// **'তার আগে আপনার নাম ও প্রশ্ন এই ফোনেই থাকে। শুধু “আমি বিপদে আছি” বাইরে যায়।'**
  String get trustAskDesc;

  /// No description provided for @trustReportNotice.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপের সমন্বয়কারীরা এই রিপোর্ট অনলাইনে পড়বে। এতে আপনার নাম থাকে না।'**
  String get trustReportNotice;

  /// No description provided for @trustCampaignNotice.
  ///
  /// In bn, this message translates to:
  /// **'অনুমোদনের পর অ্যাপের সবাই মানচিত্রে এই জায়গা ও লেখা দেখতে পাবে। এখানে ফোন নম্বর লিখবেন না।'**
  String get trustCampaignNotice;

  /// No description provided for @trustPolicyTitle.
  ///
  /// In bn, this message translates to:
  /// **'গোপনীয়তা নীতি'**
  String get trustPolicyTitle;

  /// No description provided for @trustPolicyTileDesc.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপ কোন তথ্য নেয়, কী কাজে লাগায়'**
  String get trustPolicyTileDesc;

  /// No description provided for @trustPolicyMissing.
  ///
  /// In bn, this message translates to:
  /// **'লেখাটি খোলা যায়নি।'**
  String get trustPolicyMissing;

  /// No description provided for @trustCloudTitle.
  ///
  /// In bn, this message translates to:
  /// **'আমার অনলাইন তথ্য মুছুন'**
  String get trustCloudTitle;

  /// No description provided for @trustCloudTileDesc.
  ///
  /// In bn, this message translates to:
  /// **'সার্ভারে থাকা রিপোর্ট, নাম ও অ্যাকাউন্ট'**
  String get trustCloudTileDesc;

  /// No description provided for @trustCloudIntro.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোন থেকে অ্যাপের নিজের সার্ভারে যা গেছে, তা মুছে যায়। ইন্টারনেট লাগবে। ফোনে যা আছে, তা থাকবে।'**
  String get trustCloudIntro;

  /// No description provided for @trustCloudGoesList.
  ///
  /// In bn, this message translates to:
  /// **'• “আমি নিরাপদ” ও “আমি বিপদে আছি” মেসেজ\n• ক্ষয়ক্ষতির রিপোর্ট\n• ত্রাণের অনুরোধ\n• ব্যবহারকারীর তালিকায় আপনার নাম\n• অ্যাপের অনলাইন অ্যাকাউন্ট\n• ক্ষয়ক্ষতির রিপোর্টের সাথে পাঠানো ছবি\n• আপনি যেসব AI উত্তর নিয়ে অভিযোগ করেছেন'**
  String get trustCloudGoesList;

  /// No description provided for @trustCloudStaysList.
  ///
  /// In bn, this message translates to:
  /// **'• Google-এর কাছে যাওয়া প্রশ্ন ও ছবি\n• SMS, আর অন্যের ফোনে থাকা মেসেজ\n• কোনো সমন্বয়কারী অন্য কোথাও যা লিখে রেখেছে\n• কোনো ঘোষণা একটি ফোনে এসেছে বা পড়া হয়েছে, নাম ছাড়া সেই খবর'**
  String get trustCloudStaysList;

  /// No description provided for @trustCloudDanger.
  ///
  /// In bn, this message translates to:
  /// **'এখন বিপদে থাকলে মুছবেন না। সমন্বয়কারীরা আপনার সাহায্যের ডাক আর দেখতে পাবে না।'**
  String get trustCloudDanger;

  /// No description provided for @trustCloudReportsOff.
  ///
  /// In bn, this message translates to:
  /// **'মোছার পর সমন্বয়কারীরা আপনাকে আর দেখবে না, “আমি বিপদে আছি” চাপলেও না। “অনলাইনে কী যাবে” থেকে আবার চালু করতে পারবেন।'**
  String get trustCloudReportsOff;

  /// No description provided for @trustCloudWorking.
  ///
  /// In bn, this message translates to:
  /// **'অনলাইন তথ্য মোছা হচ্ছে'**
  String get trustCloudWorking;

  /// No description provided for @trustCloudInterrupted.
  ///
  /// In bn, this message translates to:
  /// **'শেষ হয়নি: সার্ভার থেকে উত্তর আসেনি। ইন্টারনেট দেখে আবার চাপুন। যা মুছে গেছে, তা আর ফিরবে না।'**
  String get trustCloudInterrupted;

  /// No description provided for @trustCloudCount.
  ///
  /// In bn, this message translates to:
  /// **'মুছে গেছে: {count}টি'**
  String trustCloudCount(String count);

  /// No description provided for @trustCloudEmptied.
  ///
  /// In bn, this message translates to:
  /// **'মোছার অনুমতি নেই বলে লেখা খালি করা হয়েছে: {count}টি'**
  String trustCloudEmptied(String count);

  /// No description provided for @trustCloudAllGone.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপের সার্ভারে আপনার আর কিছু পাওয়া যায়নি।'**
  String get trustCloudAllGone;

  /// No description provided for @trustCloudRefused.
  ///
  /// In bn, this message translates to:
  /// **'যা মোছা যায়নি'**
  String get trustCloudRefused;

  /// No description provided for @trustCloudRefusedWhy.
  ///
  /// In bn, this message translates to:
  /// **'সার্ভার অ্যাপকে এগুলো মুছতে দেয় না, বা আছে কি না তা দেখায় না। যারা অ্যাপটি চালায়, তাদের মুছতে বলুন। কীভাবে যোগাযোগ করবেন, তা গোপনীয়তা নীতিতে আছে। তাদের এই নম্বরটি দিন:'**
  String get trustCloudRefusedWhy;

  /// No description provided for @trustCloudPartStatuses.
  ///
  /// In bn, this message translates to:
  /// **'“আমি নিরাপদ” ও “আমি বিপদে আছি” মেসেজ'**
  String get trustCloudPartStatuses;

  /// No description provided for @trustCloudPartDamage.
  ///
  /// In bn, this message translates to:
  /// **'ক্ষয়ক্ষতির রিপোর্ট'**
  String get trustCloudPartDamage;

  /// No description provided for @trustCloudPartContacts.
  ///
  /// In bn, this message translates to:
  /// **'ত্রাণের অনুরোধে দেওয়া আপনার যোগাযোগের তথ্য'**
  String get trustCloudPartContacts;

  /// No description provided for @trustCloudPartCampaigns.
  ///
  /// In bn, this message translates to:
  /// **'ত্রাণের অনুরোধ'**
  String get trustCloudPartCampaigns;

  /// No description provided for @trustCloudPartListing.
  ///
  /// In bn, this message translates to:
  /// **'ব্যবহারকারীর তালিকায় আপনার লাইন: এলোমেলো নম্বর আর শেষ কবে অ্যাপ খুলেছেন'**
  String get trustCloudPartListing;

  /// No description provided for @trustCloudPartAccount.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপের অনলাইন অ্যাকাউন্ট'**
  String get trustCloudPartAccount;

  /// No description provided for @trustCloudAccountKept.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাকাউন্টটি রাখা হয়েছে, কারণ এটি ছাড়া অ্যাপ পরে বাকিগুলো মুছতে পারবে না।'**
  String get trustCloudAccountKept;

  /// No description provided for @trustCloudAccountAnyway.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাকাউন্টও মুছুন'**
  String get trustCloudAccountAnyway;

  /// No description provided for @trustCloudCopy.
  ///
  /// In bn, this message translates to:
  /// **'নম্বরটি কপি করুন'**
  String get trustCloudCopy;

  /// No description provided for @trustCloudCopied.
  ///
  /// In bn, this message translates to:
  /// **'কপি হয়েছে'**
  String get trustCloudCopied;

  /// No description provided for @trustCloudRestart.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপ আবার খুলুন'**
  String get trustCloudRestart;

  /// No description provided for @trustCrashTitle.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাপের ত্রুটি'**
  String get trustCrashTitle;

  /// No description provided for @trustCrashTileDesc.
  ///
  /// In bn, this message translates to:
  /// **'এই ফোনেই থাকে। কপি করতে বা মুছতে পারবেন।'**
  String get trustCrashTileDesc;

  /// No description provided for @trustCrashIntro.
  ///
  /// In bn, this message translates to:
  /// **'কিছু ভুল হলে অ্যাপ সময়, নিজের সংস্করণ আর কোডের জায়গাটি লিখে রাখে। আপনার লেখা কিছু এতে থাকে না, অ্যাপ নিজে কোথাও পাঠায় না। সাহায্য চাইলে কপি করে নিজেই কাউকে পাঠান।'**
  String get trustCrashIntro;

  /// No description provided for @trustCrashNone.
  ///
  /// In bn, this message translates to:
  /// **'কোনো ত্রুটি লেখা নেই।'**
  String get trustCrashNone;

  /// No description provided for @trustCrashCopy.
  ///
  /// In bn, this message translates to:
  /// **'কপি করুন'**
  String get trustCrashCopy;

  /// No description provided for @trustCrashDelete.
  ///
  /// In bn, this message translates to:
  /// **'মুছুন'**
  String get trustCrashDelete;

  /// No description provided for @trustCrashDeleteFailed.
  ///
  /// In bn, this message translates to:
  /// **'মোছা যায়নি। আবার চেষ্টা করুন।'**
  String get trustCrashDeleteFailed;

  /// No description provided for @trustCloudPartPhotos.
  ///
  /// In bn, this message translates to:
  /// **'ক্ষয়ক্ষতির রিপোর্টের সাথে পাঠানো ছবি'**
  String get trustCloudPartPhotos;

  /// No description provided for @trustCloudPartAnswers.
  ///
  /// In bn, this message translates to:
  /// **'আপনি যেসব AI উত্তর নিয়ে অভিযোগ করেছেন'**
  String get trustCloudPartAnswers;

  /// No description provided for @consoleAreasMore.
  ///
  /// In bn, this message translates to:
  /// **'{names} ও আরও {count}টি'**
  String consoleAreasMore(String names, String count);

  /// No description provided for @consoleAreasTitle.
  ///
  /// In bn, this message translates to:
  /// **'কারা পাবে'**
  String get consoleAreasTitle;

  /// No description provided for @consoleAreasAll.
  ///
  /// In bn, this message translates to:
  /// **'সারা দেশ'**
  String get consoleAreasAll;

  /// No description provided for @consoleAreasPick.
  ///
  /// In bn, this message translates to:
  /// **'জেলা বাছুন'**
  String get consoleAreasPick;

  /// No description provided for @consoleAreasNote.
  ///
  /// In bn, this message translates to:
  /// **'যাঁরা এই জেলার ভেতরের বা কাছের কোনো জায়গা সেভ করেছেন আর যাঁরা কোনো জায়গা বাছেননি, তাঁরা এটি দেখবেন। অ্যাপের পুরোনো সংস্করণে সবাই দেখবেন।'**
  String get consoleAreasNote;

  /// No description provided for @consoleAreasSendTitle.
  ///
  /// In bn, this message translates to:
  /// **'এই জেলাগুলোতে পাঠাবেন?'**
  String get consoleAreasSendTitle;

  /// No description provided for @consoleAreasFor.
  ///
  /// In bn, this message translates to:
  /// **'এলাকা: {areas}'**
  String consoleAreasFor(String areas);

  /// No description provided for @consoleNoRecall.
  ///
  /// In bn, this message translates to:
  /// **'পাঠানো বার্তা আর ফেরানো যাবে না।'**
  String get consoleNoRecall;

  /// No description provided for @consoleReach.
  ///
  /// In bn, this message translates to:
  /// **'প্রায় {delivered}টি ফোনে পৌঁছেছে, প্রায় {seen}টিতে পড়া হয়েছে'**
  String consoleReach(String delivered, String seen);

  /// No description provided for @consoleReachNote.
  ///
  /// In bn, this message translates to:
  /// **'যেসব ফোনে ইন্টারনেট নেই বা অ্যাপের পুরোনো সংস্করণ আছে, সেগুলো এই হিসাবে নেই। অ্যাপ মুছে আবার বসালে এক ফোন দুবার গোনা হতে পারে। খুব বেশি মানুষের কাছে অ্যাপ থাকলে কিছু ফোন উত্তর দেয়, বাকিটা অ্যাপ হিসাব করে নেয়।'**
  String get consoleReachNote;

  /// No description provided for @consoleReachUnknown.
  ///
  /// In bn, this message translates to:
  /// **'কত ফোনে পৌঁছেছে, এখন জানা যাচ্ছে না'**
  String get consoleReachUnknown;

  /// No description provided for @consoleReachRefresh.
  ///
  /// In bn, this message translates to:
  /// **'আবার গুনুন'**
  String get consoleReachRefresh;

  /// No description provided for @consoleExport.
  ///
  /// In bn, this message translates to:
  /// **'ফাইলে সেভ করুন (CSV)'**
  String get consoleExport;

  /// No description provided for @consoleExportTitle.
  ///
  /// In bn, this message translates to:
  /// **'ব্যক্তিগত তথ্য ফাইলে সেভ করবেন?'**
  String get consoleExportTitle;

  /// No description provided for @consoleExportBody.
  ///
  /// In bn, this message translates to:
  /// **'ফাইলে {count}টি রিপোর্ট থাকবে। এতে মানুষের নাম, ফোন নম্বর বা ঠিকানা থাকতে পারে। ফাইলটি যে পাবে, সে সব পড়তে পারবে। সাবধানে রাখুন, কাজ শেষে মুছে ফেলুন। এই সেভ করার কথা অ্যাডমিন লগে লেখা থাকবে।'**
  String consoleExportBody(String count);

  /// No description provided for @consoleExportSave.
  ///
  /// In bn, this message translates to:
  /// **'সেভ করুন'**
  String get consoleExportSave;

  /// No description provided for @consoleExportSaved.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল সেভ হয়েছে। এতে ব্যক্তিগত তথ্য আছে, সাবধানে রাখুন।'**
  String get consoleExportSaved;

  /// No description provided for @consoleExportNot.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল সেভ হয়নি'**
  String get consoleExportNot;

  /// No description provided for @consoleExportRefused.
  ///
  /// In bn, this message translates to:
  /// **'ফাইল সেভ হয়নি, কারণ অ্যাডমিন লগে লেখা যায়নি।'**
  String get consoleExportRefused;

  /// No description provided for @consoleLogTitle.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন লগ'**
  String get consoleLogTitle;

  /// No description provided for @consoleLogEmpty.
  ///
  /// In bn, this message translates to:
  /// **'এখনো কিছু লেখা হয়নি'**
  String get consoleLogEmpty;

  /// No description provided for @consoleLoadFailed.
  ///
  /// In bn, this message translates to:
  /// **'এখন দেখানো যাচ্ছে না। ইন্টারনেট ও অ্যাডমিন লগইন দেখে নিন।'**
  String get consoleLoadFailed;

  /// No description provided for @consoleLogUnknown.
  ///
  /// In bn, this message translates to:
  /// **'অন্য কাজ'**
  String get consoleLogUnknown;

  /// No description provided for @consoleDidBroadcast.
  ///
  /// In bn, this message translates to:
  /// **'বার্তা পাঠিয়েছেন'**
  String get consoleDidBroadcast;

  /// No description provided for @consoleDidCampaignApprove.
  ///
  /// In bn, this message translates to:
  /// **'অভিযান অনুমোদন করেছেন'**
  String get consoleDidCampaignApprove;

  /// No description provided for @consoleDidCampaignReject.
  ///
  /// In bn, this message translates to:
  /// **'অভিযান বাতিল করেছেন'**
  String get consoleDidCampaignReject;

  /// No description provided for @consoleDidReportApprove.
  ///
  /// In bn, this message translates to:
  /// **'ক্ষতির রিপোর্ট অনুমোদন করেছেন'**
  String get consoleDidReportApprove;

  /// No description provided for @consoleDidReportReject.
  ///
  /// In bn, this message translates to:
  /// **'ক্ষতির রিপোর্ট বাতিল করেছেন'**
  String get consoleDidReportReject;

  /// No description provided for @consoleDidAnswer.
  ///
  /// In bn, this message translates to:
  /// **'এআই উত্তরের রিপোর্ট দেখেছেন'**
  String get consoleDidAnswer;

  /// No description provided for @consoleDidExport.
  ///
  /// In bn, this message translates to:
  /// **'তথ্য ফাইলে সেভ করেছেন'**
  String get consoleDidExport;

  /// No description provided for @consoleDidRoleGrant.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন অধিকার দিয়েছেন'**
  String get consoleDidRoleGrant;

  /// No description provided for @consoleDidRoleRevoke.
  ///
  /// In bn, this message translates to:
  /// **'অ্যাডমিন অধিকার সরিয়েছেন'**
  String get consoleDidRoleRevoke;

  /// No description provided for @consoleReviewedBy.
  ///
  /// In bn, this message translates to:
  /// **'{who} দেখেছেন, {when}'**
  String consoleReviewedBy(String who, String when);

  /// No description provided for @consoleReviewedWhen.
  ///
  /// In bn, this message translates to:
  /// **'দেখা হয়েছে {when}'**
  String consoleReviewedWhen(String when);

  /// No description provided for @consoleDecisionFailed.
  ///
  /// In bn, this message translates to:
  /// **'সেভ হয়নি। সার্ভার এটি নেয়নি।'**
  String get consoleDecisionFailed;

  /// No description provided for @consoleDecisionQueued.
  ///
  /// In bn, this message translates to:
  /// **'এখনো সার্ভারে পৌঁছায়নি। ইন্টারনেট ফিরলে সেভ হবে।'**
  String get consoleDecisionQueued;

  /// No description provided for @consoleReportQueued.
  ///
  /// In bn, this message translates to:
  /// **'এখনো পৌঁছায়নি। ইন্টারনেট ফিরলে রিপোর্টটি নিজে থেকেই যাবে।'**
  String get consoleReportQueued;

  /// No description provided for @consolePhotoAdd.
  ///
  /// In bn, this message translates to:
  /// **'একটি ছবি যোগ করুন'**
  String get consolePhotoAdd;

  /// No description provided for @consolePhotoNote.
  ///
  /// In bn, this message translates to:
  /// **'ছবি না দিলেও চলবে। আপনি আর অ্যাডমিনরা ছাড়া কেউ এটি দেখতে পাবে না। ছবির ভেতরে থাকা অবস্থানের তথ্য মুছে দেওয়া হয়।'**
  String get consolePhotoNote;

  /// No description provided for @consolePhotoBad.
  ///
  /// In bn, this message translates to:
  /// **'এই ছবিটি নেওয়া যাচ্ছে না। নতুন ছবি তুলুন বা অন্যটি বাছুন।'**
  String get consolePhotoBad;

  /// No description provided for @consolePhotoNotSent.
  ///
  /// In bn, this message translates to:
  /// **'রিপোর্ট পাঠানো হয়েছে, কিন্তু ছবিটি যায়নি।'**
  String get consolePhotoNotSent;

  /// No description provided for @consolePhotoLater.
  ///
  /// In bn, this message translates to:
  /// **'রিপোর্ট পাঠানো হয়েছে। ছবিটি পরে নিজে থেকেই যাবে।'**
  String get consolePhotoLater;

  /// No description provided for @consolePhotoLabel.
  ///
  /// In bn, this message translates to:
  /// **'রিপোর্টের ছবি'**
  String get consolePhotoLabel;

  /// No description provided for @consolePhotoError.
  ///
  /// In bn, this message translates to:
  /// **'ছবিটি দেখানো যাচ্ছে না'**
  String get consolePhotoError;

  /// No description provided for @consoleAnswersTitle.
  ///
  /// In bn, this message translates to:
  /// **'এআই উত্তর নিয়ে রিপোর্ট'**
  String get consoleAnswersTitle;

  /// No description provided for @consoleAnswersEmpty.
  ///
  /// In bn, this message translates to:
  /// **'কোনো রিপোর্ট নেই'**
  String get consoleAnswersEmpty;

  /// No description provided for @consoleAnswerQuestion.
  ///
  /// In bn, this message translates to:
  /// **'প্রশ্ন: {text}'**
  String consoleAnswerQuestion(String text);

  /// No description provided for @consoleAnswerText.
  ///
  /// In bn, this message translates to:
  /// **'এআই উত্তর: {text}'**
  String consoleAnswerText(String text);

  /// No description provided for @consoleAnswerReviewed.
  ///
  /// In bn, this message translates to:
  /// **'দেখা হয়েছে'**
  String get consoleAnswerReviewed;

  /// No description provided for @consoleReasonWrong.
  ///
  /// In bn, this message translates to:
  /// **'ভুল'**
  String get consoleReasonWrong;

  /// No description provided for @consoleReasonDangerous.
  ///
  /// In bn, this message translates to:
  /// **'বিপজ্জনক'**
  String get consoleReasonDangerous;

  /// No description provided for @consoleReasonOffensive.
  ///
  /// In bn, this message translates to:
  /// **'আপত্তিকর'**
  String get consoleReasonOffensive;

  /// No description provided for @consoleReasonOther.
  ///
  /// In bn, this message translates to:
  /// **'অন্য কারণ'**
  String get consoleReasonOther;

  /// No description provided for @reportAnswer.
  ///
  /// In bn, this message translates to:
  /// **'এই উত্তর নিয়ে অভিযোগ করুন'**
  String get reportAnswer;

  /// No description provided for @reportAnswerTitle.
  ///
  /// In bn, this message translates to:
  /// **'এই উত্তরে সমস্যা কী?'**
  String get reportAnswerTitle;

  /// No description provided for @reportAnswerNote.
  ///
  /// In bn, this message translates to:
  /// **'আপনার প্রশ্ন আর এই উত্তর অ্যাপের দায়িত্বে থাকা মানুষদের কাছে যাবে। আপনার নাম যোগ করা হয় না।'**
  String get reportAnswerNote;

  /// No description provided for @reportAnswerDone.
  ///
  /// In bn, this message translates to:
  /// **'ধন্যবাদ। অভিযোগ পাঠানো হয়েছে, বা ইন্টারনেট এলে নিজে থেকেই যাবে।'**
  String get reportAnswerDone;

  /// No description provided for @reportAnswerFailed.
  ///
  /// In bn, this message translates to:
  /// **'অভিযোগ পাঠানো যায়নি। ইন্টারনেট এলে আবার চেষ্টা করুন।'**
  String get reportAnswerFailed;

  /// No description provided for @trustDangerOff.
  ///
  /// In bn, this message translates to:
  /// **'ত্রাণের সমন্বয়কারীরা খবর পাবে না, কারণ আপনি তা বন্ধ রেখেছেন। বদলাতে চাপুন।'**
  String get trustDangerOff;

  /// No description provided for @sosPersonNotSent.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ যায়নি। পাঠাতে SOS আবার চালু করুন।'**
  String get sosPersonNotSent;

  /// No description provided for @smsTooOldTitle.
  ///
  /// In bn, this message translates to:
  /// **'মেসেজ যায়নি'**
  String get smsTooOldTitle;

  /// No description provided for @smsTooOldBody.
  ///
  /// In bn, this message translates to:
  /// **'{count}টি মেসেজ এক দিনেও সিগন্যাল পায়নি, তাই যায়নি। পরিবারকে কল করুন, বা আবার পাঠান।'**
  String smsTooOldBody(Object count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['bn', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bn':
      return AppLocalizationsBn();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
