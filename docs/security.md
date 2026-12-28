# Security

[Back to README](../README.md)

## Threat model

An always-on agent with file, browser and command tools is a valuable target, and a mistake can do real damage. The design assumes that:

| Threat | Mitigation |
|---|---|
| A stranger finds the bot | Allowlist of one user. The bot's name isn't treated as a secret. |
| A web page contains hidden instructions | Approval checks, a limited tool set, container isolation |
| A runaway loop burns money | Hard monthly cap on the API key |
| Someone on the LAN probes the host | Loopback-only bindings and no port-forwarding |
| The NAS or its backups are stolen | Archives encrypted with `age`; private key kept offline |
| The NAS backup account is compromised | It reaches one folder, over SMB only |
| The laptop is stolen | Automatic sign-in off and disk encryption on; the host can be removed from the overlay network |
| A bad update or mistake destroys data | Daily verified backups with tested restores |

## Hardening

- **Network:** the one published port binds to `127.0.0.1`. Ollama also listens on loopback only. No firewall or router openings were made for this project.
- **Access:** remote access to the host uses Tailscale, a private overlay network.
- **Secrets:** entered by hand into setup prompts. They live in the data volume and its backups, never in source control.
- **Approvals:** the agent uses its `smart` mode. A model screens flagged commands and can clear or deny them itself, so not every action asks me.
- **Tools:** web search, page extraction and browser automation are on. Image, video and speech are off.
- **Resources:** 4 GB memory limit on the container.
- **Privacy:** shared metrics are off.

## Correction: the API server was on

I had recorded the agent's API server as disabled. On December 28, a log review showed it had been running since the first start.

- **Cause:** the container image generates an API key at first start, and a usable key turns the server on.
- **Exposure:** it listens on the container's own loopback address. Requests from the host got an empty reply, and the host's LAN address refused the connection.
- **Decision:** leave it internal. Never set `API_SERVER_HOST`, and never forward its port.
- **Lesson:** check what is listening instead of trusting documented defaults.

## Standing rules

1. Never run `docker compose down -v`. It deletes the data volume.
2. Published ports stay bound to localhost, with no port-forwarding.
3. Only the owner enters secrets.
4. Reboots, deletions, spending, model provider switches, and firewall, router or BIOS changes need the owner's approval.
5. A backup counts only after a restore from it has worked.

## Known limits

- **Chats leave the house:** messages pass through Telegram and the hosted model provider. Self-hosting covers the agent and its data, not the model.
- **Down until sign-in:** after a reboot, the agent waits for someone to sign in to Windows.
- **Abrupt stops:** a Windows restart cuts the agent off. Before a planned one, run `docker compose stop`, then `docker compose start` afterward.
- **The write restriction is not a hard boundary:** `HERMES_WRITE_SAFE_ROOT` limits the agent's file tools. During testing, the agent hit that limit and still wrote the file another way. The container and its mounts are the real boundary.
- **Local archives aren't encrypted by the backup job:** they contain secrets and rely on folder permissions and disk encryption.
- **No off-site copy yet:** the laptop and NAS are in the same home.
- **The image tag isn't pinned:** Compose uses `stable`. The digest was recorded, and pinning is on the roadmap.

### Not tested

- The VPN connecting before anyone signs in
- A missed backup catching up after a reboot
- A real 30-day deletion on the NAS (the logic was tested with dummy files)
- Ollama starting at sign-in
- Reaching Ollama's port from a second LAN device (it was tested from the host against its own LAN address, which refused)
