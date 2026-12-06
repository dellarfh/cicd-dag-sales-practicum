# Image target deployment: satu image = satu release DAG.
ARG BASE_IMAGE=python:3.11-slim
FROM ${BASE_IMAGE}

ARG GIT_COMMIT=unknown
ARG GIT_REPO_URL=""

# Label ini juga menautkan package GHCR ke repository GitHub.
LABEL org.opencontainers.image.source="${GIT_REPO_URL}" \
      org.opencontainers.image.revision="${GIT_COMMIT}" \
      org.opencontainers.image.description="Release DAG penjualan (praktikum CI/CD)"

# Jangan jalankan aplikasi sebagai root (least privilege).
RUN useradd --create-home --uid 10001 dagrunner

WORKDIR /opt/data-cluster/current
COPY dags/ ./dags/
COPY src/ ./src/
COPY data/ ./data/

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    GIT_COMMIT=${GIT_COMMIT}

USER dagrunner

# Menjalankan demo DAG: mencetak ringkasan penjualan per tanggal.
CMD ["python", "-m", "dags.sales_daily_dag"]
