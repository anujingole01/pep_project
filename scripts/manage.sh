#!/usr/bin/env bash
# =============================================================================
# manage.sh — Polyglot Sandbox Automator CLI
# Usage: ./scripts/manage.sh <command>
# Commands: setup | build | test | clean | logs
# =============================================================================

set -euo pipefail

# ── Colours ───────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Colour

# ── Helpers ───────────────────────────────────────────────────────────────────
info()    { echo -e "${CYAN}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[✓]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[✗]${NC}    $*" >&2; }
header()  { echo -e "\n${BOLD}${CYAN}═══ $* ═══${NC}\n"; }

# Project root = parent of the script's directory
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="${PROJECT_ROOT}/tmp"
API_URL="http://localhost:3000"

# ── Command: setup ────────────────────────────────────────────────────────────
cmd_setup() {
  header "SETUP"

  # Check docker
  if command -v docker &>/dev/null; then
    success "docker found: $(docker --version)"
  else
    error "docker not found. Please install Docker Desktop."
    exit 1
  fi

  # Check git
  if command -v git &>/dev/null; then
    success "git found: $(git --version)"
  else
    error "git not found. Please install Git."
    exit 1
  fi

  # Create tmp directory
  mkdir -p "${TMP_DIR}"
  success "tmp directory ready: ${TMP_DIR}"

  # Pull base images
  info "Pulling base images..."
  docker pull python:3.12-slim
  docker pull node:20-alpine
  docker pull alpine:3.19
  docker pull eclipse-temurin:21-alpine
  success "Base images pulled."
}

# ── Command: build ────────────────────────────────────────────────────────────
cmd_build() {
  header "BUILD"

  # Get git commit SHA (or 'dev' if not in a repo)
  COMMIT_SHA=$(git -C "${PROJECT_ROOT}" rev-parse --short HEAD 2>/dev/null || echo "dev")
  info "Tagging images with commit: ${COMMIT_SHA}"

  # Build Python runner
  info "Building sandbox-python..."
  docker build \
    -t "sandbox-python:latest" \
    -t "sandbox-python:${COMMIT_SHA}" \
    "${PROJECT_ROOT}/containers/python"
  success "sandbox-python built and tagged."

  # Build Node.js runner
  info "Building sandbox-nodejs..."
  docker build \
    -t "sandbox-nodejs:latest" \
    -t "sandbox-nodejs:${COMMIT_SHA}" \
    "${PROJECT_ROOT}/containers/nodejs"
  success "sandbox-nodejs built and tagged."

  # Build C runner
  info "Building sandbox-c..."
  docker build \
    -t "sandbox-c:latest" \
    -t "sandbox-c:${COMMIT_SHA}" \
    "${PROJECT_ROOT}/containers/c"
  success "sandbox-c built and tagged."

  # Build C++ runner
  info "Building sandbox-cpp..."
  docker build \
    -t "sandbox-cpp:latest" \
    -t "sandbox-cpp:${COMMIT_SHA}" \
    "${PROJECT_ROOT}/containers/cpp"
  success "sandbox-cpp built and tagged."

  # Build Java runner
  info "Building sandbox-java..."
  docker build \
    -t "sandbox-java:latest" \
    -t "sandbox-java:${COMMIT_SHA}" \
    "${PROJECT_ROOT}/containers/java"
  success "sandbox-java built and tagged."

  # Build API
  info "Building sandbox-api..."
  docker build \
    -t "sandbox-api:latest" \
    -t "sandbox-api:${COMMIT_SHA}" \
    -f "${PROJECT_ROOT}/containers/api/Dockerfile" \
    "${PROJECT_ROOT}"
  success "sandbox-api built and tagged."

  echo ""
  success "All images built with tag :${COMMIT_SHA}"
}

# ── Command: test ─────────────────────────────────────────────────────────────
cmd_test() {
  header "TEST"

  # Start services
  info "Starting services with docker compose..."
  docker compose -f "${PROJECT_ROOT}/docker-compose.yml" up -d
  success "Services started."

  # Wait for API health check (up to 30s)
  info "Waiting for API to be ready..."
  RETRIES=0
  MAX_RETRIES=30
  until curl -sf "${API_URL}/health" &>/dev/null; do
    RETRIES=$((RETRIES + 1))
    if [ "${RETRIES}" -ge "${MAX_RETRIES}" ]; then
      error "API did not become ready within ${MAX_RETRIES}s."
      docker compose -f "${PROJECT_ROOT}/docker-compose.yml" logs
      exit 1
    fi
    sleep 1
  done
  success "API is ready."

  PASS=0
  FAIL=0

  # ── Python test ──────────────────────────────────────────────────────────────
  info "Running Python Hello World test..."
  PYTHON_RESPONSE=$(curl -sf -X POST "${API_URL}/execute" \
    -H "Content-Type: application/json" \
    -d '{"language":"python","code":"print(\"Hello from Python\")"}' || echo "CURL_FAILED")

  if echo "${PYTHON_RESPONSE}" | grep -q "Hello from Python"; then
    success "Python test PASSED  → $(echo "${PYTHON_RESPONSE}" | tr -d '\n')"
    PASS=$((PASS + 1))
  else
    error "Python test FAILED  → ${PYTHON_RESPONSE}"
    FAIL=$((FAIL + 1))
  fi

  # ── Node.js test ─────────────────────────────────────────────────────────────
  info "Running Node.js Hello World test..."
  NODE_RESPONSE=$(curl -sf -X POST "${API_URL}/execute" \
    -H "Content-Type: application/json" \
    -d '{"language":"nodejs","code":"console.log(\"Hello from Node.js\")"}' || echo "CURL_FAILED")

  if echo "${NODE_RESPONSE}" | grep -q "Hello from Node.js"; then
    success "Node.js test PASSED → $(echo "${NODE_RESPONSE}" | tr -d '\n')"
    PASS=$((PASS + 1))
  else
    error "Node.js test FAILED → ${NODE_RESPONSE}"
    FAIL=$((FAIL + 1))
  fi

  # ── C test ─────────────────────────────────────────────────────────────
  info "Running C Hello World test..."
  C_RESPONSE=$(curl -sf -X POST "${API_URL}/execute" \
    -H "Content-Type: application/json" \
    -d '{"language":"c","code":"#include <stdio.h>\nint main() { printf(\"Hello from C\\n\"); return 0; }"}' || echo "CURL_FAILED")

  if echo "${C_RESPONSE}" | grep -q "Hello from C"; then
    success "C test PASSED       → $(echo "${C_RESPONSE}" | tr -d '\n')"
    PASS=$((PASS + 1))
  else
    error "C test FAILED       → ${C_RESPONSE}"
    FAIL=$((FAIL + 1))
  fi

  # ── C++ test ───────────────────────────────────────────────────────────
  info "Running C++ Hello World test..."
  CPP_RESPONSE=$(curl -sf -X POST "${API_URL}/execute" \
    -H "Content-Type: application/json" \
    -d '{"language":"cpp","code":"#include <iostream>\nint main() { std::cout << \"Hello from C++\" << std::endl; return 0; }"}' || echo "CURL_FAILED")

  if echo "${CPP_RESPONSE}" | grep -q "Hello from C++"; then
    success "C++ test PASSED     → $(echo "${CPP_RESPONSE}" | tr -d '\n')"
    PASS=$((PASS + 1))
  else
    error "C++ test FAILED     → ${CPP_RESPONSE}"
    FAIL=$((FAIL + 1))
  fi

  # ── Java test ──────────────────────────────────────────────────────────
  info "Running Java Hello World test..."
  JAVA_RESPONSE=$(curl -sf -X POST "${API_URL}/execute" \
    -H "Content-Type: application/json" \
    -d '{"language":"java","code":"public class Main { public static void main(String[] args) { System.out.println(\"Hello from Java\"); } }"}' || echo "CURL_FAILED")

  if echo "${JAVA_RESPONSE}" | grep -q "Hello from Java"; then
    success "Java test PASSED    → $(echo "${JAVA_RESPONSE}" | tr -d '\n')"
    PASS=$((PASS + 1))
  else
    error "Java test FAILED    → ${JAVA_RESPONSE}"
    FAIL=$((FAIL + 1))
  fi

  # ── Cache test ───────────────────────────────────────────────────────────────
  info "Running cache test (second identical request should return cached: true)..."
  CACHE_RESPONSE=$(curl -sf -X POST "${API_URL}/execute" \
    -H "Content-Type: application/json" \
    -d '{"language":"python","code":"print(\"Hello from Python\")"}' || echo "CURL_FAILED")

  if echo "${CACHE_RESPONSE}" | grep -q '"cached":true'; then
    success "Cache test PASSED   → cached:true"
    PASS=$((PASS + 1))
  else
    error "Cache test FAILED   → ${CACHE_RESPONSE}"
    FAIL=$((FAIL + 1))
  fi

  # ── Summary ──────────────────────────────────────────────────────────────────
  echo ""
  echo -e "${BOLD}Test Summary: ${GREEN}${PASS} passed${NC} / ${RED}${FAIL} failed${NC}"

  if [ "${FAIL}" -gt 0 ]; then
    exit 1
  fi
}

# ── Command: clean ────────────────────────────────────────────────────────────
cmd_clean() {
  header "CLEAN"

  info "Stopping and removing containers + volumes..."
  docker compose -f "${PROJECT_ROOT}/docker-compose.yml" down -v --remove-orphans 2>/dev/null || true
  success "Containers removed."

  info "Removing sandbox images..."
  for img in sandbox-api sandbox-python sandbox-nodejs sandbox-c sandbox-cpp sandbox-java; do
    docker images --filter "reference=${img}" -q | xargs -r docker rmi -f 2>/dev/null || true
    success "  ${img} images removed."
  done

  info "Clearing tmp directory..."
  rm -rf "${TMP_DIR:?}"/*
  success "tmp/ cleared."

  success "Clean complete."
}

# ── Command: logs ─────────────────────────────────────────────────────────────
cmd_logs() {
  header "LOGS (Ctrl+C to stop)"
  info "Tailing logs — ERROR/CRITICAL highlighted in red..."
  echo ""
  docker compose -f "${PROJECT_ROOT}/docker-compose.yml" logs -f 2>&1 | \
    GREP_COLOR='01;31' grep --color=always -E "ERROR|CRITICAL|$"
}

# ── Dispatch ──────────────────────────────────────────────────────────────────
COMMAND="${1:-help}"

case "${COMMAND}" in
  setup)  cmd_setup  ;;
  build)  cmd_build  ;;
  test)   cmd_test   ;;
  clean)  cmd_clean  ;;
  logs)   cmd_logs   ;;
  help|--help|-h)
    echo -e "${BOLD}Polyglot Sandbox Automator — manage.sh${NC}"
    echo ""
    echo "Usage: ./scripts/manage.sh <command>"
    echo ""
    echo "Commands:"
    echo "  setup   Verify Docker/Git, create tmp dir, pull base images"
    echo "  build   Build & tag all Docker images with current Git commit SHA"
    echo "  test    Start services + run Hello World integration tests"
    echo "  clean   Remove containers, images, volumes, and temp files"
    echo "  logs    Tail compose logs with ERROR/CRITICAL highlighted in red"
    ;;
  *)
    error "Unknown command: '${COMMAND}'"
    echo "Run './scripts/manage.sh help' for usage."
    exit 1
    ;;
esac
