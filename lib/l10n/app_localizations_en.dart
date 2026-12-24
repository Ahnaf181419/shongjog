// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Shongjog';

  @override
  String get splashTitle => 'Shongjog';

  @override
  String get pageNotFound => 'Not Found';

  @override
  String get pageNotFoundDesc => 'This page could not be found.';

  @override
  String get navHome => 'Home';

  @override
  String get navShelter => 'Shelter';

  @override
  String get onboardingWelcome => 'Welcome to Shongjog';

  @override
  String get onboardingDesc =>
      'Get offline help during floods, cyclones, or emergencies. Voice chat, quick guidance cards, and shelter info — everything at your fingertips.';

  @override
  String get onboardingNotify => 'Notifications';

  @override
  String get onboardingNotifyDesc => 'To warn you as soon as there is danger';

  @override
  String get onboardingMic => 'Microphone';

  @override
  String get onboardingMicDesc => 'To ask questions by voice';

  @override
  String get onboardingGps => 'Location (GPS)';

  @override
  String get onboardingGpsDesc =>
      'To tell your family where you are in an emergency';

  @override
  String get onboardingPhone => 'SOS messages (SMS)';

  @override
  String get onboardingModelTitle => 'AI Model Download';

  @override
  String get onboardingModelHint =>
      'To download the model, go to Settings → AI Model.';

  @override
  String get skip => 'Skip';

  @override
  String get back => 'Back';

  @override
  String get next => 'Next';

  @override
  String get goToHome => 'Go to Home';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get privacyCloudHousehold =>
      'Let the cloud assistant use my family details';

  @override
  String get privacyCloudHouseholdDesc =>
      'When on, your family\'s ages and health details go over the internet to the online AI. When off, they stay on this phone.';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get themeLabel => 'Theme';

  @override
  String get themeDesc => 'Light, Dark, or follow System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get sectionLanguage => 'Language';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageDesc => 'Change the app language';

  @override
  String get langBn => 'বাংলা';

  @override
  String get langEn => 'English';

  @override
  String get sectionVoice => 'Voice';

  @override
  String get autoRead => 'Auto-read';

  @override
  String get autoReadDesc => 'AI answers will be read aloud automatically';

  @override
  String get voiceInput => 'Voice Input';

  @override
  String get voiceInputDesc => 'Ask questions by speaking';

  @override
  String get soundHint => 'Sound Alert';

  @override
  String get soundHintDesc => 'A chime when AI answer is ready';

  @override
  String get meshAutoSaveMedia => 'Save mesh media to gallery';

  @override
  String get meshAutoSaveMediaDesc =>
      'Photos and videos sent by nearby users are copied to your gallery automatically';

  @override
  String get sectionEmergency => 'Emergency';

  @override
  String get emergencyContacts => 'Emergency Contacts';

  @override
  String get emergencyContactsDesc =>
      'National numbers and your personal contacts';

  @override
  String get sectionCampaign => 'Campaign Request';

  @override
  String get campaignRequest => 'Request a Donation/Rescue Campaign';

  @override
  String get campaignRequestDesc => 'Shows on the map after admin approval';

  @override
  String get sectionAiModel => 'AI Model';

  @override
  String get sectionDiagnostics => 'Diagnostics';

  @override
  String get kbVersion => 'Knowledge Base Version';

  @override
  String get offlineAiFailed => 'Offline AI Failed to Start';

  @override
  String get offlineAiError => 'Offline AI Error';

  @override
  String get close => 'Close';

  @override
  String get sectionInfo => 'Info';

  @override
  String get clearCache => 'Clear Cache';

  @override
  String get clearCacheDesc => 'Delete chat history';

  @override
  String get aboutApp => 'About';

  @override
  String get aboutAppDesc => 'Credits, license, version';

  @override
  String get clearCacheConfirmTitle => 'Clear Cache?';

  @override
  String get clearCacheConfirmDesc =>
      'All chat history will be deleted. This cannot be undone.';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get cacheCleared => 'Cache cleared';

  @override
  String get campaignDialogTitle => 'Submit Campaign Request';

  @override
  String get campaignTypeLabel => 'Campaign Type';

  @override
  String get campaignTypeValidator => 'Select a type';

  @override
  String get campaignLocationSelected => 'Location Selected';

  @override
  String get campaignLocationPrompt => 'Select location from the map';

  @override
  String get campaignLocationTap => 'Tap to pin on the map';

  @override
  String get campaignAddress => 'Address/Place';

  @override
  String get campaignAddressHint => 'e.g., Dhaka Medical College Hospital';

  @override
  String get campaignAddressValidator => 'Enter an address';

  @override
  String get campaignLandmark => 'Clear Address/Landmark';

  @override
  String get campaignLandmarkHint => 'e.g., beside the mosque, shop no. 12';

  @override
  String get campaignDescLabel => 'Description (optional)';

  @override
  String get campaignDescHint => 'Campaign goal, time, contact number, etc.';

  @override
  String get campaignLocationRequired => 'Select location from the map';

  @override
  String get campaignSubmitted => 'Campaign request submitted';

  @override
  String get campaignSubmit => 'Submit';

  @override
  String get profileSet => 'Set Profile';

  @override
  String get emergencyCall => 'Emergency Call';

  @override
  String get notificationsTooltip => 'Notifications';

  @override
  String get statusOnline => 'Online';

  @override
  String get statusOffline => 'Offline';

  @override
  String get emergencyCards => 'Emergency Cards';

  @override
  String emergencyCardsCount(Object count) {
    return '$count quick guidance cards';
  }

  @override
  String get nearbyShelter => 'Nearby Shelter';

  @override
  String get shelterFromGps => 'Shelters via GPS';

  @override
  String get emergencyNumbers => 'Emergency Numbers';

  @override
  String get emergencyDirectoryDesc =>
      'Offline directory — national & divisional hotlines';

  @override
  String get imSafe => 'My Status';

  @override
  String get imSafeDesc => 'Safe or in danger';

  @override
  String get firstAid => 'First Aid';

  @override
  String get todaysTip => 'Today\'s Tip';

  @override
  String get homeTip1 =>
      'During flood season, boil drinking water for at least 1 minute. Keep ORS in stock to treat diarrhoea.';

  @override
  String get homeTip2 =>
      'Close windows and doors before a storm arrives. Cover them with thick cloth to guard against flying glass.';

  @override
  String get homeTip3 =>
      'In an earthquake, get under a table and move away from walls. Never use the lift.';

  @override
  String get homeTip4 =>
      'In a fire, stay low to the ground to keep below the smoke. Smoke always rises.';

  @override
  String get homeTip5 =>
      'In summer heat, drink water every 30 minutes. Wear light-coloured clothing to avoid heatstroke.';

  @override
  String get homeTip6 =>
      'Make ORS at home for diarrhoea: mix 6 level teaspoons of sugar and half a level teaspoon of salt into 1 litre of boiled, cooled water.';

  @override
  String get homeTip7 =>
      'For a snakebite, keep the bitten area below heart level. Never cut it with a knife or scissors.';

  @override
  String get homeTip8 =>
      'Before entering floodwater, disconnect electrical equipment. Move gas cylinders and lighters well away.';

  @override
  String get homeTip9 =>
      'If an earthquake catches you outdoors, stay in the open — keep clear of trees and electricity poles.';

  @override
  String get homeTip10 =>
      'If a fire starts indoors, leave calmly in single file. If there is heavy smoke, hold a wet cloth over your face.';

  @override
  String get homeTip11 =>
      'Children dehydrate quickly in heat. Give them water first and sit them in the shade.';

  @override
  String get homeTip12 =>
      'Caught outside in a storm, get quickly to a shelter or the upper floor of a solid building. Do not stay on low ground, the storm surge can drown you. Keep away from trees and electricity poles.';

  @override
  String get homeTip13 =>
      'Keep at least 3 days of drinking water and dry food per household. Store separate water for washing.';

  @override
  String get homeTip14 =>
      'Keep a first-aid kit at home: bandages, antiseptic, paracetamol, ORS sachets.';

  @override
  String get homeTip15 =>
      'After a flood, never use pond water directly. Purify it by boiling or with chlorine tablets.';

  @override
  String get homeTip16 =>
      'After an earthquake, do not go inside until the damaged parts of the building have been checked.';

  @override
  String get homeTip17 =>
      'For fever, sponge the body with a wet cloth, drink plenty of water and take only paracetamol. It could be dengue, so do not take ibuprofen or aspirin. See a doctor if it is above 102°F or lasts more than 3 days.';

  @override
  String get homeTip18 =>
      'When a sea storm signal is given, leave the coast and go to a shelter or high ground. Do not wait for the waves to rise.';

  @override
  String get homeTip19 =>
      'In an electrical emergency, never touch a switch with wet hands. Keep rubber shoes on.';

  @override
  String get offlineMessage => 'Offline Message';

  @override
  String get offlineMessageDesc => 'Talk to nearby people via Wi-Fi';

  @override
  String modelDownloadProgress(Object progress) {
    return 'Model Download $progress';
  }

  @override
  String get modelDownloading => 'Running in background';

  @override
  String get modelReady => 'Model ready — offline AI is now active.';

  @override
  String get downloadFailed => 'Download failed — try again from Settings.';

  @override
  String get aboutTitle => 'Sources';

  @override
  String get aboutBrand => 'Shongjog';

  @override
  String get aboutTagline => 'Offline Emergency Help — in Bangla';

  @override
  String get aboutDescription =>
      'The guidance in Shongjog is taken from the sources below. A health professional has not checked it yet. The app never diagnoses or prescribes. It only gives general help.';

  @override
  String get aboutEmergencyNote =>
      'In emergencies, always call 999 or go to the nearest hospital.';

  @override
  String get contactsTitle => 'Emergency Contacts';

  @override
  String get panicHeroTitle => 'Emergency Call (999)';

  @override
  String get panicHeroSubtitle => 'Slide to confirm';

  @override
  String get nationalNumbers => 'National Emergency Numbers';

  @override
  String get myContacts => 'My Contacts';

  @override
  String get addCustomContact => 'Add your personal emergency contacts';

  @override
  String get addContact => 'Add';

  @override
  String get nameAndNumberRequired => 'Enter name and number';

  @override
  String get newContact => 'New Contact';

  @override
  String get nameLabel => 'Name';

  @override
  String get nameHint => 'e.g., Dr. Ahmed';

  @override
  String get phoneLabel => 'Phone Number';

  @override
  String get phoneHint => '01XXXXXXXXX';

  @override
  String get phonePrefix => '+88 ';

  @override
  String get categoryLabel => 'Category';

  @override
  String get save => 'Save';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get noNewMessages => 'No new messages';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(Object count) {
    return '$count min ago';
  }

  @override
  String hoursAgo(Object count) {
    return '$count hr ago';
  }

  @override
  String get allDivisions => 'All';

  @override
  String get noNumbersInDivision => 'No numbers found in this division';

  @override
  String get callTooltip => 'Call';

  @override
  String beaconSentPending(Object count) {
    return 'Beacon sent. $count pending.';
  }

  @override
  String willNotifyOnReconnect(Object count) {
    return '$count people have not been told yet. Keep the app open, we will try again when there is signal.';
  }

  @override
  String get chatTitle => 'AI Assistant';

  @override
  String get chatStatusCorpus => 'Offline (Knowledge Base)';

  @override
  String get chatStatusCloud => 'Cloud AI (Gemma 4)';

  @override
  String get chatStatusLocal => 'Offline AI (Gemma 4)';

  @override
  String get chatEmergencyCall => 'Emergency Call';

  @override
  String get chatLoading => 'Preparing data...';

  @override
  String get chatError => 'An error occurred. Please call 999.';

  @override
  String get chatThinking => 'Thinking...';

  @override
  String get chatListening => 'Listening...';

  @override
  String get chatEmptyPrompt => 'Ask or type your emergency question';

  @override
  String get chatRetry => 'Try again';

  @override
  String get chatCall999 => '999 Call';

  @override
  String get chatQuickCards => 'View quick guidance cards';

  @override
  String get chatVoiceInputDisabled => 'Enable voice input in Settings';

  @override
  String get chatTryAgain => 'Try again';

  @override
  String get chatSttNoBangla =>
      'Bangla voice input is not installed on this phone. Add Bangla in Google app → Settings → Voice, or type your message.';

  @override
  String get chatSttNetwork =>
      'Voice recognition needs an internet connection. Type your message instead.';

  @override
  String get chatSttNoSpeech => 'Nothing was heard. Please try again.';

  @override
  String get chatSttUnavailable =>
      'Speech recognition is not available on this phone. Type your message instead.';

  @override
  String get chatMicPermission =>
      'Microphone permission denied. Tap to open Settings.';

  @override
  String get meshTitle => 'Offline Communication';

  @override
  String meshDeviceCount(Object count) {
    return '$count devices';
  }

  @override
  String get meshConnecting => 'Connecting via Wi-Fi...';

  @override
  String get meshSearching =>
      'Searching for nearby devices...\nKeep Wi-Fi on. If Shongjog\nusers are nearby, they\'ll appear here.';

  @override
  String meshDangerTitle(String name) {
    return '$name is in danger';
  }

  @override
  String meshDangerBody(String danger, String phone) {
    return '$danger · $phone\nReceived over the offline mesh, not verified';
  }

  @override
  String get meshPermissions =>
      'Wi-Fi and permissions required — grant permissions in Settings';

  @override
  String get meshStartFailed => 'Could not start mesh — check if Wi-Fi is on';

  @override
  String get meshRecordingFailed =>
      'Could not start recording — grant microphone permission';

  @override
  String get meshBroadcastAll => 'Will broadcast to all';

  @override
  String get meshHint => 'Type a message...';

  @override
  String get meshNoDevice => 'No device connected — message not sent';

  @override
  String get meshConnected => 'Connected';

  @override
  String get meshReconnecting => 'Reconnecting...';

  @override
  String get meshDisconnected => 'Disconnected';

  @override
  String get weatherNoLocation => 'No location — default Dhaka';

  @override
  String get weatherFallbackLabel => '📍 Dhaka (default)';

  @override
  String get weatherLocationRetry => 'Retry location';

  @override
  String get meshConnectionRequest => 'New Connection Request';

  @override
  String meshWantsToConnect(String name) {
    return '$name wants to connect with you.';
  }

  @override
  String get meshReject => 'Reject';

  @override
  String get meshAccept => 'Accept';

  @override
  String get airQualityTitle => 'Air Quality';

  @override
  String get fetchingData => 'Fetching data…';

  @override
  String get failedToFetchTryAgain => 'Failed to fetch. Try again.';

  @override
  String get airGood => 'Good';

  @override
  String get airModerate => 'Moderate';

  @override
  String get airUnhealthySensitive => 'Unhealthy for sensitive';

  @override
  String get airUnhealthy => 'Unhealthy';

  @override
  String get airVeryUnhealthy => 'Very Unhealthy';

  @override
  String get marineTitle => 'Marine Waves';

  @override
  String get meter => 'm';

  @override
  String get waveCalm => 'Calm';

  @override
  String get waveModerate => 'Moderate';

  @override
  String get waveRough => 'Rough';

  @override
  String get waveVeryRough => 'Very Rough';

  @override
  String get locCoxsBazar => 'Cox\'s Bazar';

  @override
  String get locChattogram => 'Chattogram';

  @override
  String get locBhola => 'Bhola';

  @override
  String get locPatuakhali => 'Patuakhali';

  @override
  String get locSundarbans => 'Sundarbans';

  @override
  String get locTeknaf => 'Teknaf';

  @override
  String get dayMon => 'Mon';

  @override
  String get dayTue => 'Tue';

  @override
  String get dayWed => 'Wed';

  @override
  String get dayThu => 'Thu';

  @override
  String get dayFri => 'Fri';

  @override
  String get daySat => 'Sat';

  @override
  String get daySun => 'Sun';

  @override
  String get splashTagline1 => 'Companion — Food · Rescue · Community';

  @override
  String get splashTagline2 => 'Emergency Companion';

  @override
  String get meshIncomingCall => 'Incoming call...';

  @override
  String get meshCalling => 'Calling...';

  @override
  String get meshRejectCall => 'Reject';

  @override
  String get meshAcceptCall => 'Accept';

  @override
  String get meshMute => 'Mute';

  @override
  String get meshMuted => 'Muted';

  @override
  String get meshEndCall => 'End Call';

  @override
  String get meshSpeaker => 'Speaker';

  @override
  String get meshEarpiece => 'Earpiece';

  @override
  String get triageRestart => 'Restart';

  @override
  String triageQuestion(String num, String total) {
    return 'Question $num / $total';
  }

  @override
  String get triageYes => 'Yes';

  @override
  String get triageNo => 'No';

  @override
  String get triageCall999 => 'Call 999';

  @override
  String get triageCalling999 => 'Call 999 — Dialing in phone app';

  @override
  String get shelterTitle => 'Shelter and map';

  @override
  String get shelterSearchTooltip => 'Search the map';

  @override
  String get shelterClearRoute => 'Clear Route';

  @override
  String get shelterOfflineBanner => 'Offline';

  @override
  String get shelterMapView => 'Map';

  @override
  String get shelterListView => 'List';

  @override
  String get shelterZoomIn => 'Zoom In';

  @override
  String get shelterZoomOut => 'Zoom Out';

  @override
  String get shelterDistLabel => 'Distance';

  @override
  String get shelterCapacityLabel => 'Capacity';

  @override
  String get shelterPeopleUnit => 'people';

  @override
  String get shelterSource => 'Source';

  @override
  String get shelterApproved => 'Approved';

  @override
  String get shelterAddress => 'Address';

  @override
  String get shelterLandmark => 'Landmark';

  @override
  String get shelterDesc => 'Description';

  @override
  String shelterCapacityCount(String count) {
    return 'Capacity: $count people';
  }

  @override
  String get shelterFindingRoute => 'Finding route...';

  @override
  String get shelterDetails => 'Details';

  @override
  String get shelterNoData =>
      'There is no verified shelter list on this phone yet.';

  @override
  String get shelterAskLocal =>
      'Ask your Union Parishad or a CPP volunteer where to go. If you cannot reach them, call 999 or 333.';

  @override
  String get shelterSearchMap => 'Search for a place on the map';

  @override
  String get shelterMapResultsNote =>
      'These are OpenStreetMap search results, not a list of official shelters.';

  @override
  String get summaryEmpty =>
      'There is nothing to summarise yet. Ask the AI a question or report your status, and you can create a summary here.';

  @override
  String get shelterBriefLoading => 'Loading shelter information.';

  @override
  String shelterBriefDistance(Object dist, Object name) {
    return '$name is $dist km from your location.';
  }

  @override
  String shelterBriefCapacity(Object count) {
    return ' Capacity $count people.';
  }

  @override
  String get shelterKm => 'km';

  @override
  String get shelterSearchHint =>
      'Search for an area, hospital or police station';

  @override
  String get shelterSelectDistrict => 'Select district';

  @override
  String get shelterAllDistricts => 'All districts';

  @override
  String get shelterMyLocation => 'My location';

  @override
  String get shelterLocationUnavailable => 'Location unavailable. Enable GPS.';

  @override
  String get shelterSearchEmpty => 'No shelter found';

  @override
  String get shelterNearest3 => 'Nearest 3';

  @override
  String get chatReadAloud => 'Read';

  @override
  String get chatPathCloud => 'Cloud';

  @override
  String get chatPathDevice => 'Device';

  @override
  String get chatPathCorpus => 'From a named source';

  @override
  String get chatPathCanned => '999';

  @override
  String get meshDeleteChatHistory => 'Delete chat history?';

  @override
  String meshDeleteChatBody(String peer) {
    return 'All messages with \"$peer\" will be deleted. This cannot be undone.';
  }

  @override
  String get meshDeleteChatDone => 'Chat history deleted';

  @override
  String get meshDeleteChatButton => 'Delete';

  @override
  String get meshSendMessageFailed =>
      'The message could not be sent. Check that the other phone is still connected.';

  @override
  String get meshSendMediaFailed =>
      'The photo or recording could not be sent. Check that the other phone is still connected.';

  @override
  String get meshCallTooltip => 'Voice Call';

  @override
  String get meshDeleteChatMenu => 'Delete chat history';

  @override
  String meshEmptyChat(String peer) {
    return 'No messages yet\nStart chatting with \"$peer\"';
  }

  @override
  String get meshInputHint => 'Type a message...';

  @override
  String meshHopCount(String count) {
    return '↻ $count hops';
  }

  @override
  String get meshSendImage => 'Send Image';

  @override
  String get meshSendVideo => 'Send Video';

  @override
  String get meshImageMissing => 'Image not available';

  @override
  String get meshImageLoadError => 'Image failed to load';

  @override
  String get meshVideoMissing => 'Video not available';

  @override
  String get meshVideoBadge => 'Video';

  @override
  String get meshVideoLoadError => 'Video failed to load';

  @override
  String get meshRescanTooltip => 'Rescan';

  @override
  String get meshRescanning => 'Scanning again...';

  @override
  String get meshConnectingStatus => 'Connecting...';

  @override
  String get meshConnectFailed => 'Connection failed';

  @override
  String get meshOfflineContact => 'Offline';

  @override
  String get emergencyCloseTooltip => 'Cancel';

  @override
  String get emergencyCallTitle => 'Emergency Call';

  @override
  String get emergencyCallNumber => '999';

  @override
  String get emergencySlideInstruction =>
      'Slide right to call emergency services';

  @override
  String get emergencySendSos => 'Send SOS instead';

  @override
  String get emergencySlideRelease => 'Release';

  @override
  String get emergencySlideHint => 'Slide right';

  @override
  String get emergencyCallButton => 'Call';

  @override
  String get emergencyCallFallback => 'Call someone or 999.';

  @override
  String get sosReportTitle => 'SOS Report';

  @override
  String get sosDescribeHeading => 'Describe the emergency';

  @override
  String get sosDescribeHint => 'What happened, where, who is injured...';

  @override
  String get sosAiTooltip => 'Generate with AI';

  @override
  String get sosStructuredHeading => 'Structured Report';

  @override
  String get sosFieldLocation => 'Location';

  @override
  String get sosFieldLocationHint => 'Area/Address';

  @override
  String get sosFieldHazard => 'Hazard Type';

  @override
  String get sosFieldHazardHint => 'Flood/Fire/Snake/...';

  @override
  String get sosFieldInjured => 'Number of Injured';

  @override
  String get sosFieldInjuredHint => '0';

  @override
  String get sosFieldInjury => 'Injury Description';

  @override
  String get sosFieldInjuryHint => 'Type of injury';

  @override
  String get sosFieldUrgent => 'Immediate Needs';

  @override
  String get sosFieldUrgentHint => 'Ambulance/Rescue/Medical';

  @override
  String get sosFieldAccess => 'Access Info';

  @override
  String get sosFieldAccessHint => 'Road/Landmark/Obstacles';

  @override
  String get sosSmsPreview => 'SMS Preview';

  @override
  String get sosCall999Button => 'Call 999';

  @override
  String get sosEmptyInputError => 'Please describe the situation first.';

  @override
  String get sosModelNotReady => 'Model not loaded — fill in manually.';

  @override
  String get sosAiFailed => 'AI generation failed — fill in manually.';

  @override
  String get sosAiSuccess => 'AI generated — please review.';

  @override
  String sosSentOk(String count) {
    return 'SOS message sent to $count numbers. 999 may not see texts, so call now.';
  }

  @override
  String get smsHandedOff => 'Your message is ready. Now press Send.';

  @override
  String get emergencyDialFailed =>
      'Could not open the dialer. Open your phone app and dial 999.';

  @override
  String get permissionAllow => 'Allow';

  @override
  String get sosSendFailed => 'SOS could not be sent — call 999 now.';

  @override
  String get quickCardsTitle => 'Emergency Aid Cards';

  @override
  String get quickCardsSearchHint => 'Search: first aid, snakebite, flood...';

  @override
  String get adminLogoutTitle => 'Log out?';

  @override
  String get adminLogoutBody => 'Do you want to leave the admin panel?';

  @override
  String get adminLogoutButton => 'Log out';

  @override
  String get adminTileOpen => 'Open';

  @override
  String get adminPanelTitle => 'Admin Panel';

  @override
  String get adminTabDashboard => 'Dashboard';

  @override
  String get adminTabUsers => 'Users';

  @override
  String get adminTabCampaigns => 'Campaign Requests';

  @override
  String get adminTabBroadcast => 'Message Broadcast';

  @override
  String get adminStatUsers => 'Total Users';

  @override
  String get adminStatOffline => 'Offline Sessions';

  @override
  String get adminStatMesh => 'Nearby phones';

  @override
  String get adminNoDevices => 'No connected devices';

  @override
  String get adminUnknownDevice => 'Unknown Device';

  @override
  String get adminDeviceOnline => 'Online';

  @override
  String get adminDeviceOffline => 'Offline';

  @override
  String get adminDeviceNearby => 'Nearby';

  @override
  String get adminDeviceAdmin => 'Admin';

  @override
  String get adminDeviceNeverSeen => 'Never connected';

  @override
  String get adminNoCampaigns => 'No campaign requests';

  @override
  String get adminDetailUser => 'User';

  @override
  String get adminDetailPhone => 'Phone';

  @override
  String get adminDetailAddress => 'Address';

  @override
  String get adminDetailLandmark => 'Landmark';

  @override
  String get adminDetailCoords => 'Coordinates';

  @override
  String get adminDetailTime => 'Time';

  @override
  String get adminDetailDesc => 'Description';

  @override
  String get adminDetailNotes => 'Admin Notes';

  @override
  String get adminRejectLabel => 'Rejected';

  @override
  String get adminApproveLabel => 'Approve';

  @override
  String adminApproveSuccess(String type) {
    return '$type approved — added to map';
  }

  @override
  String get adminCloseButton => 'Close';

  @override
  String get adminProximityNotified => 'Nearby users have been notified';

  @override
  String get adminNotesHint => 'Write notes...';

  @override
  String get adminBroadcastSuccess => 'Message sent';

  @override
  String get adminBroadcastQueued =>
      'Not delivered yet. It will be sent when the internet is back.';

  @override
  String get adminBroadcastFailed => 'Message not sent. Nobody received it.';

  @override
  String get adminBroadcastSection => 'Global Broadcast';

  @override
  String get adminBroadcastSubtitle => 'Send a message to all users';

  @override
  String get adminBroadcastHint => 'Type a message…';

  @override
  String get adminBroadcastButton => 'Send Message';

  @override
  String get adminLoginError => 'Wrong email or password.';

  @override
  String get adminLoginNotAdmin => 'This account does not have admin access.';

  @override
  String get adminLoginOffline =>
      'Could not reach the server. Check your internet and try again.';

  @override
  String get adminLoginTitle => 'Admin Login';

  @override
  String get adminLoginHeading => 'Admin Panel Access';

  @override
  String get adminLoginSubtitle => 'Please provide your correct credentials.';

  @override
  String get adminUsernameLabel => 'Email';

  @override
  String get adminUsernameValidator => 'Enter your email';

  @override
  String get adminPasswordLabel => 'Password';

  @override
  String get adminPasswordValidator => 'Enter password';

  @override
  String get adminLoginButton => 'Sign In';

  @override
  String get mapPickerTitle => 'Select Location on Map';

  @override
  String get mapPickerSearchHint => 'Search area (e.g., Dhaka, Chattogram)';

  @override
  String get mapPickerZoomIn => 'Zoom In';

  @override
  String get mapPickerZoomOut => 'Zoom Out';

  @override
  String get mapPickerMyLocation => 'My Location';

  @override
  String get mapPickerInstruction => 'Tap anywhere on the map to pin';

  @override
  String get mapPickerConfirm => 'Confirm Location';

  @override
  String get profileGenderLabel => 'Gender';

  @override
  String get profileGenderMale => 'Male';

  @override
  String get profileGenderFemale => 'Female';

  @override
  String get profileHealthConditions => 'Health Conditions';

  @override
  String get profilePregnant => 'Pregnant';

  @override
  String get profileDisabled => 'Disabled';

  @override
  String get profileElderly => 'Elderly';

  @override
  String get profileChildrenPresent => 'Children present';

  @override
  String get profileDisasterProne => 'Disaster-prone area';

  @override
  String get profileSaveSuccess => 'Profile saved';

  @override
  String get profileDefaultName => 'User';

  @override
  String get profileNoLocation => 'No location';

  @override
  String get profileLocationLoading => 'Loading location...';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileGallery => 'Gallery';

  @override
  String get profileCamera => 'Camera';

  @override
  String get profileDeletePhotoTitle => 'Delete photo?';

  @override
  String get profileDeletePhotoBody => 'Photo will be removed from profile.';

  @override
  String get profileRemovePhoto => 'Remove photo';

  @override
  String get profileDistrict => 'District';

  @override
  String get profileDistrictHint => 'Select division and district';

  @override
  String get profileEnterName => 'Enter name';

  @override
  String get modelStatusNotDownloaded => 'Download required';

  @override
  String modelStatusDownloading(String progress) {
    return 'Downloading $progress';
  }

  @override
  String get modelStatusReady => 'Ready';

  @override
  String get modelStatusLoading => 'Loading...';

  @override
  String get modelStatusFailed => 'Failed';

  @override
  String get modelE2bSize => '~2.5 GB';

  @override
  String get modelE2bDesc => 'Lightweight and fast. Works on all devices.';

  @override
  String get modelE4bSize => '~3.5 GB';

  @override
  String get modelE4bDesc => 'Higher quality answers. Requires 6GB+ RAM.';

  @override
  String get model12bSize => '~7-10 GB';

  @override
  String get model12bDesc => 'Best quality answers. Requires 12GB+ RAM.';

  @override
  String get modelLightLabel => 'Light';

  @override
  String get modelPowerfulLabel => 'Powerful';

  @override
  String get modelInfoTooltip => 'About this model';

  @override
  String get modelInfoDialogTitle => 'About AI Models';

  @override
  String get modelInfoVariant => 'Model';

  @override
  String get modelInfoParams => 'Parameters';

  @override
  String get modelInfoSize => 'Size';

  @override
  String get modelInfoRam => 'Runtime RAM';

  @override
  String get hazardCyclone => 'Cyclone';

  @override
  String get hazardFlood => 'Flood';

  @override
  String get hazardEarthquake => 'Earthquake';

  @override
  String hazardEarthquakeMag(Object mag) {
    return 'Earthquake M$mag';
  }

  @override
  String get damageTypeFlood => 'Flood';

  @override
  String get damageTypeFire => 'Fire';

  @override
  String get damageTypeCollapsedBuilding => 'Collapsed building';

  @override
  String get damageTypeFallenTree => 'Fallen tree';

  @override
  String get damageTypeBlockedRoad => 'Blocked road';

  @override
  String get damageTypeElectricHazard => 'Electrical hazard';

  @override
  String get damageTypeSmoke => 'Smoke';

  @override
  String get damageTypeOther => 'Other';

  @override
  String get damageTypeUnknown => 'Unknown';

  @override
  String get damageSeverityLow => 'Low';

  @override
  String get damageSeverityMedium => 'Medium';

  @override
  String get damageSeverityHigh => 'High';

  @override
  String get damageSeverityCritical => 'Critical';

  @override
  String get damageSeverityUnknown => 'Unknown';

  @override
  String get meshCallTitle => 'Mesh call';

  @override
  String meshCallIncoming(Object name) {
    return '$name is calling you';
  }

  @override
  String get homePromoCardsSubtitle =>
      'First aid, step by step, without internet';

  @override
  String get hazardWildfire => 'Wildfire';

  @override
  String get hazardVolcano => 'Volcano';

  @override
  String get hazardLandslide => 'Landslide';

  @override
  String get hazardExtremeHeat => 'Extreme Heat';

  @override
  String get hazardDrought => 'Drought';

  @override
  String get hazardSeaIce => 'Sea Ice';

  @override
  String get hazardManmade => 'Manmade';

  @override
  String get hazardOther => 'Other';

  @override
  String get severityGreen => 'Green';

  @override
  String get severityOrange => 'Orange';

  @override
  String get severityRed => 'Red';

  @override
  String get severityUnknown => 'Unknown';

  @override
  String get earthquakeLight => 'Light';

  @override
  String get earthquakeModerate => 'Moderate';

  @override
  String get earthquakeStrong => 'Strong';

  @override
  String get urgencyCritical => 'Critical';

  @override
  String get urgencyUrgent => 'Urgent';

  @override
  String get urgencyNormal => 'Normal';

  @override
  String get contactPolice => 'Police';

  @override
  String get contactFire => 'Fire';

  @override
  String get contactAmbulance => 'Ambulance';

  @override
  String get contactDisaster => 'Disaster';

  @override
  String get contactRedCrescent => 'Red Crescent';

  @override
  String get contactHealth => 'Health';

  @override
  String get contactOther => 'Other';

  @override
  String get campaignTypeFoodDonation => 'Food Donation';

  @override
  String get campaignTypeRescue => 'Rescue Operation';

  @override
  String get campaignTypeMedical => 'Medical Camp';

  @override
  String get campaignTypeShelter => 'Shelter Support';

  @override
  String get campaignTypeClothing => 'Clothing Donation';

  @override
  String get campaignTypeWater => 'Water Supply';

  @override
  String get campaignStatusPending => 'Pending';

  @override
  String get campaignStatusApproved => 'Approved';

  @override
  String get campaignStatusRejected => 'Rejected';

  @override
  String get chatSend => 'Send';

  @override
  String get adminDashboardTitle => 'System Overview';

  @override
  String get adminDashboardSubtitle => 'Nearby phones and campaigns, right now';

  @override
  String get adminQuickActions => 'Quick Actions';

  @override
  String get adminReviewCampaigns => 'Review Campaigns';

  @override
  String get adminApprove => 'Approve';

  @override
  String get adminApproved => 'Approved';

  @override
  String get adminBroadcastSend => 'Send';

  @override
  String get adminPageBackTooltip => 'Back';

  @override
  String get safetyStatusTitle => 'My Status';

  @override
  String get safetyStatusDesc =>
      'Tell your family and emergency contacts by SMS. For emergency services, call 999.';

  @override
  String get safetySafeButton => 'I\'m Safe';

  @override
  String get safetyDangerButton => 'I\'m in danger';

  @override
  String get safetyNoContacts =>
      'No emergency contacts configured. Add one in Settings → Emergency Numbers.';

  @override
  String dangerSmsSummary(Object pending, Object sent) {
    return '$sent people told, $pending not yet. Keep the app open, we will keep trying.';
  }

  @override
  String get safetyStatusSent => 'Safe status sent';

  @override
  String get safetyStatusNone => 'No status reported yet';

  @override
  String get safetyCurrentSafe => 'Current status: Safe';

  @override
  String get safetyCurrentDanger => 'Current status';

  @override
  String get dangerTypePickerTitle => 'What type of danger?';

  @override
  String get dangerTypePickerSubtitle => 'Select your situation';

  @override
  String get adminSafetyTotal => 'Total Users';

  @override
  String get adminSafetySafe => 'Safe';

  @override
  String get adminSafetyDanger => 'In Danger';

  @override
  String get adminDangerListTitle => 'Users in Danger';

  @override
  String get adminDangerListEmpty => 'No one in danger';

  @override
  String get adminDangerOpenMap => 'View on Map';

  @override
  String get triageQConscious => 'Is the person conscious?';

  @override
  String get triageQBreathing => 'Is the person breathing?';

  @override
  String get triageQBleeding => 'Is there severe bleeding?';

  @override
  String get triageQWater => 'Were they in water or drowning?';

  @override
  String get triageQSnakebite => 'Has there been a snakebite?';

  @override
  String get triageQBurn => 'Severe burn?';

  @override
  String get triageQChoking => 'Can they speak or cough?';

  @override
  String get triageNotify999 => 'Notify 999';

  @override
  String get triageDoNow => 'Do this now';

  @override
  String get triageCardNotFound => 'Card not found';

  @override
  String get triageRouteCpr => 'Start CPR';

  @override
  String get triageRouteBleeding => 'Stop bleeding';

  @override
  String get triageRouteDrowning => 'Drowning — get them out, check breathing';

  @override
  String get triageRouteSnakebite => 'Snakebite — seek medical help';

  @override
  String get triageRouteRecovery => 'Put in recovery position';

  @override
  String get triageRouteBurn => 'Severe burn — cool with water';

  @override
  String get triageRouteChoking => 'Choking — start with 5 back blows';

  @override
  String get triageRouteEscalation => 'Emergency help needed';

  @override
  String get triageStepCpr =>
      'Push hard on the center of the chest, 100–120 per minute. 30 compressions, then 2 breaths.';

  @override
  String get triageStepBleeding =>
      'Press hard with a clean cloth. Do not let go.';

  @override
  String get triageStepDrowning =>
      'Check if breathing. If not, first give 5 rescue breaths, then CPR.';

  @override
  String get triageStepSnakebite =>
      'Keep them calm and still. Do not cut, suck or tie tightly. Go to hospital now.';

  @override
  String get triageStepRecovery => 'Turn on side. Check breathing.';

  @override
  String get triageStepBurn =>
      'Cool under cool running water for 20 minutes. No ice.';

  @override
  String get triageStepChoking =>
      '5 firm back blows, then 5 abdominal thrusts. Under 1 year, chest thrusts instead.';

  @override
  String get triageStepEscalation =>
      'Call 999 or ask family/neighbors for help.';

  @override
  String get triageStateOngoing => 'Ongoing';

  @override
  String get triageStateUnknown => 'Unknown';

  @override
  String get triageSummaryPrefix => 'Triage:';

  @override
  String get triageSummaryTime => 'Time:';

  @override
  String get triageSummaryQuestions => 'Questions:';

  @override
  String get triageSummaryYes => 'Yes';

  @override
  String get triageSummaryNo => 'No';

  @override
  String get triageSummaryStatus => 'Status:';

  @override
  String get triageRouteNameCpr => 'CPR';

  @override
  String get triageRouteNameBleeding => 'Bleeding';

  @override
  String get triageRouteNameDrowning => 'Drowning';

  @override
  String get triageRouteNameSnakebite => 'Snakebite';

  @override
  String get triageRouteNameRecovery => 'Recovery Position';

  @override
  String get triageRouteNameBurn => 'Severe Burn';

  @override
  String get triageRouteNameChoking => 'Choking';

  @override
  String get triageRouteNameEscalation => 'General Emergency';

  @override
  String triageSummarySos(
    String route,
    String time,
    String count,
    String yes,
    String no,
  ) {
    return 'Triage: $route\nTime: $time\nQuestions: $count (Yes $yes / No $no)';
  }

  @override
  String triageShareableSos(
    String route,
    String time,
    String count,
    String yes,
    String no,
  ) {
    return 'Triage: $route\nTime: $time\nQuestions: $count (Yes $yes / No $no)';
  }

  @override
  String modelRamLabel(String ram) {
    return 'Your RAM: $ram';
  }

  @override
  String get modelRamLow => '4GB or less';

  @override
  String get modelRamMid => '6-8GB';

  @override
  String get modelRamHigh => '12GB+';

  @override
  String get modelTierLight => 'Light';

  @override
  String get modelTierMedium => 'Medium';

  @override
  String get modelTierPowerful => 'Powerful';

  @override
  String modelStorageUsed(String size) {
    return 'Downloaded: $size';
  }

  @override
  String get modelSemanticTitle => 'Semantic search (EmbeddingGemma)';

  @override
  String get modelSemanticActive => 'Active';

  @override
  String get modelSemanticAbsent => 'Off — using keyword search';

  @override
  String get embedderInstallButton => 'Install';

  @override
  String get embedderInstallTitle => 'Install semantic search';

  @override
  String get embedderInstallBody =>
      'EmbeddingGemma\'s HuggingFace repo is license-gated. Paste an HF access token that has been granted access to google/embeddinggemma-300m to enable smart, multilingual retrieval.';

  @override
  String get embedderTokenLabel => 'HF access token';

  @override
  String get embedderTokenHint => 'hf_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx';

  @override
  String get embedderInstallCancel => 'Cancel';

  @override
  String get embedderInstallProgress => 'Downloading embedder model…';

  @override
  String get embedderInstallSuccess => 'Semantic search is now active.';

  @override
  String embedderInstallFailed(String error) {
    return 'Install failed: $error';
  }

  @override
  String get modelBadgeExpected => 'Expected';

  @override
  String get modelBadgeAdvanced => 'Advanced';

  @override
  String get modelBadgeHeavy => 'Heavy';

  @override
  String get modelRetry => 'Retry';

  @override
  String get modelDownload => 'Download';

  @override
  String get modelActivate => 'Activate';

  @override
  String get modelActiveStatus => 'Model is active';

  @override
  String get modelDelete => 'Delete';

  @override
  String modelDownloadStarted(String label) {
    return '$label download started — running in background.';
  }

  @override
  String get modelDeleteTitle => 'Delete model?';

  @override
  String modelDeleteBody(String label, String size) {
    return '$label ($size) will be deleted.';
  }

  @override
  String get modelCancel => 'Cancel';

  @override
  String get modelDeleted => 'Model deleted';

  @override
  String get homeAiTools => 'AI Tools';

  @override
  String get homeToolPlan => 'Plan';

  @override
  String get homeToolKit => 'Kit';

  @override
  String get homeToolRisk => 'Risk';

  @override
  String get homeToolDamageScan => 'Damage Scan';

  @override
  String get homeTipTitle => 'Tip of the Day';

  @override
  String get hazardsLoadError => 'Could not load data. Try again.';

  @override
  String get hazardsNoAlerts => 'No international alerts right now';

  @override
  String get hazardsNearbyBadge => 'Across the border';

  @override
  String hazardsShowMore(String count) {
    return 'Show $count more';
  }

  @override
  String get shelterAiRiskAssessment => 'AI Risk Assessment';

  @override
  String get shelterGpsPermissionDenied => 'GPS permission not granted';

  @override
  String get shelterGpsServiceDisabled =>
      'Device location services are off — please turn them on';

  @override
  String get shelterGpsNotFound => 'GPS not found';

  @override
  String get shelterGpsUnavailable =>
      'Showing all of Bangladesh — distance from GPS unavailable';

  @override
  String get shelterOfflineTiles =>
      'Offline — map tiles won\'t load. Only areas you have opened before will show';

  @override
  String get shelterNoResults => 'No shelters found';

  @override
  String get shelterUnitKm => 'km';

  @override
  String get shelterUnitPeople => 'people';

  @override
  String get shelterNoSearchResults => 'No results found';

  @override
  String get shelterTryDifferentWords => 'Try different words';

  @override
  String get weatherClear => 'Clear';

  @override
  String get weatherPartlyCloudy => 'Partly cloudy';

  @override
  String get weatherCloudy => 'Cloudy';

  @override
  String get weatherFog => 'Fog';

  @override
  String get weatherDrizzle => 'Drizzle';

  @override
  String get weatherRain => 'Rain';

  @override
  String get weatherHeavyRain => 'Heavy rain';

  @override
  String get weatherSnow => 'Snowfall';

  @override
  String get weatherShowers => 'Rain showers';

  @override
  String get weatherHeavyShowers => 'Heavy showers';

  @override
  String get weatherStormy => 'Stormy wind';

  @override
  String get weatherThunderstorm => 'Thunderstorm';

  @override
  String get weatherUnknown => 'Unknown';

  @override
  String get chatSuggestionOrs => 'How to make ORS?';

  @override
  String get chatSuggestionShelter => 'Nearest shelter';

  @override
  String get chatSuggestionSnakebite => 'What to do if bitten by a snake?';

  @override
  String get chatSuggestionRumorSnakebite =>
      'Rumor: Is it right to cut a snakebite?';

  @override
  String get cardDetailBack => 'Go back';

  @override
  String get cardDetailNoSteps => 'No steps available for this card';

  @override
  String get cardDetailNotFound => 'Card not found';

  @override
  String get emergencyDirDhaka => 'Dhaka';

  @override
  String get emergencyDirChattogram => 'Chattogram';

  @override
  String get emergencyDirRajshahi => 'Rajshahi';

  @override
  String get emergencyDirKhulna => 'Khulna';

  @override
  String get emergencyDirBarishal => 'Barishal';

  @override
  String get emergencyDirSylhet => 'Sylhet';

  @override
  String get emergencyDirRangpur => 'Rangpur';

  @override
  String get emergencyDirMymensingh => 'Mymensingh';

  @override
  String get nationalContactPolice => 'Police';

  @override
  String get nationalContactFireService => 'Fire Service';

  @override
  String get nationalContactAmbulance => 'Ambulance';

  @override
  String get nationalContactDisasterMgmt => 'Disaster Management';

  @override
  String get nationalContactRedCrescent => 'Red Crescent';

  @override
  String get nationalContactHealthHotline => 'Health Hotline';

  @override
  String get safetyDangerFlood => 'Flood';

  @override
  String get safetyDangerFire => 'Fire';

  @override
  String get safetyDangerEarthquake => 'Earthquake';

  @override
  String get safetyDangerCyclone => 'Cyclone';

  @override
  String get safetyDangerLandslide => 'Landslide';

  @override
  String get safetyDangerTrapped => 'Trapped';

  @override
  String get safetyDangerMedical => 'Medical emergency';

  @override
  String get safetyDangerViolence => 'Violence / Unrest';

  @override
  String get safetyDangerOther => 'Other';

  @override
  String get damageTitle => 'AI Damage Scan';

  @override
  String damagePhotoError(String error) {
    return 'Could not take photo: $error';
  }

  @override
  String get damageInternetRequired =>
      'Internet is required for damage scanning.';

  @override
  String get damageApiKeyRequired =>
      'GEMINI_API_KEY is needed for AI damage scanning.';

  @override
  String damageAnalyzeError(String error) {
    return 'Could not analyze: $error';
  }

  @override
  String get damageAiAnalyzing => 'AI is analyzing photo...';

  @override
  String get damageIntroBody =>
      'Take a photo of damage or select from gallery.\nAI will identify the type and severity of damage.';

  @override
  String get damageCamera => 'Camera';

  @override
  String get damageGallery => 'Gallery';

  @override
  String get damageFeatureInfo =>
      'This feature requires internet and GEMINI_API_KEY.';

  @override
  String get damageTypeLabel => 'Damage Type';

  @override
  String get damageDescLabel => 'Description';

  @override
  String get damageRecommendLabel => 'Recommendation';

  @override
  String get damageScanAnother => 'Scan another photo';

  @override
  String get damageTryAgain => 'Try again';

  @override
  String get damageTypeBuildingCollapse => 'Collapsed building';

  @override
  String get damageTypeElectricalHazard => 'Electrical hazard';

  @override
  String get damageSeverityVeryHigh => 'Very High';

  @override
  String get damageDefaultRecommendation =>
      'For more information use the shelter tab.';

  @override
  String get damageParseFailure => 'Could not analyze the photo.';

  @override
  String get plannerTitle => 'AI Disaster Plan';

  @override
  String get plannerFamilyInfo => 'Family Information';

  @override
  String get plannerTotalMembers => 'Total Members';

  @override
  String get plannerChildren => 'Children';

  @override
  String get plannerElderly => 'Elderly';

  @override
  String get plannerHomeType => 'Home Type';

  @override
  String get plannerFloorNumber => 'Floor Number';

  @override
  String get plannerMedicalConditions =>
      'Medical Conditions (separate with commas)';

  @override
  String get plannerMedicalHint => 'e.g.: Diabetes, Asthma';

  @override
  String get plannerOther => 'Other';

  @override
  String get plannerHasPets => 'Has Pets';

  @override
  String get plannerNearbyRiver => 'Nearby River';

  @override
  String get plannerNearCoast => 'Near Coast';

  @override
  String get plannerGenerate => 'Create Plan';

  @override
  String get plannerAiPlan => 'AI Plan';

  @override
  String get plannerNewPlan => 'New Plan';

  @override
  String get plannerDone => 'Done';

  @override
  String get plannerHomeTinShed => 'Tin shed house';

  @override
  String get plannerHomePucca => 'Pucca house';

  @override
  String get plannerHomeFlat => 'Flat';

  @override
  String get plannerHomeUnknown => 'Unknown';

  @override
  String get riskTitle => 'AI Risk Assessment';

  @override
  String get riskHomeType => 'Home Type';

  @override
  String get riskFloodHistory => 'Previous Flood History';

  @override
  String get riskElevation => 'Area Elevation';

  @override
  String get riskOther => 'Other';

  @override
  String get riskNearbyRiver => 'Nearby River';

  @override
  String get riskNearCoast => 'Near Coast';

  @override
  String get riskHasElderly => 'Family has elderly';

  @override
  String get riskHasChildren => 'Family has children';

  @override
  String get riskAssessButton => 'Assess Risk';

  @override
  String get riskScoreDenominator => '/ 10';

  @override
  String get riskLevelHigh => 'High risk';

  @override
  String get riskLevelMedium => 'Moderate risk';

  @override
  String get riskLevelLow => 'Low risk';

  @override
  String get riskScoreLabel => 'Risk Score';

  @override
  String get riskRetry => 'Retry';

  @override
  String get riskDone => 'Done';

  @override
  String get riskTimeJustNow => 'Just now';

  @override
  String riskTimeMinutesAgo(String count) {
    return '$count min ago';
  }

  @override
  String riskTimeHoursAgo(String count) {
    return '$count hr ago';
  }

  @override
  String riskTimeDaysAgo(String count) {
    return '$count days ago';
  }

  @override
  String get kitTitle => 'AI Emergency Kit';

  @override
  String get kitGenerateButton => 'Generate Kit';

  @override
  String get kitAiKit => 'AI Kit';

  @override
  String get kitRetry => 'Retry';

  @override
  String get kitDone => 'Done';

  @override
  String get kitEditFamily => 'Edit';

  @override
  String get kitMoreOptions => 'More options';

  @override
  String kitSummaryMembers(String size) {
    return '$size members';
  }

  @override
  String kitSummaryChildren(String count) {
    return '$count children';
  }

  @override
  String kitSummaryElderly(String count) {
    return '$count elderly';
  }

  @override
  String get kitFamilySizeHint => 'How many people are in your family?';

  @override
  String get familyHomeTypeTinShed => 'Tin shed house';

  @override
  String get familyHomeTypePucca => 'Pucca house';

  @override
  String get familyHomeTypeFlat => 'Flat';

  @override
  String get familyHomeTypeUnknown => 'Unknown';

  @override
  String get adminTimeJustNow => 'Just now';

  @override
  String adminTimeMinutesAgo(String count) {
    return '$count min ago';
  }

  @override
  String adminTimeHoursAgo(String count) {
    return '$count hr ago';
  }

  @override
  String adminTimeDaysAgo(String count) {
    return '$count days ago';
  }

  @override
  String get adminBroadcastConfirmTitle => 'Send to everyone?';

  @override
  String get adminBroadcastConfirmBody =>
      'Every phone with this app gets this as a notification when it has internet. A sent message cannot be recalled.';

  @override
  String get adminBroadcastConfirmAction => 'Send now';

  @override
  String adminBroadcastCounter(String used, String max) {
    return '$used/$max';
  }

  @override
  String get adminBroadcastRecent => 'Recently sent';

  @override
  String get adminBroadcastNoneSent => 'Nothing sent yet.';

  @override
  String get adminReject => 'Reject';

  @override
  String get adminRejected => 'Rejected';

  @override
  String get adminConfirmApproveTitle => 'Approve this request?';

  @override
  String get adminConfirmApproveBody =>
      'Approved requests appear on the map for nearby users.';

  @override
  String get adminConfirmRejectTitle => 'Reject this request?';

  @override
  String get adminConfirmRejectBody =>
      'The request stays in the list, marked rejected.';

  @override
  String get adminPasswordShow => 'Show password';

  @override
  String get adminPasswordHide => 'Hide password';

  @override
  String get adminSigningIn => 'Signing in…';

  @override
  String get adminWriteMessage => 'Write a message...';

  @override
  String get adminDetailsLink => 'Details';

  @override
  String get adminSystemSummary => 'System Summary';

  @override
  String get chatNoAnswer =>
      'I don\'t have an answer for this question. Call 999 for help.';

  @override
  String get cloudAiNoAnswer => 'No answer found.';

  @override
  String get settingsDefaultUsername => 'User';

  @override
  String get cardAiButton => 'Ask AI';

  @override
  String get situationTitle => 'AI Situation Summary';

  @override
  String situationIntro(String count) {
    return 'Generate a situation summary from $count recent reports.';
  }

  @override
  String get situationGenerate => 'Generate summary';

  @override
  String get situationResultHeading => 'AI Summary';

  @override
  String get situationRetry => 'Again';

  @override
  String get situationDone => 'Done';

  @override
  String get modelInfoParamsE2b => '2 billion';

  @override
  String get modelInfoParamsE4b => '4 billion';

  @override
  String get modelInfoRamE2b => '~2.5 GB';

  @override
  String get modelInfoRamE4b => '~5 GB';

  @override
  String get insightCycloneTitle => 'Cyclone preparation';

  @override
  String get insightCycloneBody =>
      'Ask your Union Parishad or a CPP volunteer where to shelter before the storm arrives.';

  @override
  String get insightFloodTitle => 'Flood alert';

  @override
  String get insightFloodBody => 'Learn the steps for purifying water safely.';

  @override
  String get insightMedicalTitle => 'Medical help';

  @override
  String get insightMedicalBody =>
      'Keep an ORS recipe and emergency contacts ready.';

  @override
  String get insightOfflineTitle => 'Offline AI ready';

  @override
  String get insightOfflineBody =>
      'Shongjog can answer your questions even without the internet.';

  @override
  String proximityAlertTitle(String type) {
    return 'Nearby $type';
  }

  @override
  String proximityAlertBody(String type, String address, String distance) {
    return '$type ongoing: $address ($distance km away)';
  }

  @override
  String get commonLoading => 'Loading…';

  @override
  String get riskHomeMaterial => 'Home Material';

  @override
  String get riskHomeMaterialTinShed => 'Tin shed';

  @override
  String get riskHomeMaterialHalfPucka => 'Half-pucka';

  @override
  String get riskHomeMaterialPucka => 'Pucka';

  @override
  String get riskHomeMaterialApartment => 'Apartment';

  @override
  String get riskFloodHistoryNone => 'Never';

  @override
  String get riskFloodHistoryMinor => 'Minor';

  @override
  String get riskFloodHistoryMajor => 'Major';

  @override
  String get riskElevationLow => 'Low';

  @override
  String get riskElevationMid => 'Middle';

  @override
  String get riskElevationHigh => 'High';

  @override
  String get damageCameraPermanentDenied =>
      'Camera permission permanently denied. Please enable it in Settings.';

  @override
  String get damageCameraDenied => 'Camera permission denied.';

  @override
  String get chatFallback999 => 'For emergency help, call 999.';

  @override
  String get meshTransportNearby => 'Nearby';

  @override
  String get beaconAnonymousReporter => 'A user';

  @override
  String adminRequestApproved(String type) {
    return '$type approved';
  }

  @override
  String adminRequestRejected(String type) {
    return '$type rejected';
  }

  @override
  String get threatLevelPeace => 'Normal';

  @override
  String get threatLevelWatch => 'Stay alert';

  @override
  String get threatLevelWarning => 'High risk';

  @override
  String get threatLevelCrisis => 'Extreme danger';

  @override
  String get threatBannerWatch =>
      'Hazard activity detected — finish your preparations';

  @override
  String get threatBannerWarning =>
      'Serious danger likely — find out now where you will shelter';

  @override
  String get threatBannerCrisis => 'Move to safety now';

  @override
  String get crisisModeTitle => 'Emergency';

  @override
  String get crisisActionHelp => 'I need help';

  @override
  String get crisisActionImSafe => 'I\'m safe';

  @override
  String get crisisActionShelter => 'Shelter';

  @override
  String crisisNearestShelter(String distance) {
    return 'Nearest shelter: $distance';
  }

  @override
  String get crisisTapToAct => 'Tap the large buttons';

  @override
  String get householdCardTitle => 'My household';

  @override
  String householdMembersCount(String count) {
    return '$count members';
  }

  @override
  String householdNeedsHelpCount(String count) {
    return '$count need help moving';
  }

  @override
  String get householdSetupTitle => 'Add your household';

  @override
  String get householdSetupDesc =>
      'Reach everyone in your family with one tap in an emergency';

  @override
  String get householdCheckIn => 'Tell everyone: I\'m safe';

  @override
  String householdCheckInSent(String count) {
    return 'Notified $count people';
  }

  @override
  String householdLastCheckIn(String name, String time) {
    return '$name — safe at $time';
  }

  @override
  String get householdEmpty => 'No members added yet';

  @override
  String get householdMemberAdd => 'Add member';

  @override
  String get householdMemberName => 'Name';

  @override
  String get householdMemberRelation => 'Relation';

  @override
  String get householdMemberAge => 'Age';

  @override
  String get householdMemberNeedsHelp => 'Needs help moving';

  @override
  String get householdMemberBloodGroup => 'Blood group';

  @override
  String get householdMemberMedicalNotes => 'Medical notes';

  @override
  String get householdMemberSave => 'Save';

  @override
  String get householdMemberRemove => 'Remove member';

  @override
  String answerSourceWith(String source) {
    return 'Source: $source';
  }

  @override
  String get answerShare => 'Share';

  @override
  String get onboardingSpeak => 'Speak';

  @override
  String get onboardingAreaSaved => 'Your area is saved';

  @override
  String get medicalCardTitle => 'Emergency medical card';

  @override
  String get medicalCardBloodGroup => 'Blood group';

  @override
  String get medicalCardAllergies => 'Allergies';

  @override
  String get medicalCardMedications => 'Medications';

  @override
  String get medicalCardEmergencyContact => 'Emergency contact';

  @override
  String get medicalCardAddPrompt => 'Add details';

  @override
  String get medicalCardWidgetHint =>
      'Keep the card on your home screen — responders can read it even while your phone is locked';

  @override
  String get communityReportTitle => 'Damage report';

  @override
  String get communityReportSubmit => 'Submit report';

  @override
  String get communityMyReports => 'My reports';

  @override
  String get communityReportSent => 'Report sent — waiting for verification';

  @override
  String get communityReportPending => 'Awaiting verification';

  @override
  String get communityReportApproved => 'Approved';

  @override
  String get communityNeedHelp => 'Needs help';

  @override
  String get communityInjured => 'Injured';

  @override
  String get communityNoReports => 'No reports yet';

  @override
  String get onboardingReady => 'You\'re ready';

  @override
  String get medicalCardSubtitle => 'Blood group and medical details';

  @override
  String get sosSendButton => 'Send SOS';

  @override
  String get navHelp => 'Help';

  @override
  String get navFamily => 'Family';

  @override
  String get navAssistant => 'Assistant';

  @override
  String get homeCall999 => 'Call 999';

  @override
  String get homeWhatToDo => 'What do I do?';

  @override
  String get homeSafeNeedsFamily =>
      'First add the name and number of someone to tell';

  @override
  String get todayTitle => 'Today';

  @override
  String get todayNoData => 'No information yet';

  @override
  String get todayHazardsUnknown => 'Could not check for alerts';

  @override
  String rainChance(String percent) {
    return 'Rain $percent%';
  }

  @override
  String lastUpdated(String time) {
    return 'Updated: $time';
  }

  @override
  String get helpWhatHappened => 'What happened?';

  @override
  String get helpWhatHappenedDesc =>
      'Answer a few questions and see what to do, step by step';

  @override
  String get helpAllCards => 'See all cards';

  @override
  String get helpCallSection => 'Call someone';

  @override
  String get helpReportSection => 'Report damage in your area';

  @override
  String get communityReportDesc =>
      'Tell us about broken roads, flooding or damage';

  @override
  String get communityMyReportsDesc => 'Reports you sent and where they stand';

  @override
  String get damageScanDesc => 'Take a photo to understand the damage';

  @override
  String get familyPrepareSection => 'Get ready ahead of time';

  @override
  String get familyPlanDesc => 'Who does what, and where to meet';

  @override
  String get familyKitDesc => 'What to keep in the emergency bag';

  @override
  String get familyRiskDesc => 'How exposed your home is';

  @override
  String get modelNeedsAndroid11 =>
      'Offline AI needs Android 11 or newer. The cards and the knowledge base still work on this phone.';

  @override
  String get modelWifiOnly => 'Download on Wi-Fi only';

  @override
  String get modelWifiOnlyDesc =>
      'Turned off, this can use 2.5 GB or more of mobile data';

  @override
  String get triageTitle => 'What do I do?';

  @override
  String get warnNotifyTitle => 'Warning alerts';

  @override
  String get warnNotifyChannelDanger => 'Danger warnings';

  @override
  String get warnNotifyChannelDangerDesc =>
      'Loud alarm for serious danger where you are';

  @override
  String get warnNotifyChannelPrepare => 'Weather warnings';

  @override
  String get warnNotifyChannelPrepareDesc =>
      'Warnings that give you time to prepare';

  @override
  String get warnNotifyChannelInfo => 'Minor weather news';

  @override
  String get warnNotifyChannelInfoDesc => 'At most once a week, without sound';

  @override
  String warnNotifySource(String when) {
    return 'Source: BMD. In force until $when.';
  }

  @override
  String warnNotifyWhen(String day, String month, String period, String time) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'late': 'am',
      'dawn': 'am',
      'morning': 'am',
      'other': 'pm',
    });
    return '$day/$month, $time $_temp0';
  }

  @override
  String warnNotifyNoPlace(String areas) {
    return 'We do not know where you are. Add your place in the app to get the warnings for it.\nWarned area: $areas';
  }

  @override
  String warnNotifyOverTitle(String why) {
    String _temp0 = intl.Intl.selectLogic(why, {
      'cancelled': 'Warning taken back',
      'changed': 'Warning lowered for your place',
      'other': 'This warning\'s time is over',
    });
    return '$_temp0';
  }

  @override
  String get warnNotifyOverOthersTitle =>
      'One warning is over, another is still in force';

  @override
  String warnNotifyOverBody(String why, String headlines) {
    String _temp0 = intl.Intl.selectLogic(why, {
      'cancelled': 'BMD has taken back this warning:',
      'changed': 'BMD\'s newer message lowers this warning for your place:',
      'other':
          'The time given in this warning has passed. BMD has not said that the danger is over:',
    });
    return '$_temp0\n$headlines\n\nFollow what local officials say. Source: BMD.';
  }

  @override
  String get warnNotifyWeeklyTitle => 'Minor weather news this week';

  @override
  String warnNotifyWeeklyBody(String count) {
    return 'Low-risk BMD warnings for your places in the last week: $count.';
  }

  @override
  String get warnNotifyLastCheck => 'Last successful check';

  @override
  String get warnNotifyNeverChecked =>
      'No check has worked yet. Turn on the internet and open the app.';

  @override
  String get warnNotifyPermissionOn => 'Notifications are on';

  @override
  String get warnNotifyPermissionOff =>
      'Notifications are off. No warning can reach you.';

  @override
  String get warnNotifyPermissionFix => 'Turn on notifications';

  @override
  String get warnNotifySpeak => 'Read danger warnings aloud';

  @override
  String get warnNotifySpeakDesc =>
      'The phone tries to read them out even when the app is closed';

  @override
  String get warnNotifyTestSection => 'Try it';

  @override
  String get warnNotifyTestSend => 'Send me a test warning';

  @override
  String get warnNotifyTestLoud => 'Hear the loud one';

  @override
  String get warnNotifyTestTitle => 'TEST: this is not a real warning';

  @override
  String get warnNotifyTestBody =>
      'This is only a test. There is no danger. A real warning will look like this.';

  @override
  String get warnNotifyTestSent => 'Test warning sent';

  @override
  String get warnNotifyTestFailed =>
      'It could not be shown. Turn on notifications first.';

  @override
  String get warnNotifyKeepSection => 'Get warnings when the app is closed';

  @override
  String get warnNotifyKeepDesc =>
      'Many phones stop apps to save battery. Do these steps once. Names can differ a little between phones.';

  @override
  String get warnNotifyOtherPhones => 'Steps for other phones';

  @override
  String get warnNotifyBrandOther => 'Other phones';

  @override
  String get warnNotifyStepsXiaomi =>
      'Tap ‘App settings’ below\nTurn on ‘Autostart’\nOpen ‘Battery saver’ and choose ‘No restrictions’\nIn the recent apps list, hold this app and tap the lock';

  @override
  String get warnNotifyStepsVivo =>
      'Open ‘Battery’ in the phone settings\nFind ‘Background power consumption’ and allow this app\nSearch the settings for ‘Autostart’ and turn this app on';

  @override
  String get warnNotifyStepsOppo =>
      'Tap ‘App settings’ below\nOpen ‘Battery usage’\nTurn on ‘Allow background activity’\nTurn on ‘Allow auto launch’';

  @override
  String get warnNotifyStepsSamsung =>
      'Tap ‘App settings’ below\nOpen ‘Battery’ and choose ‘Unrestricted’\nIn the phone settings open ‘Battery’, then ‘Background usage limits’\nAdd this app to ‘Never sleeping apps’';

  @override
  String get warnNotifyStepsOther =>
      'Tap ‘App settings’ below\nOpen ‘Battery’ and choose ‘Unrestricted’\nIf there is ‘Autostart’ or ‘Auto launch’, turn it on';

  @override
  String get warnNotifyOpenBattery => 'Remove battery limits';

  @override
  String get warnNotifyOpenApp => 'App settings';

  @override
  String get warnNotifyHonest =>
      'Phones can delay or block these alerts, so warnings are not guaranteed. While the app is closed, only your saved places are checked. Keep listening to radio, TV and local announcements too.';

  @override
  String get imOkAskTitle => 'Tell your family you\'re OK?';

  @override
  String get imOkAskBody =>
      'This texts your family and saved contacts, with your location if the phone knows it. Nearby phones with this app get it too. Relief coordinators get it only if you allowed that and there is internet.';

  @override
  String get imOkAskSend => 'Send';

  @override
  String get placeTitle => 'My places';

  @override
  String get placeDesc => 'Get warnings for home, village and family';

  @override
  String get placePrompt => 'Which places should we watch?';

  @override
  String get placePromptDesc => 'Choose a district and its warnings come first';

  @override
  String get placeAddDistrict => 'Add by district';

  @override
  String get placeAddHere => 'Add where I am now';

  @override
  String get placeHereNote =>
      'Your exact spot is not kept. It is rounded to about 1 km.';

  @override
  String get placeLocating => 'Finding your location...';

  @override
  String get placeNameLabel => 'Name for this place (optional)';

  @override
  String get placeNameHint => 'e.g. Mother\'s home';

  @override
  String get placeRename => 'Rename';

  @override
  String get placeRemove => 'Remove';

  @override
  String placeRemoved(String name) {
    return '$name removed';
  }

  @override
  String get placeUndo => 'Undo';

  @override
  String placeFull(String count) {
    return 'You can keep up to $count places. Remove one to add another.';
  }

  @override
  String get placeExists => 'This place is already in your list';

  @override
  String placeNear(String district) {
    return 'Near $district';
  }

  @override
  String get placeHere => 'Where you are now';

  @override
  String get placeStatusQuiet => 'No warning';

  @override
  String get placeStatusUnknown => 'Not known yet';

  @override
  String get placeOutdoors => 'Loud lightning warnings';

  @override
  String get placeOutdoorsDesc =>
      'For people who work in fields, on boats or on rooftops';

  @override
  String get warnTitle => 'Official warning';

  @override
  String get warnOfficial => 'Weather office (BMD) warnings';

  @override
  String get warnSource => 'Bangladesh Meteorological Department (BMD)';

  @override
  String get warnQuiet => 'No BMD warning for your places right now';

  @override
  String get warnUnknown => 'BMD warnings are not known yet';

  @override
  String get warnElsewhere => 'Elsewhere in the country';

  @override
  String get warnInternational => 'From international sources';

  @override
  String get warnDanger => 'Danger';

  @override
  String get warnPrepare => 'Prepare';

  @override
  String get warnInfo => 'Information';

  @override
  String warnUntil(String time) {
    return 'Until $time';
  }

  @override
  String warnFrom(String time) {
    return 'From $time';
  }

  @override
  String warnIssued(String time) {
    return 'Issued: $time';
  }

  @override
  String get warnTomorrow => 'Tomorrow';

  @override
  String warnClock(String time, String part) {
    String _temp0 = intl.Intl.selectLogic(part, {
      'late': 'am',
      'dawn': 'am',
      'morning': 'am',
      'other': 'pm',
    });
    return '$time $_temp0';
  }

  @override
  String warnYourPlaces(String places) {
    return 'Your places: $places';
  }

  @override
  String get warnOutside => 'None of your places are in this warning';

  @override
  String get warnInstruction => 'Instructions from BMD';

  @override
  String get warnDetails => 'Details';

  @override
  String get warnAreas => 'Areas warned';

  @override
  String get warnOtherLanguage => 'BMD sent this part in Bangla only';

  @override
  String get warnReadAloud => 'Read aloud';

  @override
  String get warnReadFailed => 'Could not read this aloud';

  @override
  String get warnOriginal => 'See the original';

  @override
  String get warnOpen => 'See the full warning';

  @override
  String get warnHouse => 'What this means for my house';

  @override
  String get warnEnded => 'This warning has ended';

  @override
  String get warnEndedDesc => 'See which warnings are in force now';

  @override
  String get warnMissing => 'Could not load this warning';

  @override
  String get warnMissingDesc =>
      'It may still be in force. Turn on the internet and try again.';

  @override
  String get planTitle => 'Our plan';

  @override
  String get planSteps => 'What we do';

  @override
  String get planKit => 'What goes in the emergency bag';

  @override
  String get planAiWritten => 'AI wrote the text below. It can be wrong.';

  @override
  String get planAiNotCounted =>
      'What AI wrote does not count towards your progress.';

  @override
  String get planAiWriting =>
      'AI is writing more. You can use what is above right now.';

  @override
  String get planAiFailed =>
      'AI could not write this time. Your plan is still here.';

  @override
  String get planAskAi => 'Get more from AI';

  @override
  String planMadeAt(String when) {
    return 'Made: $when';
  }

  @override
  String get planCheckAgain => 'When to check it again?';

  @override
  String planCheckOn(String date) {
    return 'Check again: $date';
  }

  @override
  String get planCheckNow => 'Time to check this again';

  @override
  String get planCheckClear => 'Remove the date';

  @override
  String planCheckDue(String count) {
    return 'Things in the emergency bag to check again: $count';
  }

  @override
  String get planShare => 'Send by SMS';

  @override
  String get planShareSms => 'Open SMS';

  @override
  String get planShareHealth => 'Include illnesses';

  @override
  String get planShareFailed => 'The SMS app could not be opened';

  @override
  String get planNotSaved => 'It could not be saved. Please try again.';

  @override
  String get planUnreadable =>
      'Your household cannot be read right now. It has not been deleted. Try again in a moment.';

  @override
  String get planChooseHome => 'Choose your home type';

  @override
  String planNamedCounted(String names) {
    return 'Already counted: $names';
  }

  @override
  String planOneOfCounted(String count) {
    return 'One of the $count people already counted';
  }

  @override
  String pairDangerProven(String danger, String phone) {
    return '$danger · $phone\nSent from their own phone';
  }

  @override
  String pairSafeProven(String name) {
    return '$name is safe';
  }

  @override
  String pairSafeClaimed(String name) {
    return '$name says they are safe';
  }

  @override
  String get pairVerified => 'Verified: from their own phone';

  @override
  String get pairNotVerified => 'Not verified';

  @override
  String get pairOpenMap => 'Show on map';

  @override
  String get pairTitle => 'Connect family phones';

  @override
  String get pairWhy =>
      'Once phones are connected, the app can tell whether an “I am safe” or “I am in danger” message really came from your family’s phone. This needs no internet.';

  @override
  String get pairMine => 'My code';

  @override
  String get pairHow =>
      'Ask them to open the camera on their phone and point it at this code. It opens Shongjog.';

  @override
  String get pairMyNumber => 'My six digits';

  @override
  String get pairCameraFails =>
      'If the camera opens nothing, send the code by SMS or copy it. They can paste it on this page.';

  @override
  String get pairSendSms => 'Send by SMS';

  @override
  String pairSmsBody(String link) {
    return 'Connect with me in the Shongjog app. Open this link, or copy this whole message and paste it on the “Connect family phones” page:\n$link';
  }

  @override
  String get pairCopy => 'Copy the code';

  @override
  String get pairCopied => 'Code copied';

  @override
  String get pairNeedsName =>
      'Add your name first, so your family can see who is connecting.';

  @override
  String get pairNoKey =>
      'This phone cannot keep a secret code right now. Your messages still go out, but cannot be verified. Try again later.';

  @override
  String get pairTheirs => 'Their code';

  @override
  String get pairTheirsHow =>
      'Open this page on their phone too, then point your camera at their code.';

  @override
  String get pairPaste => 'Paste a code you got';

  @override
  String get pairPasteField => 'Paste the message or link here';

  @override
  String get pairNext => 'Next';

  @override
  String get pairAsks => 'Wants to connect';

  @override
  String get pairNoPhone => 'No phone number given';

  @override
  String get pairTheirNumber => 'Their six digits';

  @override
  String get pairCompare =>
      'Ask them what “My six digits” says on their phone. If it is different, do not connect: the code may be somebody else’s.';

  @override
  String get pairWho => 'Who is this?';

  @override
  String get pairNewPerson => 'Not in the list, add as new';

  @override
  String get pairRelation => 'Family';

  @override
  String pairReplaceWarning(String name) {
    return '$name is already connected with another phone. This happens after a new phone or a new install. If you are not sure, call them first. After the change, messages from the earlier phone no longer show as verified.';
  }

  @override
  String get pairAdd => 'The digits match, connect';

  @override
  String get pairReplace => 'The digits match, change the phone';

  @override
  String get pairDont => 'Do not connect';

  @override
  String get pairDone => 'Connected. Now show them your code.';

  @override
  String get pairFailed => 'Could not connect. Try again.';

  @override
  String pairAlready(String name) {
    return '$name is already connected.';
  }

  @override
  String get pairOwnLink =>
      'This is your own code. Open it on the other phone.';

  @override
  String get pairBadLink => 'This code is not right';

  @override
  String get pairBadLinkDesc =>
      'It was cut short or changed. Ask them to send it again, or scan it from their phone.';

  @override
  String get pairLockTitle => 'Medical card on the lock screen';

  @override
  String get pairLockDesc => 'A helper can read it while the phone is locked';

  @override
  String get pairLockWarning =>
      'Anyone holding this phone can read this without unlocking it.';

  @override
  String get pairLockLimits =>
      'It is off unless you turn it on. After the phone restarts, the card is gone until you open the app once. After turning it on, lock the phone and check. If you do not see it, allow notifications on the lock screen in the phone’s settings.';

  @override
  String get pairLockNobody => 'First add at least one person to your family.';

  @override
  String get pairLockPerson => 'Whose details?';

  @override
  String get pairLockFields => 'What should it show?';

  @override
  String get pairLockCall => 'Whom should they call?';

  @override
  String get pairLockNoCall => 'Show no number';

  @override
  String get pairLockPreview => 'What the lock screen will show';

  @override
  String get pairLockEmpty => 'There is nothing to show';

  @override
  String get pairLockOn => 'Show on the lock screen';

  @override
  String get pairLockUpdate => 'Update the card';

  @override
  String get pairLockOff => 'Remove from the lock screen';

  @override
  String get pairLockDone => 'The card is on. Lock the phone and check.';

  @override
  String get pairLockRemoved => 'The card is removed';

  @override
  String get pairLockFailed =>
      'Could not show the card. Check that notifications for this app are on in the phone’s settings.';

  @override
  String get myDataTitle => 'My data';

  @override
  String get myDataTileDesc => 'Keep a copy, bring it back or delete it';

  @override
  String get myDataIntro =>
      'What you entered is kept on this phone. Some of it can also go online: Settings, Privacy shows what, and you choose. Keep a copy to get it back if you lose or change the phone.';

  @override
  String get myDataBackup => 'Keep a copy';

  @override
  String get myDataBackupDesc =>
      'Family, places, contacts, preparations and settings go into one file, locked with a password.';

  @override
  String get myDataNotInside =>
      'Not in the file: pictures, chats with nearby phones, this phone’s secret code and API keys. On a new phone you need to connect with your family again.';

  @override
  String get myDataWithChat => 'Include the chat with the assistant';

  @override
  String get myDataBackupMake => 'Make the file';

  @override
  String get myDataRestore => 'Bring a copy back';

  @override
  String get myDataRestoreDesc =>
      'First you see what is in the file. Nothing changes until you agree.';

  @override
  String get myDataRestoreOpen => 'Open the file';

  @override
  String get myDataDelete => 'Delete my data';

  @override
  String get myDataDeleteDesc =>
      'Remove everything from this phone and start again';

  @override
  String get myDataSaving => 'Making the file. This can take a moment.';

  @override
  String get myDataSaved => 'The file is saved. Remember the password.';

  @override
  String get myDataNotSaved => 'The file was not saved';

  @override
  String get myDataSaveFailed =>
      'Could not make the file, so there is no copy. Try again.';

  @override
  String get myDataOpening => 'Opening the file. This can take a moment.';

  @override
  String get myDataNotABackup =>
      'This is not a Shongjog file. Nothing was changed.';

  @override
  String get myDataNewer =>
      'A newer version of the app made this file. Update the app first. Nothing was changed.';

  @override
  String get myDataDamaged =>
      'The file is damaged and cannot be read. Nothing was changed.';

  @override
  String get myDataWrongPassword =>
      'That is not the right password. Nothing was changed.';

  @override
  String get myDataOpenFailed =>
      'Could not open the file. Nothing was changed.';

  @override
  String get myDataPassword => 'Password';

  @override
  String get myDataPasswordNew => 'Choose a password';

  @override
  String get myDataPasswordAgain => 'Password again';

  @override
  String get myDataPasswordShow => 'Show the password';

  @override
  String get myDataPasswordWarning =>
      'If you forget the password, nobody can open the file, not even us.';

  @override
  String myDataPasswordShort(String count) {
    return 'Use at least $count characters';
  }

  @override
  String get myDataPasswordDiffers => 'The two passwords are not the same';

  @override
  String myDataMade(String date) {
    return 'Copy made on $date';
  }

  @override
  String get myDataReplaceWarning =>
      'For each ticked part, what is on this phone now is replaced by what is in the file. Untick anything you want to keep.';

  @override
  String myDataCount(String there) {
    return '$there in the file';
  }

  @override
  String myDataCounts(String there, String here) {
    return '$there in the file, $here on this phone now';
  }

  @override
  String get myDataAskAgain =>
      'Permission to send health details online or show them on the lock screen does not come from the file. Turn it on again if you want it.';

  @override
  String get myDataReplace => 'Replace the ticked parts';

  @override
  String get myDataRestoring => 'Bringing your data back';

  @override
  String get myDataRestoreFailed =>
      'Could not bring it back. Your earlier data was put back; please check it.';

  @override
  String get myDataRestored => 'Your data is back';

  @override
  String get myDataGroupMe => 'My name, number and district';

  @override
  String get myDataGroupFamily => 'Family members';

  @override
  String get myDataGroupPlaces => 'Places';

  @override
  String get myDataGroupContacts => 'Emergency contacts';

  @override
  String get myDataGroupPlans => 'Preparations and plans';

  @override
  String get myDataGroupSettings => 'Settings';

  @override
  String get myDataGroupChat => 'Chat with the assistant';

  @override
  String myDataSmsWaiting(String count) {
    return '$count emergency messages have not been sent yet. If you delete now, they never will be.';
  }

  @override
  String get myDataGoes => 'What will be deleted';

  @override
  String get myDataGoesList =>
      '• Name, number, photo and district\n• Family and their health details\n• Places, contacts, preparations and plans\n• All chats, voice messages, pictures and videos\n• Messages and reports still waiting to be sent\n• Notifications and the lock-screen card\n• Settings, API keys and this phone’s secret code';

  @override
  String get myDataStays => 'What this does not delete';

  @override
  String get myDataStaysList =>
      '• SMS and messages already sent\n• Reports already sent online, and the app’s online ID number\n• Pictures saved to the gallery\n• Backup files you made';

  @override
  String get myDataModel => 'Also delete the downloaded AI model';

  @override
  String get myDataModelDesc =>
      'This is a very large file. It holds nothing about you.';

  @override
  String get myDataUnderstood => 'I understand this cannot be undone';

  @override
  String get myDataHold => 'Press and hold to delete';

  @override
  String get myDataHoldHint => 'Press and hold the button to delete';

  @override
  String get myDataDeleting => 'Deleting';

  @override
  String get myDataDeleteFailed =>
      'Some of it could not be deleted. Try again.';

  @override
  String get myDataDeleted => 'Your data is deleted';

  @override
  String get myDataReopen => 'Close the app and open it again.';

  @override
  String adminClaimedSafe(String count) {
    return '$count more say they are safe, not verified';
  }

  @override
  String get sosHoldHint => 'Press and hold for 2 seconds';

  @override
  String get sosHoldMore => 'Nothing was sent. Hold for the full 2 seconds.';

  @override
  String get sosDoubleTapHint =>
      'Starts a 5 second countdown, then sends. You can cancel during the countdown.';

  @override
  String get sosGoing => 'Sending SOS';

  @override
  String sosGoingIn(String seconds) {
    return 'SOS message goes in $seconds seconds';
  }

  @override
  String get sosGoingTo => 'A message will go to 999 and your family';

  @override
  String get sosLocating => 'Finding where you are, then the message goes';

  @override
  String get sosCancelBig => 'Cancel SOS';

  @override
  String get sosCancelled => 'SOS cancelled. No message was sent.';

  @override
  String get sosTooLate =>
      'The phone went to sleep, so no SOS was sent. If you still need help, hold again or call 999.';

  @override
  String get sosIsOn => 'SOS is on';

  @override
  String get sosOpen => 'SOS is on. Tap to see it';

  @override
  String get sosWasStopped => 'Your SOS was cut off';

  @override
  String sosWasStoppedDesc(String time) {
    return 'You sent an SOS at $time, then the app closed. Your family is not getting your new location. Turn it on again, or end it?';
  }

  @override
  String get sosResume => 'Turn on again';

  @override
  String get sosCallFirst => '999 may not see texts. Call now.';

  @override
  String get sosWho => 'Who was texted';

  @override
  String get sosWhere => 'Location updates';

  @override
  String get sosPersonSent => 'Sent from this phone';

  @override
  String get sosPersonWaiting =>
      'Not sent yet. We will try again while the app is open.';

  @override
  String get sosPersonSending => 'Sending...';

  @override
  String get sosPersonUnknown => 'The app does not know if it was sent';

  @override
  String get sosNoFamily =>
      'No family number is saved, so nobody will get your new location.';

  @override
  String get sosHandedOff =>
      'This app may not send texts, so your messages app was opened. Press Send there. Your new location will not go by itself.';

  @override
  String sosUpdatesOn(String count) {
    return 'If you move 200 metres, or every 10 minutes, only your family gets your new location, $count more times. Keep this page open: updates can stop when the phone sleeps.';
  }

  @override
  String sosUpdateLast(String time) {
    return 'Last location sent at $time';
  }

  @override
  String sosUpdatesDone(String count) {
    return 'Your location was sent $count times. No more will go by themselves. If you need help, call.';
  }

  @override
  String get sosUpdateFailed =>
      'Your new location could not be sent. We will try again.';

  @override
  String sosUpdateGap(String from, String to) {
    return 'The phone paused this app from $from to $to. No location was sent then.';
  }

  @override
  String get sosNoLocation =>
      'The phone cannot find where you are. Check that location is on.';

  @override
  String sosCount(String messages, String parts) {
    return '$messages messages sent so far. They cost as much as $parts SMS.';
  }

  @override
  String get sosSafeNow => 'I am safe now';

  @override
  String get sosStop => 'Stop';

  @override
  String get sosSafeAsk => 'Tell your family you are safe?';

  @override
  String get sosSafeAskBody =>
      'Your family gets one message, and the SOS ends.';

  @override
  String get sosStopAsk => 'Stop without telling anyone?';

  @override
  String get sosStopAskBody => 'Your family will think you still need help.';

  @override
  String get sosKeepOn => 'Keep SOS on';

  @override
  String get sosStopped => 'SOS stopped. Your family was not told.';

  @override
  String get sosOverNobody => 'SOS ended. There was nobody to tell.';

  @override
  String get sosStayHint =>
      'SOS is on. To end it, press \"I am safe now\" or \"Stop\".';

  @override
  String get sosSteps => 'See it step by step. SOS stays on.';

  @override
  String get sosAwayBody =>
      'Location updates can stop while the app is not open. Tap to go back.';

  @override
  String get askTitle => 'Are your people OK?';

  @override
  String get askDesc => 'Ask by SMS. They reply with 1 or 2.';

  @override
  String get askButton => 'Ask them';

  @override
  String get askChoose => 'Who do you want to ask?';

  @override
  String askSend(String count) {
    return 'Text $count people';
  }

  @override
  String get askCost => 'Each person costs up to 2 SMS.';

  @override
  String get askTooSoon => 'You just asked. You can ask again after 5 minutes.';

  @override
  String askWaiting(String time) {
    return 'Asked at $time, no answer yet';
  }

  @override
  String askNotGone(String time) {
    return 'Tried at $time, not sent yet';
  }

  @override
  String askHandedOff(String time) {
    return 'Your messages app was opened at $time. This app does not know if it was sent.';
  }

  @override
  String get askSaidFine => 'Said 1: fine';

  @override
  String get askSaidHelp => 'Said 2: needs help';

  @override
  String get askOpenMessages => 'Open messages';

  @override
  String askFine(String time) {
    return 'Fine, $time';
  }

  @override
  String askHelp(String time) {
    return 'Needs help, $time';
  }

  @override
  String askAgain(String time) {
    return 'Asked again at $time, no new answer';
  }

  @override
  String get askFromApp => 'This came through the app. Call to make sure.';

  @override
  String get askNoPlace => 'We do not know where they are. Call and ask.';

  @override
  String get askMaps => 'See on map';

  @override
  String get askNowFine => 'Fine now';

  @override
  String get askChange => 'Change the answer';

  @override
  String get askReceived =>
      'If someone asks you, answer yourself: reply 1 or 2, or press \"I\'m safe\" above. The app never answers for you.';

  @override
  String get askOpenFailed => 'Could not open it';

  @override
  String get askTellTitle => 'Who should we tell in an emergency?';

  @override
  String get askTellDesc =>
      'Give one person\'s name and phone number. You can tell them with one tap, and add more people later.';

  @override
  String get askTellName => 'Their name';

  @override
  String get askYourName => 'Your name, to put in the message';

  @override
  String get askPhoneBad => 'Check the phone number';

  @override
  String get askNotSaved => 'Could not save this. Try again.';

  @override
  String get askRelation => 'Family';

  @override
  String get askPlaceMore => 'You can add more places later.';

  @override
  String get askPermTitle => 'What each permission is for';

  @override
  String get askPermSms =>
      'To text your family in an emergency. One text can cost more than one SMS.';

  @override
  String get askPermAll => 'Turn them on one by one';

  @override
  String get askPermHint =>
      'The app works without them. You can turn them on later in Settings.';

  @override
  String get askFinishTry => 'Try one thing now';

  @override
  String get askFinishPlan => 'Make a family plan';

  @override
  String get pairTileDesc => 'So you know a message is really from them';

  @override
  String get sosFamilyUnread =>
      'Your family\'s numbers could not be read. We are trying again. Call them if you can.';

  @override
  String get sosLateMessages =>
      'SOS messages that had not left yet are going out now, with the time you sent them.';

  @override
  String get askProven => 'Sent from their own phone.';

  @override
  String askClaimsFine(String time) {
    return 'A message in their name says they are safe, $time. Not verified: call to make sure.';
  }

  @override
  String get pairMyPhoneMissing =>
      'Your phone number is not in the code, so they cannot call you from it. Add it first.';

  @override
  String get weatherCredit => 'Weather data by Open-Meteo.com';

  @override
  String readyAll(String total) {
    return 'All $total things are done.';
  }

  @override
  String get guideStart => 'Show me step by step';

  @override
  String guideStep(String num, String total) {
    return 'Step $num of $total';
  }

  @override
  String get guideDone => 'Done';

  @override
  String get guideCant => 'I can\'t';

  @override
  String get guideStuck =>
      'Try this same step again. If you still can\'t, call 999 now.';

  @override
  String get guidePrevious => 'Previous step';

  @override
  String get guideReadAgain => 'Read it again';

  @override
  String get guideAll => 'All steps together';

  @override
  String get guideSoundOn => 'Turn sound on';

  @override
  String get guideSoundOff => 'Turn sound off';

  @override
  String get guideContinued => 'Continuing from where you were.';

  @override
  String get guideRestart => 'Start from the first step';

  @override
  String get guideEnd => 'There are no more steps on this card.';

  @override
  String get guideBeatStart => 'Start the beat';

  @override
  String get guideBeatStop => 'Stop the beat';

  @override
  String guideBeatRate(String rate, String beat) {
    return 'The card says $rate per minute. This beat is $beat per minute.';
  }

  @override
  String get guideVoiceCheck => 'Check the words, then press Send.';

  @override
  String get guideMicStop => 'Stop listening';

  @override
  String get guideStop => 'Stop';

  @override
  String get guideStopped => 'Stopped.';

  @override
  String get guideAiWrote => 'Written by AI. It can be wrong.';

  @override
  String get answerNotFound =>
      'This app has no sourced information on that. If it is urgent, call 999, or look at the first-aid cards.';

  @override
  String get answerCardLabel => 'First-aid card';

  @override
  String get answerCut => 'The rest of this answer is missing.';

  @override
  String get answerOthers => 'Not what you meant? These are close too:';

  @override
  String answerAbout(String question) {
    return 'About your earlier question: $question';
  }

  @override
  String get answerNoPosition =>
      'The phone does not know where you are, so it cannot say which shelter is nearest. Turn on location, or look at the map.';

  @override
  String get answerOpenMap => 'Open the map';

  @override
  String get answerLooking => 'Finding where you are';

  @override
  String get chatHint => 'Type your question';

  @override
  String get trustTitle => 'Privacy';

  @override
  String get trustTileDesc => 'What goes online, delete it, privacy policy';

  @override
  String get trustOnlineTitle => 'What goes online';

  @override
  String get trustOnlineTileDesc => 'Choose who sees what';

  @override
  String get trustOnlineIntro =>
      'The app works without any of this. SMS to your family, messages to nearby phones and warnings always work.';

  @override
  String get trustCoordTitle => 'Let the app’s coordinators see me';

  @override
  String get trustCoordDesc =>
      'Your name, phone number and place go to them online when you press “I’m Safe” or “I’m in danger”, so they know who needs help. They also see your name and when you last opened the app.';

  @override
  String get trustCoordOff =>
      'If this is off, they do not see you, not even when you press “I’m in danger”. Your family still gets the SMS.';

  @override
  String get trustCoordUnasked =>
      'Until you save a choice here, only “I’m in danger” goes to them, so that help is not held up.';

  @override
  String get trustAiTitle => 'Let the online AI answer';

  @override
  String get trustAiDesc =>
      'Your questions, the chat before them and photos of damage go to Google. Google may keep them, and people there may read them. Do not write names or numbers.';

  @override
  String get trustAiOff =>
      'If this is off, the phone answers by itself. Photos of damage cannot be checked then.';

  @override
  String get trustAlways => 'What goes out in any case';

  @override
  String get trustAlwaysList =>
      '• Your area, to about 1 km, to get the weather. No name.\n• The part of the map you open, places you search for, and where you are when you ask for a route\n• A random number for this app, so that announcements reach you\n• A damage report or relief request, when you send one yourself\n• A complaint about an AI answer, with your question, when you send one yourself\n• For some announcements, that they arrived on a phone or were read. No name.\n• What you say to the microphone, on phones whose speech service works online';

  @override
  String get trustSave => 'Save my choice';

  @override
  String get trustSaved => 'Saved';

  @override
  String get trustSaveFailed => 'Could not save. Try again.';

  @override
  String get trustAskTitle => 'Choose what goes online';

  @override
  String get trustAskDesc =>
      'Until then your name and questions stay on this phone. Only “I’m in danger” goes out.';

  @override
  String get trustReportNotice =>
      'The app’s coordinators read this report online. Your name is not in it.';

  @override
  String get trustCampaignNotice =>
      'After approval, everyone who uses the app can see this place and text on the map. Do not write a phone number here.';

  @override
  String get trustPolicyTitle => 'Privacy policy';

  @override
  String get trustPolicyTileDesc => 'Which data the app uses, and for what';

  @override
  String get trustPolicyMissing => 'The text could not be opened.';

  @override
  String get trustCloudTitle => 'Delete my online data';

  @override
  String get trustCloudTileDesc => 'Reports, name and account on the server';

  @override
  String get trustCloudIntro =>
      'This deletes what the app sent to its own server from this phone. You need the internet. What is on the phone stays.';

  @override
  String get trustCloudGoesList =>
      '• “I’m Safe” and “I’m in danger” messages\n• Damage reports\n• Relief requests\n• Your name in the list of users\n• The app’s online account\n• Photos sent with damage reports\n• AI answers you reported';

  @override
  String get trustCloudStaysList =>
      '• Questions and photos that went to Google\n• SMS, and messages on other people’s phones\n• What a coordinator wrote down elsewhere\n• The note that an announcement arrived on a phone or was read, without a name';

  @override
  String get trustCloudDanger =>
      'If you are in danger now, do not delete. The coordinators would no longer see your call for help.';

  @override
  String get trustCloudReportsOff =>
      'After deleting, the coordinators do not see you any more, not even when you press “I’m in danger”. You can turn that on again under What goes online.';

  @override
  String get trustCloudWorking => 'Deleting your online data';

  @override
  String get trustCloudInterrupted =>
      'Not finished: no answer from the server. Check the internet and press again. What is already deleted stays deleted.';

  @override
  String trustCloudCount(String count) {
    return 'Deleted: $count';
  }

  @override
  String trustCloudEmptied(String count) {
    return 'Emptied, because deleting was not allowed: $count';
  }

  @override
  String get trustCloudAllGone =>
      'The app finds nothing of yours on its server any more.';

  @override
  String get trustCloudRefused => 'Not deleted';

  @override
  String get trustCloudRefusedWhy =>
      'The server does not let the app delete these, or show whether there are any. Ask the people who run the app to do it. The privacy policy says how to reach them. Give them this number:';

  @override
  String get trustCloudPartStatuses =>
      '“I’m Safe” and “I’m in danger” messages';

  @override
  String get trustCloudPartDamage => 'Damage reports';

  @override
  String get trustCloudPartContacts =>
      'Your contact details for relief requests';

  @override
  String get trustCloudPartCampaigns => 'Relief requests';

  @override
  String get trustCloudPartListing =>
      'Your line in the list of users: the random number and when you last opened the app';

  @override
  String get trustCloudPartAccount => 'The app’s online account';

  @override
  String get trustCloudAccountKept =>
      'The account was kept, because without it the app cannot delete the rest later.';

  @override
  String get trustCloudAccountAnyway => 'Delete the account too';

  @override
  String get trustCloudCopy => 'Copy the number';

  @override
  String get trustCloudCopied => 'Copied';

  @override
  String get trustCloudRestart => 'Open the app again';

  @override
  String get trustCrashTitle => 'Errors in the app';

  @override
  String get trustCrashTileDesc =>
      'Kept on this phone. You can copy or delete them.';

  @override
  String get trustCrashIntro =>
      'When something goes wrong, the app notes the time, its version and the place in its code. Nothing you wrote is in it, and the app never sends it. If you want help, copy it and send it to someone yourself.';

  @override
  String get trustCrashNone => 'No errors noted.';

  @override
  String get trustCrashCopy => 'Copy';

  @override
  String get trustCrashDelete => 'Delete';

  @override
  String get trustCrashDeleteFailed => 'Could not delete. Try again.';

  @override
  String get trustCloudPartPhotos => 'Photos sent with damage reports';

  @override
  String get trustCloudPartAnswers => 'AI answers you reported';

  @override
  String consoleAreasMore(String names, String count) {
    return '$names and $count more';
  }

  @override
  String get consoleAreasTitle => 'Who gets it';

  @override
  String get consoleAreasAll => 'The whole country';

  @override
  String get consoleAreasPick => 'Choose districts';

  @override
  String get consoleAreasNote =>
      'People with a saved place in or near these districts see it, and people who have not chosen any place. Old versions of the app show it to everyone.';

  @override
  String get consoleAreasSendTitle => 'Send to these districts?';

  @override
  String consoleAreasFor(String areas) {
    return 'For: $areas';
  }

  @override
  String get consoleNoRecall => 'A sent message cannot be recalled.';

  @override
  String consoleReach(String delivered, String seen) {
    return 'Reached about $delivered phones, read on about $seen';
  }

  @override
  String get consoleReachNote =>
      'Phones without internet and phones with an old version of the app are not counted. A phone can count twice if the app was installed again. When very many people have the app, only some phones answer and the app works out the total.';

  @override
  String get consoleReachUnknown =>
      'Cannot tell now how many phones it reached';

  @override
  String get consoleReachRefresh => 'Count again';

  @override
  String get consoleExport => 'Save to a file (CSV)';

  @override
  String get consoleExportTitle => 'Save personal data to a file?';

  @override
  String consoleExportBody(String count) {
    return 'The file holds $count reports. They can contain people’s names, phone numbers and locations. Anyone who gets the file can read all of it. Keep it safe and delete it when you are done. The admin log records this export.';
  }

  @override
  String get consoleExportSave => 'Save file';

  @override
  String get consoleExportSaved =>
      'File saved. It holds personal data, keep it safe.';

  @override
  String get consoleExportNot => 'The file was not saved';

  @override
  String get consoleExportRefused =>
      'Nothing was saved, because the admin log could not be written.';

  @override
  String get consoleLogTitle => 'Admin log';

  @override
  String get consoleLogEmpty => 'Nothing logged yet';

  @override
  String get consoleLoadFailed =>
      'Cannot show this now. Check the internet and the admin sign-in.';

  @override
  String get consoleLogUnknown => 'Other action';

  @override
  String get consoleDidBroadcast => 'Sent a broadcast';

  @override
  String get consoleDidCampaignApprove => 'Approved a campaign';

  @override
  String get consoleDidCampaignReject => 'Rejected a campaign';

  @override
  String get consoleDidReportApprove => 'Approved a damage report';

  @override
  String get consoleDidReportReject => 'Rejected a damage report';

  @override
  String get consoleDidAnswer => 'Reviewed an AI answer report';

  @override
  String get consoleDidExport => 'Exported data to a file';

  @override
  String get consoleDidRoleGrant => 'Gave admin rights';

  @override
  String get consoleDidRoleRevoke => 'Took admin rights away';

  @override
  String consoleReviewedBy(String who, String when) {
    return 'Reviewed by $who, $when';
  }

  @override
  String consoleReviewedWhen(String when) {
    return 'Reviewed $when';
  }

  @override
  String get consoleDecisionFailed => 'Not saved. The server refused it.';

  @override
  String get consoleDecisionQueued =>
      'Not on the server yet. It will be saved when the internet is back.';

  @override
  String get consoleReportQueued =>
      'Not delivered yet. The report will go by itself when the internet is back.';

  @override
  String get consolePhotoAdd => 'Add one photo';

  @override
  String get consolePhotoNote =>
      'A photo is optional. Only you and the admins can see it. Location data stored inside the photo is removed.';

  @override
  String get consolePhotoBad =>
      'This photo cannot be used. Take a new one or choose another.';

  @override
  String get consolePhotoNotSent =>
      'The report was sent, but the photo was not.';

  @override
  String get consolePhotoLater =>
      'The report was sent. The photo will follow by itself.';

  @override
  String get consolePhotoLabel => 'Photo with the report';

  @override
  String get consolePhotoError => 'The photo cannot be shown';

  @override
  String get consoleAnswersTitle => 'Reported AI answers';

  @override
  String get consoleAnswersEmpty => 'No reports';

  @override
  String consoleAnswerQuestion(String text) {
    return 'Question: $text';
  }

  @override
  String consoleAnswerText(String text) {
    return 'AI answer: $text';
  }

  @override
  String get consoleAnswerReviewed => 'Mark as reviewed';

  @override
  String get consoleReasonWrong => 'Wrong';

  @override
  String get consoleReasonDangerous => 'Dangerous';

  @override
  String get consoleReasonOffensive => 'Offensive';

  @override
  String get consoleReasonOther => 'Other reason';

  @override
  String get reportAnswer => 'Report this answer';

  @override
  String get reportAnswerTitle => 'What is wrong with this answer?';

  @override
  String get reportAnswerNote =>
      'Your question and this answer go to the people who run the app. Your name is not added.';

  @override
  String get reportAnswerDone =>
      'Thank you. It is sent, or goes by itself when there is internet.';

  @override
  String get reportAnswerFailed =>
      'Could not be reported. Try again when there is internet.';

  @override
  String get trustDangerOff =>
      'Relief coordinators are not told, because you turned that off. Tap to change it.';

  @override
  String get sosPersonNotSent =>
      'Did not go. Turn the SOS on again to send it.';

  @override
  String get smsTooOldTitle => 'Messages that did not go';

  @override
  String smsTooOldBody(Object count) {
    return '$count messages found no signal for a day and were not sent. Call your family, or send them again.';
  }
}
