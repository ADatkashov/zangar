import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/jobs/photo_io.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/photo_kind_screen.dart';
import 'package:zangar_pro/ui/photo_thumb.dart';
import 'package:zangar_pro/ui/photos_section.dart';

import 'support/fake_jobs.dart' show FakeApi, job;

final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 16, 0x4A, 0x46, 0x49, 0x46, 0, 1]);
// 1x1 PNG so Image.memory can really decode in the widget test
final png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0x0D, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 0x1F, 0x15, 0xC4, 0x89,
  0, 0, 0, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xFF, 0xFF, 0x3F, 0, 5, 0xFE, 2, 0xFE, 0xA7, 0x35, 0x81, 0x84, 0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class FakePicker implements PhotoPicker {
  FakePicker(this.result);
  PickedPhoto? result;
  Object? error;
  PhotoSource? last;
  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    last = source;
    if (error != null) throw error!;
    return result;
  }
}

class GatedUploader implements PhotoUploader {
  GatedUploader(this.gate);
  final Completer<void> gate;
  @override
  Future<void> put(
    String url,
    Uint8List bytes,
    String contentType,
    void Function(double) onProgress,
  ) async {
    onProgress(0.5);
    await gate.future;
    onProgress(1);
  }
}

class FakeUploader implements PhotoUploader {
  final sent = <String>[];
  Object? error;
  @override
  Future<void> put(String url, Uint8List bytes, String contentType, void Function(double) onProgress) async {
    sent.add('$url|$contentType|${bytes.length}');
    onProgress(0.5);
    if (error != null) {
      final e = error!;
      error = null; // fail once, succeed on retry
      throw e;
    }
    onProgress(1);
  }
}

Future<void> open(WidgetTester t, FakeApi api, FakePicker picker, FakeUploader up, {JobStatus status = JobStatus.arrived}) async {
  await t.binding.setSurfaceSize(const Size(390, 2000));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(MaterialApp(home: JobScreen(job: job(status), api: api, picker: picker, uploader: up)));
  await t.pumpAndSettle();
}

/// Taps the first «Take» tile (unless the source sheet is already open) and then the [source] button.
Future<void> pickFrom(WidgetTester t, String source) async {
  if (find.byKey(Key(source)).evaluate().isEmpty) {
    await t.tap(find.byKey(const Key('photo-add-tile')).first);
    await t.pumpAndSettle();
  }
  await t.tap(find.byKey(Key(source)));
}

void main() {
  test('image type comes from the bytes, not from a name', () {
    expect(sniffImageType(jpeg), 'image/jpeg');
    expect(sniffImageType(png), 'image/png');
    expect(sniffImageType(Uint8List.fromList('RIFF\x00\x00\x00\x00WEBPVP8 '.codeUnits)), 'image/webp');
    expect(sniffImageType(Uint8List.fromList('<html>'.codeUnits)), isNull);
    expect(sniffImageType(Uint8List(0)), isNull);
  });

  testWidgets('fixed-kind section lists uploaded photos as a row of equal tiles under its count', (t) async {
    PhotoThumb.provider = (_) => MemoryImage(png);
    addTearDown(() => PhotoThumb.provider = NetworkImage.new);
    final api = FakeApi([]);
    for (var i = 1; i <= 3; i++) {
      api.photos_.add(JobPhoto(id: 'a$i', kind: PhotoKind.after, status: PhotoStatus.uploaded, sizeBytes: 1000));
    }
    api.photos_.add(JobPhoto(id: 'b1', kind: PhotoKind.before, status: PhotoStatus.uploaded, sizeBytes: 1000));
    await t.binding.setSurfaceSize(const Size(400, 1200));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [
          PhotosSection(jobId: 'j', status: JobStatus.inProgress, api: api, picker: FakePicker(null), uploader: FakeUploader(), fixedKind: PhotoKind.after),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photo-a1')), findsOneWidget);
    expect(find.byKey(const Key('photo-a3')), findsOneWidget);
    expect(find.byKey(const Key('photo-b1')), findsNothing);
    expect(t.widget<Text>(find.byKey(const Key('photos-counter'))).data, endsWith('· 3'));
    final a1 = t.getTopLeft(find.byKey(const Key('photo-a1')));
    final a2 = t.getTopLeft(find.byKey(const Key('photo-a2')));
    final a3 = t.getTopLeft(find.byKey(const Key('photo-a3')));
    expect(a2.dy, a1.dy);
    expect(a3.dy, a1.dy);
    expect(a2.dx, greaterThan(a1.dx));
    expect(a3.dx, greaterThan(a2.dx));
    expect(t.getSize(find.byKey(const Key('photo-a1'))), t.getSize(find.byKey(const Key('photo-a2'))));
  });

  testWidgets('pick, preview, upload with the server-reserved URL, confirm, and show it uploaded', (t) async {
    final api = FakeApi([]);
    final up = FakeUploader();
    final picker = FakePicker(PickedPhoto(png, 'image/png'));
    await open(t, api, picker, up);
    await t.tap(find.byKey(const Key('photo-kind-before')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photo-add-tile')), findsNWidgets(2));
    await pickFrom(t, 'photo-camera');
    await t.pumpAndSettle();
    expect(picker.last, PhotoSource.camera);
    expect(find.byKey(const Key('photo-preview')), findsOneWidget);
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pumpAndSettle();
    expect(api.calls, ['reserve:before:image/png:${png.length}', 'confirm:p1']);
    expect(up.sent.single, startsWith('https://storage.test/put/p1|image/png|'));
    expect(find.byKey(const Key('photo-p1')), findsOneWidget);
    expect(find.byKey(const Key('upload-0')), findsNothing);
  });

  testWidgets('discarding the preview sends nothing to the server', (t) async {
    final api = FakeApi([]);
    final up = FakeUploader();
    await open(t, api, FakePicker(PickedPhoto(png, 'image/png')), up);
    await t.tap(find.byKey(const Key('photo-kind-before')));
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-gallery');
    await t.pumpAndSettle();
    // «Choose another» opens the gallery again; leaving that preview drops the pick.
    await t.tap(find.byKey(const Key('photo-discard')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photo-preview')), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);
    expect(up.sent, isEmpty);
  });

  testWidgets('offline upload keeps the photo on screen and the retry reuses the same reservation', (t) async {
    final api = FakeApi([]);
    final up = FakeUploader()..error = const PhotoUploadException(0);
    await open(t, api, FakePicker(PickedPhoto(png, 'image/png')), up);
    await t.tap(find.byKey(const Key('photo-kind-before')));
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-camera');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-error-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-error-cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-error-0')), findsOneWidget);
    expect(api.calls, ['reserve:before:image/png:${png.length}']); // not confirmed
    await t.tap(find.byKey(const Key('upload-retry-0')));
    await t.pumpAndSettle();
    expect(api.reserves, 1); // the same slot
    expect(api.calls.last, 'confirm:p1');
    expect(find.byKey(const Key('upload-0')), findsNothing);
    expect(find.byKey(const Key('photo-p1')), findsOneWidget);
  });

  testWidgets('storage not configured (503) is explained and nothing is shown as uploaded', (t) async {
    final api = FakeApi([])..reserveError = const JobsApiException(503, 'storage_not_configured');
    final up = FakeUploader();
    await open(t, api, FakePicker(PickedPhoto(png, 'image/png')), up);
    await t.tap(find.byKey(const Key('photo-kind-before')));
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-camera');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-error-dialog-text')), findsOneWidget);
    expect(find.textContaining('Photo storage is not enabled'), findsWidgets);
    expect(up.sent, isEmpty);
    expect(find.byKey(const Key('photo-p1')), findsNothing);
  });

  testWidgets('an expired reservation is replaced on retry', (t) async {
    final api = FakeApi([])..confirmError = const JobsApiException(409, 'photo_expired');
    final up = FakeUploader();
    await open(t, api, FakePicker(PickedPhoto(png, 'image/png')), up);
    await t.tap(find.byKey(const Key('photo-kind-before')));
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-camera');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-error-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-error-cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-error-0')), findsOneWidget);
    api.confirmError = null;
    await t.tap(find.byKey(const Key('upload-retry-0')));
    await t.pumpAndSettle();
    expect(api.reserves, 2);
    expect(up.sent.length, 2);
    expect(find.byKey(const Key('photo-p2')), findsOneWidget);
  });

  testWidgets('unsupported file type is refused before any request', (t) async {
    final api = FakeApi([]);
    await open(t, api, FakePicker(PickedPhoto(Uint8List.fromList('<html>'.codeUnits), 'application/octet-stream')), FakeUploader());
    await t.tap(find.byKey(const Key('photo-kind-before')));
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-gallery');
    await t.pumpAndSettle();
    expect(find.textContaining('JPEG, PNG'), findsOneWidget);
    expect(api.calls, isEmpty);
  });

  testWidgets('no add buttons before arrival and after completion', (t) async {
    await open(t, FakeApi([]), FakePicker(null), FakeUploader(), status: JobStatus.enRoute);
    expect(find.byKey(const Key('photo-camera')), findsNothing);
    await open(t, FakeApi([]), FakePicker(null), FakeUploader(), status: JobStatus.completed);
    expect(find.byKey(const Key('photo-camera')), findsNothing);
  });

  testWidgets('compact layout at 320 dp and 200% text does not overflow', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)), child: w!),
      home: JobScreen(job: job(JobStatus.arrived), api: FakeApi([]), picker: FakePicker(null), uploader: FakeUploader()),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });


  testWidgets(
    'a failed upload opens the error modal; Retry from it re-sends, Cancel keeps the failed row',
    (t) async {
      final api = FakeApi([]);
      final up = FakeUploader()..error = const PhotoUploadException(0);
      await open(t, api, FakePicker(PickedPhoto(png, 'image/png')), up);
      await t.tap(find.byKey(const Key('photo-kind-before')));
      await t.pumpAndSettle();
      await pickFrom(t, 'photo-camera');
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('upload-error-dialog')),
        findsNothing,
      ); // nothing failed yet
      await t.tap(find.byKey(const Key('photo-send')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('upload-error-dialog')), findsOneWidget);
      expect(
        find.byIcon(Icons.wifi),
        findsOneWidget,
      ); // offline hint only for a real offline failure
      await t.tap(find.byKey(const Key('upload-error-retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('upload-error-dialog')), findsNothing);
      expect(api.reserves, 1);
      expect(find.byKey(const Key('photo-p1')), findsOneWidget);
      expect(find.byKey(const Key('upload-0')), findsNothing);
    },
  );

  testWidgets('the modal has no connection hint for a non-network failure', (
    t,
  ) async {
    final api = FakeApi([])
      ..confirmError = const JobsApiException(409, 'photo_expired');
    await open(
      t,
      api,
      FakePicker(PickedPhoto(png, 'image/png')),
      FakeUploader(),
    );
    await t.tap(find.byKey(const Key('photo-kind-before')));
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-camera');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-error-dialog')), findsOneWidget);
    expect(find.byIcon(Icons.wifi), findsNothing);
    await t.tap(find.byKey(const Key('upload-error-close')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-error-0')), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-drop-0')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-queue')), findsNothing);
  });

  testWidgets(
    'queue shows real count, percent and a per-photo cancel while uploading',
    (t) async {
      final gate = Completer<void>();
      final up = GatedUploader(gate);
      final api = FakeApi([]);
      await t.binding.setSurfaceSize(const Size(400, 1400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                PhotosSection(
                  jobId: 'j',
                  status: JobStatus.inProgress,
                  api: api,
                  picker: FakePicker(PickedPhoto(png, 'image/png')),
                  uploader: up,
                  fixedKind: PhotoKind.after,
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await pickFrom(t, 'photo-camera');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('photo-send')));
      await t.pump();
      await t.pump();
      expect(find.byKey(const Key('upload-queue')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('upload-queue-count'))).data,
        matches(r'0 \D+ 1$'),
      );
      expect(
        t.widget<Text>(find.byKey(const Key('upload-queue-percent'))).data,
        '50%',
      );
      // With a photo still on its way, system Back asks before leaving.
      await t.binding.handlePopRoute();
      await t.pump();
      expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('discard-stay')));
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(const Key('upload-cancel-0')));
      await t.pump();
      expect(find.byKey(const Key('upload-queue')), findsNothing);
      gate.complete();
      await t.pumpAndSettle();
      // The bytes were on their way: the dropped photo must still never be confirmed into the order.
      expect(api.calls.where((c) => c.startsWith('confirm:')), isEmpty);
    },
  );

  testWidgets('confirmed leave cancels the photos that are not on the server yet', (t) async {
    final gate = Completer<void>();
    final api = FakeApi([]);
    await t.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          PhotosSection(
            jobId: 'j',
            status: JobStatus.inProgress,
            api: api,
            picker: FakePicker(PickedPhoto(png, 'image/png')),
            uploader: GatedUploader(gate),
            fixedKind: PhotoKind.after,
          ),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-camera');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pump();
    await t.pump();
    await t.binding.handlePopRoute();
    await t.pump();
    await t.tap(find.byKey(const Key('discard-leave')));
    await t.pump(const Duration(seconds: 1));
    gate.complete();
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('confirm:')), isEmpty);
  });

  testWidgets(
    'the add tile follows the photos and offers camera or gallery',
    (t) async {
      PhotoThumb.provider = (_) => MemoryImage(png);
      addTearDown(() => PhotoThumb.provider = NetworkImage.new);
      final api = FakeApi([]);
      api.photos_.add(
        JobPhoto(
          id: 'a1',
          kind: PhotoKind.after,
          status: PhotoStatus.uploaded,
          sizeBytes: 1000,
        ),
      );
      final picker = FakePicker(PickedPhoto(png, 'image/png'));
      await t.binding.setSurfaceSize(const Size(400, 1400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      Widget host(JobStatus st, PhotoKind fixed) => MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              PhotosSection(
                jobId: 'j',
                status: st,
                api: api,
                picker: picker,
                uploader: FakeUploader(),
                fixedKind: fixed,
              ),
            ],
          ),
        ),
      );
      await t.pumpWidget(host(JobStatus.inProgress, PhotoKind.after));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('photo-add-tile')), findsOneWidget);
      expect(find.byKey(const Key('photo-dropzone')), findsNothing);
      expect(find.byKey(const Key('photo-camera')), findsNothing);
      await t.tap(find.byKey(const Key('photo-add-tile')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('photo-gallery')), findsOneWidget);
      await pickFrom(t, 'photo-camera');
      await t.pumpAndSettle();
      expect(picker.last, PhotoSource.camera);
      expect(find.byKey(const Key('photo-preview')), findsOneWidget);
      await t.tap(find.byKey(const Key('photo-discard')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('photo-preview')), findsOneWidget); // retake
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await t.pumpWidget(
        host(JobStatus.completed, PhotoKind.after),
      ); // uploads no longer allowed
      await t.pumpAndSettle();
      expect(find.byKey(const Key('photo-add-tile')), findsNothing);
    },
  );

  testWidgets('no add tile once the job reached the 20 photo cap', (t) async {
    PhotoThumb.provider = (_) => MemoryImage(png);
    addTearDown(() => PhotoThumb.provider = NetworkImage.new);
    final api = FakeApi([]);
    for (var i = 0; i < maxPhotosPerJob; i++) {
      api.photos_.add(
        JobPhoto(
          id: 'a$i',
          kind: PhotoKind.after,
          status: PhotoStatus.uploaded,
          sizeBytes: 10,
        ),
      );
    }
    await t.binding.setSurfaceSize(const Size(400, 3000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              PhotosSection(
                jobId: 'j',
                status: JobStatus.inProgress,
                api: api,
                picker: FakePicker(null),
                uploader: FakeUploader(),
                fixedKind: PhotoKind.after,
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photo-add-tile')), findsNothing);
  });


  test('http uploader sends a PUT with the content type and no Authorization header, and maps failures', () async {
    final seen = <http.BaseRequest>[];
    final ok = HttpPhotoUploader(client: MockClient.streaming((req, body) async {
      seen.add(req);
      await body.drain<void>();
      return http.StreamedResponse(const Stream.empty(), 200);
    }));
    final progress = <double>[];
    await ok.put('https://storage.test/x?sig=1', jpeg, 'image/jpeg', progress.add);
    expect(seen.single.method, 'PUT');
    expect(seen.single.headers['Content-Type'], 'image/jpeg');
    expect(seen.single.headers.containsKey('Authorization'), isFalse);
    expect(progress.last, 1.0);
    final denied = HttpPhotoUploader(client: MockClient.streaming((req, body) async {
      await body.drain<void>();
      return http.StreamedResponse(const Stream.empty(), 403);
    }));
    await expectLater(denied.put('https://storage.test/x', jpeg, 'image/jpeg', (_) {}), throwsA(isA<PhotoUploadException>().having((e) => e.status, 'status', 403)));
    final offline = HttpPhotoUploader(client: MockClient.streaming((req, body) async => throw http.ClientException('no route')));
    await expectLater(offline.put('https://storage.test/x', jpeg, 'image/jpeg', (_) {}), throwsA(isA<PhotoUploadException>().having((e) => e.status, 'status', 0)));
  });

  // On Android a node that merged with its row took the whole width, so a tap on it missed the tile.
  testWidgets('the add tile is its own accessibility node, as large as the tile', (t) async {
    final semantics = t.ensureSemantics();
    await t.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: PhotoKindScreen(
          job: job(JobStatus.inProgress, id: 'j'),
          kind: PhotoKind.after,
          api: FakeApi([]),
          picker: FakePicker(PickedPhoto(png, 'image/png')),
          uploader: FakeUploader(),
        ),
      ),
    );
    await t.pumpAndSettle();
    final tile = find.byKey(const Key('photo-add-tile')).first;
    expect(t.getSemantics(tile).rect.size, t.getSize(tile));
    semantics.dispose();
  });

  testWidgets('an upload is shown among the photos, and leaving with it on the way asks first', (t) async {
    PhotoThumb.provider = (_) => MemoryImage(png);
    addTearDown(() => PhotoThumb.provider = NetworkImage.new);
    final api = FakeApi([]);
    final gate = Completer<void>();
    await t.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: PhotoKindScreen(
          job: job(JobStatus.inProgress, id: 'j'),
          kind: PhotoKind.after,
          api: api,
          picker: FakePicker(PickedPhoto(png, 'image/png')),
          uploader: GatedUploader(gate),
        ),
      ),
    );
    await t.pumpAndSettle();
    await pickFrom(t, 'photo-camera');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-send')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('photo-uploading-hint')), findsOneWidget);
    await t.tap(find.byKey(const Key('photo-kind-continue')));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('discard-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('discard-stay')));
    await t.pump(const Duration(seconds: 1));
    api.photos_.add(
      JobPhoto(id: 'done', kind: PhotoKind.after, status: PhotoStatus.uploaded, sizeBytes: 1),
    );
    gate.complete();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photo-uploading-hint')), findsNothing);
    expect(find.text('Done'), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith('confirm:')), hasLength(1));
  });
}
