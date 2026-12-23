# GT Profit Tracker

Aplikasi Flutter Android untuk mencatat aset, modal, transaksi, dan profit Growtopia.

## Fitur
- Dashboard saldo WL, DL, BGL dan total aset.
- Inventaris item dengan jumlah, harga modal rata-rata, dan estimasi harga pasar.
- Transaksi beli/jual yang memperbarui saldo dan inventaris.
- Profit terealisasi dari penjualan.
- Laporan harian, mingguan, dan bulanan.
- Data tersimpan lokal di perangkat menggunakan SharedPreferences.

## Menjalankan
1. Instal Flutter SDK dan Android Studio/Android SDK.
2. Ekstrak folder proyek.
3. Jalankan `flutter pub get`.
4. Jalankan `flutter run` atau buat APK dengan `flutter build apk --release`.
5. APK hasil build berada di `build/app/outputs/flutter-apk/app-release.apk`.

## Konversi
1 DL = 100 WL, 1 BGL = 100 DL = 10.000 WL.
Semua kalkulasi internal memakai WL. Harga pasar adalah estimasi manual yang kamu masukkan,
bukan harga pasar live dari Growtopia.

## Catatan
Data hanya disimpan di perangkat. Ekspor/cloud backup belum disertakan.

## Fitur simulasi investasi
- Pembelian item dengan nama yang sama digabung ke inventaris.
- Modal rata-rata dihitung secara tertimbang berdasarkan jumlah dan harga beli.
- Setiap pembelian tetap tersimpan sebagai baris transaksi tersendiri.
- Tombol Simulasi jual menghitung hasil dan estimasi profit tanpa mengubah data.
- Tombol Catat penjualan mengonfirmasi transaksi dan memperbarui saldo/stok.
