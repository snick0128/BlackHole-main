import 'package:soul/Helpers/config.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:palette_generator/palette_generator.dart';

Future<List<Color>> getColors({
  required ImageProvider imageProvider,
}) async {
  try {
    PaletteGenerator paletteGenerator;
    paletteGenerator = await PaletteGenerator.fromImageProvider(imageProvider);
    final Color dominantColor =
        paletteGenerator.dominantColor?.color ?? Colors.black;
    final Color darkMutedColor =
        paletteGenerator.darkMutedColor?.color ?? Colors.black;
    final Color lightMutedColor =
        paletteGenerator.lightMutedColor?.color ?? dominantColor;
    if (dominantColor.computeLuminance() < darkMutedColor.computeLuminance()) {
      GetIt.I<MyTheme>().playGradientColor = [
        darkMutedColor,
        dominantColor,
      ];
      return [
        darkMutedColor,
        dominantColor,
      ];
    } else if (dominantColor == darkMutedColor) {
      GetIt.I<MyTheme>().playGradientColor = [
        lightMutedColor,
        darkMutedColor,
      ];
      return [
        lightMutedColor,
        darkMutedColor,
      ];
    } else {
      GetIt.I<MyTheme>().playGradientColor = [
        dominantColor,
        darkMutedColor,
      ];
      return [
        dominantColor,
        darkMutedColor,
      ];
    }
  } catch (e) {
    // Fallback colors on error (e.g., CORS issue on web)
    const fallback = [Colors.black, Colors.black];
    GetIt.I<MyTheme>().playGradientColor = fallback;
    return fallback;
  }
}
