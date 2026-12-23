import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/profile/districts_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, List<String>> block(String locale) {
    final raw = jsonDecode(File('assets/data/districts.json').readAsStringSync())
        as Map<String, dynamic>;
    return (raw[locale] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as List).cast<String>()));
  }

  // Independent source of truth: bn name -> en name, by division.
  const expected = <String, Map<String, String>>{
    'Dhaka': {
      'ঢাকা': 'Dhaka', 'গাজীপুর': 'Gazipur', 'নারায়ণগঞ্জ': 'Narayanganj',
      'মানিকগঞ্জ': 'Manikganj', 'মুন্সিগঞ্জ': 'Munshiganj',
      'রাজবাড়ী': 'Rajbari', 'ফরিদপুর': 'Faridpur', 'গোপালগঞ্জ': 'Gopalganj',
      'মাদারীপুর': 'Madaripur', 'শরীয়তপুর': 'Shariatpur',
      'কিশোরগঞ্জ': 'Kishoreganj', 'নরসিংদী': 'Narsingdi',
      'টাঙ্গাইল': 'Tangail',
    },
    'Chattogram': {
      'চট্টগ্রাম': 'Chattogram', 'কক্সবাজার': "Cox's Bazar",
      'রাঙ্গামাটি': 'Rangamati', 'বান্দরবান': 'Bandarban',
      'খাগড়াছড়ি': 'Khagrachhari', 'ফেনী': 'Feni', 'নোয়াখালী': 'Noakhali',
      'লক্ষ্মীপুর': 'Lakshmipur', 'কুমিল্লা': 'Cumilla',
      'চাঁদপুর': 'Chandpur', 'ব্রাহ্মণবাড়িয়া': 'Brahmanbaria',
    },
    'Rajshahi': {
      'রাজশাহী': 'Rajshahi', 'বগুড়া': 'Bogura', 'পাবনা': 'Pabna',
      'নাটোর': 'Natore', 'সিরাজগঞ্জ': 'Sirajganj',
      'চাঁপাইনবাবগঞ্জ': 'Chapainawabganj', 'নওগাঁ': 'Naogaon',
      'জয়পুরহাট': 'Joypurhat',
    },
    'Khulna': {
      'খুলনা': 'Khulna', 'বাগেরহাট': 'Bagerhat', 'সাতক্ষীরা': 'Satkhira',
      'যশোর': 'Jashore', 'ঝিনাইদহ': 'Jhenaidah', 'মাগুরা': 'Magura',
      'নড়াইল': 'Narail', 'কুষ্টিয়া': 'Kushtia', 'মেহেরপুর': 'Meherpur',
      'চুয়াডাঙ্গা': 'Chuadanga',
    },
    'Barishal': {
      'বরিশাল': 'Barishal', 'পটুয়াখালী': 'Patuakhali',
      'পিরোজপুর': 'Pirojpur', 'ভোলা': 'Bhola', 'বরগুনা': 'Barguna',
      'ঝালকাঠি': 'Jhalokathi',
    },
    'Sylhet': {
      'সিলেট': 'Sylhet', 'মৌলভীবাজার': 'Moulvibazar',
      'হবিগঞ্জ': 'Habiganj', 'সুনামগঞ্জ': 'Sunamganj',
    },
    'Rangpur': {
      'রংপুর': 'Rangpur', 'দিনাজপুর': 'Dinajpur', 'কুড়িগ্রাম': 'Kurigram',
      'লালমনিরহাট': 'Lalmonirhat', 'নীলফামারী': 'Nilphamari',
      'পঞ্চগড়': 'Panchagarh', 'ঠাকুরগাঁও': 'Thakurgaon',
      'গাইবান্ধা': 'Gaibandha',
    },
    'Mymensingh': {
      'ময়মনসিংহ': 'Mymensingh', 'জামালপুর': 'Jamalpur',
      'শেরপুর': 'Sherpur', 'নেত্রকোণা': 'Netrokona',
    },
  };

  test('64 unique districts under 8 divisions, in both locales', () {
    for (final locale in ['bn', 'en']) {
      final b = block(locale);
      expect(b, hasLength(8));
      final all = b.values.expand((v) => v).toList();
      expect(all, hasLength(64));
      expect(all.toSet(), hasLength(64), reason: 'duplicate in $locale');
    }
  });

  test('each division holds the right districts, bn and en aligned', () {
    final bn = block('bn');
    final en = block('en');
    expect(en.keys, orderedEquals(expected.keys));
    final bnDivs = bn.values.toList();
    final enDivs = en.values.toList();
    for (var i = 0; i < 8; i++) {
      final want = expected[en.keys.elementAt(i)]!;
      expect(Map.fromIterables(bnDivs[i], enDivs[i]), want);
    }
  });

  group('districts saved before the list was corrected', () {
    Future<String?> savedAfterLoad(String saved, {int loads = 1}) async {
      SharedPreferences.setMockInitialValues({'user_district': saved});
      for (var i = 0; i < loads; i++) {
        await loadDistricts('bn');
      }
      final id = (await SharedPreferences.getInstance())
          .getString('user_district')!;
      return districtFromCanonicalId(block('bn'), id)?.district;
    }

    // The old positions, copied from the list that shipped.
    const old = {
      '__district_0_11': 'নেত্রকোণা',
      '__district_0_12': 'গাজীপুর', // was Tongi, a town in Gazipur
      '__district_0_13': 'কুমিল্লা',
      '__district_0_14': 'চাঁদপুর',
      '__district_0_15': 'লক্ষ্মীপুর',
      '__district_7_4': 'টাঙ্গাইল',
      'টঙ্গী': 'গাজীপুর',
      'Tongi': 'গাজীপুর',
      '__district_1_7': 'লক্ষ্মীপুর', // unchanged positions stay put
      '__district_3_8': 'মেহেরপুর',
    };
    for (final e in old.entries) {
      test('${e.key} still means ${e.value}', () async {
        expect(await savedAfterLoad(e.key), e.value);
        expect(await savedAfterLoad(e.key, loads: 3), e.value,
            reason: 'must migrate only once');
      });
    }

    test('an id saved after the correction is left alone', () async {
      SharedPreferences.setMockInitialValues({});
      await loadDistricts('bn');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_district', '__district_0_12');
      await Future.wait([loadDistricts('bn'), loadDistricts('en')]);
      expect(prefs.getString('user_district'), '__district_0_12');
    });
  });
}
