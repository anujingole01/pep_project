# The OmniCode Sandbox Automator

> A containerized, automated code-execution platform — a simplified LeetCode/Replit backend.

---

## Features

- **TypeScript REST API** — `POST /execute` accepts code and runs it in an isolated Docker container
- **Python, Node.js, C, C++ & Java runners** — non-root users, network isolation, memory & CPU limits
- **Redis** — result caching (TTL 5 min) + sliding-window rate limiting (10 req/60 s)
- **Full lifecycle CLI** — `scripts/manage.sh` with `setup / build / test / clean / logs`
- **Docker Compose orchestration** — single command to run everything

---

## Project Structure

```
/
├── src/                        ← TypeScript Runner API
│   ├── index.ts                ← Express entry point
│   ├── types.ts                ← Shared interfaces
│   ├── routes/
│   │   └── execute.ts          ← POST /execute
│   ├── services/
│   │   ├── runner.ts           ← Docker container spawner
│   │   └── cache.ts            ← Redis cache helper
│   └── middleware/
│       └── rateLimiter.ts      ← Redis-backed rate limiter
├── containers/
│   ├── api/Dockerfile          ← API image (multi-stage)
│   ├── python/Dockerfile       ← Python 3.12 runner
│   └── nodejs/Dockerfile       ← Node.js 20 runner
├── scripts/
│   └── manage.sh               ← Automation CLI
├── docker-compose.yml
└── tmp/                        ← Ephemeral code files (auto-created)
```

---

## Quick Start

> **Prerequisite:** Docker Desktop must be running.

```bash
# 1. Check tools and pull base images
./scripts/manage.sh setup

# 2. Build all Docker images (tagged with Git commit SHA)
./scripts/manage.sh build

# 3. Run integration tests (Hello World in Python & Node.js)
./scripts/manage.sh test

# 4. Tail logs with error highlighting
./scripts/manage.sh logs

# 5. Tear everything down
./scripts/manage.sh clean
```

---

## API Reference

### `POST /execute`

**Request:**
```json
{
  "language": "python",   // "python" | "nodejs"
  "code": "print('Hello')"
}
```

**Response:**
```json
{
  "stdout": "Hello\n",
  "stderr": "",
  "exitCode": 0,
  "cached": false
}
```

### `GET /health`
Returns `{ "status": "ok" }`.

---

## Security Practices

| Practice | Detail |
|---|---|
| Non-root execution | All runner containers use a `runner` user (UID 1001) |
| Ephemeral containers | `--rm` flag — container is deleted after each run |
| Network isolation | `--network none` — runner has no internet access |
| Resource limits | `--memory=256m --cpus=0.5` per execution |
| Temp file cleanup | Code files deleted immediately after execution |

---

## Learning Objectives

- **Environment parity** with Docker
- **CI/CD fundamentals** via shell scripting
- **Infrastructure as Code** with Docker Compose
- **Container security & isolation**
- **Redis** for caching and rate limiting
