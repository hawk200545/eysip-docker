# EYSIP Control Panel

Small NestJS control panel for local minikube session simulation.

Data is intentionally in memory for now:

- Users disappear when the Nest process restarts.
- Login tokens disappear when the Nest process restarts.
- Session records in the API disappear when the Nest process restarts, but
  Kubernetes resources remain until deleted.

## Run

Install dependencies:

```bash
cd control-panel
npm install
```

Start minikube before creating Pods:

```bash
minikube start --cpus 4 --memory 8192 --disk-size 40g
minikube addons enable ingress
kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller
```

Run the control panel:

```bash
npm run dev
```

Open:

```text
http://localhost:3000
```

The API uses the existing script:

```text
k8s/minikube/session.sh
```

Override the script when targeting another Kubernetes environment:

```bash
K8S_SESSION_SCRIPT=k8s/eks/session.sh \
HOST_SUFFIX=ros2.example.com \
npm run dev
```

Per-session CPU, memory, and PVC storage defaults live in:

```text
k8s/minikube/resources.yaml
```

Session URLs default to `$(minikube ip).nip.io` hostnames, for example:

```text
http://hawk.192.168.49.2.nip.io/editor
```

## API

Signup:

```bash
curl -s http://localhost:3000/api/auth/signup \
  -H 'Content-Type: application/json' \
  -d '{"username":"user-a","password":"secret1"}'
```

Login:

```bash
curl -s http://localhost:3000/api/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"user-a","password":"secret1"}'
```

Create the user's session:

```bash
curl -s -X POST http://localhost:3000/api/sessions \
  -H "Authorization: Bearer $TOKEN"
```

Refresh status:

```bash
curl -s http://localhost:3000/api/sessions/status \
  -H "Authorization: Bearer $TOKEN"
```

Get URLs:

```bash
curl -s http://localhost:3000/api/sessions/url \
  -H "Authorization: Bearer $TOKEN"
```

Stop the user's Pod/session while keeping PVC storage:

```bash
curl -s -X DELETE http://localhost:3000/api/sessions \
  -H "Authorization: Bearer $TOKEN"
```

Destroy the user's session and PVC storage:

```bash
curl -s -X DELETE http://localhost:3000/api/sessions/destroy \
  -H "Authorization: Bearer $TOKEN"
```
