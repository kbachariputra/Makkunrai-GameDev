# Makkunrai-GameDev
Repositori game "Makkunrai" untuk memenuhi tugas proyek mata kuliah Game Application Development.
Anggota Kelompok:
- Kasyful Haq B.
- Rasendriya Andhika
- Futih Millati Addinillah
- Hanif Ahmad Syauqi
- Muhammad Naufal Arbanin

## Kebutuhan

- **Godot 4.7.1 stable**, versi standar (bukan versi .NET). Seluruh anggota tim harus memakai versi yang persis sama, karena versi Godot yang berbeda menulis ulang file scene dengan cara yang berbeda.
- **Git**

## Instalasi dan menjalankan dari source

1. Unduh Godot 4.7.1 dari [godotengine.org](https://godotengine.org/download/archive/). Versi lama ada di bagian "Archive". Godot tidak perlu diinstal, cukup ekstrak lalu jalankan.
2. Clone repository:
   ```bash
   git clone https://github.com/kbachariputra/Makkunrai-GameDev.git
   ```
3. Buka Godot, klik **Import**, lalu pilih file `project.godot` di dalam folder hasil clone.
4. Tunggu proses import pertama selesai. Godot membuat ulang folder `.godot/` di komputer masing-masing, dan folder itu tidak disimpan di Git.
5. Tekan **F5** untuk menjalankan game. Game dimulai dari menu utama.

## Memainkan hasil build

Jika kamu diberi build (file zip atau unduhan rilis):

1. Ekstrak foldernya. Simpan file `.exe` dan `.pck` di folder yang sama.
2. Jalankan `Makkunrai.exe`.

## Mengekspor game dari editor

1. Buka proyek di Godot 4.7.1.
2. Buka **Editor → Manage Export Templates** lalu klik **Download and Install**. Langkah ini butuh koneksi internet dan hanya perlu dilakukan sekali untuk setiap versi Godot.
3. Buka **Project → Export**, klik **Add...**, lalu pilih **Windows Desktop**. Platform lain caranya sama, tetapi membutuhkan template dan pengaturan masing-masing.
4. Atur **Export Path**, misalnya `build/Makkunrai.exe`.
5. Biarkan **Export With Debug** dalam keadaan mati untuk build final.
6. Opsional: aktifkan **Embed PCK** pada Binary Format agar hasilnya berupa satu file `.exe`.
7. Klik **Export Project**.
8. Uji game hasil ekspor dengan menjalankan `.exe` di luar editor, lalu zip foldernya untuk dibagikan.

Catatan:

- `export_presets.cfg` tercantum di `.gitignore`, jadi setiap orang membuat preset ekspornya sendiri.
- Jangan commit folder `build/`. Tambahkan ke `.gitignore` jika belum ada.

## Kontrol

### Di dalam dunia game

| Aksi | Tombol |
| --- | --- |
| Bergerak | `W` `A` `S` `D` |
| Interaksi (berbicara, melanjutkan dialog, mengambil item, membuka etalase, memakai pintu) | `E` |
| Buka atau tutup inventaris | `B` |
| Pilih slot hotbar 1 sampai 4 | `1` `2` `3` `4` |
| Skill check: hentikan jarum di zona hijau | `Space` |

### Di menu inventaris dan etalase

| Aksi | Tombol |
| --- | --- |
| Memindahkan pilihan | `W` `A` `S` `D` |
| Konfirmasi, ambil, atau serahkan item yang dipilih | `Enter` (atau `Space` di etalase) |
| Tutup etalase | `Esc` |
| Tutup inventaris | `B` |

## Kontribusi

Alur kerja tim (tiket Jira, branch, commit, dan pull request) dijelaskan di [CONTRIBUTING.md](CONTRIBUTING.md).

## Gambaran folder

| Folder | Isi |
| --- | --- |
| `assets/` | Gambar, audio, dan font |
| `scenes/` | Peta, entitas, dan scene UI beserta skripnya |
| `scripts/autoload/` | Manager global (objective, inventaris, sanity, checkpoint, dan lainnya) |
| `resources/` | File data item dan objective |
