import 'package:flutter/material.dart';

class StoryImage extends StatelessWidget {
  const StoryImage({super.key, required this.imageAsset});
  final String imageAsset;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: Image.asset(
        imageAsset,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
    ),
  );
}
