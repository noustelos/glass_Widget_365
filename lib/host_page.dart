import 'package:flutter/foundation.dart';

import 'host_page_stub.dart' if (dart.library.js_interop) 'host_page_web.dart';

/// Rings when the page around the widget asks for its first view, as
/// 365orthodoxy.com does when a visitor closes the phone they tried it in.
final HomeRequest homeRequest = HomeRequest();

class HomeRequest extends ChangeNotifier {
  void ring() => notifyListeners();
}

void listenToHostPage() => onHostMessage((message) {
      if (message == '365orthodoxy:home') homeRequest.ring();
    });
