# Quick Start - Running Soul on Web

## 1. Run in Development Mode

```bash
# Option 1: Run with Chrome (disable web security for development)
flutter run -d chrome --web-browser-flag "--disable-web-security"

# Option 2: Run on web server
flutter run -d web-server --web-port=8080
```

## 2. Build for Production

```bash
flutter build web --release
```

The output will be in `build/web/` directory.

## 3. Deploy

Upload the contents of `build/web/` to any static hosting service:
- Firebase Hosting
- Netlify
- Vercel
- GitHub Pages
- Any web server

## CORS Proxy

The app uses `https://corsproxy.io/?` by default to handle CORS issues.

To change the proxy, edit `lib/APIs/api.dart` and update:
```dart
String corsProxy = 'https://your-proxy-url/';
```

For production, consider deploying your own CORS proxy. See `WEB_DEPLOYMENT.md` for details.

## Limitations on Web

- No background audio playback
- No file downloads
- Limited audio format support
- No native sharing

For full functionality, use the native mobile/desktop apps.
