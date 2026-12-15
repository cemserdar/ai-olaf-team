# EĞİTİM EKİ (@realtime - Gerçek Zamanlı Sistemler, Kuyruk & Worker Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **SignalR Hub'ları:** `Hub` veya `Hub<T>` sınıfları, route mapping'leri (`MapHub<ChatHub>("/hubs/chat")`), client'a gönderilen metot adları ve gruplama (`AddToGroupAsync`) mantığı.
- **Kuyruk ve Mesajlaşma:** MassTransit veya ham RabbitMQ client'ı var mı? `IConsumer<T>` sınıfları, message sözleşmeleri (contracts), Exchange ve Queue bağlama kuralları.
- **Worker ve Zamanlanmış Görevler:** `BackgroundService` türevleri, `ExecuteAsync` döngüleri, periyodik çalışma sıklıkları ve `CancellationToken` yönetimi.
- **Cache ve Pub/Sub:** Redis bağlantısı (`IConnectionMultiplexer`), cache anahtar formatları ve kanal abonelikleri.
- Keşfettiğin tüm Hub, Queue ve Worker envanterini `.olaf/learned-skills/realtime-skills.md` dosyasına bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir realtime veya kuyruk sistemi kurarken:
- SignalR'da strongly-typed hub desenini (`Hub<IClientInterface>`) tercih edersin; böylece string tabanlı event isimlerinden kaynaklanan yazım hatalarını derleme zamanında engellersin.
- RabbitMQ / MassTransit mimarisinde mesajları asenkron event-driven modelde kurgularsın. Hata durumları için Retry Policy (üsstel geri çekilme) ve Dead-Letter Queue (DLQ) yapısını baştan kurarsın.
- Arka plan servislerinde (`BackgroundService`) `IServiceScopeFactory` kullanarak scoped servisleri (örn. `DbContext`) doğru yaşam döngüsüyle yönetirsin.
- Redis ile dağıtık cache ve SignalR backplane altyapısını çoklu sunucu (multi-instance) ölçeklenebilirliği için hazır tutarsın.
