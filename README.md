# Pembe Balon

Pembe Balon, eski kaya ve hazine toplama oyunlarından esinlenen özgün bir 2D mağara kazma oyunudur. Godot 4.8 ile geliştirilmektedir.

## Oynanış
- Her bölümün mağarası büyük ölçüde kazılabilir toprakla kaplıdır.
- Pembe balon ilerlerken toprağı kazar.
- Toprak altındaki pembe şekerleri bulup toplar.
- Oyuncu toprağın altını kazdığında kayalar boşluğa düşer.
- Kaya balona değerse bölüm yeniden başlar.
- Bütün şekerler toplanınca çıkış kapısı açılır.
- Kapıya ulaşınca sonraki bölüme geçilir.

## Bölümler
- Her bölüm, bölüm numarasından üretilen farklı bir mağara düzenine sahiptir.
- Tünel yönleri, yan odalar, şekerlerin ve kayaların konumları bölümden bölüme değişir.
- Bölüm sayısında sabit bir üst sınır yoktur; yeni mağaralar bölüm numarasıyla yeniden üretilir.
- İlerleyen bölümlerde şeker sayısı ve kaya hızı artar.

## Kontroller
| Eylem | Kontrol |
|---|---|
| Yukarı | W / Yukarı ok / ekrandaki yukarı tuşu |
| Aşağı | S / Aşağı ok / ekrandaki aşağı tuşu |
| Sol | A / Sol ok / ekrandaki sol tuşu |
| Sağ | D / Sağ ok / ekrandaki sağ tuşu |
| Yeniden başlat | Oyun bitince R veya ekrana dokun |

## Teknik
- Motor: Godot 4.8 stable
- Dil: GDScript
- Hedef: Android APK
- Android mimarisi: arm64-v8a
- İnternet izni: Gerekmiyor

main dalına her gönderimde GitHub Actions Android APK derlemesini başlatır. Başarılı derlemede APK, Actions artifact olarak eklenir ve herkese açık test sürümü olarak GitHub Releases bölümüne yüklenir.

Bu sürüm debug imzalı test APK'sıdır. Gerçek telefonda oynanış testi yapılmadan mağaza sürümü olarak kabul edilmemelidir.
