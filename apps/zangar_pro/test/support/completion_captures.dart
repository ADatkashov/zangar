import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/jobs/photo_io.dart';
import 'package:zangar_pro/ui/photo_kind_screen.dart';
import 'package:zangar_pro/ui/work_schedule_screen.dart';
import 'package:zangar_pro/ui/photo_thumb.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/estimate_editor_screen.dart';
import 'package:zangar_pro/ui/estimate_line_screen.dart';
import 'package:zangar_pro/ui/availability_screen.dart';

import 'pushed.dart';
import 'fake_jobs.dart' as ui;
import 'shot.dart';

import 'capture_fixtures.dart';

/// Gradient stand-ins for uploaded photos (the harness has no network images).
const _photoPngs = [
  'iVBORw0KGgoAAAANSUhEUgAAAAYAAAAGCAIAAABvrngfAAAAMklEQVR4nGO8dmLHt5+/v//8AyG///zDhMb/9vM3ExofoQrOh6pC5n//+YcJjf/95x8AJ45oisduXA8AAAAASUVORK5CYII=',
  'iVBORw0KGgoAAAANSUhEUgAAAAYAAAAGCAIAAABvrngfAAAAMUlEQVR4nF3MMQoAIAzAQGzS///I2aV/chBEOx6EjLlKSBFShWhOiWYxmk/1+X15DxtcZgPpSZ8//AAAAABJRU5ErkJggg==',
  'iVBORw0KGgoAAAANSUhEUgAAAAYAAAAGCAIAAABvrngfAAAAL0lEQVR4nF3KMQoAIAzFUPxD0vsPnT2qiyh0CTzI6t1C4a1kuDDD8i7/m2Ehw6UHZQgEmkButhEAAAAASUVORK5CYII=',
];

/// Picker stand-in for the photo-flow captures: always returns the same tiny
/// PNG, so the preview dialog (ref 49) renders without a platform picker.
/// Gallery with several images (ref 49).
class _FakeGallery extends _FakePicker implements MultiPhotoPicker {
  _FakeGallery(this.all) : super(all.first);

  final List<Uint8List> all;

  @override
  Future<List<PickedPhoto>> pickMany(int limit) async => [for (final b in all) PickedPhoto(b, 'image/png')];
}

class _FakePicker implements PhotoPicker {
  _FakePicker(this.bytes);

  final Uint8List bytes;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async =>
      PickedPhoto(bytes, 'image/png');
}

/// Uploader stand-in: gated (ref 50, stays uploading) or failing (ref 51).
class _FakeUploader implements PhotoUploader {
  _FakeUploader({this.gate, this.fail = false});

  final Completer<void>? gate;
  final bool fail;

  @override
  Future<void> put(
    String url,
    Uint8List bytes,
    String contentType,
    void Function(double) onProgress,
  ) async {
    if (fail) throw const PhotoUploadException(0);
    await gate?.future;
    onProgress(1);
  }
}

void registerCompletionCaptures() {
  testWidgets('capture completion 53 54 55', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    final job = api.jobs.firstWhere((j) => j.status == JobStatus.inProgress);
    // Seed the server truth the report screens render: an approved estimate
    // (works + materials, 6 100 ₸) and uploaded before/after photos.
    api.estimates_.add(
      const Estimate(
        id: 'e1',
        kind: EstimateKind.estimate,
        title: 'Ремонт смесителя',
        amountTenge: 6100,
        status: EstimateStatus.approved,
        lines: [
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Диагностика смесителя',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 0,
          ),
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Замена картриджа смесителя',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 0,
          ),
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Проверка герметичности и тест',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 0,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Картридж для смесителя (35 мм)',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 5500,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Уплотнительное кольцо',
            qty: 2,
            unit: 'шт',
            unitPriceTenge: 300,
          ),
        ],
      ),
    );
    for (var i = 1; i <= 3; i++) {
      api.photos_.add(
        JobPhoto(
          id: 'before$i',
          kind: PhotoKind.before,
          status: PhotoStatus.uploaded,
          sizeBytes: 1000,
        ),
      );
      api.photos_.add(
        JobPhoto(
          id: 'after$i',
          kind: PhotoKind.after,
          status: PhotoStatus.uploaded,
          sizeBytes: 1000,
        ),
      );
    }

    Future<void> toReport(WidgetTester t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-complete')));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro53',
      JobScreen(job: job, api: api),
      logical: const Size(400, 800),
      settle: toReport,
    );
    await captureScreen(
      t,
      'pro54',
      JobScreen(job: job, api: api),
      logical: const Size(400, 800),
      settle: (t) async {
        await toReport(t);
        await t.tap(find.byKey(const Key('final-continue')));
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro55',
      JobScreen(job: job, api: api),
      logical: const Size(450, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-complete')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('final-continue')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('action-confirm')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture completion variants 53 54 55', skip: !shotsEnabled, (
    t,
  ) async {
    final api = tripApi();
    final job = api.jobs.firstWhere((j) => j.status == JobStatus.inProgress);
    api.estimates_.add(
      const Estimate(
        id: 'e1',
        kind: EstimateKind.estimate,
        title: 'Ремонт смесителя',
        amountTenge: 6100,
        status: EstimateStatus.approved,
        lines: [
          EstimateLine(
            kind: EstimateLineKind.service,
            title: 'Замена картриджа смесителя',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 0,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Картридж для смесителя (35 мм)',
            qty: 1,
            unit: 'шт',
            unitPriceTenge: 5500,
          ),
          EstimateLine(
            kind: EstimateLineKind.material,
            title: 'Уплотнительное кольцо',
            qty: 2,
            unit: 'шт',
            unitPriceTenge: 300,
          ),
        ],
      ),
    );
    api.photos_.add(
      const JobPhoto(
        id: 'before1',
        kind: PhotoKind.before,
        status: PhotoStatus.uploaded,
        sizeBytes: 1000,
      ),
    );
    api.photos_.add(
      const JobPhoto(
        id: 'after1',
        kind: PhotoKind.after,
        status: PhotoStatus.uploaded,
        sizeBytes: 1000,
      ),
    );
    Future<void> toReport(WidgetTester t) async {
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('action-complete')));
      await t.pumpAndSettle();
    }

    Future<void> toConfirm(WidgetTester t) async {
      await toReport(t);
      await t.tap(find.byKey(const Key('final-continue')));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro53_tall',
      JobScreen(job: job, api: api),
      logical: const Size(400, 1100),
      settle: toReport,
    );
    await captureScreen(
      t,
      'pro53_320',
      JobScreen(job: job, api: api),
      logical: const Size(320, 900),
      settle: toReport,
    );
    await captureScreen(
      t,
      'pro53_dark',
      JobScreen(job: job, api: api),
      logical: const Size(400, 1100),
      mode: ThemeMode.dark,
      settle: toReport,
    );
    await captureScreen(
      t,
      'pro54_320',
      JobScreen(job: job, api: api),
      logical: const Size(320, 800),
      settle: toConfirm,
    );
    await captureScreen(
      t,
      'pro54_dark',
      JobScreen(job: job, api: api),
      logical: const Size(400, 800),
      mode: ThemeMode.dark,
      settle: toConfirm,
    );
    final api2 = tripApi();
    final job2 = api2.jobs.firstWhere((j) => j.status == JobStatus.inProgress);
    Future<void> toDone(WidgetTester t) async {
      await toConfirm(t);
      await t.tap(find.byKey(const Key('action-confirm')));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro55_320',
      JobScreen(job: job, api: api),
      logical: const Size(320, 700),
      settle: toDone,
    );
    await captureScreen(
      t,
      'pro55_dark',
      JobScreen(job: job2, api: api2),
      logical: const Size(450, 800),
      mode: ThemeMode.dark,
      settle: toDone,
    );
  });

  testWidgets('capture photo flow 46 49 50 51 52', skip: !shotsEnabled, (
    t,
  ) async {
    // padded to a phone-photo size (decoders ignore trailing bytes) so the queue shows real megabytes
    final shot = Uint8List(4400000)..setAll(0, base64Decode(_photoPngs[0]));
    Widget section(JobStatus status, PhotoUploader uploader, {PhotoPicker? picker}) {
      final api = tripApi();
      for (var i = 0; i < 3; i++) {
        api.photos_.add(
          JobPhoto(id: 'done$i', kind: PhotoKind.after, status: PhotoStatus.uploaded, sizeBytes: 4000000 + i * 500000),
        );
      }
      PhotoThumb.provider = (url) => MemoryImage(
        base64Decode(_photoPngs[int.parse(url.substring(url.length - 1)) % 3]),
      );
      return Pushed(PhotoKindScreen(
        job: api.jobs.firstWhere((j) => j.status == status),
        kind: PhotoKind.after,
        api: api,
        picker: picker ?? _FakePicker(shot),
        uploader: uploader,
      ));
    }
    final jobApi = tripApi();
    final inProgressJob = jobApi.jobs.firstWhere(
      (j) => j.status == JobStatus.inProgress,
    );
    Future<void> openKind(String key) async {
      await t.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        if (find.byKey(Key(key)).evaluate().isNotEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -250));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }

    await captureScreen(
      t,
      'pro46',
      JobScreen(job: inProgressJob, api: jobApi),
      logical: const Size(400, 800),
      settle: (_) => openKind('photo-kind-before'),
    );
    // Customer's problem photos on a job (no owner reference shows them): tall canvas, block in context.
    for (final (name, status) in [('pro21-client-photos', JobStatus.assigned), ('pro24-client-photos', JobStatus.accepted)]) {
      final photoApi = tripApi()..problemPhotoIds = ['p0', 'p1', 'p2'];
      PhotoThumb.provider = (url) => MemoryImage(base64Decode(_photoPngs[int.parse(url.substring(url.length - 1)) % 3]));
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await captureScreen(
          t,
          mode == ThemeMode.dark ? '${name}_dark' : name,
          JobScreen(
            key: ValueKey('$name-$mode'),
            job: ui.job(status, id: 'a', slot: DateTime(2026, 12, 14, 14), title: 'Установка смесителя', orderNumber: '4587', customerName: 'Айнур М.'),
            api: photoApi,
          ),
          logical: const Size(512, 1100),
          mode: mode,
          settle: (t) async {
            await t.pumpAndSettle();
            // image decoding happens outside the fake clock
            await t.runAsync(() async {
              for (final e in find.byType(Image).evaluate()) {
                await precacheImage((e.widget as Image).image, e);
              }
            });
            await t.pumpAndSettle();
          },
        );
      }
    }
    final afterApi = tripApi();
    for (var i = 0; i < 3; i++) {
      afterApi.photos_.add(
        JobPhoto(
          id: 'after$i',
          kind: PhotoKind.after,
          status: PhotoStatus.uploaded,
          sizeBytes: 1000,
        ),
      );
    }
    PhotoThumb.provider = (url) => MemoryImage(
      base64Decode(_photoPngs[int.parse(url.substring(url.length - 1)) % 3]),
    );
    addTearDown(() => PhotoThumb.provider = NetworkImage.new);
    await captureScreen(
      t,
      'pro52',
      JobScreen(job: inProgressJob, api: afterApi),
      logical: const Size(450, 800),
      settle: (t) async {
        await openKind('photo-kind-after');
        // in-memory photos decode on a real async tick the fake clock skips
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await t.pump();
      },
    );
    await captureScreen(
      t,
      'pro49',
      section(
        JobStatus.inProgress,
        _FakeUploader(),
        picker: _FakeGallery([for (var i = 0; i < 5; i++) base64Decode(_photoPngs[i % 3])]),
      ),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-add-tile')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-gallery')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-next')));
        await t.pumpAndSettle();
        // the preview decodes on a real async tick the fake clock skips
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await t.pump();
      },
    );
    final gate = Completer<void>();
    await captureScreen(
      t,
      'pro50',
      section(JobStatus.inProgress, _FakeUploader(gate: gate)),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-add-tile')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-camera')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-send')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await t.pump(const Duration(milliseconds: 100));
      },
    );
    await captureScreen(
      t,
      'pro51',
      section(JobStatus.inProgress, _FakeUploader(fail: true)),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-add-tile')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-camera')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('photo-send')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture company schedule 59 60', skip: !shotsEnabled, (t) async {
    final api = tripApi();
    api.scheduleData.addAll([
      for (var d = 1; d <= 5; d++)
        ProScheduleDay(weekday: d, start: '09:00', end: '18:00'),
    ]);
    await captureScreen(
      t,
      'pro59',
      shell(api),
      logical: const Size(400, 800),
      settle: (t) async {
        await t.pumpAndSettle();
        await tab(t, 'tab-schedule');
        await t.tap(find.byKey(const Key('schedule-mode-week')));
        await t.pumpAndSettle();
        for (var i = 0; i < 8; i++) {
          if (find.byKey(const Key('company-schedule')).evaluate().isNotEmpty) {
            break;
          }
          await t.drag(find.byType(Scrollable).first, const Offset(0, -250));
          await t.pumpAndSettle();
        }
        await t.ensureVisible(find.byKey(const Key('open-work-schedule')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('open-work-schedule')));
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro59_dark',
      WorkScheduleScreen(api: api, me: api.meData, days: api.scheduleData, onMeChanged: (_) {}),
      logical: const Size(400, 800),
      mode: ThemeMode.dark,
    );
    await captureScreen(
      t,
      'pro59_320',
      WorkScheduleScreen(api: api, me: api.meData, days: api.scheduleData, onMeChanged: (_) {}),
      logical: const Size(320, 800),
      textScale: 2,
      locale: const Locale('kk'),
    );
    await captureScreen(
      t,
      'pro60',
      AvailabilityScreen(api: api, initialAvailable: true, management: true),
      logical: const Size(369, 800),
    );
    await captureScreen(
      t,
      'pro60_320',
      AvailabilityScreen(api: api, initialAvailable: true, management: true),
      logical: const Size(320, 800),
      textScale: 1.5,
    );
    await captureScreen(
      t,
      'pro60_dark',
      AvailabilityScreen(api: api, initialAvailable: true, management: true),
      logical: const Size(369, 800),
      mode: ThemeMode.dark,
    );
  });

  testWidgets('capture estimate preview 41', skip: !shotsEnabled, (t) async {
    final job = Job(
      id: 'r',
      status: JobStatus.arrived,
      serviceTitle: 'Ремонт смесителя на кухне',
      slot: DateTime(2026, 1, 30, 14),
      slotEnd: DateTime(2026, 1, 30, 17),
      street: 'Алматы, ул. Сатпаева, 90',
      apartment: 'кв. 45',
      version: 1,
      orderNumber: 'ZP-01458',
      customerName: 'Айгерім Н.',
    );
    await captureScreen(
      t,
      'pro41',
      Pushed(
        EstimateEditorScreen(
          api: tripApi(),
          jobId: 'r',
          initialTitle: 'Ремонт смесителя на кухне',
          orderNumber: 'ZP-01458',
          job: job,
          onCall: () {},
          onDirections: () async {},
        ),
      ),
      settle: (t) async {
        await t.pumpAndSettle();
        Future<void> addLine(String kindKey, String title, String price) async {
          await t.ensureVisible(find.byKey(const Key('est-add-line')));
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('est-add-line')));
          await t.pumpAndSettle();
          await t.tap(find.byKey(Key(kindKey)));
          await t.enterText(find.byKey(const Key('line-title')), title);
          await t.enterText(find.byKey(const Key('line-price')), price);
          await t.tap(find.byKey(const Key('line-save')));
          await t.pumpAndSettle();
        }

        await addLine('line-kind-service', 'Замена смесителя', '12000');
        await addLine('line-kind-material', 'Смеситель для кухни', '24900');
        await t.tap(find.byKey(const Key('est-send')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture estimate lines 39 40', skip: !shotsEnabled, (t) async {
    await captureScreen(
      t,
      'pro39',
      const EstimateLineScreen(),
      statusInset: 24,
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('line-title')),
          'Установка смесителя',
        );
        await t.enterText(find.byKey(const Key('line-price')), '25000');
        await t.pumpAndSettle();
      },
    );
    await captureScreen(
      t,
      'pro40',
      const EstimateLineScreen(
        initial: EstimateLine(
          kind: EstimateLineKind.service,
          title: 'Замена картриджа смесителя',
          qty: 1,
          unit: 'шт',
          unitPriceTenge: 12000,
        ),
        orderTitle: 'Ремонт смесителя на кухне',
        orderNumber: 'ZP-01458',
      ),
      statusInset: 24,
    );
  });
}
