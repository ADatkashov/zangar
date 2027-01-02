import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/jobs/photo_io.dart';
import 'package:zangar_pro/location/location_sharing.dart';
import 'package:zangar_pro/ui/location_sharing_scope.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/photo_kind_screen.dart';
import 'package:zangar_pro/ui/photo_thumb.dart';

import '../../../../packages/zangar_chat/test/support/fake_chat_api.dart';
import 'fake_jobs.dart' as ui;
import 'fake_sharing.dart';
import 'pushed.dart';
import 'shot.dart';

/// Gradient stand-in for uploaded photos (the harness has no network images).
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAYAAAAGCAIAAABvrngfAAAAMklEQVR4nGO8dmLHt5+/v//8AyG///zDhMb/9vM3ExofoQrOh6pC5n//+YcJjf/95x8AJ45oisduXA8AAAAASUVORK5CYII=';

class _Picker implements PhotoPicker {
  @override
  Future<PickedPhoto?> pick(PhotoSource source) async => PickedPhoto(base64Decode(_png), 'image/png');
}

class _Uploader implements PhotoUploader {
  _Uploader({this.gate, this.fail = false});
  final Completer<void>? gate;
  final bool fail;

  @override
  Future<void> put(String url, Uint8List bytes, String contentType, void Function(double) onProgress) async {
    if (fail) throw const PhotoUploadException(0);
    onProgress(0.5);
    await gate?.future;
  }
}

/// V3.1 job states (en route, arrived, in progress, completed report), photo screens and viewer, on the 390x844 frame.
void registerJobStateCaptures() {
  testWidgets('capture job states and photos V3.1', skip: !shotsEnabled, (t) async {
    PhotoThumb.provider = (_) => MemoryImage(base64Decode(_png));
    addTearDown(() => PhotoThumb.provider = NetworkImage.new);
    final now = CityTime.now();
    Job job(JobStatus s) => ui.job(
      s,
      id: 'r',
      slot: DateTime(now.year, now.month, now.day, 14),
      slotEnd: DateTime(now.year, now.month, now.day, 15),
      startedAt: DateTime(now.year, now.month, now.day, 14, 12),
      title: 'Замена смесителя',
      orderNumber: 'Z-100042',
      customerName: 'Алия Н.',
      note: 'Течёт под раковиной, перекрыли воду. Нужно сегодня.',
    );
    ui.FakeApi api(JobStatus s, {int before = 2, int after = 1}) {
      final a = ui.FakeApi([job(s)])..problemPhotoIds = ['p0', 'p1', 'p2'];
      for (final (kind, n) in [(PhotoKind.before, before), (PhotoKind.after, after)]) {
        for (var i = 0; i < n; i++) {
          a.photos_.add(JobPhoto(id: '${kind.name}$i', kind: kind, status: PhotoStatus.uploaded, sizeBytes: 1000000));
        }
      }
      a.paymentData = const OrderPayment(amountTenge: 9500);
      a.report = const WorkReport(
        stages: [
          WorkStage(id: 's1', position: 1, title: 'Демонтаж старого сифона', status: StageStatus.done),
          WorkStage(id: 's2', position: 2, title: 'Установка трубы', status: StageStatus.inProgress),
          WorkStage(id: 's3', position: 3, title: 'Проверка на протечки', status: StageStatus.pending),
        ],
        comment: 'Заменил участок трубы и сифон',
      );
      return a;
    }

    Future<void> images(WidgetTester t) async {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump(const Duration(milliseconds: 100));
    }

    Future<void> tapKey(WidgetTester t, String key) async {
      await t.tap(find.byKey(Key(key)).last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
    }

    Future<void> shot(String name, Widget Function() screen, {Future<void> Function(WidgetTester)? then, Size size = const Size(390, 844), double scale = 1, bool pushed = true}) =>
        captureScreen(
          t,
          name,
          KeyedSubtree(
            key: ValueKey(name),
            // A tab screen is captured as the root it is, without a back button.
            child: (pushed ? Pushed.new : (Widget w) => w)(ChatScope(
              services: ChatServices(
                api: FakeChatApi(side: ChatSide.specialist),
                cache: ChatCache(store: ChatStore.memory(<String, String>{}), account: () => 'spec'),
              ),
              child: screen(),
            )),
          ),
          logical: size,
          textScale: scale,
          statusInset: 44,
          settle: (t) async {
            await t.pumpAndSettle();
            if (then != null) await then(t);
            await images(t);
          },
        );

    for (final (name, status) in [
      ('jobstate-enroute', JobStatus.enRoute),
      ('jobstate-arrived', JobStatus.arrived),
      ('jobstate-inprogress', JobStatus.inProgress),
      ('jobstate-report', JobStatus.completed),
    ]) {
      final a = api(status);
      await shot(name, () => JobScreen(job: a.jobs.single, api: a));
    }
    // Frames 127:202365, 127:202410 and 127:202450 are the «Today» tab in the three states of a job.
    for (final (name, status) in [
      ('jobstate-today', JobStatus.inProgress),
      ('jobstate-today-enroute', JobStatus.enRoute),
      ('jobstate-today-arrived', JobStatus.arrived),
    ]) {
      final a = api(status);
      // The trip has its location card, which needs a sharing scope.
      final sharing = LocationSharing(api: FakeLocationApi(), source: FakePositions(), jobs: () async => a.jobs, now: DateTime.now);
      addTearDown(sharing.dispose);
      await shot(
        name,
        () => LocationSharingScope(sharing: sharing, child: ProShell(api: a, settings: AppSettings(), onSignOut: () {})),
        pushed: false,
        then: status == JobStatus.enRoute
            ? (t) async {
                await tapKey(t, 'location-sharing-start');
                await t.pumpAndSettle();
              }
            : null,
      );
    }
    // The tap alternative of the slide (frames 171:365851, 171:365870, 171:365889).
    for (final (name, status) in [
      ('jobstate-confirm-depart', JobStatus.accepted),
      ('jobstate-confirm-arrive', JobStatus.enRoute),
      ('jobstate-confirm-start', JobStatus.arrived),
    ]) {
      final a = api(status);
      await shot(name, () => JobScreen(job: a.jobs.single, api: a), then: (t) => tapKey(t, 'slide-alternative'));
    }
    await shot(
      'jobstate-enroute-200',
      () {
        final a = api(JobStatus.enRoute);
        return JobScreen(job: a.jobs.single, api: a);
      },
      size: const Size(320, 700),
      scale: 2,
    );

    PhotoKindScreen photos(ui.FakeApi a, {PhotoUploader? up}) =>
        PhotoKindScreen(job: a.jobs.single, kind: PhotoKind.after, api: a, picker: _Picker(), uploader: up ?? _Uploader());

    // The add tile asks for the source first; the older screen has the two source buttons in place.
    Future<void> source(WidgetTester t) async {
      if (find.byKey(const Key('photo-camera')).evaluate().isEmpty) await tapKey(t, 'photo-add-tile');
    }

    Future<void> send(WidgetTester t) async {
      await source(t);
      await tapKey(t, 'photo-camera');
      await images(t);
      await tapKey(t, 'photo-send');
      await images(t);
    }

    final money = api(JobStatus.completed);
    await shot('jobstate-money', () => JobScreen(job: money.jobs.single, api: money), then: (t) => tapKey(t, 'job-money'));
    await shot('jobstate-photos', () => photos(api(JobStatus.inProgress)));
    await shot('jobstate-photos-source', () => photos(api(JobStatus.inProgress)), then: source);
    await shot(
      'jobstate-photos-preview',
      () => photos(api(JobStatus.inProgress)),
      then: (t) async {
        await source(t);
        await tapKey(t, 'photo-camera');
        await images(t);
      },
    );
    final gate = Completer<void>();
    await shot('jobstate-photos-uploading', () => photos(api(JobStatus.inProgress, after: 0), up: _Uploader(gate: gate)), then: send);
    await shot(
      'jobstate-photos-failed',
      () => photos(api(JobStatus.inProgress, after: 0), up: _Uploader(fail: true)),
      then: (t) async {
        await send(t);
        await tapKey(t, 'upload-error-cancel');
        await images(t);
      },
    );
    for (final (name, key, size, scale) in [
      ('jobstate-stages', 'job-stages', const Size(390, 844), 1.0),
      ('jobstate-price', 'job-price', const Size(390, 844), 1.0),
      ('jobstate-stages-200', 'job-stages', const Size(320, 700), 2.0),
    ]) {
      final a = api(JobStatus.inProgress);
      await shot(name, () => JobScreen(job: a.jobs.single, api: a), size: size, scale: scale, then: (t) async {
        await t.scrollUntilVisible(find.byKey(Key(key)), 150, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(find.byKey(Key(key)));
        await t.pumpAndSettle();
        await tapKey(t, key);
        await t.pumpAndSettle();
      });
    }
    for (final (name, size, scale) in [
      ('jobstate-inprogress-tall', const Size(390, 1250), 1.0),
      ('jobstate-inprogress-200', const Size(320, 700), 2.0),
    ]) {
      final a = api(JobStatus.inProgress);
      await shot(name, () => JobScreen(job: a.jobs.single, api: a), size: size, scale: scale);
    }
    final va = api(JobStatus.enRoute);
    await shot(
      'jobstate-viewer',
      () => JobScreen(job: va.jobs.single, api: va),
      then: (t) async {
        await images(t);
        await t.scrollUntilVisible(find.byKey(const Key('client-photo-p0')), 150, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(find.byKey(const Key('client-photo-p0')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('client-photo-p0')));
        await t.pumpAndSettle();
      },
    );
  });
}
