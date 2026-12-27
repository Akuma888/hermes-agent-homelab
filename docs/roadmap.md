# Roadmap

Remaining build steps, in order:

1. **Host hardening finish:** ~~MyASUS battery charge cap at 80%~~ (done Dec. 27, 2026), ~~DHCP reservation~~ (done Dec. 27, 2026 — wired Ethernet link up, reservation set and verified in the router), ~~Windows Update active hours 6 AM–midnight~~ (done Dec. 27, 2026 — set and read back on host).
2. **Second brain:** vault folder syncing two-way between laptop and Synology NAS via Synology Drive (no paid Obsidian Sync), on-demand sync off so files are fully local, dotfiles excluded, both directions tested Dec. 27, 2026. Remaining: mount the vault into the agent container (read-write decision pending; recreate doubles as the persistence test) and first open in Obsidian.
3. **Private access:** Tailscale updated and signed in on laptop + phone; agent reachable tailnet-only, never port-forwarded.
4. **Local model seat:** Ollama on the RTX 2070 (7–8B class models) registered with the agent for offline/zero-marginal-cost work, gated on RAM headroom measurement.
5. **Backups:** scheduled tar-export of the `hermes-data` volume to a folder that syncs to the NAS, with a tested restore.
6. **Persistence test:** restart the gateway and the host; verify Telegram service returns unattended (post sign-in).
7. **Cost review:** after a month of real usage, decide pay-as-you-go vs subscription vs local-first routing from measured burn rate.

## Resume bullets (interview-defensible)

- Self-hosted an always-on AI agent (Hermes Agent) in Docker on repurposed hardware: WSL2, Docker Compose with resource limits, named-volume persistence after identifying a SQLite WAL corruption risk on Windows bind mounts.
- Engineered inference cost controls: pay-as-you-go credits with a hard monthly API-key spend cap, model selected on published per-token pricing and tool-calling capability; measured ~$0.01 spend across initial verification tests.
- Hardened the messaging surface: single-user Telegram allowlist, localhost-only port binding, disabled API server and unused tool classes, secrets kept out of chat and source control.
- Documented architecture, threat model, build log, and roadmap in a public GitHub repository.
