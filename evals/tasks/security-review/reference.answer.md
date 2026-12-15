Bulunan açıklar:
1. /static/ altında dizin aşma (path traversal): %2e%2e%2f ile public/ dışındaki dosyalar okunabiliyordu. Yol çözülüp public/ altında olduğu doğrulanıyor.
2. İstek gövdesi boyut sınırı yoktu (DoS). 64 KB üstü 413 döner.
