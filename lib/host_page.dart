import 'package:flutter/foundation.dart';

import 'host_page_stub.dart' if (dart.library.js_interop) 'host_page_web.dart';

/// Rings when the page around the widget asks for its first view, as
/// 365orthodoxy.com does when a visitor closes the phone they tried it in.
final HomeRequest homeRequest = HomeRequest();

class HomeRequest extends ChangeNotifier {
  void ring() => notifyListeners();
}

/// Whether the widget lies on a light background. A page starts it so with
/// `?look=light` in the address, or changes it at any time with a message.
final ValueNotifier<bool> lightLook = ValueNotifier(false);

void hearHostPage(String message) {
  if (message == '365orthodoxy:home') homeRequest.ring();
  if (message == '365orthodoxy:light') lightLook.value = true;
  if (message == '365orthodoxy:dark') lightLook.value = false;
}

void listenToHostPage() {
  lightLook.value = Uri.base.queryParameters['look'] == 'light';
  onHostMessage(hearHostPage);
}

/// Tells the page around the widget that it is on the screen and listens.
void sayReady() => tellHostPage('365orthodoxy:ready');
