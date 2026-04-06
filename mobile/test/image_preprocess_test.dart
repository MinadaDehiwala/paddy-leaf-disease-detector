import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paddy_leaf_disease_detector/core/utils/image_preprocess.dart';

void main() {
  test('decodeAndResizeImage + buildInputTensor keeps raw RGB values', () {
    final source = img.Image(width: 2, height: 2);
    source.setPixelRgb(0, 0, 255, 0, 0);
    source.setPixelRgb(1, 0, 0, 255, 0);
    source.setPixelRgb(0, 1, 0, 0, 255);
    source.setPixelRgb(1, 1, 255, 255, 255);

    final encoded = Uint8List.fromList(img.encodePng(source));
    final resized = decodeAndResizeImage(bytes: encoded, inputSize: 2);
    final input = buildInputTensor(image: resized);

    expect(input.length, 1);
    expect(input[0].length, 2);
    expect(input[0][0].length, 2);
    expect(input[0][0][0].length, 3);

    final firstPixel = input[0][0][0];
    expect(firstPixel[0], closeTo(255.0, 0.0001));
    expect(firstPixel[1], closeTo(0.0, 0.0001));
    expect(firstPixel[2], closeTo(0.0, 0.0001));
  });
}
