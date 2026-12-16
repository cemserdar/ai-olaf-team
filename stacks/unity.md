# STACK: unity - Unity (C#)

## KEY: architect
- Kod yalnızca `Assets/` (ve `Packages/`) altında derlenir; Assembly Definition (`.asmdef`) ile modüllere böl. Ayar ve oynanış verisi ScriptableObject'te.
- İncele: `ProjectSettings/ProjectVersion.txt` (sürüm), `Packages/manifest.json`, render hattı (URP/HDRP), sahne listesi.

## KEY: backend
- Oyun projesinde @backend = oyun mantığı ve sistemler (durum, kurallar, kayıt); sunucu/API yoksa bu rol.
- `Update` içinde `GetComponent`/`Find`/ayırma yok; referansları `Awake`'te önbelleğe al. Kural kodu MonoBehaviour dışında (saf C#) ki Edit Mode testte koşsun.
- Kayıt `Application.persistentDataPath` altında; sürüm alanı.

## KEY: frontend
- Oyun projesinde @frontend = sahneler ve oyun içi arayüz (menü, HUD, ekranlar).
- UI Toolkit (UXML/USS) ya da UGUI Canvas (projede hangisi varsa); metin Localization paketiyle. Canvas'ları sık değişen ve sabit olarak ayır.

## KEY: qa
- Unity Test Framework: Edit Mode / Play Mode testleri `Assets/Tests/` altında; komut satırı `-batchmode -runTests -testPlatform EditMode`.

## KEY: devops
- `Library/`, `Temp/`, `Logs/`, `obj/` commit edilmez; büyük ikili varlıklar için Git LFS. CI: game-ci/unity-builder ve unity-test-runner.
