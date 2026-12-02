# Kubernetes for the expense app

This folder runs the whole stack on Minikube:
- the Flutter web app
- the Express API
- MongoDB
- Mongo Express

You can deploy it in two ways:

- **Kustomize** (plain YAML in this folder): `kubectl apply -k k8s/`
- **Helm** (templated chart in [`helm/expense-app`](../helm/expense-app)): `helm install ...`

Use one of them per namespace.

## Concepts, mapped to this project

| Concept | What it is | Where it is used here |
| ------- | ---------- | --------------------- |
| **Pod** | One or more containers that run together | Every app part runs in pods (`kubectl -n expense-app get pods`) |
| **Deployment** | Keeps N identical pods running and replaces them in rolling updates | `server` (2), `web` (2), `mongo-express` (1) |
| **StatefulSet** | Like a Deployment, but each pod gets a fixed name and its own disk | `mongo` → pod `mongo-0` with PVC `mongo-data-mongo-0` |
| **Service: ClusterIP** | Stable internal address that load-balances to pods | `server:3000` (only reachable inside the cluster) |
| **Service: headless** | `clusterIP: None`, DNS points straight at the pods | `mongo` (gives `mongo-0.mongo`) |
| **Service: NodePort** | Opens a port (30000–32767) on every node | `web` on 30088 |
| **Service: LoadBalancer** | Asks the cloud for an external IP (on Minikube, `minikube tunnel` provides one) | `mongo-express` on 8081 (NodePort 30081 as well) |
| **Ingress** | HTTP(S) routing by host name or path, with TLS | `expense.local` → `web`, `db.expense.local` → `mongo-express` |
| **ConfigMap** | Non-secret settings | `mongo-config` (host, port, DB name), `web-nginx` (nginx config) |
| **Secret** | Passwords, keys and certificates | `mongo-credentials`, `expense-tls` |
| **Namespace** | A group of objects, which also gives an easy way to delete them all | `expense-app` |
| **PV / PVC / StorageClass** | A disk (PV), a request for a disk (PVC), and a kind of disk that can be created on demand (StorageClass) | Mongo's PVC is created automatically by Minikube's `standard` StorageClass. [`examples/storage.yaml`](examples/storage.yaml) does it by hand. |
| **Probes** | Kubernetes checks if a container is ready or still alive | `/health` on the API, `mongosh ping` on MongoDB |
| **Kustomize** | Lists which YAML files belong to the app, built into kubectl | [`kustomization.yaml`](kustomization.yaml) |
| **Helm** | A package manager that turns templates and values into YAML | [`helm/expense-app`](../helm/expense-app) |

**Architecture:** a real cluster has *control plane* nodes and *worker* nodes. The control plane runs the API server, scheduler, controller manager and etcd. Worker nodes run kubelet, kube-proxy and the container runtime. Minikube puts both roles on one node: `kubectl get nodes` shows only `minikube`.

## Files

| File | Contents |
| ---- | -------- |
| `namespace.yaml` | Namespace `expense-app` |
| `config.yaml` | ConfigMap `mongo-config` |
| `mongo.yaml` | Headless Service + StatefulSet with a 1Gi volume |
| `server.yaml` | API Deployment + ClusterIP Service |
| `web.yaml` | nginx ConfigMap + web Deployment + NodePort Service |
| `mongo-express.yaml` | Deployment + LoadBalancer Service |
| `ingress.yaml` | Host-based Ingress with TLS |
| `kustomization.yaml` | Lists the files above for `kubectl apply -k` |
| `examples/secret.example.yaml` | Template for the `mongo-credentials` Secret |
| `examples/storage.yaml` | Optional StorageClass + PV + PVC learning demo |

## Deploy with Kustomize

```sh
minikube start
kubectl apply -f k8s/namespace.yaml
kubectl -n expense-app create secret generic mongo-credentials --from-env-file=.env
kubectl apply -k k8s/
kubectl -n expense-app rollout status statefulset/mongo
kubectl -n expense-app rollout status deploy/server
```

`kubectl kustomize k8s/` prints the combined YAML without applying it.

## HTTPS (TLS on the Ingress)

Create a self-signed certificate for both host names and store it as a TLS Secret.
`k8s/tls/` is git-ignored.

```sh
mkdir -p k8s/tls
openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
  -keyout k8s/tls/tls.key -out k8s/tls/tls.crt \
  -subj "/CN=expense.local" \
  -addext "subjectAltName=DNS:expense.local,DNS:db.expense.local"
kubectl -n expense-app create secret tls expense-tls --cert=k8s/tls/tls.crt --key=k8s/tls/tls.key

minikube addons enable ingress
echo "127.0.0.1 expense.local db.expense.local" | sudo tee -a /etc/hosts
minikube tunnel      # keep this running
```

Open https://expense.local and https://db.expense.local. The browser warns because the
certificate is self-signed. Accept it, or trust it on macOS:
`sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain k8s/tls/tls.crt`.
`http://` redirects to `https://`.

Test without `/etc/hosts` or a tunnel:

```sh
kubectl -n ingress-nginx port-forward svc/ingress-nginx-controller 8443:443 &
curl --cacert k8s/tls/tls.crt --resolve expense.local:8443:127.0.0.1 https://expense.local:8443/api/expenses
```

## Deploy with Helm

Install Helm with `brew install helm`. The chart creates the same objects. Defaults are in
[`values.yaml`](../helm/expense-app/values.yaml).

The object names are fixed (`web`, `server`, `mongo` and so on), because nginx proxies to
`server:3000`. Install the chart into a namespace that the Kustomize setup doesn't use.
The Kustomize version already uses the `*.local` hosts, so either turn off the chart's Ingress
or remove the Kustomize setup first.

```sh
helm lint helm/expense-app --set mongo.auth.password=x
helm template expense helm/expense-app --set mongo.auth.password=x   # see the YAML

helm install expense helm/expense-app -n expense-helm --create-namespace \
  --set mongo.auth.password=YourPassword123 \
  --set ingress.enabled=false
kubectl -n expense-helm rollout status deploy/server

helm list -n expense-helm
helm upgrade expense helm/expense-app -n expense-helm --reuse-values --set server.replicas=3
helm history expense -n expense-helm
helm rollback expense 1 -n expense-helm
helm uninstall expense -n expense-helm
kubectl delete namespace expense-helm   # also removes MongoDB's PVC (the data)
```

Don't pass `--wait` unless `minikube tunnel` is running. Mongo Express is a LoadBalancer
Service, and Helm waits for its external IP. Without a tunnel it never gets one, so the
release times out and shows as `failed`. Alternatively, pass `--set mongoExpress.service.type=NodePort`.

**Kustomize vs Helm:** Kustomize applies plain YAML as written, with optional patches on top.
Helm generates the YAML from templates and `values.yaml`. Helm also records every install or
upgrade as a numbered *release*, so you can list, upgrade and roll back.

## Storage demo (PV, PVC, StorageClass by hand)

```sh
kubectl apply -f k8s/examples/storage.yaml
kubectl get sc manual; kubectl get pv storage-demo-pv; kubectl -n storage-demo get pvc
kubectl -n storage-demo exec storage-demo -- cat /data/log.txt
kubectl -n storage-demo delete pod storage-demo && kubectl apply -f k8s/examples/storage.yaml
kubectl -n storage-demo exec storage-demo -- cat /data/log.txt   # two lines: the data survived
kubectl delete namespace storage-demo; kubectl delete pv storage-demo-pv; kubectl delete sc manual
```

## kubectl cheat sheet

```sh
kubectl get nodes
kubectl -n expense-app get all,pvc,ingress,secret,configmap
kubectl -n expense-app describe pod mongo-0
kubectl -n expense-app logs deploy/server -f
kubectl -n expense-app exec -it mongo-0 -- mongosh -u admin -p
kubectl -n expense-app scale deploy/server --replicas=3
kubectl -n expense-app set image deploy/web web=varunpatil1121/expense-app:1.4
kubectl -n expense-app rollout status deploy/web
kubectl -n expense-app rollout undo deploy/web
kubectl -n expense-app port-forward svc/mongo 27019:27017
kubectl -n expense-app delete pod mongo-0      # comes back as mongo-0 with the same data
minikube service web -n expense-app --url
kubectl delete namespace expense-app           # remove everything, including the data
```
