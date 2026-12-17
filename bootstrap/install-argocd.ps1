# Installs Argo CD into the current kubectl context (your kind cluster).
# Usage:  .\bootstrap\install-argocd.ps1
$ErrorActionPreference = "Stop"
$ArgoVersion = "v3.6.4"

kubectl config current-context

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

# Server-side apply: the Argo CD CRDs are too large for client-side apply
kubectl apply -n argocd --server-side --force-conflicts `
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/$ArgoVersion/manifests/install.yaml"

kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
kubectl -n argocd rollout status deploy/argocd-repo-server --timeout=300s
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=300s

# Custom Pod health check (Flink TaskManager pods show Healthy instead of Progressing)
kubectl -n argocd patch configmap argocd-cm --type merge --patch-file "$PSScriptRoot\argocd-cm-pod-health.yaml"

$pw = kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}"
$plain = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($pw))
Write-Host ""
Write-Host "Argo CD is up. Login: admin / $plain"
Write-Host "UI:  kubectl -n argocd port-forward svc/argocd-server 8080:443   then open https://localhost:8080"
