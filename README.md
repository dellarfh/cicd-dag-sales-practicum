# Praktikum CI/CD & Deployment Workflow

Studi kasus: otomatisasi validasi dan deployment definisi DAG pemrosesan data penjualan.

## Isi proyek
- `dags/`: definisi DAG Python demonstrasi.
- `src/`: fungsi transformasi data.
- `data/`: dataset CSV latihan.
- `tests/`: unit test menggunakan `unittest`.
- `.github/workflows/ci-cd.yml`: pipeline GitHub Actions.
- `Dockerfile`: image target deployment (satu image = satu release).
- `.github/workflows/rollback.yml`: workflow rollback manual.
- `scripts/deploy.sh`: build, smoke test, dan push image ke GHCR dengan tag `current`/`previous`.
- `scripts/rollback.sh`: rollback dengan menukar tag `current` dan `previous`.

Ikuti `PANDUAN_PRAKTIKUM_CICD.md`, kecuali bagian 6 dan 10 (VM/runner) diabaikan dan bagian deployment/rollback diganti dengan `PANDUAN_DOCKER.md`.

> Catatan: DAG di proyek ini adalah representasi Python yang netral-platform, bukan DAG Apache Airflow. Tujuannya mempraktikkan alur CI/CD dan pemindahan file. Integrasi dengan platform orkestrasi tertentu memerlukan penyesuaian.
> Catatan: branch fitur untuk latihan Pull Request.