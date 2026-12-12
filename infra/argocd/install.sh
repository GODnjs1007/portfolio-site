#!/usr/bin/env bash
# Argo CD 설치 (portfolio VM에서 한 번). 다시 실행해도 된다: sudo bash infra/argocd/install.sh
set -euo pipefail
cd "$(dirname "$0")"
VERSION=v3.6.6
k() { k3s kubectl "$@"; }

echo "1/4 Argo CD 설치 (화면 없는 최소 버전)"
k get namespace argocd >/dev/null 2>&1 || k create namespace argocd
k apply -n argocd --server-side --force-conflicts -f "https://raw.githubusercontent.com/argoproj/argo-cd/$VERSION/manifests/core-install.yaml" >/dev/null
k -n argocd scale deploy/argocd-applicationset-controller --replicas=0   # 안 쓰는 기능이라 꺼서 램 아낌

echo "2/4 켜질 때까지 기다리기 (몇 분 걸림)"
k -n argocd rollout status deploy/argocd-redis --timeout=300s
k -n argocd rollout status deploy/argocd-repo-server --timeout=300s
k -n argocd rollout status sts/argocd-application-controller --timeout=300s

echo "3/4 deploy 브랜치를 보게 연결"
echo "연결 전 오류:"; k -n argocd get application site -o jsonpath='{range .status.conditions[*]}{.type}: {.message}{"\n"}{end}' 2>/dev/null || true
k apply -f site-app.yaml
for _ in $(seq 36); do
  S=$(k -n argocd get application site -o jsonpath='{.status.sync.status}/{.status.health.status}')
  [ "$S" = "Synced/Healthy" ] && break
  sleep 5
done

echo "4/4 결과"
echo "Argo CD: $S"
k -n argocd get application site -o jsonpath='{range .status.conditions[*]}{.type}: {.message}{"\n"}{end}'
k -n argocd get pods
k -n portfolio get pods -o custom-columns=NAME:.metadata.name,READY:.status.containerStatuses[0].ready,IMAGE:.spec.containers[0].image
curl -s -m 10 -o /dev/null -w "ihaewon.com %{http_code}\n" https://ihaewon.com/ || true
free -h
