# STACK: flutter - Flutter / Dart

## KEY: mobile
- Uzun listeler `ListView.builder`/`SliverList`; kararlı `Key`; mümkün olan her widget `const`.
- Durum yönetimi Riverpod, Bloc veya Provider (projede hangisi varsa; karıştırma); iş mantığı widget içinde değil.
- `SafeArea`, `MediaQuery`; platform ayrımı `Platform.isIOS`/`Theme.of(context).platform` tek yerde.
- `StreamSubscription`, `AnimationController`, `TextEditingController` `dispose()` içinde kapatılır; `async` sonrası `context` kullanmadan önce `mounted` kontrolü.
- Gizli veri `flutter_secure_storage`; yerel veri drift/sqflite/Isar/Hive.
- İncele: `pubspec.yaml`, `lib/` yapısı, router (go_router), `analysis_options.yaml`.

## KEY: uiux
- Token'lar `ThemeData`/`ColorScheme` + `ThemeExtension`; Material 3.

## KEY: qa
- `flutter_test` widget testleri, `integration_test`; mock için mocktail. Komut: `flutter test`.

## KEY: devops
- `flutter analyze`, `flutter test`, `flutter build apk|appbundle|ipa`; dağıtım Fastlane veya Codemagic.

## KEY: security
- API anahtarları koda gömülmez (`--dart-define` + sunucu tarafı proxy); release'te obfuscation.
