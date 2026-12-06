# Addendum: Deployment dengan Docker di GitHub (tanpa VM Ubuntu)

Dokumen ini menggantikan bagian yang berkaitan dengan VM pada `PANDUAN_PRAKTIKUM_CICD.md`, sesuai arahan dosen:

1. Seluruh modul dikerjakan di GitHub.
2. Arsitektur memakai Docker. Bagian 6 dan 10 (VM Ubuntu dan self-hosted runner) diabaikan.

## 1. Peta perubahan

| Bagian modul asli | Status |
|---|---|
| 1–5, 7–9 (teori, Git, Python, repo, test lokal) | Tetap |
| 6 (VM Ubuntu) dan 10 (self-hosted runner) | **Diabaikan** |
| 11 (workflow), 12 (deploy pertama), 15 (rollback) | **Diganti** oleh dokumen ini |
| 13, 14 (eksperimen gagal), 16 (Git), 17 (keamanan), 18 (troubleshooting) | Tetap, dengan penyesuaian di bawah |
| 19–21 (tugas, rubrik, pertanyaan) | Tetap, bukti disesuaikan |

## 2. Arsitektur

```text
git push main
   |
   v
GitHub Actions
   |
   +-- job validate : Black -> Flake8 -> unittest
   |        | gagal -> pipeline berhenti, deploy dilewati
   v        | lulus
   +-- job deploy (needs: validate, hanya branch main)
            |
            +-- docker build   -> image berisi dags/ src/ data/
            +-- smoke test     -> cek file + jalankan DAG di dalam container
            +-- tag current/previous
            +-- docker push    -> GitHub Container Registry (ghcr.io)
            +-- verify         -> pull current, cek commit, jalankan DAG
```

Padanan dengan desain VM:

| Desain VM | Desain Docker |
|---|---|
| `releases/<commit>-<run-id>/` | tag image `<commit12>-<run-id>` (permanen) |
| symlink `current` | tag image `current` |
| symlink `previous` | tag image `previous` |
| rollback = ubah symlink | rollback = tukar tag `current` dan `previous` |
| user `ghrunner`, bukan root | user `dagrunner` (UID 10001) di dalam image |
| self-hosted runner | runner GitHub-hosted `ubuntu-latest` |

Runner GitHub bersifat sementara, sehingga folder atau container di dalamnya hilang setelah run selesai. Karena itu status release disimpan di registry (GHCR), bukan di disk runner.

## 3. File yang ditambah atau diubah

| File | Fungsi |
|---|---|
| `Dockerfile` | Image `python:3.11-slim`, menyalin `dags/`, `src/`, `data/`, berjalan sebagai non-root |
| `.dockerignore` | Menjaga image tetap kecil (tanpa tests, scripts, .git) |
| `.github/workflows/ci-cd.yml` | Job `deploy` kini di `ubuntu-latest`, membangun dan mendorong image |
| `.github/workflows/rollback.yml` | Workflow manual untuk rollback |
| `scripts/deploy.sh` | Build, smoke test, atur `previous`/`current`, push |
| `scripts/rollback.sh` | Tukar `current` dan `previous`, verifikasi, push |

## 4. Langkah pengerjaan

### Langkah 1: Persiapan lokal (bagian 5 modul asli)
Pasang Git dan Python 3.11. Docker Desktop **tidak wajib**, karena build dan deploy berjalan di GitHub. Docker lokal hanya dipakai jika kamu ingin mencoba `docker build` sendiri.

### Langkah 2: Buat repository dan push (bagian 7 modul asli)
Buat repository `cicd-dag-sales-practicum`, ekstrak proyek, lalu:

```bash
cd cicd-deployment-practicum
git init
git branch -M main
git add .
git commit -m "Initial commit: CI/CD DAG sales practicum (Docker)"
git remote add origin https://github.com/USERNAME/cicd-dag-sales-practicum.git
git push -u origin main
```

### Langkah 3: Tes lokal (bagian 8 modul asli)

```bash
python3 -m venv .venv
source .venv/bin/activate        # Windows PowerShell: .\.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
black --check .
flake8 .
python -m unittest discover -s tests -v
python -m dags.sales_daily_dag
```

Hasil yang benar: 4 test OK, dan ringkasan 3 tanggal. Total omzet **Rp351.000**.

### Langkah 4: Amati deployment pertama
Push di Langkah 2 sudah memicu workflow. Buka tab **Actions**, pilih run `CI-CD-DAG`, dan pastikan:

1. Job `validate` hijau (Black, Flake8, unit test).
2. Job `deploy` hijau. Pada log akan muncul `Belum ada release sebelumnya (deployment pertama)` dan `Deployment berhasil`.
3. Di halaman utama repository, bagian kanan **Packages**, ada package berisi tag `current` dan `<commit12>-<run-id>`.

Bukti verifikasi (pengganti bagian 12.1) adalah log step **Verify deployed release**. Isinya daftar file di dalam image dan keluaran DAG.

### Langkah 5: Eksperimen kegagalan (Praktik 7 dan 8)
Tambahkan `unused_variable = 123` ke salah satu file Python, lalu commit dan push. Hasil yang benar:
- `validate` merah di step Flake8.
- `deploy` berstatus **skipped**.
- Tag `current` di Packages tidak berubah (cek commit pada label atau waktu push).

Perbaiki kodenya, lalu push lagi. Lakukan hal sama untuk unit test gagal (ubah nilai `351000` di test, lalu kembalikan).

### Langkah 6: Tugas C (fungsi baru)
Tambahkan fungsi rata-rata nilai transaksi di `src/sales_transform.py`, misalnya `average_order_value(rows)`, beserta minimal 2 test. Jalankan `black .`, `flake8 .`, dan test lokal sebelum push.

### Langkah 7: Tugas D (rollback)
1. Pastikan sudah ada **dua deployment sukses** (Langkah 4 dan Langkah 6 sudah cukup).
2. Di GitHub: **Actions → Rollback-DAG → Run workflow** (branch `main`).
3. Pada log step **Rollback**, bagian "Sebelum rollback" dan "Rollback selesai" menampilkan commit `current` dan `previous` sebelum dan sesudah. Keduanya tertukar. Screenshot ini adalah bukti rollback.
4. Menjalankan rollback sekali lagi akan menukar kembali.

## 5. Penyesuaian jawaban dan bukti

- **Pertanyaan 9:** pada praktikum ini hanya ada runner GitHub-hosted. Perbandingan dengan self-hosted dijawab secara konseptual.
- **Pertanyaan 10:** least privilege diterapkan lewat `USER dagrunner` di image, dan lewat `permissions:` minimum di workflow (`contents: read`, `packages: write` hanya pada job yang perlu).
- **Pertanyaan 13:** commit terhubung ke release lewat label image `org.opencontainers.image.revision` dan nama tag `<commit12>-<run-id>`.
- **Pertanyaan 15:** rollback berbasis tag hanya memindahkan penunjuk image. Ia tidak mengembalikan data, konfigurasi, atau efek samping yang sudah terjadi, dan hanya mengingat satu release ke belakang.
- **Bukti kumpulan:** ganti screenshot "struktur direktori target" dengan screenshot tab **Packages** (daftar tag) dan log step Verify.

## 6. Troubleshooting khusus Docker/GHCR

| Gejala | Penyebab | Solusi |
|---|---|---|
| `denied: permission_denied: write_package` | Job tidak punya izin atau package belum terhubung ke repo | Pastikan blok `permissions: packages: write` ada. Jika package sudah ada tapi tak terhubung, buka halaman package → **Package settings → Manage Actions access**, tambahkan repo dengan peran Write |
| `repository name must be lowercase` | Nama image memakai huruf besar | Sudah ditangani step "Set image name" (`${GITHUB_REPOSITORY,,}`) |
| Rollback gagal: "Release sebelumnya tidak ditemukan" | Baru satu deployment yang berhasil | Lakukan satu deploy sukses lagi |
| Workflow Rollback tidak muncul di tab Actions | File belum ada di branch default | Pastikan `.github/workflows/rollback.yml` sudah di-push ke `main` |
| Job deploy skipped | Validasi gagal, atau bukan branch `main` | Buka log `validate` |

## 7. Apa yang sudah diuji, dan apa yang belum

**Sudah diuji di lingkungan saya:** Black, Flake8, dan 4 unit test lulus. Sintaks YAML dan shell valid. Pada Docker nyata, `deploy.sh` dua kali dan `rollback.sh` dua kali berjalan benar: `previous` terisi, `current` dan `previous` tertukar bolak-balik, error tertangani saat belum ada `previous`, dan image berjalan sebagai non-root.

**Belum bisa diuji di sini:** push dan pull ke GHCR dan eksekusi di runner GitHub, karena butuh repository dan token milikmu. Image dasar `python:3.11-slim` juga tidak bisa diunduh dari lingkungan saya, jadi pengujian memakai image dasar lokal pengganti. Kedua hal itu baru terbukti saat kamu menjalankannya di GitHub pada Langkah 4.
