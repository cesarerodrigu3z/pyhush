# PyHush — Product Requirements Document (MVP)

**Version:** 0.1 · **Status:** Draft · **Owner:** cocodev · **Purpose:** CCA-F Architecture skills demo

---

## 1. Overview

PyHush is a secrets management service (in the spirit of Azure Key Vault) built as a demonstration of modern software architecture practices: clean service design, versioned secret storage at scale, a fully automated CI/CD pipeline, reproducible development environments, and an AI assistant that makes secrets *discoverable* without ever exposing their values.

### Goals
1. Store and retrieve secrets securely with full version history, designed to scale.
2. Showcase engineering excellence: CI/CD, testing, security scanning, containerized environments, infrastructure-as-code readiness.
3. Provide an AI assistant that helps users find and understand secrets through metadata — a novel, security-conscious UX layer.

### Non-goals (MVP)
- Multi-tenancy, RBAC beyond a basic token model, HSM integration, key management (signing/wrapping), SDKs for other languages, high-availability clustering.

---

## 2. Personas

| Persona | Need |
|---|---|
| **Developer** | Store/retrieve secrets from apps and CI pipelines via API/CLI |
| **Platform engineer** | Audit usage, enforce hygiene, manage lifecycle |
| **New team member** | Find the right secret among hundreds without tribal knowledge → AI assistant |

---

## 3. Functional Requirements

### 3.1 Secret storage & retrieval
- **FR-1:** Create a secret with `name`, `value`, optional `tags`, `description`, `expires_at`.
- **FR-2:** Retrieve latest value of a secret by name (authenticated).
- **FR-3:** Retrieve a specific version by `name + version`.
- **FR-4:** List secrets returning metadata only — values are never included in list responses.
- **FR-5:** Soft delete with recovery window (default 7 days) before purge.

### 3.2 Versioning at scale
- **FR-6:** Every write to an existing name creates an immutable new version; versions are never mutated.
- **FR-7:** Version records store: monotonically increasing version number, created_at, created_by, content hash.
- **FR-8:** Pagination on all list endpoints (cursor-based, not offset — scales past millions of rows).
- **FR-9:** Storage layout designed for horizontal growth: secrets table partitioned/keyed by name hash; values stored as encrypted blobs referenced by (name, version).
- **FR-10:** Configurable retention policy: keep last N versions or all (MVP default: all, with N documented as the scale lever).

### 3.3 Security
- **FR-11:** Envelope encryption: each secret value encrypted with a unique data key (AES-256-GCM); data keys encrypted by a master key derived via Argon2id from a vault password (MVP) — architecture leaves a seam to swap in a cloud KMS.
- **FR-12:** Bearer-token authentication on all endpoints; tokens scoped read-only or read-write.
- **FR-13:** Append-only audit log: every operation records actor, action, secret name, version, timestamp, result. Values are never logged.
- **FR-14:** Secrets never appear in logs, error messages, or traces.

### 3.4 AI assistant ("Hush Assistant")
- **FR-15:** Chat endpoint (`POST /assistant/query`) accepting natural-language questions.
- **FR-16:** The assistant operates through read-only, metadata-only tools:
  - `search_secrets_metadata(query, tags)` — fuzzy/semantic search over names, tags, descriptions
  - `get_version_history(name)` — version timeline with actors and timestamps
  - `query_audit_log(filters)` — who did what, when
- **FR-17:** Hard guardrail: no assistant tool has access to decrypted values or the encryption layer. Enforced architecturally (separate service boundary / DB role without access to the values store), not by prompting alone.
- **FR-18:** Assistant answers return secret *references* (name, version, tags) that the user can then fetch through the normal authenticated API.
- **FR-19:** Example queries the MVP must handle:
  - "Which secret holds the production database password?"
  - "Show me the rotation history of the payments API key."
  - "What secrets under prod/ haven't been rotated in 90 days?"

#### 3.4.1 Semantic search
- **FR-20:** Secret metadata (name, description, tags) is embedded at write time; embeddings stored alongside metadata (pgvector in the metadata store).
- **FR-21:** `search_secrets_metadata` performs hybrid retrieval: keyword match + vector similarity, merged and ranked, so "the key for sending customer emails" resolves to `smtp/sendgrid-prod` with no keyword overlap.
- **FR-22:** Embeddings are computed only from metadata fields — values never enter the embedding pipeline (enforced at the service boundary, same as all assistant tooling).

#### 3.4.2 Orphan & hygiene analysis
- **FR-23:** Assistant tool `analyze_orphans(inactive_days)` identifies secrets with zero read operations in the given window (default 180 days), returning name, last access, last rotation, and owner.
- **FR-24:** Each orphan result includes a suggested action: archive, delete (soft), or investigate — based on age, version count, and access history.

#### 3.4.3 Vault reports
- **FR-25:** `POST /assistant/report` generates an on-demand **Vault Health Report** covering: rotation compliance (secrets past policy age), upcoming expirations, orphan candidates, naming-convention outliers, and activity summary (creates/rotations/deletes in period).
- **FR-26:** Reports are produced by the assistant from metadata/audit tools and rendered in two formats: Markdown (CLI: `pyhush report`) and JSON (for pipeline consumption — e.g., a scheduled CI job that fails or alerts on compliance regressions).
- **FR-27:** Reports are reproducible: each report records the query window and data snapshot timestamp; no secret values ever appear in any report output.

### 3.5 Interfaces
- **FR-28:** REST API (FastAPI) with OpenAPI docs auto-generated.
- **FR-29:** CLI (`pyhush set|get|list|history|ask|report`) built on the same API client.

---

## 4. Engineering Environment & CI/CD (first-class deliverables)

### 4.1 Development environment
- **ENG-1:** Dev container (`devcontainer.json` + Dockerfile) — one-command reproducible environment.
- **ENG-2:** `docker-compose.yml` spinning up API + PostgreSQL + assistant service locally.
- **ENG-3:** Dependency management with `uv` (or Poetry); lockfile committed.
- **ENG-4:** Pre-commit hooks: `ruff` (lint + format), `mypy` (strict typing), secret-detection hook (e.g., gitleaks) — a secrets manager that leaks secrets in git is the demo's anti-joke.
- **ENG-5:** Makefile/justfile with canonical tasks: `make dev`, `make test`, `make lint`, `make run`.

### 4.2 CI pipeline (GitHub Actions)
- **ENG-6:** On every PR: lint → type-check → unit tests → integration tests (spun up via docker-compose service containers) → coverage gate (≥85%).
- **ENG-7:** Security stage: `bandit` (SAST), `pip-audit` (dependency CVEs), `gitleaks` (secret scanning), Trivy scan on the built image.
- **ENG-8:** Build stage: multi-stage Docker build, image tagged with git SHA, pushed to registry (GHCR).
- **ENG-9:** Branch protection: PRs require green pipeline + review.

### 4.3 CD pipeline
- **ENG-10:** Merge to `main` → deploy to a staging environment (container platform of choice — Fly.io / Azure Container Apps / k8s manifests included as IaC).
- **ENG-11:** Tagged release (`v*`) → semantic-release generates changelog, publishes versioned image, deploys to "prod" demo environment.
- **ENG-12:** Smoke tests run post-deploy; automatic rollback on failure.
- **ENG-13:** Database migrations via Alembic, executed as a pipeline step with dry-run check on PRs.

### 4.4 Observability (demo-scope)
- **ENG-14:** Structured JSON logging, `/health` and `/metrics` (Prometheus) endpoints, request tracing IDs.

---

## 5. Architecture Summary

```
            ┌────────────┐        ┌──────────────────┐
  CLI ────► │  REST API   │──────► │  Secrets Service │──► Encrypted value store
  Apps ───► │  (FastAPI)  │        │  (versioning,    │        (PostgreSQL)
            └─────┬──────┘        │   envelope enc.) │
                  │               └──────────────────┘
                  ▼                        │ metadata only (separate DB role)
            ┌────────────┐                 ▼
            │   Hush     │        ┌──────────────────┐
            │ Assistant  │──────► │ Metadata + Audit │
            │ (Claude +  │        │      store       │
            │ tool use)  │        └──────────────────┘
            └────────────┘
```

Key architectural statement: the assistant lives on the other side of a privilege boundary. Its database role physically cannot read the values table.

---

## 6. Success Criteria (demo script)

1. `make dev` → full environment up in under 2 minutes.
2. Open a PR with a failing test → pipeline blocks merge; fix → green → auto-deploy to staging.
3. Store a secret, rotate it 3 times, list versions, retrieve v2.
4. Ask the assistant "which secret is the prod DB password?" → correct reference returned, value never shown.
5. Ask a semantic query with no keyword overlap ("the key for sending customer emails") → correct reference found.
6. Run `pyhush report` → Vault Health Report flags a seeded orphan and an expiring cert; show the JSON variant consumed by a scheduled CI job.
7. Show the audit log capturing everything, including the assistant's tool calls.
8. Tag `v0.1.0` → changelog, versioned image, prod deploy — all automatic.

## 7. Milestones

| # | Milestone | Contents |
|---|---|---|
| M1 | Skeleton + environment | Repo, devcontainer, CI lint/test stages, FastAPI hello |
| M2 | Core vault | CRUD, envelope encryption, versioning, migrations |
| M3 | Pipeline complete | Security scans, image build, staging CD, smoke tests |
| M4 | Assistant core | Metadata tools, Claude integration, guardrail boundary |
| M5 | Assistant intelligence | Semantic search (pgvector), orphan analysis, Vault Health Report (MD + JSON) |
| M6 | Polish | Audit log surface, CLI `ask`/`report`, release flow, README + architecture doc |

## 8. Risks & Mitigations

- **Assistant leaks values** → architectural isolation (separate DB role, no decrypt path), plus tests asserting values never appear in assistant responses.
- **Scale claims unproven** → include a seed script generating 100k secrets / 1M versions and demonstrate pagination + query latency.
- **Demo environment fragility** → everything containerized; smoke tests + rollback in CD.