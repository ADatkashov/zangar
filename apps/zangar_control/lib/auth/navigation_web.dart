import 'dart:js_interop';

@JS('window.location.assign')
external void navigate(String location);
