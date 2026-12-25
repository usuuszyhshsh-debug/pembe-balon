# Pembe Balon

Pembe Balon, eski kaya ve hazine toplama oyunlarından esinlenen özgün bir 2D mağara bulmacasıdır. Godot 4.8 ile geliştirilmektedir.

## İlk oynanabilir sürüm
- Pembe balonu WASD veya yön tuşlarıyla hareket ettir.
- Telefonda ekrandaki yön tuşlarını kullan.
- Toprağı kazarak ilerle.
- Düşen kayalardan kaçın; yatayda önündeki boşluğa itebilirsin.
- Tüm şekerleri topla ve çıkış kapısına ulaş.
- Her bölümde taşlar daha hızlı düşer ve daha fazla şeker gerekir.

## Geliştirme
- Motor: Godot 4.8 stable
- Dil: GDScript
- Hedef: Android APK
- Android mimarisi: arm64-v8a
- İnternet izni: Gerekmiyor

Main dalına her gönderimde veya Actions sekmesinden elle başlatıldığında GitHub Actions Android APK üretmeyi dener. Başarılı derlemede APK, Actions artifact olarak eklenir ve herkese açık bir deneme sürümü olarak GitHub Releases bölümüne yüklenir.

Bu ilk APK debug imzalı test sürümüdür; Google Play yayını için hazırlanmış imzalı mağaza paketi değildir.

## Kontroller
| Eylem | Kontrol |
|---|---|
| Yukarı | W / Yukarı ok / ekrandaki yukarı tuşu |
| Aşağı | S / Aşağı ok / ekrandaki aşağı tuşu |
| Sol | A / Sol ok / ekrandaki sol tuşu |
| Sağ | D / Sağ ok / ekrandaki sağ tuşu |
| Yeniden başlat | Oyun bitince R veya ekrana dokun |

Bu depo ilk oynanabilir prototipi içerir. Gerçek telefonda açılış ve dokunmatik testleri yapılmadan test edildi olarak işaretlenmez.
