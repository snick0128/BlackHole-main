import 'package:flutter/foundation.dart' show kIsWeb;

class WebHelper {
  // Cloudflare Worker Proxy for Saavn API
  static const String saavnProxy = 'https://soul-saavn-proxy.snick0128.workers.dev';
  
  // Public fallbacks for other strictly third-party APIs
  static const String fallbackProxy = 'https://corsproxy.io/?';

  static Uri getProxiedUri(Uri uri) {
    if (kIsWeb) {
      final urlString = uri.toString();
      
      // Use a unified query-parameter approach for ALL external URLs (Saavn, YouTube, Images, etc.)
      // This is the most robust way to handle CORS proxying on the web.
      return Uri.parse('$saavnProxy/?${Uri.encodeComponent(urlString)}');
    }
    return uri;
  }
}
