# Roadmap

Remaining build steps, in order:

1. **Host hardening finish:** ~~MyASUS battery charge cap at 80%~~ (done Dec. 27, 2026), ~~DHCP reservation~~ (done Dec. 27, 2026 — wired Ethernet link up, reservation set and verified in the router), ~~Windows Update active hours 6 AM–midnight~~ (done Dec. 27, 2026 — set and read back on host).
2. ~~**Second brain**~~ — done Dec. 27, 2026: vault syncing two-way laptop↔NAS via Synology Drive (on-demand off, dotfiles excluded, both directions tested) and mounted read-write into the agent container at `/vault`; agent-written test note verified hash-identical on laptop and NAS copies.
3. **Private access:** Tailscale updated and laptop signed in Dec. 27, 2026; laptop verified connected in the admin console Dec. 27, 2026; phone and NAS present in the machine list (phone online state unconfirmed; console client-version discrepancy open); tray startup off, unattended mode recommended, decision pending. Agent reachable tailnet-only, never port-forwarded.
4. ~~**Local model seat**~~ — closed as deferred Dec. 27, 2026 (owner decision: skip Ollama pending the RAM-upgrade decision). fit check done read-only Dec. 27, 2026, nothing installed. The agent requires ≥64k context with ~13k tokens fixed overhead; free VRAM ~6.1/8 GiB and RAM ~2.6/15.8 GB leave room only for a 4B Q4 model, with tool-reliability below the current cloud model and negligible savings at current spend.
5. ~~**Backups**~~ — done Dec. 27, 2026: daily 3:30 AM local archive of the `hermes-data` volume + Compose file with checksum (brief container pause for a clean database copy), scheduled-task run verified independently, restore test into a separate volume passed (all files restored, databases integrity-ok, config/auth identical). Caveats: local-only does not protect against host loss; archives contain secrets (restricted folder ACL); signed-in session required; retention set to 30 days Dec. 27, 2026 (dummy-file tested: 31/45-day sets deleted, newest always kept, deletions only after a verified backup and logged; dry run clean, real scheduled run succeeded); offsite/encrypted copy approved Dec. 27, 2026 and starting: age-encrypted second copy to a private NAS folder with a scoped account, private key held by the owner in a password manager and on paper, never in chat. Backup script waits up to 10 minutes for Docker (stand-in tested, clean failure path, real scheduled run succeeded, retention dry run clean).
6. **Persistence test:** container restart-persistence passed Dec. 27, 2026; full host reboot still untested (Docker Desktop AutoStart enabled Dec. 27, 2026, but starts at sign-in, so service returns post sign-in).
7. **Cost review:** after a month of real usage, decide pay-as-you-go vs subscription vs local-first routing from measured burn rate.

## Resume bullets (interview-defensible)

- Self-hosted an always-on AI agent (Hermes Agent) in Docker on repurposed hardware: WSL2, Docker Compose with resource limits, named-volume persistence after identifying a SQLite WAL corruption risk on Windows bind mounts.
- Engineered inference cost controls: pay-as-you-go credits with a hard monthly API-key spend cap, model selected on published per-token pricing and tool-calling capability; measured ~$0.01 spend across initial verification tests.
- Hardened the messaging surface: single-user Telegram allowlist, localhost-only port binding, disabled API server and unused tool classes, secrets kept out of chat and source control.
- Documented architecture, threat model, build log, and roadmap in a public GitHub repository.
