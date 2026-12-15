# STACK: android - Android (Kotlin, Jetpack Compose)

## KEY: mobile
- UI Jetpack Compose; listeler `LazyColumn` + `key`; durum `ViewModel` + `StateFlow`, `collectAsStateWithLifecycle()`.
- Coroutine'ler `viewModelScope`/`lifecycleScope` içinde; I/O `Dispatchers.IO`; `GlobalScope` yok.
- DI Hilt veya Koin (projede hangisi varsa); yerel veri Room, ayarlar DataStore.
- Kenardan kenara: `WindowInsets`/`enableEdgeToEdge()`.
- İncele: `build.gradle(.kts)`, `AndroidManifest.xml`, `libs.versions.toml`, modül yapısı.

## KEY: uiux
- Token'lar Material 3 `MaterialTheme` (colorScheme, typography, shapes).

## KEY: qa
- JUnit + MockK + Turbine; UI testleri Compose test kuralları. Komut: `./gradlew test connectedAndroidTest`.

## KEY: devops
- `./gradlew lint test assembleRelease|bundleRelease`; imzalama anahtarı CI gizli bilgisi olarak.

## KEY: security
- Gizli veri EncryptedSharedPreferences/Keystore; release'te R8 küçültme.
