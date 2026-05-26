#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/base/session-template.yaml"
RESOURCE_FILE="${RESOURCE_FILE:-${SCRIPT_DIR}/resources.yaml}"

NAMESPACE="${NAMESPACE:-eysip-sessions}"
IMAGE="${IMAGE:-girisangarj/main-container:latest}"
STORAGE_CLASS="${STORAGE_CLASS:-gp3}"
STORAGE_SIZE="${STORAGE_SIZE:-5Gi}"
INGRESS_GROUP="${INGRESS_GROUP:-eysip-sessions}"
ALB_SCHEME="${ALB_SCHEME:-internet-facing}"
HOST_SUFFIX="${HOST_SUFFIX:-}"

yaml_value() {
  local key="$1"
  local default_value="$2"

  if [[ -f "${RESOURCE_FILE}" ]]; then
    local value
    value="$(awk -F ':' -v key="${key}" '
      $1 == key {
        sub(/^[[:space:]]+/, "", $2)
        sub(/[[:space:]]+#.*$/, "", $2)
        gsub(/^"|"$/, "", $2)
        print $2
        exit
      }
    ' "${RESOURCE_FILE}")"
    if [[ -n "${value}" ]]; then
      printf '%s\n' "${value}"
      return
    fi
  fi

  printf '%s\n' "${default_value}"
}

CPU_REQUEST="${CPU_REQUEST:-$(yaml_value cpuRequest 500m)}"
MEMORY_REQUEST="${MEMORY_REQUEST:-$(yaml_value memoryRequest 1Gi)}"
CPU_LIMIT="${CPU_LIMIT:-$(yaml_value cpuLimit 2)}"
MEMORY_LIMIT="${MEMORY_LIMIT:-$(yaml_value memoryLimit 4Gi)}"
DEV_WS_STORAGE="${DEV_WS_STORAGE:-$(yaml_value devWsStorage "${STORAGE_SIZE}")}"
ROS_STORAGE="${ROS_STORAGE:-$(yaml_value rosStorage "${STORAGE_SIZE}")}"
GAZEBO_STORAGE="${GAZEBO_STORAGE:-$(yaml_value gazeboStorage "${STORAGE_SIZE}")}"

usage() {
  cat <<EOF
Usage:
  HOST_SUFFIX=ros2.example.com $0 create <session-id>
  HOST_SUFFIX=ros2.example.com $0 delete <session-id>
  HOST_SUFFIX=ros2.example.com $0 destroy <session-id>
  HOST_SUFFIX=ros2.example.com $0 status <session-id>
  HOST_SUFFIX=ros2.example.com $0 list
  HOST_SUFFIX=ros2.example.com $0 url <session-id>
  HOST_SUFFIX=ros2.example.com $0 wait <session-id>
  HOST_SUFFIX=ros2.example.com $0 render <session-id>

Environment:
  IMAGE=${IMAGE}
  NAMESPACE=${NAMESPACE}
  STORAGE_CLASS=${STORAGE_CLASS}
  STORAGE_SIZE=${STORAGE_SIZE}
  RESOURCE_FILE=${RESOURCE_FILE}
  CPU_REQUEST=${CPU_REQUEST}
  MEMORY_REQUEST=${MEMORY_REQUEST}
  CPU_LIMIT=${CPU_LIMIT}
  MEMORY_LIMIT=${MEMORY_LIMIT}
  DEV_WS_STORAGE=${DEV_WS_STORAGE}
  ROS_STORAGE=${ROS_STORAGE}
  GAZEBO_STORAGE=${GAZEBO_STORAGE}
  INGRESS_GROUP=${INGRESS_GROUP}
  ALB_SCHEME=${ALB_SCHEME}
  HOST_SUFFIX=${HOST_SUFFIX:-<required>}
EOF
}

require_kubectl() {
  if ! command -v kubectl >/dev/null 2>&1; then
    echo "kubectl is required but was not found in PATH" >&2
    exit 1
  fi
}

require_host_suffix() {
  if [[ -z "${HOST_SUFFIX}" ]]; then
    echo "HOST_SUFFIX is required for EKS, for example: HOST_SUFFIX=ros2.example.com" >&2
    exit 1
  fi
}

validate_session_id() {
  local session_id="$1"
  if [[ ! "${session_id}" =~ ^[a-z0-9]([-a-z0-9]*[a-z0-9])?$ ]]; then
    echo "Invalid session id: ${session_id}" >&2
    echo "Use lowercase letters, numbers, and hyphens. It must start and end with a letter or number." >&2
    exit 1
  fi
}

host_for() {
  local session_id="$1"
  printf '%s.%s\n' "${session_id}" "${HOST_SUFFIX}"
}

render() {
  local session_id="$1"
  local host
  host="$(host_for "${session_id}")"

  sed \
    -e "s|__NAMESPACE__|${NAMESPACE}|g" \
    -e "s|__SESSION_ID__|${session_id}|g" \
    -e "s|__IMAGE__|${IMAGE}|g" \
    -e "s|__HOST__|${host}|g" \
    -e "s|__HOST_SUFFIX__|${HOST_SUFFIX}|g" \
    -e "s|__STORAGE_CLASS__|${STORAGE_CLASS}|g" \
    -e "s|__INGRESS_GROUP__|${INGRESS_GROUP}|g" \
    -e "s|__ALB_SCHEME__|${ALB_SCHEME}|g" \
    -e "s|__CPU_REQUEST__|${CPU_REQUEST}|g" \
    -e "s|__MEMORY_REQUEST__|${MEMORY_REQUEST}|g" \
    -e "s|__CPU_LIMIT__|${CPU_LIMIT}|g" \
    -e "s|__MEMORY_LIMIT__|${MEMORY_LIMIT}|g" \
    -e "s|__DEV_WS_STORAGE__|${DEV_WS_STORAGE}|g" \
    -e "s|__ROS_STORAGE__|${ROS_STORAGE}|g" \
    -e "s|__GAZEBO_STORAGE__|${GAZEBO_STORAGE}|g" \
    "${TEMPLATE}"
}

create_session() {
  local session_id="$1"
  render "${session_id}" | kubectl apply -f -
  echo
  echo "Session ${session_id} is being created with image ${IMAGE}."
  print_urls "${session_id}"
}

delete_session() {
  local session_id="$1"
  kubectl delete deploy,replicaset,pod,svc,ingress \
    -n "${NAMESPACE}" \
    -l "eysip/session-id=${session_id}" \
    --ignore-not-found
}

destroy_session() {
  local session_id="$1"
  kubectl delete all,ingress,pvc \
    -n "${NAMESPACE}" \
    -l "eysip/session-id=${session_id}" \
    --ignore-not-found
}

status_session() {
  local session_id="$1"
  kubectl get pod,deploy,svc,ingress,pvc \
    -n "${NAMESPACE}" \
    -l "eysip/session-id=${session_id}" \
    -o wide
}

wait_session() {
  local session_id="$1"
  kubectl rollout status "deployment/eysip-${session_id}" \
    -n "${NAMESPACE}" \
    --timeout="${ROLLOUT_TIMEOUT:-300s}"
}

list_sessions() {
  local output
  output="$(kubectl get deploy \
    -n "${NAMESPACE}" \
    -l app.kubernetes.io/name=eysip-ros2-session \
    -o go-template='{{range .items}}{{index .metadata.labels "eysip/session-id"}}{{"\t"}}{{or .status.readyReplicas 0}}/{{.spec.replicas}}{{"\t"}}{{(index .spec.template.spec.containers 0).image}}{{"\n"}}{{end}}' \
    2>/dev/null || true)"

  if [[ -z "${output}" ]]; then
    return 0
  fi

  printf 'SESSION\tREADY\tIMAGE\n'
  printf '%s' "${output}"
}

print_urls() {
  local session_id="$1"
  local host
  host="$(host_for "${session_id}")"

  cat <<EOF
Primary session host:
  http://${host}

Recommended service URLs:
  http://terminal1-${session_id}.${HOST_SUFFIX}
  http://terminal2-${session_id}.${HOST_SUFFIX}
  http://terminal3-${session_id}.${HOST_SUFFIX}
  http://terminal4-${session_id}.${HOST_SUFFIX}
  http://editor-${session_id}.${HOST_SUFFIX}
  http://gazebo-${session_id}.${HOST_SUFFIX}
  http://rviz-${session_id}.${HOST_SUFFIX}
EOF
}

main() {
  local command="${1:-}"
  local session_id="${2:-}"

  case "${command}" in
    create|delete|destroy|status|url|wait|render)
      if [[ -z "${session_id}" ]]; then
        usage >&2
        exit 1
      fi
      validate_session_id "${session_id}"
      ;;
    list)
      ;;
    -h|--help|help|"")
      usage
      exit 0
      ;;
    *)
      usage >&2
      exit 1
      ;;
  esac

  case "${command}" in
    create)
      require_kubectl
      require_host_suffix
      create_session "${session_id}"
      ;;
    delete)
      require_kubectl
      delete_session "${session_id}"
      ;;
    destroy)
      require_kubectl
      destroy_session "${session_id}"
      ;;
    status)
      require_kubectl
      status_session "${session_id}"
      ;;
    list)
      require_kubectl
      list_sessions
      ;;
    url)
      require_host_suffix
      print_urls "${session_id}"
      ;;
    wait)
      require_kubectl
      wait_session "${session_id}"
      ;;
    render)
      require_host_suffix
      render "${session_id}"
      ;;
  esac
}

main "$@"
