# Minikube Per-User Session Simulation

This directory simulates the production session model locally with minikube:
one Kubernetes workload per user session, one service, one ingress set, and
separate persistent volumes for the user's workspace and runtime state.

## Publish The Image

The Kubernetes template defaults to pulling the latest image from Docker Hub:

```bash
docker login

docker build \
  -t girisangarj/main-container:v1.0.2 \
  -t girisangarj/main-container:latest \
  docker/ros2

docker push girisangarj/main-container:v1.0.2
docker push girisangarj/main-container:latest
```

Verify the cloud image is pullable:

```bash
docker pull girisangarj/main-container:latest
```

## Start Minikube

Use enough local resources for ROS2, Gazebo, GzWeb, RViz, and PVCs:

```bash
minikube start --cpus 4 --memory 8192 --disk-size 40g
minikube addons enable ingress
```

Wait for the ingress controller:

```bash
kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller
```

## Create Sessions

Create one session:

```bash
./k8s/minikube/session.sh create user-a
```

Create a second isolated session:

```bash
./k8s/minikube/session.sh create user-b
```

Pin a specific image version instead of `latest`:

```bash
IMAGE=girisangarj/main-container:v1.0.2 ./k8s/minikube/session.sh create user-a
```

The default settings are:

```bash
IMAGE=girisangarj/main-container:latest
NAMESPACE=eysip-sessions
HOST_SUFFIX=$(minikube ip).nip.io
RESOURCE_FILE=k8s/minikube/resources.yaml
```

Resource requests, limits, and PVC sizes are controlled by:

```yaml
cpuRequest: "500m"
memoryRequest: "1Gi"
cpuLimit: "2"
memoryLimit: "4Gi"
devWsStorage: "5Gi"
rosStorage: "1Gi"
gazeboStorage: "2Gi"
```

Override the whole file:

```bash
RESOURCE_FILE=/path/to/resources.yaml ./k8s/minikube/session.sh create user-a
```

Or override one value directly:

```bash
CPU_LIMIT=1 MEMORY_LIMIT=2Gi ./k8s/minikube/session.sh create user-a
```

## Access URLs

Print URLs for a session:

```bash
./k8s/minikube/session.sh url user-a
```

Use the root-path service hosts:

```text
http://terminal1-user-a.ros2.localtest.me
http://terminal2-user-a.ros2.localtest.me
http://terminal3-user-a.ros2.localtest.me
http://terminal4-user-a.ros2.localtest.me
http://editor-user-a.ros2.localtest.me
http://gazebo-user-a.ros2.localtest.me
http://rviz-user-a.ros2.localtest.me
```

The Kubernetes template still includes path-based ingress routes such as
`/editor`, but the control panel shows the root-path hosts because they are more
reliable for apps that use absolute asset paths or websockets.

GzWeb is on demand. The Gazebo URL may show no active scene until the user runs
`gazebo ...` or `gzserver ...` inside a terminal. When the Gazebo server exits,
GzWeb is stopped too.

By default, the script uses `$(minikube ip).nip.io` so the hostname resolves to
the minikube ingress IP. If you override `HOST_SUFFIX` with a localhost-style
domain and your minikube driver does not expose ingress on localhost, use:

```bash
minikube tunnel
```

or inspect the ingress address:

```bash
kubectl -n eysip-sessions get ingress
```

## Inspect Sessions

List sessions:

```bash
./k8s/minikube/session.sh list
```

Inspect one session:

```bash
./k8s/minikube/session.sh status user-a
```

Check the image pull and events:

```bash
kubectl -n eysip-sessions describe pod -l eysip/session-id=user-a
```

## Stop Sessions

Stop runtime resources for one session while keeping PVCs:

```bash
./k8s/minikube/session.sh delete user-a
```

This deletes the Deployment, Pod, Service, and Ingress, but keeps:

```text
eysip-user-a-dev-ws
eysip-user-a-ros
eysip-user-a-gazebo
```

Create the same session again to remount the existing PVCs:

```bash
./k8s/minikube/session.sh create user-a
```

## Destroy Sessions

Destroy runtime resources and PVC storage for one session:

```bash
./k8s/minikube/session.sh destroy user-a
```

Both commands target only resources labeled with `eysip/session-id=user-a`;
other user sessions remain untouched.

## Validate Isolation And Persistence

1. Create `user-a` and `user-b`.
2. Open the editor or terminal for `user-a`.
3. Create a file under `/home/user/dev_ws`.
4. Confirm the file is not present in `user-b`.
5. Stop `user-a` with `session.sh delete user-a`.
6. Recreate `user-a` with `session.sh create user-a`.
7. Confirm the file under `/home/user/dev_ws` is still present.
8. Confirm `/home/user/dev_ws`, `/home/user/.ros`, and `/home/user/.gazebo`
   are writable by UID/GID `1000`.

## Troubleshooting Image Pulls

If Pods show `ImagePullBackOff`, verify the image exists and is public or that
the cluster has pull credentials:

```bash
docker pull girisangarj/main-container:latest
kubectl -n eysip-sessions describe pod -l eysip/session-id=user-a
```

For a private Docker Hub repository, create an image pull secret and add it to
the Deployment template:

```bash
kubectl -n eysip-sessions create secret docker-registry dockerhub \
  --docker-server=https://index.docker.io/v1/ \
  --docker-username=<username> \
  --docker-password=<token> \
  --docker-email=<email>
```
