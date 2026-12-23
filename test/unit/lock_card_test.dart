import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/medical_card/lock_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String? shown;
  var phoneShowsIt = true;

  const salma = HouseholdMember(
      name: 'Salma', relation: '', age: 6, bloodGroup: 'O+',
      medicalNotes: 'Asthma'); //
  const choice = LockCardChoice(
      person: 'Salma', fields: {LockCardField.blood}, callName: 'Rahim');

  setUp(() async {
    SharedPreferences.setMockInitialValues({'pref_locale': 'en'});
    FlutterSecureStorage.setMockInitialValues({});
    shown = null;
    phoneShowsIt = true;
    LockCard.debugShow = (title, body) async {
      shown = title == null || !phoneShowsIt ? null : '$title\n$body';
      return shown != null;
    };
    await HouseholdStore.addMember(salma);
    await HouseholdStore.addMember(const HouseholdMember(
        name: 'Rahim', relation: '', phone: '01712345678'));
  });
  tearDown(() => LockCard.debugShow = null);

  test('is off until turned on', () async {
    await LockCard.start();
    expect(shown, isNull);
  });

  test('shows only what was chosen, returns at launch, and goes when turned off',
      () async {
    expect(await LockCard.set(choice), isTrue);
    expect(shown, allOf(contains('Salma'), contains('O+'),
        contains('01712345678'), isNot(contains('Asthma'))));

    shown = null; // the phone restarted
    await LockCard.start();
    expect(shown, contains('O+'));

    await LockCard.set(null);
    expect(shown, isNull);
    await LockCard.start();
    expect(shown, isNull);
  });

  test('follows the household, and goes with the person', () async {
    await LockCard.start();
    await LockCard.set(choice);
    await HouseholdStore.updateMemberAt(0, salma.copyWith(bloodGroup: 'AB-'));
    await pumpEventQueue();
    expect(shown, contains('AB-'));
    await HouseholdStore.removeMemberAt(0);
    await pumpEventQueue();
    expect(shown, isNull);
  });

  test('does not say it is on when the phone refuses it', () async {
    phoneShowsIt = false;
    expect(await LockCard.set(choice), isFalse);
    expect(await LockCard.choice(), isNull);
  });

  test('saves no health details of its own', () async {
    await LockCard.set(choice);
    final raw = (await SharedPreferences.getInstance())
        .getString(LockCard.prefKey)!;
    expect(raw, isNot(contains('O+')));
  });
}
