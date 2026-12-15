# STACK: ios - iOS (Swift, SwiftUI)

## KEY: mobile
- UI SwiftUI; listeler `List`/`LazyVStack`, `Identifiable` modeller; durum `@Observable` (iOS 17+) veya `ObservableObject`.
- Eşzamanlılık Swift Concurrency (`async/await`, `Task`, `@MainActor` UI güncellemeleri); görev iptali `.task` ile otomatik.
- Yerel veri SwiftData/Core Data; gizli veri Keychain.
- İncele: `*.xcodeproj`/`Package.swift`, hedefler ve şemalar, `Info.plist`.

## KEY: uiux
- Token'lar Asset Catalog renkleri + özel `ShapeStyle`/`Font` uzantıları; Dynamic Type desteği.

## KEY: qa
- XCTest veya Swift Testing; UI testleri XCUITest. Komut: `xcodebuild test -scheme <Şema>`.

## KEY: devops
- `xcodebuild` + Fastlane (match ile imzalama); dağıtım TestFlight.

## KEY: security
- ATS açık; Keychain erişim düzeyi en kısıtlı seçenek.
