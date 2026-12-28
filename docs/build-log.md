# Build Log — December 27, 2026

One-morning build, roughly 8:00–10:00 AM CT, including church. Recorded honestly, failures included, because the corrections are the engineering.

## 1. Host selection

Options considered: Synology NAS as host, buying a mini PC, or an always-on Asus ROG Strix G512LW laptop already owned. Chose the laptop: zero purchase, discrete GPU (RTX 2070 8 GB) for a future local-model seat, NAS stays in its file/backup role.

Inventory corrected the plan twice: the laptop runs **Windows 10 Home** (plan assumed 11) with **192 GB free** (plan assumed ~213 GB), 15.8 GB usable RAM, i7-10870H. 16 GB RAM shared by Windows + agent + future local model is the top risk; a DDR4-3200 SO-DIMM upgrade was researched but not bought.

## 2. Host prep

- Power: AC sleep/hibernate timeouts set to never; lid-close set to do nothing.
- Virtualization scare: `VirtualizationFirmwareEnabled` reported False, initially diagnosed as VT-x off in BIOS. Wrong — a hypervisor was already running, making that flag a known false negative. `HypervisorPresent` after reboot returned True. No BIOS change needed. Lesson: verify with a discriminator test before acting on a single flag.
- WSL2: first `wsl --install -d Ubuntu` only enabled Windows features; after reboot no distro existed. Rerunning the install provisioned Ubuntu 2 successfully.
- Docker Desktop 4.103.0 installed via winget (hash-verified); Engine 29.10.2, Compose v5.8.1, hello-world verified. A pending post-install reboot was cleared before setup.

## 3. Staging the agent

Pulled `nousresearch/hermes-agent:stable` (5.9 GB on disk; first pull was cut off mid-download and resumed reusing completed layers at ~2 MB/s). Wrote the Compose file, validated with `docker compose config`, created no container yet.

**Correction that mattered:** the first Compose draft bind-mounted a Windows folder for agent data. Review caught that Hermes' SQLite `state.db` runs in WAL mode and Windows bind mounts (9p/drvfs across the Docker VM boundary) can silently corrupt WAL databases while still passing integrity checks. Switched to a named volume before first run, when there was nothing to migrate. Added `shm_size: 2gb` for browser tooling.

## 4. Inference provider and cost control

Chose Nous Portal **Free plan + $10 pay-as-you-go top-up** over a $20/month subscription: measure real burn rate first, consolidate later only if it earns it. Created an API key with a **$10/month hard spend limit**.

Billing subtlety worth knowing: Portal OAuth sign-in spends plan included usage (zero-priced models only on Free), while API keys and top-up credits are the pay-as-you-go route. Setup used the own-key route; usage reporting later confirmed top-up credits being drawn ($9.99 remaining after first tests).

## 5. Model selection

From the live catalog with per-million-token pricing: rejected frontier models at $8–$20 input (would drain a $10 test budget in a few agent loops) and chat-tuned Hermes-4 models (documented as weak at tool-calling loops). Selected **google/gemini-3.8-flash** ($0.83/$4.12) — strong tool calling, ~1M context, cheap. Reasoning effort: medium. Tool Gateway: web search + browser automation on; image/video/speech off to protect budget. Telemetry off.

## 6. Messaging surface

Telegram chosen as the first surface (email considered and deferred). Bot created via BotFather; token entered by hand into the gateway wizard only. **Allowlist restricted to one numeric user ID** — leaving it empty would mean open access for anyone who finds the bot, and the agent has terminal access. Home channel set for scheduled-job delivery.

## 7. Verification

- Gateway container started; Telegram test message answered 9:55 AM CT.
- Web-search test (live weather query) passed, proving tool routing, not just chat.
- `/usage`: 5 API calls, ~82K tokens (mostly prompt-cached), **$9.99 of $10 credits remaining**.
- Health check: 523 MiB of 4 GiB memory limit, 0 restarts, no errors in 500 log lines.

## 8. Post-launch findings

- Laptop was on Wi-Fi at a different DHCP address than expected; Ethernet cable was plugged in but the adapter showed no link. Resolved same day (Dec. 27, 2026): Ethernet link came up, laptop wired with Wi-Fi offline, and a DHCP reservation for the wired interface was set and verified in the router's reserved-addresses list. (The address the plan had assumed for the laptop in fact belonged to another device on the LAN.)
- Tailscale was installed but offline on an old version; updated Dec. 27, 2026 (installer hash verified, service auto-start), laptop signed in Dec. 27, 2026, laptop verified connected in admin console Dec. 27, 2026; phone/NAS in machine list, phone online unconfirmed, console version discrepancy open; tray startup off, unattended mode decision pending.
- Windows Update active hours were found set backwards (9 PM–6 AM, allowing daytime update restarts); corrected to 6 AM–midnight and verified by read-back on host Dec. 27, 2026.
- Only ~2.8 GB RAM free with a browser resident — local-model seat waits for steady-state measurement.
- Obsidian vault sync set up Dec. 27, 2026: two-way laptop↔NAS sync via Synology Drive, on-demand sync off (files fully local for container reads), dotfiles excluded so app settings stay per-device, both directions tested (NAS-side edit arrived in 6 seconds), starts at sign-in. Container mount completed read-write at `/vault` Dec. 27, 2026; agent-written test note hash-identical across laptop/NAS copies, no write errors.
- Container restart-persistence test passed Dec. 27, 2026; full host reboot untested (Docker Desktop starts at sign-in caveat stands). Daily local `hermes-data` backup completed Dec. 27, 2026 (3:30 AM archive of volume + Compose file with checksum, brief container pause for clean DB copy, scheduled run verified independently, restore test into a separate volume passed with databases integrity-ok and config/auth identical; nothing syncs to the NAS). Caveats: local-only, archives contain secrets under restricted ACL, signed-in session required, retention set to 30 days and dummy-file tested Dec. 27, 2026, age-encrypted NAS backup copy completed Dec. 27, 2026 (encrypted archive on NAS, owner decrypted it in the restore test, one unreadable duplicate deleted, local backups intact, agent running clean; key held by owner offline). Build complete; local-model seat reopened Dec. 28, 2026 with Qwen3.5-4B as settled pick. Final reconciliation Dec. 27, 2026: full reboot test passed (all returned after sign-in, auto sign-in deliberately off), Tailscale unattended mode on with phone reached over Wi-Fi and mobile data, NAS retention 30 days in both places. Known limits: agent down after reboot until sign-in; planned restarts should `docker compose stop` first; write-safe-root is not a hard boundary. Still open: first unattended backup log check, paper-key verification + Compose copy off-laptop, off-building copy decision. Tailscale key expiry disabled for the host laptop only Dec. 27, 2026, console verified. Backup script now waits up to 10 minutes for Docker; Docker Desktop AutoStart found off and enabled. Local-model fit check (read-only, nothing installed): ≥64k context requirement plus ~13k fixed overhead against ~6.1/8 GiB free VRAM and ~2.6/15.8 GB free RAM fits only a 4B Q4 model — owner decided Dec. 27, 2026 to skip/defer, then superseded Dec. 28, 2026: Qwen3.5-4B recorded as the settled local-model pick and the Ollama step reopened (fit: total 4.61–5.11 GiB at q8 KV against ~6.1 GiB free VRAM at 64k context). Install pending. Still open: phone on Tailscale, offsite/encrypted backup copy, full reboot test.
- Local-model step closed Dec. 28, 2026: Ollama 0.40.26 + Qwen3.5-4B Q4_K_M at num_ctx 65536, q8 KV, loopback-only; 100% GPU ~6.3 GiB, 57 tok/s, tool tests 6/6 thinking-on. Vault-write test failed thinking-off (wrong path, no read-back, false success report); Gemini restored as main model, no automatic local fallback, retest after RAM. Correction: the Hermes API server is actually ON since at least Dec. 27, 2026 (container-internal only, not exposed); earlier "off" reports retired.
