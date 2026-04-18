#!/usr/bin/env bash
# Start Keycloak for MedDiagnose local development
# Run from project root: ./scripts/start-keycloak.sh

set -e
cd "$(dirname "$0")/.."

echo "Starting Keycloak..."
docker compose -f docker-compose.keycloak.yml up -d

echo ""
echo "Waiting for Keycloak to be ready (may take ~60 seconds)..."
for i in {1..30}; do
  if curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/health/ready 2>/dev/null | grep -q 200; then
    echo ""
    echo "Keycloak is ready!"
    echo ""
    echo "  Admin:  http://localhost:8080 (admin / admin)"
    echo "  Realm:  meddiagnose"
    echo "  Login:  http://localhost:8001/api/v1/auth/keycloak/login"
    echo ""
    echo "  Test users: keycloak.patient@meddiagnose.demo / Patient@123"
    echo "              keycloak.doctor@meddiagnose.demo / Doctor@123"
    echo ""
    exit 0
  fi
  sleep 2
  printf "."
done

echo ""
echo "Keycloak may still be starting. Check: http://localhost:8080"
exit 0
