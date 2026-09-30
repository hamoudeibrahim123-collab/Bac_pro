import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/core/services/ai/image_solution_service.dart';

void main() {
  const service = ImageSolutionService();

  test('supports common image formats', () {
    expect(service.supportsPath('question.png'), isTrue);
    expect(service.supportsPath('question.JPG'), isTrue);
    expect(service.supportsPath('question.jpeg'), isTrue);
    expect(service.supportsPath('question.webp'), isTrue);
  });

  test('rejects unsupported image formats', () {
    expect(service.supportsPath('question.pdf'), isFalse);
    expect(service.supportsPath('question.gif'), isFalse);
    expect(service.supportsPath('question.txt'), isFalse);
  });
}
