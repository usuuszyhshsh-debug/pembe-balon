# Pembe Balon

Godot 4.8 ile geliştirilen, kazılabilir mağarada geçen özgün 2D Android oyunudur.

## Oynanış
- Her bölümün oynanabilir iç alanındaki bütün kareler başlangıçta kazılabilir toprakla kaplıdır; önceden açılmış tünel veya boş oda yoktur.
- Pembe balon hareket ettiği karedeki toprağı kazarak ilerler.
- Şekerler, kayalar ve çıkış kapısı toprağın üzerinde görünen nesneler olarak yerleştirilir; bunlar toprağın altında boşluk oluşturmaz.
- Kayalar, oyuncunun kazıp boşalttığı hücrelere düşer.
- Kaya balona değerse bölüm yeniden başlar.
- Bütün şekerler toplandığında çıkışa girilebilir.

## Bölümler
- Her bölümde bütün oynanabilir alan yeniden toprakla doldurulur.
- Başlangıç ve çıkış noktaları dört farklı köşe arasında değişir.
- Şeker ve kaya konumları bölüm numarasına göre farklı oluşturulur.
- Bölüm sayısı sınırlı değildir; sonraki bölümler farklı yerleşimlerle üretilir.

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
- Mimari: arm64-v8a
- İnternet bağlantısı: Gerekmiyor

main dalına gönderilen değişiklikler GitHub Actions ile Android APK olarak derlenir ve başarılı olduğunda herkese açık GitHub Releases sürümüne yüklenir. APK debug imzalı test sürümüdür; gerçek telefonda oynanış testi gerekir.
