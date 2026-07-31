#!/bin/sh
# Backup do PostgreSQL do CERES (usuários, dispositivos, configurações de válvula).
#
# Uso manual:
#   docker compose exec -T postgres pg_dump -U admin smart_irrigation | gzip > backup.sql.gz
#
# Uso automático: o serviço "backup" do docker-compose executa este script
# diariamente. Os arquivos ficam em ./backups (volume do host).
#
# Restauração:
#   gunzip -c backups/ceres_AAAA-MM-DD.sql.gz | docker compose exec -T postgres \
#     psql -U admin -d smart_irrigation
set -eu

DIR="${BACKUP_DIR:-/backups}"
KEEP_DAYS="${BACKUP_KEEP_DAYS:-14}"
STAMP="$(date +%Y-%m-%d_%H%M)"
OUT="$DIR/ceres_$STAMP.sql.gz"

mkdir -p "$DIR"

echo "[$(date -Is)] iniciando backup -> $OUT"
PGPASSWORD="$PG_PASSWORD" pg_dump \
  -h "${PG_HOST:-postgres}" \
  -U "${PG_USER:-admin}" \
  -d "${PG_DATABASE:-smart_irrigation}" \
  | gzip > "$OUT"

SIZE=$(du -h "$OUT" | cut -f1)
echo "[$(date -Is)] backup concluído ($SIZE)"

# Remove backups mais antigos que KEEP_DAYS
find "$DIR" -name 'ceres_*.sql.gz' -type f -mtime "+$KEEP_DAYS" -delete 2>/dev/null || true
echo "[$(date -Is)] retenção aplicada: $KEEP_DAYS dias"
