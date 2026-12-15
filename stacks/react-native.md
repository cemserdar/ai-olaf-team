# STACK: react-native - React Native / Expo

## KEY: mobile
- Büyük listelerde `ScrollView` yasak; `FlatList`/`FlashList` + `keyExtractor`, gerekirse `getItemLayout`, öğe bileşeni `memo`.
- Güvenli alan `react-native-safe-area-context`; klavye `KeyboardAvoidingView` veya `react-native-keyboard-controller`.
- Platform ayrımı `Platform.select()` veya `.ios.tsx`/`.android.tsx`.
- Navigasyon Expo Router veya React Navigation (projede hangisi varsa), tipli rota parametreleri.
- Gizli veri `expo-secure-store` (düz AsyncStorage değil); offline veri SQLite/WatermelonDB/MMKV.
- İncele: `app.json`/`app.config.*`, `eas.json`, `package.json` (expo, react-native).

## KEY: uiux
- Token'lar tema nesnesi veya NativeWind/Tamagui teması; dokunma alanı en az 44x44.

## KEY: qa
- Jest + React Native Testing Library; E2E Maestro veya Detox.

## KEY: devops
- `npx expo-doctor`, `eas build --profile <development|preview|production>`; OTA güncellemeler `eas update`.

## KEY: security
- Sırlar `app.config` içine gömülmez (`EXPO_PUBLIC_` değişkenleri herkese açıktır).
