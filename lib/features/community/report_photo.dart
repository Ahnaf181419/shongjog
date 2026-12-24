import 'dart:typed_data';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/community_report_service.dart';
import '../../l10n/app_localizations.dart';

/// What `firestore.rules` accepts for one photo.
const maxPhotoBytes = 500000;

/// [jpeg] without anything but the picture: no place, time, phone model or
/// thumbnail. Null when it is not a JPEG we can read to the end.
///
/// The photo picker makes the picture smaller, but it copies the EXIF data,
/// the position included, into the new file. Of all that only the orientation
/// stays, or photos would lie on their side.
Uint8List? cleanJpeg(Uint8List jpeg) {
  final data = ByteData.sublistView(jpeg);
  final out = BytesBuilder()..add(const [0xFF, 0xD8]);
  try {
    if (data.getUint16(0) != 0xFFD8) return null;
    var picture = false;
    var i = 2;
    while (true) {
      if (jpeg[i] != 0xFF) return null;
      final marker = jpeg[i + 1];
      if (marker == 0xFF) {
        i++; // padding
        continue;
      }
      if (marker == 0xD9) {
        // Whatever comes after the end is not part of the picture.
        out.add(const [0xFF, 0xD9]);
        return picture ? out.toBytes() : null;
      }
      final end = i + 2 + data.getUint16(i + 2);
      if (end < i + 4 || end > jpeg.length) return null;
      final segment = Uint8List.sublistView(jpeg, i, end);
      if (marker == 0xE1) {
        final turn = _orientation(segment);
        if (turn > 1) {
          out.add([
            0xFF, 0xE1, 0, 34, ...'Exif'.codeUnits, 0, 0, //
            ...'MM'.codeUnits, 0, 42, 0, 0, 0, 8, 0, 1, //
            0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, turn, 0, 0, 0, 0, 0, 0,
          ]);
        }
      } else if (marker != 0xFE && (marker < 0xE0 || marker > 0xEF)) {
        // Not a comment, not data of some app: the picture itself.
        out.add(segment);
      }
      i = end;
      if (marker != 0xDA) continue;
      // The coded picture runs to the next real marker.
      picture = true;
      while (jpeg[i] != 0xFF ||
          jpeg[i + 1] == 0 ||
          (jpeg[i + 1] >= 0xD0 && jpeg[i + 1] <= 0xD7)) {
        i++;
      }
      out.add(Uint8List.sublistView(jpeg, end, i));
    }
  } on RangeError {
    return null; // cut off
  }
}

/// The EXIF orientation, 1 (upright) to 8, or 1 when there is none.
int _orientation(Uint8List segment) {
  try {
    if (String.fromCharCodes(segment, 4, 8) != 'Exif') return 1;
    final tiff = ByteData.sublistView(segment, 10);
    final order = tiff.getUint8(0) == 0x49 ? Endian.little : Endian.big;
    final ifd = tiff.getUint32(4, order);
    for (var n = 0; n < tiff.getUint16(ifd, order); n++) {
      final at = ifd + 2 + n * 12;
      if (tiff.getUint16(at, order) != 0x0112) continue;
      final turn = tiff.getUint16(at + 8, order);
      return turn >= 1 && turn <= 8 ? turn : 1;
    }
  } on RangeError {
    // Broken EXIF: show it as it is.
  }
  return 1;
}

/// The one photo of a report being written: add, look, remove.
class ReportPhotoField extends StatefulWidget {
  const ReportPhotoField(
      {super.key, required this.photo, required this.onChanged});

  final Uint8List? photo;
  final ValueChanged<Uint8List?> onChanged;

  @override
  State<ReportPhotoField> createState() => _ReportPhotoFieldState();
}

class _ReportPhotoFieldState extends State<ReportPhotoField> {
  Future<void> _pick() async {
    final l10n = AppLocalizations.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: Text(l10n.profileCamera),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(l10n.profileGallery),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    Uint8List? photo;
    try {
      final file = await ImagePicker().pickImage(
          source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 60);
      if (file == null) return;
      photo = cleanJpeg(await file.readAsBytes());
    } catch (e) {
      debugPrint('[ReportPhoto] not read: ${e.runtimeType}');
    }
    if (!mounted) return;
    if (photo == null || photo.length > maxPhotoBytes) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.consolePhotoBad)));
      return;
    }
    widget.onChanged(photo);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photo = widget.photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShongjogTheme.space2,
      children: [
        if (photo == null)
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.add_a_photo_rounded),
            label: Text(l10n.consolePhotoAdd),
          )
        else ...[
          _Picture(photo),
          TextButton.icon(
            onPressed: () => widget.onChanged(null),
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(l10n.profileRemovePhoto),
          ),
        ],
        Text(l10n.consolePhotoNote,
            style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// The photo of a report that was sent. Takes no room when there is none.
class ReportPhotoView extends StatefulWidget {
  const ReportPhotoView(this.reportId, {super.key, required this.service});

  final String reportId;
  final CommunityReportService service;

  @override
  State<ReportPhotoView> createState() => _ReportPhotoViewState();
}

class _ReportPhotoViewState extends State<ReportPhotoView> {
  // `Future.sync`: without a Firebase app the call itself throws.
  late final _photo = Future.sync(() => widget.service.photo(widget.reportId));

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _photo,
        builder: (context, snapshot) {
          final photo = snapshot.data;
          if (photo == null && !snapshot.hasError) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: ShongjogTheme.space2),
            child: photo != null
                ? _Picture(photo)
                : Text(AppLocalizations.of(context).consolePhotoError,
                    style: Theme.of(context).textTheme.bodySmall),
          );
        },
      );
}

class _Picture extends StatelessWidget {
  const _Picture(this.photo);

  final Uint8List photo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(ShongjogTheme.radius),
      child: Image.memory(
        photo,
        height: 220,
        fit: BoxFit.contain,
        semanticLabel: l10n.consolePhotoLabel,
        // Somebody else sent these bytes.
        errorBuilder: (_, _, _) => Text(l10n.consolePhotoError,
            style: Theme.of(context).textTheme.bodySmall),
      ),
    );
  }
}
