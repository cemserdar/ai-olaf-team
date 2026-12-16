# STACK: godot - Godot (GDScript / C#)

## KEY: architect
- Sahne ağacı ve sinyaller: üst düğüm alt düğümü çağırır, alt düğüm üste sinyalle konuşur ("call down, signal up"). Autoload yalnızca gerçekten global durum için.
- Oynanış değerleri veride (Resource `.tres`, JSON ya da veri betiği); koda sabit gömülmez.
- İncele: `project.godot` (sürüm, autoload, ana sahne, render), `export_presets.cfg`, kod kökü (`scripts/`, `src/` ya da `res://` altı).

## KEY: backend
- Oyun projesinde @backend = oyun mantığı ve sistemler (durum, kurallar, kayıt); sunucu/API yoksa bu rol.
- GDScript'te statik tip (`var x: int`, `-> void`); `class_name` çakışmasına dikkat. Kural kodu düğümden bağımsız (saf fonksiyon / Resource) ki başsız testte koşsun.
- `_process` içinde her kare yeni nesne, doku ya da düğüm üretme; önbelleğe al. Zaman `delta` ile.
- Kayıt `user://` altında (ConfigFile/JSON); sürüm alanı ve bozuk dosya için güvenli dönüş.

## KEY: frontend
- Oyun projesinde @frontend = sahneler ve oyun içi arayüz (menü, HUD, ekranlar).
- Arayüz `Control` düğümleri ve `Container`'larla; çözünürlük `display/window/stretch` ayarına göre. Metin `tr()` ya da projenin çeviri katmanıyla, sabit dize yok.
- Görünmeyen ya da örtülü bir öğenin zamanlayıcısı/animasyonu durumu ilerletmemeli (örtü açıkken akış durur).
- Kodla kurulan düğümleri `queue_free()` ile kaldır; `Tween` ve sinyal bağlantılarını düğümle birlikte sonlandır.

## KEY: qa
- Başsız test: `godot --headless --path . --script <test>.gd` (SceneTree betiği, sonunda `quit(0|1)`) ya da projede varsa GUT/gdUnit4. Önce projenin kendi test komutunu bul.
- Görsel değişiklikte ekran görüntüsü: `xvfb-run -a godot --path . --script <betik>` (Linux). "Ayrıştırma geçti" çalıştırma değildir; oynayarak doğrula.

## KEY: devops
- Dışa aktarma: `godot --headless --export-release "<ön ayar>" <çıktı>`; şablonlar Godot sürümüyle aynı olmalı. `.godot/` klasörü commit edilmez.

## KEY: refactor
- Büyük ekran betiklerini sistemlere böl (girdi, durum, çizim); değişikliği küçük ve yerel tut, sahne dosyalarını (`.tscn`) elle düzenlerken UID'leri koru.
