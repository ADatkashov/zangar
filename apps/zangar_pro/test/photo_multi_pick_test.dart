import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/jobs/photo_io.dart';
import 'package:zangar_pro/ui/photo_preview_screen.dart';
import 'package:zangar_pro/ui/photos_section.dart';

import 'photos_test.dart' show FakeUploader, FakePicker, jpeg, png;
import 'support/fake_jobs.dart' show FakeApi;

class _ManyPicker extends FakePicker implements MultiPhotoPicker {
  _ManyPicker(this.many) : super(null);
  final List<PickedPhoto> many;
  int? limit;
  @override
  Future<List<PickedPhoto>> pickMany(int limit) async {
    this.limit = limit;
    return many;
  }
}

Future<void> pickFromGallery(WidgetTester t, FakeApi api, PhotoPicker picker, FakeUploader up) async {
  await t.binding.setSurfaceSize(const Size(400, 1000));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      body: ListView(children: [
        PhotosSection(jobId: 'j', status: JobStatus.inProgress, api: api, picker: picker, uploader: up, fixedKind: PhotoKind.after),
      ]),
    ),
  ));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('photo-add-tile')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('photo-gallery')));
  await t.pumpAndSettle();
}

String position(WidgetTester t) => t.widget<Text>(find.byKey(const Key('photo-position'))).data!;

void main() {
  final good = [PickedPhoto(jpeg, 'image/jpeg'), PickedPhoto(png, 'image/png'), PickedPhoto(jpeg, 'image/jpeg')];

  testWidgets('several photos page with arrows and thumbnails, one is dropped, the rest upload in order', (t) async {
    final api = FakeApi([]);
    final picker = _ManyPicker(good);
    final up = FakeUploader();
    await pickFromGallery(t, api, picker, up);
    expect(picker.limit, maxPhotosPerJob);
    expect(position(t), 'Photo 1 of 3');
    expect(find.byKey(const Key('photo-previous')), findsNothing);
    await t.tap(find.byKey(const Key('photo-next')));
    await t.pumpAndSettle();
    expect(position(t), 'Photo 2 of 3');
    await t.tap(find.byKey(const Key('photo-strip-2')));
    await t.pumpAndSettle();
    expect(position(t), 'Photo 3 of 3');
    expect(find.byKey(const Key('photo-next')), findsNothing);
    await t.tap(find.byKey(const Key('photo-strip-1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-discard')));
    await t.pumpAndSettle();
    expect(position(t), 'Photo 2 of 2');
    expect(up.sent, isEmpty);
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pumpAndSettle();
    expect([for (final sent in up.sent) sent.split('|')[1]], ['image/jpeg', 'image/jpeg']);
  });

  testWidgets('the preview fits 320 dp with 200 % text', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)), child: child!),
      home: PhotoPreviewScreen(photos: good, kind: PhotoKind.after),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('files the server would reject are left out and counted', (t) async {
    final picker = _ManyPicker([good.first, PickedPhoto(png, 'application/octet-stream')]);
    await pickFromGallery(t, FakeApi([]), picker, FakeUploader());
    expect(find.byKey(const Key('photo-preview')), findsOneWidget);
    expect(find.byKey(const Key('photo-position')), findsNothing);
    expect(find.textContaining('Photos skipped: 1'), findsOneWidget);
  });

  testWidgets('only as many as the job has room for are kept', (t) async {
    final api = FakeApi([]);
    for (var i = 0; i < maxPhotosPerJob - 2; i++) {
      api.photos_.add(JobPhoto(id: 'p$i', kind: PhotoKind.before, status: PhotoStatus.uploaded, sizeBytes: 1));
    }
    final picker = _ManyPicker(good);
    await pickFromGallery(t, api, picker, FakeUploader());
    expect(picker.limit, 2);
    expect(position(t), 'Photo 1 of 2');
  });

  testWidgets('a failing batch keeps every row, each with its own retry', (t) async {
    final api = FakeApi([]);
    final up = _AlwaysOffline();
    await pickFromGallery(t, api, _ManyPicker(good), up);
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pumpAndSettle();
    expect(up.tries, 3);
    expect(find.byType(Dialog), findsNothing);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('upload-retry-$i')), findsOneWidget);
    }
  });
}

class _AlwaysOffline extends FakeUploader {
  int tries = 0;
  @override
  Future<void> put(String url, bytes, String contentType, void Function(double) onProgress) async {
    tries++;
    throw const PhotoUploadException(0);
  }
}
