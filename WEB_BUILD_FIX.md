# Web Build Issues - Quick Fix Guide

## Current Status

The app has been updated for web support, but there are some missing widget files that need to be addressed.

## Missing Files

The following widget files are referenced but don't exist in the codebase:

1. **`lib/CustomWidgets/data_search.dart`** - Search delegate widget
2. **`lib/CustomWidgets/playlist_head.dart`** - Playlist header widget

These files are imported in:
- `lib/Screens/Library/downloads.dart`
- `lib/Screens/Library/liked.dart`
- `lib/Screens/LocalMusic/downed_songs.dart`
- `lib/Screens/LocalMusic/downed_songs_desktop.dart`

## Quick Fix (Temporary)

I've commented out the missing imports in `downloads.dart`. You need to do the same for the other files.

### Option 1: Comment Out Missing Features (Quick)

Run this command to comment out all references:

```bash
# This will allow the app to compile, but search functionality will be disabled
# You'll need to manually comment out the imports and usages in:
# - lib/Screens/Library/liked.dart
# - lib/Screens/LocalMusic/downed_songs.dart  
# - lib/Screens/LocalMusic/downed_songs_desktop.dart
```

### Option 2: Create Stub Widgets (Better)

Create minimal stub versions of the missing widgets:

**lib/CustomWidgets/data_search.dart:**
```dart
import 'package:flutter/material.dart';

class DataSearch extends SearchDelegate<Map> {
  final List data;
  
  DataSearch({required this.data});
  
  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: Icon(Icons.arrow_back),
      onPressed: () {
        close(context, {});
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return Center(child: Text('Search: $query'));
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return Center(child: Text('Type to search'));
  }
}

class DownloadsSearch extends DataSearch {
  final bool isDowns;
  
  DownloadsSearch({required List data, this.isDowns = false}) : super(data: data);
}
```

**lib/CustomWidgets/playlist_head.dart:**
```dart
import 'package:flutter/material.dart';

class PlaylistHead extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? imageUrl;
  
  const PlaylistHead({
    Key? key,
    required this.title,
    this.subtitle,
    this.imageUrl,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16),
      child: Column(
        children: [
          if (imageUrl != null)
            Image.network(imageUrl!, height: 200, width: 200),
          SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          if (subtitle != null)
            Text(subtitle!, style: TextStyle(fontSize: 16)),
        ],
      ),
    );
  }
}
```

## Running on Web (After Fix)

Once you've fixed the missing widgets:

```bash
# For development (disables web security)
flutter run -d chrome --web-browser-flag "--disable-web-security"

# For production build
flutter build web --release
```

## Alternative: Skip Web for Now

If you want to test the native app first:

```bash
# Run on Android
flutter run -d android

# Run on iOS
flutter run -d ios

# Run on macOS
flutter run -d macos
```

## Web-Specific Notes

When running on web:
- File downloads won't work (browser limitation)
- Background audio is limited
- Some platform-specific features are disabled
- API calls go through CORS proxy

## Next Steps

1. **Create the missing widget files** (Option 2 above)
2. **Test the build**: `flutter run -d chrome`
3. **If successful**, proceed with web deployment
4. **If issues persist**, check the error messages and fix accordingly

## Need Help?

Check these files for reference:
- `WEB_QUICKSTART.md` - Quick start guide
- `WEB_DEPLOYMENT.md` - Full deployment guide
- `IMPLEMENTATION_SUMMARY.md` - What was changed

## Contact

If you need the original widget implementations, you may need to:
1. Check the project's git history
2. Look for similar widgets in the codebase
3. Implement custom versions based on your needs
