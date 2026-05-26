# EKS ROS2 Session Experiment

This folder adapts the minikube session simulation to Amazon EKS.

The EKS shape is:

- One Deployment/Pod per user session.
- One ClusterIP Service per session.
- One AWS ALB-backed Ingress per session.
- Three EBS-backed PVCs per session:
  - `/home/user/dev_ws`
  - `/home/user/.ros`
  - `/home/user/.gazebo`
- Docker image pulled from Docker Hub:
  - `girisangarj/main-container:latest`

The EKS template intentionally uses subdomain hosts only. The minikube
path-rewrite ingress depends on nginx annotations; AWS ALB ingress does not
perform those nginx rewrites.

## Prerequisites

Install locally:

```bash
aws --version
kubectl version --client
eksctl version
helm version
```

You also need:

- An EKS cluster with EC2 worker nodes.
- AWS Load Balancer Controller installed.
- Amazon EBS CSI driver installed.
- A real DNS suffix you control, for example `ros2.example.com`.

For cost control, start with a small cluster and one session. ROS2/Gazebo GUI
workloads are memory-heavy, so `t3.xlarge` or larger nodes are more realistic
than tiny nodes.

## Create A Test Cluster

Example only. Pick your own region, node type, and desired capacity.

```bash
export AWS_REGION=ap-south-1
export CLUSTER_NAME=eysip-ros2-lab

eksctl create cluster \
  --name "$CLUSTER_NAME" \
  --region "$AWS_REGION" \
  --managed \
  --nodes 2 \
  --node-type t3.xlarge
```

Confirm access:

```bash
kubectl get nodes
```

## Install AWS Load Balancer Controller

The Ingress manifests in this folder require the AWS Load Balancer Controller.
Install it with the IAM role/service account flow from the AWS EKS docs, then
install the chart:

```bash
helm repo add eks https://aws.github.io/eks-charts
helm repo update

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName="$CLUSTER_NAME" \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller
```

Verify:

```bash
kubectl -n kube-system rollout status deployment/aws-load-balancer-controller
```

## Install EBS CSI And StorageClass

Install the Amazon EBS CSI driver for your cluster using the AWS managed add-on
or your existing platform workflow. Then create the `gp3` StorageClass used by
the session template:

```bash
kubectl apply -f k8s/eks/storageclass-gp3.yaml
kubectl get storageclass gp3
```

## Create A Session

Set a DNS suffix you control:

```bash
export HOST_SUFFIX=ros2.example.com
```

Create one test session:

```bash
./k8s/eks/session.sh create user-a
./k8s/eks/session.sh wait user-a
./k8s/eks/session.sh status user-a
```

Watch the ALB address appear:

```bash
kubectl -n eysip-sessions get ingress eysip-user-a-subdomains -w
```

Create DNS for the wildcard session hosts. In Route 53, point:

```text
*.ros2.example.com
```

to the ALB DNS name shown in the Ingress `ADDRESS` column. Use a Route 53
Alias record when the zone is hosted in Route 53, or a wildcard CNAME if your
DNS provider supports it.

## Access URLs

```text
http://terminal1-user-a.ros2.example.com
http://terminal2-user-a.ros2.example.com
http://terminal3-user-a.ros2.example.com
http://terminal4-user-a.ros2.example.com
http://editor-user-a.ros2.example.com
http://gazebo-user-a.ros2.example.com
http://rviz-user-a.ros2.example.com
```

The script prints the same URLs:

```bash
./k8s/eks/session.sh url user-a
```

## Run The Control Panel Against EKS

The control panel defaults to the minikube script. Point it at the EKS script:

```bash
cd control-panel

K8S_SESSION_SCRIPT=k8s/eks/session.sh \
HOST_SUFFIX=ros2.example.com \
npm run dev
```

Open:

```text
http://localhost:3000
```

Signup/login, then create a session or launch the cockpit. The API will create
EKS resources instead of minikube resources.

## Pin A Docker Image

By default, EKS pulls:

```text
girisangarj/main-container:latest
```

Pin a known image:

```bash
IMAGE=girisangarj/main-container:v1.0.4 \
HOST_SUFFIX=ros2.example.com \
./k8s/eks/session.sh create user-a
```

## Cleanup

Stop the runtime resources while keeping PVCs:

```bash
HOST_SUFFIX=ros2.example.com ./k8s/eks/session.sh delete user-a
```

Destroy the session and EBS-backed PVCs:

```bash
HOST_SUFFIX=ros2.example.com ./k8s/eks/session.sh destroy user-a
```

Delete the cluster when finished experimenting:

```bash
eksctl delete cluster --name "$CLUSTER_NAME" --region "$AWS_REGION"
```

## Troubleshooting

Check pod image pulls:

```bash
kubectl -n eysip-sessions describe pod -l eysip/session-id=user-a
```

Check PVC binding:

```bash
kubectl -n eysip-sessions get pvc -l eysip/session-id=user-a
```

Check ALB controller events:

```bash
kubectl -n eysip-sessions describe ingress eysip-user-a-subdomains
kubectl -n kube-system logs deployment/aws-load-balancer-controller
```

If DNS is not ready yet, the ALB may still exist but browser URLs will not
resolve. Fix the wildcard DNS record first.
