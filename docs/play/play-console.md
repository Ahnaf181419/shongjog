# Google Play: answers for Play Console

Taken from what the code does, on 24 December 2026. Policy pages were read the same day. Check both again before sending anything in: a wrong Data safety form is itself a violation.

`[TO FILL]` marks what only the owner knows. "Unsure" marks what could not be confirmed.

## Do these first

1. Fill the blanks in `assets/data/privacy-policy.md`, copy it to `docs/privacy/privacy-policy.md`, and have a lawyer read it.
2. Publish the policy at a public web address. Google wants a normal page, not a PDF, open in every country ([User data policy](https://support.google.com/googleplay/android-developer/answer/9888076)).
3. Publish a web page where people can ask for deletion without the app. Google asks for this from apps that create accounts ([account deletion](https://support.google.com/googleplay/android-developer/answer/13327111)). The app makes a hidden, nameless account at the first start. Google's page does not say whether that counts. Assume it does.
4. Put the delete rules in `firestore.rules` on the live project. Until then the app can delete almost nothing online, and tells people so.
5. Settle the Gemini problem below. It can block the release.
6. Create the release key and keep a copy in a safe place. Nobody else can do this for you. `scripts/build_release.sh` refuses the debug key.

## Gemini: two rules that do not fit this app

- The [Gemini API terms](https://aistudio.google.com/docs/terms) say users must be 18 or older, and that it may not be used in an app directed at, or likely to be used by, people under 18. A family disaster app is likely to be used by them.
- The same terms forbid use in clinical practice or to give medical advice. The assistant answers first-aid questions.
- On the free service, people at Google may read what is sent, and the terms say not to send personal data. The paid service is not used for training.

Options: set the target age to 18 and over and use the paid service; or ship without the online AI (empty `config/cloud_ai`, and the phone answers by itself). Ask a lawyer about the medical point. The assistant and the damage photos are off until a person turns them on.

## AI-generated content

Google asks chat apps built on AI to let people report a bad answer [without leaving the app](https://support.google.com/googleplay/android-developer/answer/13985936). The app has this under every AI answer in the assistant. Reports arrive in the admin console, where someone has to read them.

## SEND_SMS

Allowed only as an exception. The [SMS and Call Log policy](https://support.google.com/googleplay/android-developer/answer/10208820) normally wants the app to be the phone's SMS app. Its list of exceptions has "Physical safety / emergency alerts to send SMS", described as "Apps that send SMS alerts in emergency situations", for `SEND_SMS` only. That is this use. It is reviewed case by case, only as long as there is no other way, and can be withdrawn.

Choose this use case in the form, and write:

> Shongjog is a disaster-safety app for Bangladesh. A person in danger holds one button. The app then texts their place and status to family numbers they chose earlier, also when there is no internet. It repeats the message until the network takes it, and later sends an update. Opening the SMS app instead needs several more steps per message, which an injured or trapped person may not manage, and it cannot retry. The app sends only to numbers the person entered. It does not read, receive or store other SMS, and does not send advertising or invitations.

Points that need care:
- The core use must be clear in the listing. The draft listing opens with it.
- "I'm Safe" also sends an SMS. Describe it as part of the same emergency alert.
- A video is required ([how to declare](https://support.google.com/googleplay/android-developer/answer/9214102)): save a family number, hold SOS, let the countdown end, show the SMS arriving on a second phone. Then switch to flight mode and show it waiting. Use invented names and your own numbers.
- Review can take several weeks, and the release waits for it.

If it is refused:
1. Read the reason, correct the form or video, and send it again.
2. Meanwhile, release without the permission: remove the `SEND_SMS` line from the manifest and build again. The app already opens the phone's own SMS app with the text filled in when it has no permission (`lib/core/pending_sms_service.dart`). The person then presses Send there. Automatic retries and later updates stop working, so the SOS texts in the app must say so. Test this build on a real phone first; it has not been tried.
3. Keep the full version as a direct download, clearly marked.

## Other permissions

Checked against the merged manifest of the release build.

- **Location, precise and approximate**: asked when needed, only while the app is open. There is no `ACCESS_BACKGROUND_LOCATION`, so the background location form does not apply. Use: place in SOS and status messages, nearest shelter, routes, weather. Weather gets it rounded to about 1 km.
- **Full-screen notification** (`USE_FULL_SCREEN_INTENT`): needs a [declaration](https://support.google.com/googleplay/android-developer/answer/13392821). Only alarm and calling apps get it switched on by default. The app uses it for danger warnings and for calls between nearby phones. Do not claim to be an alarm or calling app. Without it, Android shows a normal high-priority notification; the person can allow it in the phone's settings.
- **Ignore battery saving** (`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`): Android's [list of accepted uses](https://developer.android.com/training/monitoring-device-state/doze-standby#exemption-cases) has "Safety app: apps that keep their users and their families safe". The app asks only on the warning settings page.
- **Exact alarms**: not used, not declared. Nothing to fill in.
- **Background work**: WorkManager looks for warnings about every 15 minutes when there is internet. Android may delay it. It reads public warning feeds and sends nothing about the person.
- **Foreground service**: see "Added by libraries" below.
- **Notifications**: warnings, announcements, messages and calls from nearby phones. No declaration needed.
- **Bluetooth, nearby Wi-Fi devices, Wi-Fi state**: pass SOS, status and chat between phones without internet. `BLUETOOTH_SCAN` and `NEARBY_WIFI_DEVICES` do not carry `neverForLocation`, which is right only if the app needs location from them. Unsure: ask a developer to check with the Nearby Connections library.
- **Microphone**: speech to text by the phone's own service, and voice messages to nearby phones.
- **Camera**: damage photos, profile photo, pictures to nearby phones. Pictures from the gallery come through Android's photo picker, so no photo permission is needed.

### Added by libraries

Not in our manifest, but in the built app:
- `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_SHORT_SERVICE`, and services marked `location` (geolocator), `dataSync` and `shortService` (model download). The app starts none of its own, and lacks the location and dataSync service permissions, so those two cannot run on Android 14 and later. If Play Console asks about the short service, the use is the download of the AI model that the person started. Unsure whether it asks.
- `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED`, `ACCESS_NETWORK_STATE`: for the background warning check. No declaration needed.
- `READ_GSERVICES`: from a Google library. No declaration known.
- There is no advertising ID permission. Answer **no** in the advertising ID form.

## Data safety form

Google counts data as "collected" when it leaves the phone, also through a library ([definitions](https://support.google.com/googleplay/android-developer/answer/10787469)). SMS and messages between nearby phones are sent by the person to people they chose.

General questions:
- Collects or shares user data: **yes**
- Encrypted in transit: **yes** (all addresses in the code are https; Firebase encrypts too). Messages between nearby phones use Google Nearby Connections or Wi-Fi Direct. Unsure whether Google counts these.
- People can ask for deletion: **yes**, once the web page above exists

| Data type | Collected | Shared | Optional | Purpose | Where in the app |
|---|---|---|---|---|---|
| Name | yes | no | yes | App functionality | status messages, list of users |
| Phone number | yes | no | yes | App functionality | status messages |
| User IDs | yes | no | no | App functionality | nameless Firebase account |
| Precise location | yes | yes, see below | yes | App functionality | status, damage report, relief request, route |
| Approximate location | yes | yes, see below | yes | App functionality | weather and air quality |
| Health info | yes | no, if Google acts for you | yes | App functionality | family facts for the online AI; number of injured in a damage report |
| Other in-app messages | yes | no, if Google acts for you | yes | App functionality | questions to the online AI |
| Photos | yes | no, if Google acts for you | yes | App functionality | damage photo for the online AI, photo with a damage report |
| Other user-generated content | yes | no | yes | App functionality | text of reports and requests, reported AI answers |
| In-app search history | yes | yes, see below | yes | App functionality | place names typed in the map |
| Crash logs, diagnostics | no | no | | | kept on the phone |
| SMS, contacts, calendar, files, finance, browsing, ads ID | no | no | | | numbers of family members go only into the SMS network |

"Shared": weather, map, search and route services get a place or a search word directly. They are not under contract with this project, so the safe answer is **shared**. Google allows "not shared" for things the person starts and expects, which fits searches and routes, but hardly the weather.

"If Google acts for you": Firebase and paid Gemini process data for the project. On the free Gemini service Google may also use the data itself. Then answer **shared** for messages, photos and health info.

The voice goes to the phone's own speech service. The app does not get or send the recording. Unsure whether Google wants it named; the policy text does so.

Not "ephemeral": reports and names are stored.

## Health apps declaration

[Every developer fills this in](https://support.google.com/googleplay/android-developer/answer/14738291). Choose "Emergency and First Aid" and "Medical Reference and Education". Not a medical device.

The [health policy](https://support.google.com/googleplay/android-developer/answer/16679511) wants the sentence "not a medical device and does not diagnose, treat, cure, or prevent any medical condition" in the description, and a reminder to ask a healthcare professional. Both are in the draft listing. Google's page does not mention an organisation account. Unsure: Play Console may still ask for one.

## Government information

The app shows warnings of the Bangladesh Meteorological Department and the numbers 999 and 333, but is not from the government. Google wants [easy-to-see sources in the description, and a clear statement that the app does not represent a government](https://support.google.com/googleplay/android-developer/answer/9514050). Both are in the draft. In the "Government apps" form answer **no**.

## Content rating (IARC form)

- Category: utility / reference
- Violence, sex, drugs, gambling, bad language: none made by the app. The guide describes injuries and first aid in words. Say so if asked about medical content.
- People can talk to each other: **yes** (chat, voice and pictures between nearby phones, without moderation)
- Shows people's content to others: **yes** (approved relief requests on the map)
- Shares place with others: **yes**
- Buys, ads: none
- Online AI writes answers: **yes**, if asked

Google's rules for people's content want a way to report and block. The nearby chat has neither. Unsure how strictly this is applied to chat between phones in the same room; check before release.

## Target age

18 and over, because of the Gemini terms, unless the online AI is taken out. Do not choose any group under 13: that brings in the Families rules.

## Other rules checked

- Target Android version: 36 is [needed since 31 August 2026](https://support.google.com/googleplay/android-developer/answer/11926878). The app has 36.
- Size on 24 December 2026: APK 32.9 MB, bundle file 69.0 MB. Google allows at most [500 MB for the base part](https://support.google.com/googleplay/android-developer/answer/9859372) of the bundle, counted as the compressed download. Above 200 MB people on mobile data get a notice. The AI model is fetched later inside the app.
- Personal developer accounts opened after 13 November 2023 need [12 testers for 14 days in a row](https://support.google.com/googleplay/android-developer/answer/14151465) before the public release.
- The app's id is `dev.hackathon.shongjog`. It can never be changed after the first upload. Decide now.
- `versionCode` is 1. It must go up with every upload.
- Open-Meteo's free service is for [non-commercial use](https://open-meteo.com/en/terms). OpenStreetMap's search has a limit of [one request a second for the whole app](https://operations.osmfoundation.org/policies/nominatim/), and asks not to send personal data. Many users will need a paid or own service.

## Bangladesh law

Not settled here. News reports speak of a Personal Data Protection Ordinance from November 2025, changed in 2026, with rules on consent, on sending data abroad and on local copies. They contradict each other on dates and on local copies. A lawyer has to say what is in force and what it asks for. Official texts: <http://bdlaws.minlaw.gov.bd>.
