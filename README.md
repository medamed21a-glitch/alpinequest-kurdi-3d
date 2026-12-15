# alpinequest_kurdi_3d

AlpineQuest Kurdî 3D, Sorani (ckb) varsayılan Kürtçe arayüzlü 3D
navigasyon ve coğrafi veri uygulamasıdır.

## Taybetmendî

- WebView içindeki MapLibre GL JS ile 3D terrain, hillshade ve eğimli harita
- GPS konumu, pusula ve GPS iz kaydı
- GPX/KML/GeoJSON/CSV içe aktarma ve GPX/KML/CSV dışa aktarma
- Waypoint oluşturma, düzenleme ve silme
- İz listesi, mesafe istatistiği ve zaman kaydırıcısı
- Çevrimdışı bölge listesi (tile indirme henüz desteklenmiyor)
- Sorani, Kurmanji ve İngilizce destekli RTL arayüz

## Derxistin

```sh
flutter pub get
flutter analyze
flutter build apk --release
```

GitHub Actions `main` veya `master` dalındaki değişikliklerde APK
derler ve `alpinequest-kurdi-apk` adıyla artifact olarak yükler.
