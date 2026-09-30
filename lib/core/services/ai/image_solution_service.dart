class ImageSolutionService {
  const ImageSolutionService();

  Future<String> extractAndExplain(String imagePath) async {
    throw UnsupportedError(
      'تحليل الصور يحتاج OCR/vision provider أصلياً. لم يتم اختلاق قراءة للصورة.',
    );
  }

  bool supportsPath(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp');
  }
}
