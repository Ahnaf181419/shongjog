/// Everything the app keeps on this phone, by key and by file.
///
/// Deleting does not depend on this list: it removes whatever is there except
/// the AI model. The list decides what goes into a backup.
/// `test/unit/data_inventory_test.dart` fails when the code uses a key that is
/// not here.
library;

/// What a person can choose to restore, in the order shown.
enum DataGroup { me, family, places, contacts, plans, settings, chat }

class DataKey {
  /// In the backup, as part of [group].
  const DataKey(DataGroup this.group, Type this.type, {this.secret = false})
      : why = null;

  /// Not in the backup: [why].
  const DataKey.stays(this.why, {this.secret = false})
      : group = null,
        type = null;

  final DataGroup? group;

  /// The type a restored value must have.
  final Type? type;
  final String? why;

  /// Kept in the encrypted store. A copy in plain preferences, if there is
  /// one, is the newer (see HouseholdStore).
  final bool secret;
}

const _cache = DataKey.stays('fetched again by itself');
const _phone = DataKey.stays('about this phone, wrong on another');
const _askAgain = DataKey.stays('shares health details, so ask again');
const _key = DataKey.stays('a secret key', secret: true);
const _moved = DataKey.stays('in pref_household_profile by now');

const dataKeys = <String, DataKey>{
  // Me
  'user_name': DataKey(DataGroup.me, String),
  'user_phone': DataKey(DataGroup.me, String),
  'user_district': DataKey(DataGroup.me, String),
  // Says which numbering `user_district` uses, so the two travel together.
  'pref_districts_64': DataKey(DataGroup.me, bool),
  'user_photo_path': _phone,
  'user_id': _phone,

  // Family
  'pref_household_profile': DataKey(DataGroup.family, String, secret: true),
  'pref_household_checkins':
      DataKey.stays('when people last said they were safe', secret: true),
  'family_reports':
      DataKey.stays('messages from paired phones', secret: true),

  // Places
  'pref_places': DataKey(DataGroup.places, String),
  'pref_works_outdoors': DataKey(DataGroup.places, bool),

  // An emergency going on right now; it ends within two days
  'sos_session': DataKey.stays('an SOS that is on'),
  'ask_ok': DataKey.stays('answers to "are you OK?"'),
  'pref_guide_place': DataKey.stays('the open first-aid step, for an hour'),

  // Contacts
  'pref_custom_contacts': DataKey(DataGroup.contacts, String),
  'pref_saved_contacts': DataKey.stays('names of phones that were nearby'),

  // Plans
  'pref_readiness_state': DataKey(DataGroup.plans, String),
  'pref_our_plan': DataKey(DataGroup.plans, String, secret: true),

  // The planner's own family, from before it moved into the household
  'family_size': _moved,
  'family_children': _moved,
  'family_elderly': _moved,
  'family_pets': _moved,
  'family_home_type': _moved,
  'family_floor': _moved,
  'family_medical': _moved,
  'family_river': _moved,
  'family_coast': _moved,

  // Settings
  'pref_locale': DataKey(DataGroup.settings, String),
  'pref_theme_mode': DataKey(DataGroup.settings, String),
  'pref_auto_read': DataKey(DataGroup.settings, bool),
  'pref_voice_input': DataKey(DataGroup.settings, bool),
  'pref_sound_enabled': DataKey(DataGroup.settings, bool),
  'pref_speak_danger': DataKey(DataGroup.settings, bool),
  'pref_mesh_autosave_media': DataKey(DataGroup.settings, bool),
  'pref_cloud_household': _askAgain,
  'pref_online_coordinators': DataKey.stays('consent, so ask again'),
  'pref_online_ai': DataKey.stays('consent, so ask again'),
  'pref_online_known': _phone,
  'pref_untold_report':
      DataKey.stays('a report on its way to the coordinators'),
  'pref_plan_reminded': _phone,
  'pref_online_open_danger':
      DataKey.stays('a danger report sent from this phone'),
  'pref_lock_card': _askAgain,
  'pref_has_onboarded': _phone,
  'pref_is_admin_device': _phone,
  'pref_dialect': DataKey.stays('no longer used'),
  'mesh_device_id': _phone,
  'active_model_variant': _phone,
  'kb_version': _phone,

  // Weather, warnings and the widget
  'feed_located': _cache,
  'feed_coast': _cache,
  'feed_bmd': _cache,
  'feed_bmd_at': _cache,
  'last_alert': _cache,
  'warning_record': _cache,
  'warning_check_fails': _cache,
  'widget_level': _cache,
  'widget_title': _cache,
  'widget_until_ms': _cache,
  'widget_checked_ms': _cache,

  // Encrypted store: never in a backup, which may lie around anywhere
  'identity_seed': _key,
  'gemini_api_key': _key,
  'gemini_api_keys': _key,
  'gemini_api_key_index': _key,
  'gemini_api_key_rotation_day': _key,
  'hf_token': _key,
};

/// Files in the app's documents folder. All of them go when the person
/// deletes their data; only the chat with the assistant can be backed up.
const dataFiles = <String, String>{
  'chat_history.json': 'chat with the assistant',
  'mesh_chat': 'folder: chats with nearby phones',
  'mesh_*': 'voice, pictures and videos sent and received nearby',
  'profile_photo.jpg': 'profile photo',
  'pending_sms.json': 'emergency messages still waiting for a signal',
  'admin_broadcasts.json': 'announcements received',
  'campaign_requests.json': 'relief requests filed',
  'crash_log.json': 'last errors, without their message text',
};

/// Whether a file belongs to the AI model or the search index built from the
/// guide. Those hold nothing personal and cost a very large download.
bool isModelFile(String name) =>
    name.startsWith('com.bbflight.background_downloader') ||
    RegExp(r'\.(litertlm|tflite|task|model|bin)$'
            r'|\.(litertlm|tflite|task)[._].*cache$')
        .hasMatch(name);

/// The same for preferences: where the model plugin notes what is installed.
bool isModelKey(String key) =>
    key == 'active_model_variant' ||
    key == 'protected_files' ||
    key == 'external_paths' ||
    RegExp(r'^(model|embedding_model|embedding_tokenizer|installed|active_inference|active_embedding)_')
        .hasMatch(key);
