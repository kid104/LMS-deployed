import 'package:flutter/material.dart';

Future<void> showFullScreenImageDialog(
  BuildContext context, {
  required ImageProvider<Object> image,
  String? semanticLabel,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              child: Center(
                child: Image(
                  image: image,
                  fit: BoxFit.contain,
                  semanticLabel: semanticLabel,
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: SafeArea(
              child: IconButton(
                tooltip: 'Close image',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
