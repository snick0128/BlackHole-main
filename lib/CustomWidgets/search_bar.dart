import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class SearchBar extends StatefulWidget {
  final bool isYt;
  final Widget body;
  final bool autofocus;
  final bool liveSearch;
  final bool showClose;
  final Widget? leading;
  final String? hintText;
  final TextEditingController controller;
  final Function(String)? onQueryChanged;
  final Function(String) onSubmitted;
  final Function(List)? onSuggestionsChanged;
  const SearchBar({
    super.key,
    this.leading,
    this.hintText,
    this.showClose = true,
    this.autofocus = false,
    this.onQueryChanged,
    this.onSuggestionsChanged,
    required this.body,
    required this.isYt,
    required this.controller,
    required this.liveSearch,
    required this.onSubmitted,
  });

  @override
  State<SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<SearchBar> {
  String tempQuery = '';
  String query = '';
  final ValueNotifier<bool> hide = ValueNotifier<bool>(true);
  final ValueNotifier<List> suggestionsList = ValueNotifier<List>([]);

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.body,
        ValueListenableBuilder(
          valueListenable: hide,
          builder: (
            BuildContext context,
            bool hidden,
            Widget? child,
          ) {
            return Visibility(
              visible: !hidden,
              child: GestureDetector(
                onTap: () {
                  hide.value = true;
                },
              ),
            );
          },
        ),
        Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(8.0, 10.0, 16.0, 10.0),
              child: Row(
                children: [
                  if (widget.leading != null) widget.leading!,
                  Expanded(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A1A),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.08),
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: Colors.white.withOpacity(0.6),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: widget.controller,
                              autofocus: widget.autofocus,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                              ),
                              textAlignVertical: TextAlignVertical.center,
                              decoration: InputDecoration(
                                hintText: widget.hintText,
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                  fontSize: 15,
                                ),
                                border: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              keyboardType: TextInputType.text,
                              textInputAction: TextInputAction.search,
                              onChanged: (val) {
                                tempQuery = val;
                                if (val.trim().isEmpty) {
                                  hide.value = true;
                                  suggestionsList.value = [];
                                  if (widget.onSuggestionsChanged != null) {
                                    widget.onSuggestionsChanged!([]);
                                  }
                                  if (widget.onQueryChanged != null) {
                                    widget.onQueryChanged!(val);
                                  }
                                  return;
                                }
                                
                                // Industry standard: Trigger after 2 chars or if contains space
                                if (val.trim().length >= 2 || val.contains(' ')) {
                                  hide.value = false;
                                  
                                  // Debounce: 350ms
                                  Future.delayed(
                                    const Duration(milliseconds: 350),
                                    () async {
                                      // Cancel previous if user keeps typing
                                      if (tempQuery == val && tempQuery != query) {
                                        query = tempQuery;
                                        if (widget.onQueryChanged != null) {
                                          final results = await widget.onQueryChanged!(tempQuery);
                                          if (results is List) {
                                            suggestionsList.value = results;
                                            if (widget.onSuggestionsChanged != null) {
                                              widget.onSuggestionsChanged!(results);
                                            }
                                          }
                                        }
                                      }
                                    },
                                  );
                                }
                              },
                              onSubmitted: (submittedQuery) {
                                if (submittedQuery.trim().isNotEmpty) {
                                  query = submittedQuery;
                                  widget.onSubmitted(submittedQuery);
                                  hide.value = true;
                                }
                              },
                            ),
                          ),
                          if (widget.showClose)
                            ValueListenableBuilder(
                              valueListenable: hide,
                              builder: (context, bool hidden, child) {
                                if (hidden || widget.controller.text.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return GestureDetector(
                                  onTap: () {
                                    widget.controller.clear();
                                    suggestionsList.value = [];
                                  },
                                  child: Icon(
                                    Icons.close_rounded,
                                    color: Colors.white.withOpacity(0.6),
                                    size: 20,
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
