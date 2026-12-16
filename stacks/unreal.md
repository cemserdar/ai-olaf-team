# STACK: unreal - Unreal Engine (C++ / Blueprint)

## KEY: architect
- Modüller `Source/<Modül>/`; içerik `Content/`. Performans gerektiren ve çekirdek mantık C++'ta, ayar ve akış Blueprint'te; Blueprint'ten C++'a bağımlılık yönü tek.
- İncele: `*.uproject` (motor sürümü, eklentiler), `Config/Default*.ini`, `Source/*.Build.cs`.

## KEY: backend
- Oyun projesinde @backend = oyun mantığı ve sistemler (durum, kurallar, kayıt); sunucu/API yoksa bu rol.
- `UPROPERTY`/`UFUNCTION` makroları ve çöp toplayıcı kuralları; ham işaretçi yerine `TObjectPtr`/`TWeakObjectPtr`. Tick'i gereksiz yere açma.
- Çok oyunculuda sunucu yetkili; replikasyon kurallarına uy.

## KEY: frontend
- Oyun projesinde @frontend = sahneler ve oyun içi arayüz (menü, HUD, ekranlar).
- UMG widget hiyerarşisi sığ; veri bağlama ve olay odaklı güncelleme, her kare `Tick` ile değil. Metin `FText`/`LOCTEXT` ile.

## KEY: qa
- Automation testleri `Source/<Modül>/Private/Tests/`; komut satırında `-ExecCmds="Automation RunTests <filtre>" -nullrhi -unattended`.

## KEY: devops
- `Binaries/`, `Intermediate/`, `Saved/`, `DerivedDataCache/` commit edilmez; varlıklar için Git LFS veya Perforce. Paketleme: RunUAT BuildCookRun.
