import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart' show BuildContext, Localizations, SizedBox,
    StatelessWidget, SwitchListTile, Text, ValueListenableBuilder, Widget;

enum Application { client, business, pro, control }
enum Operation { auth, rest, catalog, order, photo, maps, websocket }
typedef Transport = Future<http.Response> Function(http.BaseRequest Function());

String failureCode(Object error) => switch (error) {
  TimeoutException() => 'timeout',
  StateError() => 'state',
  FormatException() => 'format',
  FlutterError() => 'framework',
  _ => 'unexpected',
};

String _hex(int bytes) {
  final random = Random.secure();
  return List.generate(bytes, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

String correlationId() {
  final id = _hex(16);
  final variant = (8 + Random.secure().nextInt(4)).toRadixString(16);
  return '${id.substring(0, 8)}-${id.substring(8, 12)}-4${id.substring(13, 16)}-'
      '$variant${id.substring(17, 20)}-${id.substring(20)}';
}

// Keep only package source coordinates. Never pass arbitrary exception text or URLs.
StackTrace safeStack(StackTrace stack) {
  final frame = RegExp(r'\((package:zangar[_a-z]+/[a-zA-Z0-9_/]+\.dart:\d+:\d+)\)$');
  final locations = stack.toString().split('\n').take(64)
      .map((line) => frame.firstMatch(line)?.group(1)).whereType<String>().toList();
  return StackTrace.fromString([
    for (int i = 0; i < locations.length; i++) '#$i      application (${locations[i]})',
  ].join('\n'));
}

class Diagnostics {
  Diagnostics(this.app);
  final Application app;
  static const environment = String.fromEnvironment('ZANGAR_ENV', defaultValue: 'UNSET');
  bool _enabled = false;
  final _errors = StreamController<String>.broadcast();
  final List<String> _recent = [];
  List<String> get recentErrors => List.unmodifiable(_recent);
  Stream<String> get errors => _errors.stream;

  static Diagnostics? _installed;
  static const _reviewed = bool.fromEnvironment('ZANGAR_DIAGNOSTICS_AVAILABLE');
  static const _store = FlutterSecureStorage();
  String get _key => 'diagnostics.v1.${app.name}.$environment';
  final _setting = ValueNotifier<bool?>(null);
  bool _changing = false;
  bool _failed = false;

  Future<void> restore() async {
    if (!kIsWeb && Firebase.apps.isEmpty) return;
    if (!{'DEV', 'STAGE', 'PROD'}.contains(environment)) {
      await _safe(() => _activate(false));
      return;
    }
    try {
      final prior = !kIsWeb && await _store.read(key: _key) == 'yes';
      if (prior && _reviewed) {
        await _activate(true, restoring: true);
      } else if (!kIsWeb) {
        await _activate(false);
        await _store.delete(key: _key);
      }
      if (_reviewed) _setting.value = _enabled;
    } catch (_) {
      _enabled = false;
      await _safe(() => _activate(false));
    }
  }

  void install() {
    _installed = this;
    if (kIsWeb) unawaited(restore());
    final framework = FlutterError.onError;
    FlutterError.onError = (details) {
      report(details.exception, stack: details.stack);
      framework?.call(details);
    };
    final dispatcher = PlatformDispatcher.instance;
    final previous = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      report(error, fatal: true, stack: stack);
      return previous?.call(error, stack) ?? false;
    };
  }

  // Only call with an explicit user decision. Firebase initialization belongs to push.
  Future<void> consent(bool allowed) async {
    if (!_reviewed || _changing || _setting.value == null) return;
    _changing = true;
    _setting.value = null;
    try {
      if (!kIsWeb) {
        if (allowed) {
          await _store.write(key: _key, value: 'yes');
        } else {
          await _store.delete(key: _key);
        }
      }
      await _activate(allowed);
      _failed = false;
    } catch (_) {
      _failed = true;
      await _safe(() => _activate(false));
      if (!kIsWeb) await _safe(() => _store.delete(key: _key));
    } finally {
      _changing = false;
      _setting.value = _enabled;
    }
  }

  Future<void> _activate(bool allowed, {bool restoring = false}) async {
    _enabled = false;
    if (!allowed) _recent.clear();
    if (allowed && !{'DEV', 'STAGE', 'PROD'}.contains(environment)) return;
    if (!kIsWeb) {
      if (Firebase.apps.isEmpty) return;
      final crash = FirebaseCrashlytics.instance;
      if (allowed) {
        if (!restoring) await crash.deleteUnsentReports();
        await crash.setCustomKey('application', app.name);
        await crash.setCustomKey('environment', environment);
        await crash.setCustomKey('session', _hex(16));
      }
      await Future.wait([
        crash.setCrashlyticsCollectionEnabled(allowed),
        FirebasePerformance.instance.setPerformanceCollectionEnabled(allowed),
      ]);
      if (!allowed) await crash.deleteUnsentReports();
    }
    _enabled = allowed;
  }

  void report(Object error, {StackTrace? stack, bool fatal = false}) {
    if (!_enabled) return;
    final code = failureCode(error);
    if (kIsWeb) {
      if (_recent.length == 32) _recent.removeAt(0);
      _recent.add(code);
    }
    _errors.add(code);
    if (!kIsWeb) {
      unawaited(_safe(() => FirebaseCrashlytics.instance.recordError(
        code, safeStack(stack ?? StackTrace.current), fatal: fatal, printDetails: false,
      )));
    }
  }

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Never recursively report SDK failures.
    }
  }

  Future<T> measure<T>(Operation op, Future<T> Function() action) async {
    if (!_enabled || kIsWeb) return action();
    Trace? trace;
    final started = _safe(() async {
      trace = FirebasePerformance.instance.newTrace('zangar_${op.name}');
      trace!.putAttribute('application', app.name);
      trace!.putAttribute('environment', environment);
      await trace!.start();
    });
    var outcome = 'ok';
    try {
      final result = await action();
      if (result is http.Response) {
        if (result.statusCode >= 500) {
          outcome = 'server_error';
        } else if (result.statusCode >= 400) {
          outcome = 'client_error';
        }
      }
      return result;
    } catch (error) {
      outcome = failureCode(error);
      rethrow;
    } finally {
      unawaited(_safe(() async {
        await started;
        trace?.putAttribute('outcome', outcome);
        await trace?.stop();
      }));
    }
  }

  static void realtime(String kind, Duration elapsed) {
    final diagnostics = _installed;
    if (diagnostics == null || !diagnostics._enabled || kIsWeb) return;
    const allowed = {'ready', 'reconnect', 'timeout', 'unauthorized', 'closed', 'replay', 'reset', 'poll'};
    if (!allowed.contains(kind)) return;
    unawaited(diagnostics._safe(() async {
      final trace = FirebasePerformance.instance.newTrace('zangar_websocket');
      trace.putAttribute('application', diagnostics.app.name);
      trace.putAttribute('environment', environment);
      trace.putAttribute('outcome', kind);
      await trace.start();
      if (elapsed > Duration.zero) trace.incrementMetric('elapsed_ms', elapsed.inMilliseconds);
      await trace.stop();
    }));
  }

  Transport instrument(Transport send) => (build) => measure(Operation.rest, () {
    if (!_enabled) return send(build);
    final id = _hex(16);
    final correlation = correlationId();
    return send(() {
      final request = build();
      request.headers.putIfAbsent('X-Correlation-Id', () => correlation);
      request.headers.putIfAbsent('traceparent', () => '00-$id-${_hex(8)}-00');
      return request;
    });
  });
}

class DiagnosticsSetting extends StatelessWidget {
  const DiagnosticsSetting({super.key});

  @override
  Widget build(BuildContext context) {
    final diagnostics = Diagnostics._installed;
    if (diagnostics == null || !Diagnostics._reviewed) return const SizedBox.shrink();
    final lang = Localizations.localeOf(context).languageCode;
    String tr(String ru, String kk, String en) => lang == 'ru' ? ru : lang == 'kk' ? kk : en;
    return ValueListenableBuilder<bool?>(
      valueListenable: diagnostics._setting,
      builder: (context, value, child) {
        if (value == null) return const SizedBox.shrink();
        return SwitchListTile(
          title: Text(tr('Диагностика', 'Диагностика', 'Diagnostics')),
          subtitle: Text(diagnostics._failed
              ? tr('Не удалось сохранить выбор. Повторите попытку.', 'Таңдау сақталмады. Қайталаңыз.', 'Could not save your choice. Try again.')
              : kIsWeb
                  ? tr('Ошибки в памяти этой вкладки', 'Осы қойынды жадындағы қателер', 'Keep errors in this tab only')
                  : tr('Отправлять в Firebase отчёты о сбоях и скорости работы с этого устройства',
                      'Осы құрылғыдан ақаулар мен өнімділік есептерін Firebase жүйесіне жіберу',
                      'Send crash and performance reports from this device to Firebase')),
          value: value,
          onChanged: diagnostics.consent,
        );
      },
    );
  }
}
