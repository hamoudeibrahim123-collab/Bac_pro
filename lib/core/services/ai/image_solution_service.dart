class ImageSolutionService {
  const ImageSolutionService();

  Future<String> extractAndExplain(String imagePath) async {
    throw UnsupportedError(
      'تحليل الصور يحتاج OCR/vision provider أصلياً. لم يتم اختلاق قراءة للصورة.',
    );
  }
}
