#!/usr/bin/env bash
set -Eeuo pipefail

NAMESPACE="${1:-kambista}"
DEPLOYMENT="${2:-reports-api}"
SERVICE="${3:-reports-api}"
PORT="${4:-3000}"

echo "Esperando rollout de ${DEPLOYMENT} en ${NAMESPACE}..."

kubectl rollout status \
  "deployment/${DEPLOYMENT}" \
  --namespace "${NAMESPACE}" \
  --timeout 120s

echo "Verificando pods..."

kubectl get pods \
  --namespace "${NAMESPACE}" \
  --selector "app=${DEPLOYMENT}"

echo "Iniciando port-forward temporal..."

kubectl port-forward \
  --namespace "${NAMESPACE}" \
  "service/${SERVICE}" \
  "${PORT}:${PORT}" > /tmp/reports-api-port-forward.log 2>&1 &

PORT_FORWARD_PID=$!

cleanup() {
  if kill -0 "${PORT_FORWARD_PID}" 2>/dev/null; then
    kill "${PORT_FORWARD_PID}"
  fi
}

trap cleanup EXIT

for attempt in {1..15}; do
  if curl --fail --silent "http://localhost:${PORT}/health" > /dev/null; then
    break
  fi

  if [[ "${attempt}" -eq 15 ]]; then
    echo "La API no respondió a /health"
    cat /tmp/reports-api-port-forward.log
    exit 1
  fi

  sleep 2
done

curl --fail --silent --show-error \
  "http://localhost:${PORT}/health"

curl --fail --silent --show-error \
  "http://localhost:${PORT}/ready"

echo
echo "Despliegue verificado correctamente."