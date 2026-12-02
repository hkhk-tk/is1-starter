#!/bin/bash
# k3s server. Kausta manifests failid rakendab k3s ise, kubectl-i pole vaja.
M=/var/lib/rancher/k3s/server/manifests
mkdir -p $M
cat > $M/labseis-production.yaml <<'YAML'
${production}
YAML
cat > $M/labseis-staging.yaml <<'YAML'
${staging}
YAML
cat > $M/headlamp.yaml <<'YAML'
${headlamp}
YAML
curl -sfL https://get.k3s.io | K3S_TOKEN='${token}' sh -s - server --write-kubeconfig-mode 600 --node-taint CriticalAddonsOnly=true:NoExecute
# Paroolid luuakse klastris: need ei ole koodis, state'is ega user_data's
until k3s kubectl get nodes >/dev/null 2>&1; do sleep 5; done
for ns in production staging; do
  k3s kubectl create namespace $ns --dry-run=client -o yaml | k3s kubectl apply -f -
  k3s kubectl -n $ns create secret generic labseis \
    --from-literal=DB_PASSWORD=$(openssl rand -hex 16) \
    --from-literal=DB_ROOT_PASSWORD=$(openssl rand -hex 16) \
    --from-literal=RABBITMQ_PASSWORD=$(openssl rand -hex 16) \
    --from-literal=TEACHER_TOKEN=$(openssl rand -hex 16)
done
