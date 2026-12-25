# HomeTube

تطبيق أندرويد أصلي بنظام Flutter لعرض الفيديوهات وإدارة المحتوى والقنوات.

## الميزات
- صفحة رئيسية مع تصنيفات الفيديوهات
- مشاهدة الفيديو مع دعم HLS عبر Chewie
- إدارة القنوات والمكتبة
- تسجيل دخول للخادم (حساب / كود إقران / ضيف)
- مسح وعرض رموز QR
- لوحات الإدارة وإحصائيات الآباء
- دعم اللغة العربية واتجاه RTL

## البناء
```bash
flutter pub get
flutter build apk --release
```

## مسار ملف APK الناتج
```
build/app/outputs/flutter-apk/app-release.apk
```

## GitHub Actions
يتم بناء التطبيق تلقائياً عند كل عملية دفع إلى الفرع `main` عبر ملف `.github/workflows/android-build.yml`.