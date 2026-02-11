import 'dart:js' as js;

class WebUtils {
  static String get hostname => js.context['location']['hostname'].toString();
  static void hardReload() {
    js.context.callMethod('eval', ['window.location.reload(true)']);
  }
}
