<div align="center">

# 🧾 Dijital Fiş — QR & OCR Tabanlı Fiş, Harcama ve Garanti Takip Sistemi

**Alışveriş fişlerini QR kod ve cihaz içi ML Kit OCR ile saniyeler içinde dijitalleştiren, harcama kategorilerini analiz eden ve ürün garanti sürelerini takip eden tam yığın (Full-Stack) mobil platform.**

![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B?style=flat-square&logo=flutter&logoColor=white)
![Node.js](https://img.shields.io/badge/Node.js-Express-339933?style=flat-square&logo=nodedotjs&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=flat-square&logo=postgresql&logoColor=white)
![ML Kit](https://img.shields.io/badge/Google_ML_Kit-OCR-4285F4?style=flat-square&logo=google&logoColor=white)

</div>

---

## ✨ Öne Çıkan Özellikler

- **📷 QR ve Akıllı OCR Tarama:** `mobile_scanner` ile e-Arşiv/mağaza QR kodlarını okuma ve `google_mlkit_text_recognition` ile fiziksel fişlerden tutar, tarih ve mağaza bilgisini otomatik ayrıştırma (`receipt_parser.dart`).
- **🔐 Kriptografik Fiş Doğrulama:** Backend tarafında QR imza doğrulama (`qrCrypto.js`), JWT kimlik doğrulama ve `Zod` şema kontrolü.
- **🛡️ Garanti Süresi Takibi:** Elektronik ve dayanıklı tüketim ürünlerine ait fişleri garanti cüzdanına dönüştürme, kalan gün sayacı ve bitiş uyarıları (`warranty_screen.dart`).
- **📊 Otomatik Kategori & Harcama Analizi:** Mağaza ve ürün kalemlerine göre otomatik harcama sınıflandırma (`categorizer.js`) ve dönemsel grafik panelleri (`analytics_screen.dart`).
- **💼 Paket & Üyelik Mimarisi:** Bireysel, Pro ve Kurumsal kullanım kotaları ve cüzdan yönetimi.

---

## 🗂️ Proje Yapısı

```text
dijital-fis/
├── backend/                # Node.js + Express + PostgreSQL + JWT + Zod REST API
│   ├── src/routes/         # auth, receipts, warranties, analytics uç noktaları
│   ├── src/utils/          # categorizer.js, qrCrypto.js
│   └── tests/              # Node test runner birim/entegrasyon testleri
└── mobile/                 # Flutter (Dart) Mobil & Masaüstü Uygulaması
    └── lib/
        ├── models/         # Fiş ve garanti veri modelleri
        ├── screens/        # Tarama, Fiş Listesi, Garanti, Analiz ve Profil ekranları
        └── services/       # OCR fiş ayrıştırıcı ve yerel cüzdan servisi
```

---

## 🚀 Kurulum ve Çalıştırma

### 1. Backend API
```bash
cd backend
npm install
npm run dev
```

### 2. Testleri Çalıştırma
```bash
cd backend
npm test
```

### 3. Flutter Mobil Uygulama
```bash
cd mobile
flutter pub get
flutter run
```
