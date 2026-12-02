# expense_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Backend (Express + MongoDB)

The app stores expenses through the Express API in `server/`, which saves them in MongoDB.

**Everything in Docker:** copy `.env.example` to `.env`, set the passwords, then run
`docker compose up -d --build`.

| Service       | URL                    |
| ------------- | ---------------------- |
| Web app       | http://localhost:8088  |
| API           | http://localhost:3000  |
| Mongo Express | http://localhost:8081  |
| MongoDB       | mongodb://localhost:27018 (the Homebrew `mongod` keeps 27017) |

**Server without Docker** (needs a local `mongod`):

```sh
cd server
cp .env.example .env
npm install
npm run dev
```

The app calls `http://localhost:3000` (`http://10.0.2.2:3000` on the Android emulator).
On a real phone, pass your computer's address:
`flutter run --dart-define=API_URL=http://192.168.x.x:3000`

API: `GET /expenses`, `PUT /expenses/:id` (create or replace), `DELETE /expenses/:id`.

## Kubernetes (Minikube)

Manifests are in `k8s/` (Kustomize) and `helm/expense-app` (Helm chart). See
[k8s/README.md](k8s/README.md) for concepts, HTTPS, Helm, the storage demo and a kubectl cheat sheet.
They run everything in the `expense-app` namespace:

| Part     | Kind                        | Image                                | Reached at |
| -------- | --------------------------- | ------------------------------------ | ---------- |
| Web app  | Deployment (2) + NodePort   | `varunpatil1121/expense-app:1.3`     | NodePort 30088 |
| API      | Deployment (2) + ClusterIP  | `varunpatil1121/expense-server:1.0`  | `server:3000` (inside the cluster) |
| MongoDB  | StatefulSet + 1Gi PVC       | `mongo:8.0`                          | `mongo:27017` (inside the cluster) |
| Mongo Express | Deployment + LoadBalancer | `mongo-express:1.0.2`           | NodePort 30081 (log in with the Mongo root user) |

Configuration: credentials are in the Secret `mongo-credentials`, and the DB host, port and name
are in the ConfigMap `mongo-config` (`k8s/config.yaml`). The Ingress (`k8s/ingress.yaml`) serves
the app at `expense.local` and Mongo Express at `db.expense.local`.

In the cluster the web app calls `/api/...` on its own address, and nginx (ConfigMap `web-nginx`)
forwards it to the API. That's why the web image is built with `API_URL=/api`.

**Build and push images** (only needed after code changes; bump the tags in `k8s/*.yaml`):

```sh
docker build --build-arg API_URL=/api -t varunpatil1121/expense-app:1.3 .
docker build -t varunpatil1121/expense-server:1.0 ./server
docker push varunpatil1121/expense-app:1.3
docker push varunpatil1121/expense-server:1.0
```

**Deploy:**

```sh
kubectl apply -f k8s/namespace.yaml
# MongoDB credentials from your .env (see k8s/examples/secret.example.yaml)
kubectl -n expense-app create secret generic mongo-credentials --from-env-file=.env
kubectl apply -k k8s/
kubectl -n expense-app rollout status statefulset/mongo
kubectl -n expense-app rollout status deploy/server
kubectl -n expense-app rollout status deploy/web
```

**Open the app** (with the Docker driver on macOS, keep this terminal open):

```sh
minikube service web -n expense-app --url
minikube service mongo-express -n expense-app --url
```

**Or use the Ingress hostnames:**

```sh
minikube addons enable ingress
echo "127.0.0.1 expense.local db.expense.local" | sudo tee -a /etc/hosts
minikube tunnel        # keep running; then open https://expense.local and https://db.expense.local
# For a trusted certificate instead of the default one, create the expense-tls Secret (k8s/README.md)
```

**Useful commands:**

```sh
kubectl -n expense-app get pods,svc,pvc
kubectl -n expense-app logs deploy/server
kubectl -n expense-app port-forward svc/mongo 27019:27017   # connect a Mongo client locally
kubectl delete namespace expense-app                       # remove everything (including the data)
```
