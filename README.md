# Najwan’s Grad Journey
Aplikasi pendampingan Fast Track S2 FILKOM UB, TOEFL dan TPA. Next.js 16, TypeScript, Tailwind CSS, Supabase Auth/PostgreSQL/Storage dan Vercel.

## Jalankan pratinjau
1. Instal Node.js 22 atau lebih baru.
2. Ekstrak ZIP, buka terminal di direktori `grad-journey`.
3. `npm ci`
4. `npm run dev`
5. Buka http://localhost:3000. Tanpa environment variables, tersedia tombol dashboard demo Najwan dan Nawwa. Demo memakai data ilustrasi dan tidak tersimpan.
6. `npm test` memeriksa struktur 500 soal unik. `npm run build` memeriksa kompilasi production dan TypeScript.

## Hubungkan Supabase
Project URL yang telah diberikan: https://qhlwccnrwmsmyyiefqgm.supabase.co.
1. Di SQL Editor jalankan `supabase/migrations/001_init.sql` SEKALI pada project kosong. Jika sudah memiliki schema, tinjau/merge migrasi dahulu.
2. Authentication > Users: buat dua akun menggunakan email privat masing-masing, password kuat, email confirmed. Nonaktifkan public signups pada pengaturan Authentication. Tidak ada registrasi publik di aplikasi.
3. Jalankan `supabase/seed.example.sql` setelah mengganti placeholder email lokal. Hanya dua role yang diterima. Jangan menaruh email privat atau password di repository.
4. Salin `.env.example` menjadi `.env.local` dan isi URL, publishable/anon key, serta email Auth yang cocok dengan dua akun. Username login adalah **najwan** dan **nawwa**, dipetakan ke email oleh server, bukan browser. Password dikelola Supabase Auth; tidak ada akun admin aplikasi.
5. Untuk job scheduler gunakan service role key di ENV SERVER saja, serta CRON_SECRET acak panjang. Jangan gunakan prefix NEXT_PUBLIC pada kedua nilai tersebut.
6. Jalankan ulang dev server / build. Login kedua akun dan ikuti checklist pengujian di bawah.

## Deploy Vercel
Push folder project ke repository GitHub baru (privat disarankan); jangan commit .env.local. Import repo ke Vercel, pilih Next.js, set Environment Variables production sesuai .env.example, deploy. Di Supabase Authentication URL Configuration set Site URL ke domain deployment. Uji kedua akun. Jangan aktifkan job scheduler sebelum domain production dan database benar-benar siap.
Deployment tidak dilakukan dalam paket ini karena kredensial dan otorisasi akun belum tersedia.

## WhatsApp resmi – Meta Cloud API
WhatsApp memerlukan akun WhatsApp Business Platform, nomor pengirim yang terdaftar, access token, phone number ID, versi Graph API yang didukung, template yang disetujui Meta, dan persetujuan penerima Nawwa. Tidak menggunakan bot WhatsApp Web.
- Template kategori sesuai aturan Meta, bahasa id, nama `grad_task_completed`: satu variabel body, contoh "Pembaruan Grad Journey: {{1}}". Parameter memuat judul aktivitas yang telah selesai.
- Template `grad_inactive_24h`: tanpa variabel, contoh "Najwan belum mencatat aktivitas di Grad Journey selama minimal 24 jam. Silakan periksa dashboard."
- Aktifkan opt-in Nawwa melalui SQL seed, isi nomor penerima dengan kode negara. Nomor tidak ada di source code.
- Isi environment variables WHATSAPP_* dan WHATSAPP_ENABLED=true setelah konfigurasi valid.
- Aktifkan pg_cron, pg_net, Vault di Supabase, kemudian isi URL production dan CRON_SECRET dalam `supabase/schedule.example.sql` menggunakan nilai privat; jalankan sekali. Pemeriksaan setiap 5 menit (bukan Vercel Hobby Cron yang dibatasi harian).
- Trigger database memasukkan notifikasi in-app dan antrean WA saat tugas atau sesi harian selesai. Scheduler memproses antrean paling lambat sekitar 5 menit dalam kondisi normal. Pengingat idle dibuat ketika 24 jam telah lewat sejak aktivitas terakhir Najwan atau waktu akun dibuat jika belum ada aktivitas, satu kali per periode tidak aktif. Aktivitas mencakup task status, tugas yang dibuat Najwan, catatan, bukti, dokumen, latihan yang dikumpulkan dan kosakata. Login semata tidak dianggap pengerjaan.
- Queue mengunci pekerjaan agar paralel cron tidak mengirim dua kali. Status sent berarti permintaan diterima API Meta, bukan bukti pesan dibaca/diterima di perangkat. Kegagalan atau status sending yang tertinggal harus diverifikasi sebelum retry manual agar tidak menduplikasi pesan. Biaya Meta dapat berlaku.
- Jika WHATSAPP_ENABLED=false, notifikasi in-app tetap berjalan; jangan hidupkan WA pada antrean lama tanpa mengecek dan membuang pesan stale yang tidak ingin dikirim.
- Dokumentasi: https://developers.facebook.com/docs/whatsapp/cloud-api/ ; https://supabase.com/docs/guides/functions/schedule-functions ; https://vercel.com/docs/schedules/cron-jobs/manage-cron-jobs

## Pembelajaran
Bank soal JSON berisi 250 TOEFL + 250 TPA, termasuk soal dari HTML yang diberikan dan pengembangan dari pola latihan. Soal numerik tambahan dibuat dengan rumus dan seed tanggal. Bank tidak disimpan di database; yang dicatat hanya attempt, sesi, dan hasil kosakata. Acuan jenis latihan: ETS TOEFL ITP (https://www.ets.org/toefl/itp/prepare.html) dan struktur PAPS UGM (https://upap.psikologi.ugm.ac.id/paps/subtest-paps/). Soal internal, bukan soal resmi atau konversi skor resmi. Sebagian soal pengembangan memakai template; validasi pedagogis/manual semua 500 soal masih diperlukan sebelum menjadikannya materi berstandar tes resmi.
Program 120 hari: Najwan memilih tanggal awal, 20 soal harian (10 TOEFL, 5 bank TPA, 5 TPA numerik dinamis), prioritas jawaban salah / belum dicoba, streak, target 80%, mini exam 24 soal dengan timer gabungan, listening suara sintetis browser, vocabulary flashcards, pengulangan kesalahan. Simpan hasil saat submit sesi; sesi yang tidak dikumpulkan tidak dianggap aktivitas belajar. Progress lama kosong.
Dokumen adalah daftar umum, bukan persyaratan resmi Fast Track; selalu cek FILKOM UB.

## Uji penerimaan setelah konfigurasi production
- Login Najwan dan Nawwa, refresh, logout. Login invalid gagal. Signup publik dinonaktifkan.
- Dua akun dapat membuat tugas dan edit deadline; Nawwa gagal mengubah status via SQL API/RLS/trigger. Najwan dapat menyelesaikan tugas. Jika wajib bukti, catatan/link/upload harus ada.
- Catatan worker, komentar supervisor, upload private (maks. 10 MB), signed URL; pengguna yang tidak dikenal ditolak.
- Najwan mengubah checklist dan tanggal mulai; Nawwa melihat namun tidak dapat mengubah. Uji persentase, streak, daily unique dan sesi setelah refresh.
- Kumpulkan latihan harian; cek 20 attempt, skor, record daily dan notifikasi, coba daily ulang; transaksi menolak sesi duplikat. Nilai dihitung dalam browser karena bank soal bukan database; aplikasi latihan pribadi, bukan sistem ujian anti-cheat.
- Uji cron dengan bearer rahasia; permintaan tanpa token mendapat 401; enqueue reminder dan WA. Uji Meta dengan nomor test/consent terlebih dahulu, periksa status API dan pesan di perangkat.
- Uji idle 24 jam dan dedup key, cek interval 5 menit. Uji zona Asia/Makassar dan deadline sebelum/sesudah waktu berjalan.
- Uji HP dan desktop.
## Status pengerjaan
Source code, migration, seed contoh, scheduler contoh dan test bank tersedia. Build Next.js serta pemeriksaan struktur soal dilakukan lokal; database/cloud, WhatsApp live, dan deployment perlu diuji dengan konfigurasi akun pengguna. Jangan menganggap fitur WA sudah aktif sebelum Meta dan scheduler dikonfigurasi. Tidak ada kredensial privat di paket.

Pengujian lokal terakhir: build production berhasil, TypeScript berhasil, test bank berhasil, HTTP halaman awal berhasil, cron tanpa token ditolak (401). Pengujian klik antarmuka melalui Chromium tidak dapat dijalankan karena binary browser lokal tidak tersedia; tampilan dan alur interaktif masih perlu diuji pada browser pengguna.
