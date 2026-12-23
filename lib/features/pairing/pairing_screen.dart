import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import '../my_data/tile_card.dart';
import 'identity.dart';
import 'pair_link.dart';

Future<void> openPairing(BuildContext context) => Navigator.push(
    context, AppPageRoute<void>(builder: (_) => const PairingScreen()));

/// Open a link from outside the app. It only asks; nothing is saved before
/// the person says so.
Future<void> openPairLink(BuildContext context, String link) => Navigator.push(
    context, AppPageRoute<void>(builder: (_) => PairRequestScreen(link)));

/// The six digits, in the reader's own, in two groups to read aloud.
String _spoken(String number, AppLocalizations l10n) => digitsForLocale(
    '${number.substring(0, 3)} ${number.substring(3)}', l10n.localeName);

/// My code, for the other phone's camera, and a place to paste theirs.
class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key});

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  bool _loading = true;
  bool _hasKey = false;
  PairLink? _mine;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await Identity.publicKey();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _hasKey = key != null;
      _mine = key == null
          ? null
          : PairLink.own(
              name: prefs.getString('user_name') ?? '',
              phone: prefs.getString('user_phone') ?? '',
              key: key);
    });
  }

  void _say(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _sms(PairLink link) async {
    final l10n = AppLocalizations.of(context);
    var opened = false;
    try {
      // Not queryParameters: that writes spaces as '+', which the SMS app
      // shows literally.
      opened = await launchUrl(Uri(
          scheme: 'sms',
          query: 'body=${Uri.encodeComponent(l10n.pairSmsBody('$link'))}'));
    } catch (_) {
      // Said below.
    }
    if (!opened && mounted) _say(l10n.failedToFetchTryAgain);
  }

  Future<void> _paste() async {
    final text = await showDialog<String>(
        context: context, builder: (_) => const _PasteDialog());
    if (text == null || !mounted) return;
    await openPairLink(context, text);
  }

  Widget _profileButton(AppLocalizations l10n) => FilledButton.icon(
        onPressed: () async {
          await pushNamedSafe(context, AppRoutes.profile);
          await _load();
        },
        icon: const Icon(Icons.person_rounded),
        label: Text(l10n.profileTitle),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final mine = _mine;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pairTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : AppList(children: [
              Text(l10n.pairWhy, style: text.bodyMedium),
              SectionLabel(l10n.pairMine),
              if (mine != null) ...[
                if (mine.phone.isEmpty) ...[
                  Text(l10n.pairMyPhoneMissing, style: text.bodyMedium),
                  _profileButton(l10n),
                ],
                Text(l10n.pairHow, style: text.bodyMedium),
                AppCard(
                  // Cameras need dark on white, also in the dark theme.
                  color: ShongjogTheme.white,
                  child: Center(
                    child: QrImageView(
                      data: '$mine',
                      size: 260,
                      semanticsLabel: l10n.pairMine,
                    ),
                  ),
                ),
                _Number(l10n.pairMyNumber, mine.number),
                Text(l10n.pairCameraFails, style: text.bodySmall),
                OutlinedButton.icon(
                  onPressed: () => _sms(mine),
                  icon: const Icon(Icons.sms_rounded),
                  label: Text(l10n.pairSendSms),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: '$mine'));
                    if (mounted) _say(l10n.pairCopied);
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(l10n.pairCopy),
                ),
              ] else if (_hasKey) ...[
                Text(l10n.pairNeedsName, style: text.bodyMedium),
                _profileButton(l10n),
              ] else
                Text(l10n.pairNoKey, style: text.bodyMedium),
              SectionLabel(l10n.pairTheirs),
              Text(l10n.pairTheirsHow, style: text.bodyMedium),
              OutlinedButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste_rounded),
                label: Text(l10n.pairPaste),
              ),
            ]),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.label, this.number);

  final String label;
  final String number;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: ShongjogTheme.space1,
          children: [
            Text(label, style: text.bodyMedium),
            Text(
              _spoken(number, l10n),
              style: text.headlineMedium,
              // Digit by digit, not "four hundred thousand".
              semanticsLabel:
                  digitsForLocale(number.split('').join(' '), l10n.localeName),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.pairPaste),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLines: 4,
        decoration: InputDecoration(labelText: l10n.pairPasteField),
      ),
      actions: [
        TextButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(context, _text.text),
          child: Text(l10n.pairNext),
        ),
      ],
    );
  }
}

/// "This person wants to be added": who, their number, the six digits to
/// compare, and whom in the family it is.
class PairRequestScreen extends StatefulWidget {
  const PairRequestScreen(this.link, {super.key});

  /// Unchecked text from anywhere.
  final String link;

  @override
  State<PairRequestScreen> createState() => _PairRequestScreenState();
}

/// Stands for "somebody new" in the list of family members.
const _newPerson = -1;

class _PairRequestScreenState extends State<PairRequestScreen> {
  late final PairLink? _link = PairLink.parse(widget.link);
  bool _loading = true;
  bool _busy = false;
  bool _own = false;
  List<HouseholdMember> _members = const [];
  int _chosen = _newPerson;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final link = _link;
    if (link == null) {
      _loading = false;
      return;
    }
    final own = await Identity.publicKey() == link.key;
    final members = (await HouseholdStore.load()).members;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _own = own;
      _members = members;
      _chosen = members.indexWhere((m) =>
          link.phone.isNotEmpty && phoneTail(m.phone) == phoneTail(link.phone));
      if (_chosen < 0) {
        _chosen = members.indexWhere((m) => m.name.trim() == link.name);
      }
    });
  }

  HouseholdMember? get _known =>
      _members.where((m) => m.publicKey == _link!.key).firstOrNull;

  /// The person whose working connection this would replace.
  HouseholdMember? get _replaced {
    if (_chosen == _newPerson) return null;
    final m = _members[_chosen];
    return m.publicKey == null ? null : m;
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final done = await savePairing(
        _link!, _chosen == _newPerson ? null : _members[_chosen],
        relation: l10n.pairRelation);
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(
        SnackBar(content: Text(done ? l10n.pairDone : l10n.pairFailed)));
    if (done) {
      Navigator.pushReplacement(
          context, AppPageRoute<void>(builder: (_) => const PairingScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final link = _link;
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (link == null) {
      body = AppList(children: [
        Text(l10n.pairBadLink, style: text.titleMedium),
        Text(l10n.pairBadLinkDesc, style: text.bodyMedium),
      ]);
    } else if (_own) {
      body = AppList(
          children: [Text(l10n.pairOwnLink, style: text.titleMedium)]);
    } else if (_known case final known?) {
      body = AppList(children: [
        Text(l10n.pairAlready(known.name), style: text.titleMedium),
      ]);
    } else {
      final replaced = _replaced;
      body = AppList(children: [
        MergeSemantics(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.pairAsks, style: text.bodyMedium),
                Text(link.name, style: text.titleLarge),
                Text(
                    link.phone.isEmpty
                        ? l10n.pairNoPhone
                        : digitsForLocale(link.phone, l10n.localeName),
                    style: text.titleMedium),
              ],
            ),
          ),
        ),
        _Number(l10n.pairTheirNumber, link.number),
        Text(l10n.pairCompare, style: text.bodyMedium),
        SectionLabel(l10n.pairWho),
        TileCard(children: [
          RadioGroup<int>(
            groupValue: _chosen,
            onChanged: (v) => setState(() => _chosen = v ?? _newPerson),
            child: Column(children: [
              for (final (i, m) in _members.indexed)
                RadioListTile<int>(
                  value: i,
                  title: Text(m.name),
                  subtitle: m.relation.isEmpty ? null : Text(m.relation),
                ),
              RadioListTile<int>(
                value: _newPerson,
                title: Text(l10n.pairNewPerson),
              ),
            ]),
          ),
        ]),
        if (replaced != null)
          Container(
            decoration: ShongjogTheme.toneChip(context, SemanticTone.danger),
            padding: const EdgeInsets.all(ShongjogTheme.space4),
            child: Semantics(
              liveRegion: true,
              child: Text(
                l10n.pairReplaceWarning(replaced.name),
                style: text.bodyMedium?.copyWith(
                    color: ShongjogTheme.toneInk(context, SemanticTone.danger)),
              ),
            ),
          ),
        FilledButton.icon(
          onPressed: _busy ? null : _save,
          icon: const Icon(Icons.verified_user_rounded),
          label: Text(replaced == null ? l10n.pairAdd : l10n.pairReplace),
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l10n.pairDont),
        ),
      ]);
    }
    return Scaffold(appBar: AppBar(title: Text(l10n.pairTitle)), body: body);
  }
}

/// Save the key of [link] on [member], or on a new person for null. True once
/// it is there: the store hides its own failures.
Future<bool> savePairing(PairLink link, HouseholdMember? member,
    {required String relation}) async {
  if (member == null) {
    await HouseholdStore.addMember(HouseholdMember(
      name: link.name,
      relation: relation,
      phone: link.phone.isEmpty ? null : link.phone,
      publicKey: link.key,
    ));
  } else {
    // Members have no id, and the list may have changed since it was shown.
    final wanted = jsonEncode(member.toJson());
    final now = (await HouseholdStore.load()).members;
    final index = now.indexWhere((m) => jsonEncode(m.toJson()) == wanted);
    if (index < 0) return false;
    final has = now[index].phone?.trim() ?? '';
    await HouseholdStore.updateMemberAt(
      index,
      now[index].copyWith(
        publicKey: link.key,
        phone: has.isEmpty && link.phone.isNotEmpty ? link.phone : null,
      ),
    );
  }
  final after = (await HouseholdStore.load()).members;
  return after.where((m) => m.publicKey == link.key).length == 1;
}
