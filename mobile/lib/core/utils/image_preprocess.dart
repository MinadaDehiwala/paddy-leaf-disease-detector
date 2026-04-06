import 'dart:typed_data';

import 'package:image/image.dart' as img;

img.Image decodeAndResizeImage({
  required Uint8List bytes,
  required int inputSize,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw StateError('Unable to decode selected image.');
  }
  return img.copyResize(decoded, width: inputSize, height: inputSize);
}

List<List<List<List<double>>>> buildInputTensor({required img.Image image}) {
  return List.generate(
    1,
    (_) => List.generate(
      image.height,
      (y) => List.generate(image.width, (x) {
        final pixel = image.getPixel(x, y);
        // Model graph performs MobileNet preprocessing internally; feed raw RGB.
        return [pixel.r.toDouble(), pixel.g.toDouble(), pixel.b.toDouble()];
      }),
    ),
  );
}
