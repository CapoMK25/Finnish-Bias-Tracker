#!/bin/bash
set -euxo pipefail

cat >> /etc/ecs/ecs.config <<ECS
ECS_CLUSTER=${cluster_name}
ECS_ENABLE_TASK_IAM_ROLE=true
ECS_ENABLE_TASK_IAM_ROLE_NETWORK_HOST=true
ECS_INSTANCE_ATTRIBUTES={"fbt.role": "${is_db_node ? "db" : "web"}"}
ECS

%{ if is_db_node ~}
# Wait for the gp3 EBS volume (attached as /dev/sdf, shows up as a 2nd NVMe disk)
DEV=""
for i in $(seq 1 60); do
  DEV=$(lsblk -dpno NAME,TYPE | awk '$2=="disk"{print $1}' | grep -v "$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | sed 's|^|/dev/|')" | head -n1 || true)
  [ -n "$DEV" ] && break
  sleep 5
done
if ! blkid "$DEV"; then mkfs.xfs "$DEV"; fi
mkdir -p /mnt/pgdata
UUID=$(blkid -s UUID -o value "$DEV")
grep -q "$UUID" /etc/fstab || echo "UUID=$UUID /mnt/pgdata xfs defaults,nofail 0 2" >> /etc/fstab
mount -a
mkdir -p /mnt/pgdata/data

# Nightly pg_dump -> S3 (container is named ecs-...-postgres-...)
cat > /usr/local/bin/pg-backup.sh <<'BAK'
#!/bin/bash
set -euo pipefail
C=$(docker ps --filter "name=postgres" --format '{{.Names}}' | head -n1)
[ -z "$C" ] && exit 1
docker exec "$C" pg_dump -U ${db_user} -d ${db_name} -Fc | \
  aws s3 cp - "s3://${bucket}/pg/$(date +%F).dump"
BAK
chmod +x /usr/local/bin/pg-backup.sh
echo '0 2 * * * root /usr/local/bin/pg-backup.sh >> /var/log/pg-backup.log 2>&1' > /etc/cron.d/pg-backup
%{ endif ~}
