# Architecture and Security Notes

## Threat model

An always-on agent with shell/tool access is a high-value target and a high-blast-radius tool. The design assumes: the messaging surface will be discovered by strangers, the model will occasionally be manipulated by content it reads, and the host will reboot at inconvenient times.

## Controls in place

- **Single-user allowlist.** The Telegram gateway answers exactly one numeric user ID. Everyone else is ignored. This is the primary access control; the bot username is not treated as a secret.
- **No inbound network exposure.** The only published port binds `127.0.0.1`. The agent API server is on but container-internal only and not exposed (corrected Dec. 28, 2026; earlier "disabled" reports retired). No router port-forwarding. Remote access is via Tailscale (tailnet-only) rather than any public endpoint.
- **Hard spend cap.** The inference API key carries a $10/month limit, bounding the cost of a runaway loop or a successful prompt-injection that tries to burn tokens.
- **Tool minimization.** Web search and browser automation enabled; image, video, and speech generation disabled. Fewer tools, smaller blast radius, lower burn.
- **Secrets handling.** Keys and tokens were entered manually into setup wizards, never pasted into chat or committed to source control. They live only in the Docker named volume. This repository contains no credentials, user IDs, or network addresses.
- **Resource limits.** Container capped at 4 GB RAM with 2 GB shared memory, so the agent cannot starve the host.
- **Telemetry off.**
- **Data integrity.** Named volume instead of a Windows bind mount to avoid silent SQLite WAL corruption across the Docker VM filesystem boundary.

## Known limitations (accepted, documented)

- Docker Desktop starts on sign-in, not at boot: after a Windows restart the agent is down until sign-in. Mitigated by overnight-only update windows; auto-login was rejected as a security tradeoff.
- The agent's data volume is a single point of failure until the scheduled tar-export backup to the NAS is in place. `docker compose down -v` would delete it; this is called out in the Compose file itself.
- 16 GB host RAM is thin once a local model shares the box; the local-model seat is gated on steady-state measurement.
- Approval cards for sensitive agent actions stay ON; convenience does not override the checkpoint.
