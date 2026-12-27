import 'dart:async';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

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

class Diagnostics {
  Diagnostics(this.app);
  final Application app;
  static const environment = String.fromEnvironment('ZANGAR_ENV', defaultValue: 'DEV');
  bool _enabled = false;
  final _errors = StreamController<String>.broadcast();
  Stream<String> get errors => _errors.stream;

  void install() {
    final framework = FlutterError.onError;
    FlutterError.onError = (details) {
      report(details.exception);
      framework?.call(details);
    };
    final dispatcher = PlatformDispatcher.instance;
    final previous = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      report(error, fatal: true);
      return previous?.call(error, stack) ?? false;
    };
  }

  // Only call with an explicit user decision. Firebase initialization belongs to push.
  Future<void> consent(bool allowed) async {
    _enabled = false;
    if (!{'DEV', 'STAGE', 'PROD'}.contains(environment)) return;
    if (!kIsWeb) {
      if (Firebase.apps.isEmpty) return;
      final crash = FirebaseCrashlytics.instance;
      if (allowed) {
        await crash.deleteUnsentReports();
        await crash.setCustomKey('application', app.name);
        await crash.setCustomKey('environment', environment);
        await crash.setCustomKey('session', _hex(16));
      }
      await crash.setCrashlyticsCollectionEnabled(allowed);
      await FirebasePerformance.instance.setPerformanceCollectionEnabled(allowed);
      if (!allowed) await crash.deleteUnsentReports();
    }
    _enabled = allowed;
  }

  void report(Object error, {bool fatal = false}) {
    if (!_enabled) return;
    final code = failureCode(error);
    _errors.add(code);
    if (!kIsWeb) {
      unawaited(_safe(() => FirebaseCrashlytics.instance.recordError(
        code, StackTrace.current, fatal: fatal, printDetails: false,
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
      return await action();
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

  Transport instrument(Transport send) => (build) => measure(Operation.rest, () {
    if (!_enabled) return send(build);
    final id = _hex(16);
    return send(() {
      final request = build();
      request.headers.putIfAbsent('X-Correlation-Id', () => id);
      request.headers.putIfAbsent('traceparent', () => '00-$id-${_hex(8)}-00');
      return request;
    });
  });
}
