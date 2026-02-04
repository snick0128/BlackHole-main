import 'package:flutter/material.dart';

class DataSearch extends SearchDelegate<Map> {
  final List data;
  final String? tempPath;
  
  DataSearch({required this.data, this.tempPath});
  
  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, {});
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    final results = data.where((item) {
      final title = item['title']?.toString().toLowerCase() ?? '';
      final artist = item['artist']?.toString().toLowerCase() ?? '';
      final album = item['album']?.toString().toLowerCase() ?? '';
      final searchLower = query.toLowerCase();
      
      return title.contains(searchLower) ||
             artist.contains(searchLower) ||
             album.contains(searchLower);
    }).toList();

    if (results.isEmpty) {
      return Center(
        child: Text('No results found for "$query"'),
      );
    }

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];
        return ListTile(
          leading: item['image'] != null
              ? Image.network(item['image'], width: 50, height: 50, fit: BoxFit.cover)
              : const Icon(Icons.music_note),
          title: Text(item['title'] ?? 'Unknown'),
          subtitle: Text(item['artist'] ?? 'Unknown Artist'),
          onTap: () {
            close(context, item);
          },
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.isEmpty) {
      return Center(
        child: Text('Type to search in ${data.length} songs'),
      );
    }
    
    return buildResults(context);
  }
}

class DownloadsSearch extends DataSearch {
  final bool isDowns;
  
  DownloadsSearch({required List data, this.isDowns = false}) : super(data: data);
}
