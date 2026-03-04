import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

class PostImage extends StatelessWidget {
  const PostImage({
    super.key,
    required this.image,
    required this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.fit = BoxFit.cover,
  });

  final String? image;
  final double width;
  final double height;
  final BorderRadius borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final String? value = image;
    if (value == null || value.isEmpty) {
      return _placeholder();
    }

    if (value.startsWith('data:image')) {
      try {
        final String encoded = value.substring(value.indexOf(',') + 1);
        final Uint8List bytes = base64Decode(encoded);
        return ClipRRect(
          borderRadius: borderRadius,
          child: Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
          ),
        );
      } catch (_) {
        return _placeholder();
      }
    }

    if (value.startsWith('http://') || value.startsWith('https://')) {
      return ClipRRect(
        borderRadius: borderRadius,
        child: Image.network(
          value,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (BuildContext context, Object error, StackTrace? st) {
            return _placeholder();
          },
        ),
      );
    }

    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE6EDF1),
        borderRadius: borderRadius,
      ),
      child: const Icon(Icons.image_outlined),
    );
  }
}
