# k8s-poc: Argo CD + Flink Kubernetes Operator on kind

```
bootstrap/install-argocd.ps1     # step 1: installs Argo CD (v3.6.4)
argocd/root-app.yaml             # step 3: app-of-apps, applied once by hand
argocd/apps/01-cert-manager.yaml # wave 0  - Helm chart from charts.jetstack.io
argocd/apps/02-flink-operator.yaml # wave 1 - Helm chart from downloads.apache.org (1.15.0)
argocd/apps/03-flink-jobs.yaml   # wave 2  - syncs ./flink-jobs from Git
flink-jobs/basic-example.yaml    # the FlinkDeployment
```

## 1. Install Argo CD
```powershell
kubectl config use-context kind-<your-cluster>
.\bootstrap\install-argocd.ps1
kubectl -n argocd port-forward svc/argocd-server 8080:443   # https://localhost:8080
```

## 2. Push this folder to Git
Argo CD pulls from Git, not from your disk. Create an empty repo, then replace
`https://github.com/CHANGE-ME/k8s-poc.git` in `argocd/root-app.yaml` and
`argocd/apps/03-flink-jobs.yaml`, and push:
```powershell
git init -b main; git add .; git commit -m "argocd + flink"; git remote add origin <url>; git push -u origin main
```
Private repo: register it first with
`argocd repo add <url> --username <user> --password <PAT>` (or via the UI: Settings > Repositories).

## 3. Bootstrap the apps
```powershell
kubectl apply -f argocd/root-app.yaml
kubectl -n argocd get applications -w
```
Expected: cert-manager → flink-operator → flink-jobs all `Synced / Healthy` within a few minutes.

## 4. Verify Flink
```powershell
kubectl -n flink get flinkdeployment,pods
kubectl -n flink port-forward svc/basic-example-rest 8081   # Flink UI at http://localhost:8081
```

## Day-2: GitOps flow
Change `flink-jobs/basic-example.yaml` (e.g. `parallelism`, image), commit, push →
Argo CD syncs and the operator performs the upgrade. Add more jobs as more files in `flink-jobs/`.

## Troubleshooting
* **x509 / certificate errors** (Zscaler on the corporate laptop): repo-server fetching Helm/Git
  or kind nodes pulling images. Add the Zscaler root CA to `argocd-tls-certs-cm`
  (one key per host: charts.jetstack.io, downloads.apache.org, github.com) and to the kind nodes
  (`extraMounts` the CA into `/usr/local/share/ca-certificates/` and run `update-ca-certificates`,
  then restart containerd).
* **flink-jobs stuck "unknown kind FlinkDeployment"**: the operator CRDs aren't there yet;
  the retry policy handles it, or click Sync again once flink-operator is Healthy.
* **Webhook errors on FlinkDeployment**: cert-manager not ready yet; check
  `kubectl -n cert-manager get pods`.
* **Pods Pending**: kind is out of memory. Give Docker Desktop at least 6–8 GB, or drop
  the TaskManager memory.
