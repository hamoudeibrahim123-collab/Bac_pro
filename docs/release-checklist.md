# قائمة جاهزية الإصدار

## قبل الإصدار

- [ ] تشغيل CI حتى ينجح التحليل والاختبارات.
- [ ] ضبط أسرار توقيع Android الأربعة في GitHub Actions.
- [ ] ضبط متغيرات `BAC_PRO_API_URL` و`GOOGLE_WEB_CLIENT_ID` عند الحاجة.
- [ ] اختبار تسجيل الدخول وتدوير refresh token.
- [ ] اختبار مسار onboarding على جهاز Android صغير/داكن واختيار العلمي والأدبي والتأكد من ظهور زر التالي فعلياً.
- [ ] تثبيت APK الجديد والتأكد من رقم الإصدار/البناء قبل اختبار الإصدار، لتجنب اختبار APK قديم.
- [ ] اختبار الدراسة بدون شبكة.
- [ ] اختبار نموذج GGUF على جهاز Android حقيقي.
- [ ] اختبار الميكروفون ومنح صلاحية التسجيل.
- [ ] اختبار OCR على صور واضحة؛ ميزة ML Kit الحالية موجهة للخطوط التي يدعمها المحرك، لذلك يجب التحقق من لغة المادة على الجهاز.
- [ ] اختبار استعادة الامتحان بعد إغلاق التطبيق.
- [ ] التحقق من عدم وجود توقيع Debug في APK/AAB.
- [ ] أرشفة SHA-256 للـ APK/AAB المنشور.

## ملاحظات

الصوت يعتمد على خدمات التعرف/النطق المتاحة على الجهاز، بينما OCR يعتمد على ML Kit على Android/iOS. الذكاء التوليدي يبقى محلياً عبر نموذج GGUF الموجود في التطبيق.


## Production hardening gates
- [ ] Run Alembic migrations successfully against a production-like PostgreSQL instance before API startup.
- [ ] Verify API health reports database readiness and preserve request IDs in logs.
- [ ] Verify Android APK/AAB installation on devices enforcing 16 KB native page alignment.
- [ ] Verify full backup/restore including curriculum files and supported local preferences.
- [ ] Verify offline curriculum retrieval against a large corpus using the SQLite FTS5 index.
