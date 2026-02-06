import 'dart:html' as html;

dynamic _deferredPrompt;

bool get hasDeferredPrompt => _deferredPrompt != null;

bool isStandaloneMode() {
  try {
    final isStandalone = html.window.matchMedia('(display-mode: standalone)').matches;
    final isMinimalUI = html.window.matchMedia('(display-mode: minimal-ui)').matches;
    final isFullscreen = html.window.matchMedia('(display-mode: fullscreen)').matches;
    final isIOSStandalone = (html.window.navigator as dynamic).standalone == true;
    return isStandalone || isIOSStandalone || isMinimalUI || isFullscreen;
  } catch (e) {
    return false;
  }
}

void initA2HSListener({Function? onInstalled}) {
  html.window.addEventListener('beforeinstallprompt', (event) {
    // Prevent the mini-infobar from appearing on mobile
    event.preventDefault();
    // Stash the event so it can be triggered later.
    _deferredPrompt = event;
  });

  html.window.addEventListener('appinstalled', (event) {
    _deferredPrompt = null;
    if (onInstalled != null) onInstalled();
  });
}

Future<void> triggerAppInstallation() async {
  if (_deferredPrompt != null) {
    // Show the install prompt
    _deferredPrompt.prompt();
    // Wait for the user to respond to the prompt
    final choiceResult = await _deferredPrompt.userChoice;
    if (choiceResult['outcome'] == 'accepted') {
      print('User accepted the A2HS prompt');
    } else {
      print('User dismissed the A2HS prompt');
    }
    _deferredPrompt = null;
  } else {
    // Fallback or instructions for browsers that don't support programmatic prompt (iOS)
    // We can handle icons/instructions in the UI sheet
  }
}
bool isIOSWeb() {
  final String ua = html.window.navigator.userAgent;
  return ua.contains('iPhone') || ua.contains('iPad');
}
