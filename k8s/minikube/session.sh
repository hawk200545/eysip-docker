#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/base/session-template.yaml"

NAMESPACE="${NAMESPACE:-eysip-sessions}"
IMAGE="${IMAGE:-girisangarj/main-container:latest}"
STORAGE_SIZE="${STORAGE_SIZE:-5Gi}"
if [[ -z "${HOST_SUFFIX:-}" ]]; then
  if command -v minikube >/dev/null 2>&1 && minikube ip >/dev/null 2>&1; then
    HOST_SUFFIX="$(minikube ip).nip.io"
  else
    HOST_SUFFIX="ros2.localtest.me"
  fi
fi

usage() {
  cat <<EOF
Usage:
  $0 create <session-id>
  $0 delete <session-id>
  $0 status <session-id>
  $0 list
  $0 url <session-id>
  $0 render <session-id>

Environment:
  IMAGE=${IMAGE}
  NAMESPACE=${NAMESPACE}
  STORAGE_SIZE=${STORAGE_SIZE}
  HOST_SUFFIX=${HOST_SUFFIX}
EOF
}

require_kubectl() {
  if ! command -v kubectl >/dev/null 2>&1; then
    echo "kubectl is required but was not found in PATH" >&2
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
    -e "s|__STORAGE_SIZE__|${STORAGE_SIZE}|g" \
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

Convenience path routes:
  http://${host}/terminal/1
  http://${host}/terminal/2
  http://${host}/terminal/3
  http://${host}/terminal/4
  http://${host}/editor
  http://${host}/gazebo
  http://${host}/rviz

Root-path service hosts:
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
    create|delete|status|url|render)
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
      create_session "${session_id}"
      ;;
    delete)
      require_kubectl
      delete_session "${session_id}"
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
      print_urls "${session_id}"
      ;;
    render)
      render "${session_id}"
      ;;
  esac
}

main "$@"
