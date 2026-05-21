# Docker-ROS2

## What is this?

* A Docker container for ROS2 and Gazebo for a browser-based learning platform.
* All GUI tools (Gazebo, RViz2) are accessible via the browser — no display server required.


## Prerequisites

* docker, docker-compose
* minikube and kubectl for Kubernetes session simulation
* Node.js and npm for the control panel


## Port Reference

| Port | Service | URL |
|------|---------|-----|
| 8080 | Web Terminal 1 (ttyd) | http://localhost:8080 |
| 8081 | Web Terminal 2 (ttyd) | http://localhost:8081 |
| 8082 | Web Terminal 3 (ttyd) | http://localhost:8082 |
| 8083 | Web Terminal 4 (ttyd) | http://localhost:8083 |
| 6070 | Monaco Code Editor | http://localhost:6070 |
| 6080 | Gazebo Viewer (GzWeb) | http://localhost:6080 |
| 6090 | RViz2 Viewer (noVNC) | http://localhost:6090 |


## Getting started

```bash
git clone {this-repository}
cd {this-repository}
docker compose build
docker compose up -d
docker compose exec ros2 bash
```

* If your user id is not 1000, add `--build-arg user_id=$(id -u)` to `docker compose build` command.

## Minikube control panel

The NestJS control panel in `control-panel/` provides RAM-only signup/login and
buttons for creating, deleting, and inspecting one Kubernetes session per user.

```bash
minikube start --cpus 4 --memory 8192 --disk-size 40g
minikube addons enable ingress
kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller

cd control-panel
npm install
npm run dev
```

Open:

```text
http://localhost:3000
```

The API calls `k8s/minikube/session.sh`, which creates per-user Deployments,
Services, Ingresses, and PVCs. Stopping a session keeps PVCs for persistence;
destroying a session removes the PVCs too.

Per-session CPU, memory, and PVC storage defaults live in
`k8s/minikube/resources.yaml`.

GzWeb is started on demand. It stays off when a session Pod boots, starts when a
user runs `gazebo` or `gzserver`, and stops again when that Gazebo server exits.

### ROS2

From [Introducing turtlesim and rqt — ROS 2 Documentation: Galactic documentation](https://docs.ros.org/en/galactic/Tutorials/Turtlesim/Introducing-Turtlesim.html#start-turtlesim)

```bash
ros2 run turtlesim turtlesim_node
```

### Gazebo

From [Testing Gazebo and ROS 2 integration | Gazebo : Tutorial](https://gazebosim.org/tutorials?tut=ros2_installing&cat=connect_ros#TestingGazeboandROS2integration)


```bash
gazebo --verbose /opt/ros/galactic/share/gazebo_plugins/worlds/gazebo_ros_diff_drive_demo.world
```

Open another terminal

```bash
ros2 topic pub /demo/cmd_demo geometry_msgs/Twist '{linear: {x: 1.0}, angular: {z: 1.0}}' -1
```


## Set up your workspace

You may better to follow this steps to set up your workspace.
[Creating a workspace — ROS 2 Documentation: Galactic documentation](https://docs.ros.org/en/galactic/Tutorials/Workspace/Creating-A-Workspace.html)


## Other commands

### docker-compose

```bash
docker compose stop
```

```bash
docker compose down
```

```bash
docker compose exec --user root ros2 bash
```
