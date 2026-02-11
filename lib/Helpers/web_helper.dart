import 'package:flutter/foundation.dart' show kIsWeb;

class WebHelper {
  // Cloudflare Worker Proxy for Saavn API
  static const String saavnProxy = 'https://soul-saavn-proxy.snick0128.workers.dev';
  
  // Public fallbacks for other strictly third-party APIs
  static const String fallbackProxy = 'https://corsproxy.io/?';

  static Uri getProxiedUri(Uri uri) {
    if (kIsWeb) {
      final urlString = uri.toString();
      if (urlString.startsWith(saavnProxy)) return uri;
      
      // Use a unified query-parameter approach for ALL external URLs
      // Removing any trailing slash from saavnProxy to avoid double slashes
      final cleanProxy = saavnProxy.endsWith('/') 
          ? saavnProxy.substring(0, saavnProxy.length - 1) 
          : saavnProxy;
          
      return Uri.parse('$cleanProxy/?${Uri.encodeComponent(urlString)}');
    }
    return uri;
  }
}
