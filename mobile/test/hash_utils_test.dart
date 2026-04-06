import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_leaf_disease_detector/core/utils/hash_utils.dart';

void main() {
  test('sha256OfString returns expected digest', () {
    final hash = sha256OfString('hello');
    expect(
      hash,
      '2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824',
    );
  });
}
