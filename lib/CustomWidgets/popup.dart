import 'dart:ui';
import 'package:flutter/material.dart';

class PopupDialog {
  void showPopup({
    required BuildContext context,
    required Widget child,
    double radius = 20.0,
    Color? backColor,
  }) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
          child: AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 20.0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
            ),
            backgroundColor: Colors.transparent,
            content: Stack(
              children: [
                GestureDetector(onTap: () => Navigator.pop(context)),
                Padding(
                  padding: const EdgeInsets.only(top: 25.0),
                  child: Card(
                    elevation: 10.0,
                    shadowColor: Colors.black54,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(radius),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.secondary.withOpacity(0.4),
                        width: 1.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    color: backColor ?? (Theme.of(context).brightness == Brightness.dark 
                        ? Colors.grey[900]?.withOpacity(0.9) 
                        : Colors.white.withOpacity(0.9)),
                    child: child,
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Card(
                      elevation: 10.0,
                      shadowColor: Colors.black26,
                      color: Theme.of(context).colorScheme.secondary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(50.0),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(5.0),
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
