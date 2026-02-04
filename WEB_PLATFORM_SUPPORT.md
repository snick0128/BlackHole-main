# Soul - Web Platform Support

## Summary of Changes

This update enables the Soul music player to run on the web platform with proper CORS handling for API calls.

### Files Modified

1. **lib/APIs/api.dart**
   - Added web platform detection using `kIsWeb`
   - Integrated CORS proxy support for web browsers
   - Conditional imports for platform-specific features
   - Uses `https://corsproxy.io/?` as default CORS proxy

2. **lib/main.dart**
   - Added conditional initialization for web vs native platforms
   - Web-specific Hive initialization
   - Skips platform-specific features (audio service, display mode) on web
   - Added `startServiceWeb()` function for web initialization

3. **web/index.html**
   - Added CORS meta tags
   - Added security headers
   - Improved metadata and descriptions
   - Added viewport configuration

### Files Created

1. **lib/APIs/api_web.dart**
   - Web-specific API implementation (alternative approach)
   - Can be used if you want completely separate implementations

2. **lib/APIs/api_selector.dart**
   - Conditional export for platform-specific APIs

3. **WEB_DEPLOYMENT.md**
   - Comprehensive guide for deploying to web
   - CORS proxy setup instructions
   - Multiple deployment options (Firebase, Netlify, Vercel, etc.)
   - Security considerations

4. **WEB_QUICKSTART.md**
   - Quick start guide for developers
   - Simple commands to run and build

## How It Works

### CORS Handling

Web browsers enforce CORS (Cross-Origin Resource Sharing) policies that prevent direct API calls to external domains. To solve this:

1. **CORS Proxy**: All API requests are routed through a CORS proxy
2. **Default Proxy**: `https://corsproxy.io/?` (free, public)
3. **Customizable**: Easy to change to your own proxy

### Platform Detection

```dart
if (kIsWeb) {
  // Web-specific code
  // Uses CORS proxy for API calls
} else {
  // Native platform code
  // Direct API calls or custom proxy
}
```

### API Request Flow

**Native Platforms:**
```
App → JioSaavn API → Response
```

**Web Platform:**
```
App → CORS Proxy → JioSaavn API → CORS Proxy → Response
```

## Running on Web

### Development

```bash
# Run with Chrome (recommended for development)
flutter run -d chrome --web-browser-flag "--disable-web-security"

# Run on web server
flutter run -d web-server --web-port=8080
```

### Production Build

```bash
flutter build web --release
```

Output: `build/web/`

## Deployment Options

### Quick Deploy (Free)

1. **Netlify**: Drag & drop `build/web` folder
2. **Vercel**: `cd build/web && vercel`
3. **Firebase**: `firebase deploy`
4. **GitHub Pages**: Push to `gh-pages` branch

### Custom CORS Proxy (Recommended for Production)

For production use, deploy your own CORS proxy:

1. **Cloudflare Workers** (Free tier available)
2. **Heroku** (Free tier available)
3. **Railway** (Free tier available)
4. **Your own server**

See `WEB_DEPLOYMENT.md` for detailed instructions.

## Configuration

### Change CORS Proxy

Edit `lib/APIs/api.dart`:

```dart
// Line ~20
String corsProxy = 'https://your-proxy-url/';
```

### Environment Variable

```bash
flutter build web --dart-define=CORS_PROXY=https://your-proxy.com/
```

Then in code:
```dart
String corsProxy = const String.fromEnvironment(
  'CORS_PROXY',
  defaultValue: 'https://corsproxy.io/?',
);
```

## Limitations on Web

Due to browser security and API limitations:

- ❌ Background audio playback
- ❌ File system downloads
- ❌ Native sharing
- ❌ Some audio formats
- ❌ Platform-specific plugins

For full functionality, use native apps (Android, iOS, Windows, macOS, Linux).

## Troubleshooting

### CORS Errors

If you see CORS errors:

1. Check that CORS proxy is accessible
2. Try alternative proxy: `https://api.allorigins.win/raw?url=`
3. For development: Run with `--web-browser-flag "--disable-web-security"`

### Build Errors

If build fails:

1. Run `flutter clean`
2. Run `flutter pub get`
3. Try `flutter build web --release`

### API Not Working

1. Check browser console for errors
2. Verify CORS proxy is working
3. Test API endpoint directly
4. Check network tab in browser DevTools

## Security Notes

⚠️ **Important for Production:**

1. **Public CORS Proxies**: Can log your requests. Use your own proxy.
2. **API Keys**: Never expose in client-side code
3. **HTTPS**: Always use HTTPS in production
4. **Rate Limiting**: Public proxies have rate limits

## Next Steps

1. ✅ Test the web app locally
2. ✅ Deploy to a hosting service
3. ✅ Set up your own CORS proxy (recommended)
4. ✅ Configure environment variables
5. ✅ Test on different browsers
6. ✅ Monitor performance and errors

## Support

For issues or questions:

1. Check `WEB_DEPLOYMENT.md` for detailed guides
2. Check `WEB_QUICKSTART.md` for quick commands
3. Open an issue on GitHub
4. Check browser console for errors

## Contributing

Improvements to web support are welcome! Please submit PRs for:

- Better CORS handling
- Performance optimizations
- Browser compatibility fixes
- Documentation improvements

---

**Note**: This is a community-driven open-source project. Web support is provided as-is. For the best experience, use the native apps.
