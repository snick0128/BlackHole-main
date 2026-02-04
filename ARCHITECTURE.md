# Architecture Diagram - Web Platform Support

## Request Flow Comparison

### Native Platforms (Android, iOS, Desktop)
```
┌─────────────┐
│   Flutter   │
│     App     │
└──────┬──────┘
       │
       │ Direct HTTP Request
       │
       ▼
┌─────────────┐
│  JioSaavn   │
│     API     │
└──────┬──────┘
       │
       │ JSON Response
       │
       ▼
┌─────────────┐
│   Flutter   │
│     App     │
└─────────────┘
```

### Web Platform (Browser)
```
┌─────────────┐
│   Flutter   │
│   Web App   │
└──────┬──────┘
       │
       │ HTTP Request
       │
       ▼
┌─────────────┐
│    CORS     │
│    Proxy    │
│ (corsproxy) │
└──────┬──────┘
       │
       │ Forwarded Request
       │
       ▼
┌─────────────┐
│  JioSaavn   │
│     API     │
└──────┬──────┘
       │
       │ JSON Response
       │
       ▼
┌─────────────┐
│    CORS     │
│    Proxy    │
│  + Headers  │
└──────┬──────┘
       │
       │ Response with CORS headers
       │
       ▼
┌─────────────┐
│   Flutter   │
│   Web App   │
└─────────────┘
```

## Platform Detection Flow

```
┌─────────────────────┐
│   App Starts        │
└──────────┬──────────┘
           │
           ▼
    ┌──────────────┐
    │   kIsWeb?    │
    └──┬────────┬──┘
       │        │
   YES │        │ NO
       │        │
       ▼        ▼
┌──────────┐  ┌──────────────┐
│   Web    │  │   Native     │
│  Setup   │  │   Setup      │
└────┬─────┘  └──────┬───────┘
     │               │
     │               │
     ▼               ▼
┌──────────┐  ┌──────────────┐
│ - CORS   │  │ - Audio      │
│   Proxy  │  │   Service    │
│ - No     │  │ - Display    │
│   Audio  │  │   Mode       │
│   Svc    │  │ - File       │
│ - Hive   │  │   System     │
│   Web    │  │ - Full       │
│          │  │   Features   │
└──────────┘  └──────────────┘
```

## File Structure

```
lib/
├── APIs/
│   ├── api.dart ⭐ (Modified)
│   │   ├── kIsWeb detection
│   │   ├── CORS proxy for web
│   │   └── Direct calls for native
│   │
│   ├── api_web.dart (Alternative)
│   │   └── Web-specific implementation
│   │
│   └── api_selector.dart
│       └── Conditional export
│
├── main.dart ⭐ (Modified)
│   ├── Platform detection
│   ├── Conditional initialization
│   └── Web vs Native setup
│
└── ... (other files unchanged)

web/
└── index.html ⭐ (Modified)
    ├── CORS meta tags
    ├── Security headers
    └── Viewport config

Documentation/
├── README.md ⭐ (Updated)
├── WEB_QUICKSTART.md
├── WEB_DEPLOYMENT.md
├── WEB_PLATFORM_SUPPORT.md
└── IMPLEMENTATION_SUMMARY.md

Examples/
└── cors-proxy-cloudflare-worker.js
```

## CORS Proxy Options

```
┌─────────────────────────────────────┐
│     CORS Proxy Options              │
└─────────────────────────────────────┘

1. Public Proxies (Development)
   ├── corsproxy.io ⭐ (Default)
   │   ├── Free
   │   ├── No setup
   │   └── Rate limited
   │
   ├── allorigins.win
   │   ├── Free
   │   ├── No setup
   │   └── Rate limited
   │
   └── cors-anywhere (public instance)
       ├── Free
       ├── No setup
       └── Rate limited

2. Self-Hosted (Production)
   ├── Cloudflare Workers ⭐ (Recommended)
   │   ├── Free tier
   │   ├── Fast
   │   ├── Global CDN
   │   └── Easy deployment
   │
   ├── Heroku
   │   ├── Free tier
   │   ├── Easy deployment
   │   └── cors-anywhere
   │
   ├── Railway
   │   ├── Free tier
   │   ├── Easy deployment
   │   └── Modern platform
   │
   └── Your own server
       ├── Full control
       ├── No limits
       └── Requires setup
```

## Deployment Flow

```
┌─────────────────┐
│  Development    │
│     Code        │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  flutter build  │
│   web --release │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│   build/web/    │
│   (Static       │
│    Files)       │
└────────┬────────┘
         │
         ├─────────────┬─────────────┬─────────────┐
         │             │             │             │
         ▼             ▼             ▼             ▼
    ┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐
    │Firebase│   │Netlify │   │ Vercel │   │ GitHub │
    │Hosting │   │        │   │        │   │  Pages │
    └────────┘   └────────┘   └────────┘   └────────┘
         │             │             │             │
         └─────────────┴─────────────┴─────────────┘
                       │
                       ▼
              ┌─────────────────┐
              │   Live Web App  │
              └─────────────────┘
```

## Feature Comparison

```
┌────────────────────────────────────────────────────┐
│              Feature Comparison                    │
├────────────────────┬──────────┬────────────────────┤
│     Feature        │  Native  │       Web          │
├────────────────────┼──────────┼────────────────────┤
│ Music Streaming    │    ✅    │        ✅          │
│ Search             │    ✅    │        ✅          │
│ Playlists          │    ✅    │        ✅          │
│ Favorites          │    ✅    │        ✅          │
│ Queue Management   │    ✅    │        ✅          │
│ Lyrics             │    ✅    │        ✅          │
│ Themes             │    ✅    │        ✅          │
│ UI Features        │    ✅    │        ✅          │
├────────────────────┼──────────┼────────────────────┤
│ Background Audio   │    ✅    │        ❌          │
│ File Downloads     │    ✅    │        ❌          │
│ Native Sharing     │    ✅    │        ❌          │
│ Audio Service      │    ✅    │        ❌          │
│ Display Mode       │    ✅    │        ❌          │
│ File System        │    ✅    │        ❌          │
└────────────────────┴──────────┴────────────────────┘

Legend:
✅ = Fully Supported
❌ = Not Available (Browser Limitation)
```

## Code Changes Summary

```
Modified Files: 3
├── lib/APIs/api.dart
│   └── + CORS proxy support
│       + Platform detection
│       + Conditional requests
│
├── lib/main.dart
│   └── + Web initialization
│       + Platform detection
│       + Conditional features
│
└── web/index.html
    └── + CORS headers
        + Security headers
        + Meta tags

New Files: 7
├── Documentation (5)
│   ├── WEB_QUICKSTART.md
│   ├── WEB_DEPLOYMENT.md
│   ├── WEB_PLATFORM_SUPPORT.md
│   ├── IMPLEMENTATION_SUMMARY.md
│   └── ARCHITECTURE.md (this file)
│
└── Code (2)
    ├── lib/APIs/api_web.dart
    └── cors-proxy-cloudflare-worker.js
```

## Security Flow

```
┌─────────────────────────────────────┐
│         Security Layers             │
└─────────────────────────────────────┘

1. Browser Security
   ├── HTTPS Required
   ├── CORS Enforcement
   └── Content Security Policy

2. CORS Proxy
   ├── Adds CORS headers
   ├── Forwards requests
   └── No data modification

3. API Security
   ├── JioSaavn API
   ├── Rate limiting
   └── Standard security

4. App Security
   ├── No API keys in code
   ├── Environment variables
   └── Secure storage (Hive)
```

## Performance Considerations

```
┌─────────────────────────────────────┐
│      Performance Optimization       │
└─────────────────────────────────────┘

Web Platform:
├── CORS Proxy adds latency
│   └── Solution: Use fast proxy (Cloudflare)
│
├── No native audio service
│   └── Solution: Use HTML5 audio
│
├── Browser rendering
│   └── Solution: Use CanvasKit renderer
│
└── Network requests
    └── Solution: Implement caching

Native Platform:
├── Direct API calls (faster)
├── Native audio service
├── Platform-optimized rendering
└── Full feature set
```

---

## Legend

- ⭐ = Important/Modified file
- ✅ = Supported feature
- ❌ = Not supported
- 🔒 = Security consideration
- ⚡ = Performance consideration
