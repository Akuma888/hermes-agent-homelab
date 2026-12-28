# Self-Hosted Hermes Agent — Home Lab Platform

A self-hosted AI agent running 24/7 on repurposed hardware, built and documented as a platform-engineering exercise: containerized deployment, cost-capped inference, hardened messaging surface, and an honest build log including what broke.

**Status:** Build complete December 27, 2026; live since that morning. Local model: Qwen3.5-4B settled pick (Dec. 28, 2026), Ollama step closed Dec. 28, 2026: installed and tested (100% GPU, ~6.3 GiB, 57 tok/s, tool tests 6/6 thinking-on); Gemini restored as main model after a vault-write failure thinking-off, no automatic local fallback. Telegram gateway verified end to end, web-search tooling verified, ~$0.01 inference spend across first test exchanges against a $10/month hard cap.

## Architecture

```
Telegram (allowlisted to one user ID)
        │
        ▼
┌─────────────────────────────────────────────┐
│  Asus ROG Strix G512LW (always-on host)     │
│  Windows 10 · WSL2 · Docker Desktop         │
│                                             │
│  ┌───────────────────────────────────────┐  │
│  │ hermes container (gateway run)        │  │
│  │ image: nousresearch/hermes-agent      │  │
│  │ mem_limit 4G · shm 2gb                │  │
│  │ 127.0.0.1:8642 only (API server on, container-internal only — corrected Dec. 28, 2026)  │  │
│  │ volume: hermes-data -> /opt/data      │  │
│  └───────────────────────────────────────┘  │
└─────────────────────────────────────────────┘
        │
        ▼
Nous Portal (Free plan + pay-as-you-go credits)
  model: google/gemini-3.8-flash, reasoning: medium
  tools: web search & extract, browser automation
```

## Design decisions

- **Repurposed hardware, no purchase.** A 2020 gaming laptop (i7-10870H, 16 GB RAM, RTX 2070 8 GB) became the always-on host instead of buying a mini PC or hosting on the NAS. The NAS stays file/backup duty.
- **Test alongside, don't consolidate.** The agent runs next to an existing AI stack on a $10 pay-as-you-go budget with a hard monthly spend limit on the API key, so real burn rate is measured before any subscription commitment.
- **Model chosen on cost/tool-calling tradeoff.** Gemini 3.8 Flash ($0.83/$4.12 per M tokens at selection time) over frontier models 5–25× the price; chat-tuned models explicitly avoided because they are weak at agent tool loops. Model is switchable at runtime.
- **Named volume, not a bind mount.** Hermes keeps sessions in SQLite WAL mode; Windows bind mounts cross the Docker VM boundary (9p/drvfs) and can silently corrupt a WAL database. Data lives on a Docker named volume; backups are tar exports.
- **Least-privilege surface.** Telegram allowlist restricted to a single numeric user ID; gateway port bound to localhost only; API server on but container-internal only, not exposed (earlier "off" reports corrected Dec. 28, 2026); image/video/speech tools disabled to protect the test budget; telemetry off.
- **Secrets never transit chat.** API keys and bot tokens were entered by hand into setup wizards only and live in the container volume.

## Repository contents

- [`docker-compose.yml`](docker-compose.yml) — the exact deployment definition (no secrets; configuration lives in the volume).
- [`docs/build-log.md`](docs/build-log.md) — step-by-step build record, including failures and corrections.
- [`docs/architecture-and-security.md`](docs/architecture-and-security.md) — threat model, hardening choices, known limitations.
- [`docs/roadmap.md`](docs/roadmap.md) — remaining work: Obsidian second brain, Tailscale-only access, local Ollama model seat, backup schedule.

## Operations quick reference

```powershell
cd hermes-agent
docker compose up -d            # start gateway
docker compose logs -f hermes   # watch logs
docker compose restart          # restart gateway
# NEVER: docker compose down -v  (deletes the volume: keys, config, database)
```

Known limitation: Docker Desktop AutoStart is enabled (found off and turned on Dec. 27, 2026) but it starts on sign-in, not at boot, so after a Windows restart the agent stays down until sign-in; full reboot test passed Dec. 27, 2026 (everything returned after sign-in; auto sign-in deliberately off). Planned Windows restarts should `docker compose stop` first; the agent's write-safe-root is not a hard boundary. Windows Update active hours are set to 6 AM–midnight (verified on host Dec. 27, 2026) to keep update restarts overnight.

## Skills demonstrated

Docker / Docker Compose · WSL2 · container resource limits · SQLite WAL failure modes · API cost engineering and spend caps · Telegram bot gateway with allowlist access control · LLM tool-calling model selection · host power management for always-on service · technical documentation
