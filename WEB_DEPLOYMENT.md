# Soul - Web Deployment Guide

This guide explains how to run the Soul music player on the web with proper CORS handling.

## Overview

The web version of Soul uses a CORS proxy to make API calls to JioSaavn and other music services. This is necessary because browsers enforce CORS (Cross-Origin Resource Sharing) policies that prevent direct API calls to external domains.

## CORS Proxy Configuration

### Default CORS Proxy

By default, the app uses `https://corsproxy.io/?` as the CORS proxy. This is configured in `lib/APIs/api_web.dart`:

```dart
String corsProxy = 'https://corsproxy.io/?';
```

### Alternative CORS Proxies

You can use any of these alternative CORS proxies by changing the `corsProxy` variable:

1. **corsproxy.io** (Default)
   - URL: `https://corsproxy.io/?`
   - Free, no setup required
   - Rate limited

2. **allorigins.win**
   - URL: `https://api.allorigins.win/raw?url=`
   - Free, no setup required

3. **cors-anywhere (Self-hosted)**
   - URL: `https://your-domain.com/`
   - Requires deployment
   - No rate limits
   - [GitHub: cors-anywhere](https://github.com/Rob--W/cors-anywhere)

4. **Your own proxy**
   - Deploy your own CORS proxy for production use
   - Recommended for better reliability and performance

## Running the Web App

### Development Mode

```bash
# Run in Chrome with web security disabled (for development only)
flutter run -d chrome --web-browser-flag "--disable-web-security"

# Or run normally (requires CORS proxy)
flutter run -d web-server --web-port=8080
```

### Build for Production

```bash
# Build the web app
flutter build web --release

# The output will be in build/web/
# Deploy this folder to any static hosting service
```

## Deployment Options

### 1. Firebase Hosting

```bash
npm install -g firebase-tools
firebase login
firebase init hosting
firebase deploy
```

### 2. Netlify

1. Drag and drop the `build/web` folder to Netlify
2. Or connect your GitHub repo for automatic deployments

### 3. Vercel

```bash
npm install -g vercel
cd build/web
vercel
```

### 4. GitHub Pages

```bash
# Add to your repository
git add build/web
git commit -m "Deploy web app"
git subtree push --prefix build/web origin gh-pages
```

## Setting Up Your Own CORS Proxy

For production use, it's recommended to deploy your own CORS proxy:

### Using cors-anywhere

1. Clone the repository:
```bash
git clone https://github.com/Rob--W/cors-anywhere.git
cd cors-anywhere
npm install
```

2. Deploy to Heroku, Railway, or any Node.js hosting:
```bash
# For Heroku
heroku create your-cors-proxy
git push heroku main
```

3. Update `lib/APIs/api_web.dart`:
```dart
String corsProxy = 'https://your-cors-proxy.herokuapp.com/';
```

### Using Cloudflare Workers

Create a Cloudflare Worker with this code:

```javascript
addEventListener('fetch', event => {
  event.respondWith(handleRequest(event.request))
})

async function handleRequest(request) {
  const url = new URL(request.url)
  const targetUrl = url.searchParams.get('url')
  
  if (!targetUrl) {
    return new Response('Missing url parameter', { status: 400 })
  }

  const response = await fetch(targetUrl, {
    headers: request.headers
  })

  const newResponse = new Response(response.body, response)
  newResponse.headers.set('Access-Control-Allow-Origin', '*')
  newResponse.headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
  newResponse.headers.set('Access-Control-Allow-Headers', 'Content-Type')
  
  return newResponse
}
```

## Platform-Specific Features

### Web Limitations

The following features are not available on web:

- Audio Service (background playback)
- Display mode optimization
- File system access for downloads
- Native sharing
- Some platform-specific plugins

### Web-Specific Implementations

The app includes web-specific implementations for:

- API calls with CORS proxy (`lib/APIs/api_web.dart`)
- Simplified audio handling
- Browser-based storage using Hive

## Troubleshooting

### CORS Errors

If you see CORS errors in the browser console:

1. Check that the CORS proxy is working
2. Try a different CORS proxy
3. For development, run with `--web-browser-flag "--disable-web-security"`

### Audio Playback Issues

Web audio playback has limitations:

- Some audio formats may not be supported
- Background playback is limited
- Consider using the native app for full functionality

### Performance

For better performance:

1. Use `flutter build web --release`
2. Enable caching in your hosting service
3. Use a CDN for static assets
4. Consider using CanvasKit renderer: `flutter build web --web-renderer canvaskit`

## Security Considerations

1. **CORS Proxy**: Public CORS proxies can log your requests. Use your own proxy for production.
2. **API Keys**: Don't expose API keys in client-side code.
3. **HTTPS**: Always deploy to HTTPS-enabled hosting.
4. **Content Security Policy**: Configure CSP headers in your hosting service.

## Environment Variables

You can configure the CORS proxy using environment variables:

```dart
// In lib/APIs/api_web.dart
String corsProxy = const String.fromEnvironment(
  'CORS_PROXY',
  defaultValue: 'https://corsproxy.io/?',
);
```

Then build with:
```bash
flutter build web --dart-define=CORS_PROXY=https://your-proxy.com/
```

## Contributing

If you improve the web implementation, please contribute back to the project!

## License

Same as the main Soul project.
