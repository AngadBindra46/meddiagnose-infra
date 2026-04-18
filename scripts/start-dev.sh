#!/bin/bash
# Start MedDiagnose for local development (avoids Docker port conflicts)
set -e
cd "$(dirname "$0")/.."

echo "Starting MedDiagnose dev servers..."
echo ""

# Start backend on 8001 (8000 often used by Docker)
echo "1. Starting backend on http://localhost:8001"
cd backend
python -m uvicorn app.main:app --host 0.0.0.0 --port 8001 &
BACKEND_PID=$!
cd ..

# Wait for backend to be ready
sleep 3
if curl -s -o /dev/null -w "%{http_code}" http://localhost:8001/health | grep -q 200; then
  echo "   Backend ready."
else
  echo "   Backend may still be starting..."
fi

# Start frontend on 5174 (5173 often used by Docker)
echo ""
echo "2. Starting frontend on http://localhost:5174"
cd web-dashboard
npm run dev &
FRONTEND_PID=$!
cd ..

echo ""
echo "=========================================="
echo "MedDiagnose is running!"
echo ""
echo "  App:    http://localhost:5174"
echo "  Login:  patient1@gmail.com / Patient@123"
echo ""
echo "Press Ctrl+C to stop both servers."
echo "=========================================="

wait $BACKEND_PID $FRONTEND_PID
