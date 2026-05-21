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
STORAGE_SIZE=5Gi
HOST_SUFFIX=$(minikube ip).nip.io
```

## Access URLs

Print URLs for a session:

```bash
./k8s/minikube/session.sh url user-a
```

Convenience path routes:

```text
http://user-a.ros2.localtest.me/terminal/1
http://user-a.ros2.localtest.me/terminal/2
http://user-a.ros2.localtest.me/terminal/3
http://user-a.ros2.localtest.me/terminal/4
http://user-a.ros2.localtest.me/editor
http://user-a.ros2.localtest.me/gazebo
http://user-a.ros2.localtest.me/rviz
```

Some browser apps use absolute root paths for assets and websockets. If a
convenience path route does not work cleanly, use the root-path service hosts:

```text
http://terminal1-user-a.ros2.localtest.me
http://terminal2-user-a.ros2.localtest.me
http://terminal3-user-a.ros2.localtest.me
http://terminal4-user-a.ros2.localtest.me
http://editor-user-a.ros2.localtest.me
http://gazebo-user-a.ros2.localtest.me
http://rviz-user-a.ros2.localtest.me
```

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

## Delete Sessions

Delete all resources for one session, including PVCs:

```bash
./k8s/minikube/session.sh delete user-a
```

This targets only resources labeled with `eysip/session-id=user-a`; other user
sessions remain running.

## Validate Isolation And Persistence

1. Create `user-a` and `user-b`.
2. Open the editor or terminal for `user-a`.
3. Create a file under `/home/user/dev_ws`.
4. Confirm the file is not present in `user-b`.
5. Confirm `/home/user/dev_ws`, `/home/user/.ros`, and `/home/user/.gazebo`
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
