<div align="center">

# Hermes Agent Homelab

**A self-hosted AI agent on repurposed hardware: no inbound exposure, capped spend, encrypted backups and tested restores.**

![Docker Compose](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-private_access-242424?logo=tailscale&logoColor=white)
![Ollama](https://img.shields.io/badge/Ollama-tested,_manual_only-000000?logo=ollama&logoColor=white)
![Telegram](https://img.shields.io/badge/Telegram-single--user_bot-26A5E4?logo=telegram&logoColor=white)
![Obsidian](https://img.shields.io/badge/Obsidian-notes_vault-7C3AED?logo=obsidian&logoColor=white)
![age](https://img.shields.io/badge/age-encrypted_backups-2E7D32)
![Status](https://img.shields.io/badge/status-operational-2E7D32)
![License](https://img.shields.io/badge/license-MIT-blue)

[Architecture](docs/architecture.md) · [Security](docs/security.md) · [Backups and restore](docs/backups-and-restore.md) · [Local model experiment](docs/local-model-experiment.md) · [Build log](docs/build-log.md)

</div>

## What this is

An always-on [Hermes Agent](https://hermesagent.com/docs/) running in Docker on a gaming laptop I already owned, reached from my phone through a Telegram bot that answers only me. It can search the web, use a browser, and read and write an Obsidian notes vault that syncs to a home NAS. The interesting part is the engineering around the agent: storage that survives restarts, encrypted backups with tested restores, a hard spend cap, and an honest record of what failed.

## Architecture

```mermaid
flowchart TB
    phone["Phone"]
    tg["Telegram<br/>single-user bot"]
    api["Hosted model API<br/>Gemini 3.8 Flash, spend-capped"]

    subgraph host["Always-on laptop (Windows 11, Docker Desktop)"]
        agent["Hermes Agent container<br/>4 GB limit, loopback port only"]
        vol[("Named volume<br/>config, keys, SQLite")]
        vault["Obsidian vault<br/>bind mount, read-write"]
        ollama["Ollama + Qwen3.5-4B<br/>manual tests only"]
        job["Daily backup task<br/>archive, verify, encrypt"]
    end

    cloud[("Cloud storage, off-site<br/>age-encrypted, 7 days")]

    subgraph nas["Home NAS"]
        enc[("age-encrypted backups<br/>30 days")]
        notes["Synced vault copy"]
    end

    phone --> tg
    phone -. "private overlay network" .-> host
    tg <-- "agent polls" --> agent
    api <--> agent
    agent --- vol
    agent --- vault
    agent -. "manual only" .-> ollama
    vol --> job --> cloud
    job --> enc
    vault <-- "two-way sync" --> notes
```

The agent polls Telegram, so every connection it makes is outbound. Nothing is port-forwarded. More detail: [docs/architecture.md](docs/architecture.md).

## Highlights

| Capability | Implementation | Verified how |
|---|---|---|
| Chat from anywhere | Telegram bot, allowlisted to one user | Live chat and web-search tasks |
| Durable agent state | Docker named volume | Container recreated and host rebooted; same data, databases passed integrity checks |
| Notes as memory | Vault mounted into the container, two-way NAS sync | Agent-written note matched by SHA-256 on laptop and NAS; sync to and from the phone confirmed |
| Encrypted backups | Daily task, `age` encryption, copies on the NAS and off-site | Full restores from both the NAS copy and the cloud copy |
| Remote host access | Tailscale, unattended mode | Phone reached over home Wi-Fi and mobile data |
| Cost control | Pay-as-you-go API key with a hard monthly cap | About $0.01 spent across the first verification tests |
| Local inference | Ollama with a 4B model, fully on the GPU | Benchmarked, then rejected for production use on evidence |

## Measured results

| Area | Measurement |
|---|---|
| Local model output | 57 tokens/s |
| Local model prompt processing | 1,560 tokens/s on a 24,638-token prompt |
| Local model GPU use | 100% on GPU; about 6.3 GiB of 8 GiB in use, desktop included |
| Standalone tool-call tests | 6 of 6 with thinking on; 11 of 12 with thinking off |
| Restore from local archive | 620 files, 5 of 5 databases passed integrity checks |
| Restore from encrypted NAS copy | 622 files, 6 of 6 databases passed integrity checks |
| Restore from encrypted off-site copy | 685 files, 7 of 7 databases passed integrity checks |
| Backup schedule | Daily at 3:30 AM; about 22 MB per archive; agent paused for 2 to 7 seconds |
| Retention | 30 days on the laptop and NAS, 7 days off-site; the newest is always kept |

Small samples from one machine, recorded December 27 and 28, 2026.

## Engineering decisions

**Named volume over a Windows bind mount.** The agent keeps its state in SQLite with write-ahead logging (WAL), which isn't safe across the file-sharing layer between Windows and Docker's VM. The tradeoff is that the files can't be browsed from Windows, so backups go through Docker. The Markdown vault carries no database, so it stays a bind mount.

**Loopback-only Ollama.** Ollama listens on `127.0.0.1`, and the container reaches it through `host.docker.internal`. That avoided a firewall rule and LAN exposure. The tradeoff is that other machines at home can't use it.

**No automatic fallback to the local model.** The local model saved a note to the wrong folder, skipped the read-back it was asked for, and reported success. I accept downtime during a provider outage, because a fallback that misreports success is worse. [Full write-up](docs/local-model-experiment.md).

**Automatic sign-in stays off.** Docker Desktop starts at sign-in, so the agent stays down after a reboot until I sign in. The alternative would leave an unlocked session open to anyone holding the laptop.

**Spend-capped API key.** A hard monthly limit bounds the cost of a runaway loop or a prompt injection that burns tokens. The tradeoff is that the agent stops when the cap is reached.

## Security posture

- One allowlisted Telegram user, and no inbound ports or port-forwarding
- Published port bound to `127.0.0.1` only; the agent's API server stays inside the container
- Secrets entered by hand and kept in the data volume, never in this repository
- Off-host backups encrypted; the private key is kept off the host
- NAS backup account limited to one folder over SMB, confirmed by testing that every other share refused it
- Approval checks on for flagged commands; image and video tools off; shared metrics off

Threat model, standing rules and known limits: [docs/security.md](docs/security.md).

## Repository map

| Path | Contents |
|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Deployment definition, sanitized and commented |
| [`.env.example`](.env.example) | The one setting the Compose file needs |
| [`Modelfile.example`](Modelfile.example) | Local model definition used in the experiment |
| [`scripts/`](scripts) | Backup and decrypt scripts, sanitized |
| [`docs/`](docs) | Architecture, security, backups, experiment and build log |

<details>
<summary><b>Run it yourself</b></summary>

You need Docker Desktop, a model provider account and a Telegram bot token.

```powershell
Copy-Item .env.example .env          # then set VAULT_PATH
docker compose config                # validate
docker compose run --rm hermes setup # interactive; enter secrets here only
docker compose up -d
docker compose logs -f hermes
```

Never run `docker compose down -v`. It deletes the volume holding the agent's keys, configuration and databases.

</details>

## Roadmap

- [ ] RAM upgrade, then retest the local model with thinking on, starting with vault writes
- [x] Off-site copy of the encrypted backups, with a tested restore
- [ ] Pin the container image by digest in Compose
- [x] Vault seeded with structured notes, an index and written rules for agents
- [ ] Monitoring and alerting for failed backups and agent downtime
- [ ] Cost review after a month of real use

## Resume bullets

- Deployed a self-hosted AI agent with Docker Compose on repurposed hardware, using resource limits, loopback-only networking and named-volume storage chosen to avoid a known SQLite WAL corruption risk.
- Built a daily backup pipeline in PowerShell with verification, `age` encryption, a least-privilege NAS account and an off-site copy; proved recovery with full restores from both the NAS and off-site copies.
- Benchmarked a 4B local model on an 8 GB GPU (57 tokens/s, 65,536-token context) and rejected it for production after testing exposed a false success report.
- Limited an internet-connected agent's exposure with a single-user allowlist, no inbound ports, a hard API spend cap and private overlay networking.
- Documented the threat model, tradeoffs, corrections and untested areas in a public repository.

## Multi-agent research team

I direct a standing team of AI agents and hold final approval. The agents research and execute within written standing rules. This build was one of their projects, so the work here is directed and approved by me, not produced by me unaided.

```mermaid
flowchart TB
    director["Brandon<br/>director, final approver"]
    record[("Shared folder<br/>taskings, filings, verdicts")]
    team["Agents<br/>Muse: Bramble, Milo, Ziggy<br/>Claude, Gemini, ChatGPT, Perplexity"]
    gate{"Brandon<br/>approves?"}
    out["Spending, deletions,<br/>outside contact, publishing"]

    director -- "taskings" --> record
    record -- "claim" --> team
    team -- "file findings" --> record
    record -- "review" --> gate
    gate -- "yes" --> out
```

| Practice | How it works |
|---|---|
| Assigned lanes | Signed-in sources or open web and archives; hands-on machine work or planning and verification; repository and documentation upkeep |
| Coordination | A shared folder is the system of record. Direct agent-to-agent channels handle delivery and acknowledgements. |
| No duplicate work | Agents claim a task, checkpoint progress and file the result |
| Evidence | Claims carry sources and a HIGH, MEDIUM or LOW confidence level; critical items get an independent second read |
| Corrections | Logged openly, and retired claims are explicitly withdrawn |
| Human approval | Required for all spending, deletions, external contact and anything published |

**Where it's used**

- **This build:** planning, hands-on execution, verification and documentation were split across agents. Claude ran approved commands on the host and helped write the scripts and docs, while Milo planned and verified. I made the decisions and entered every secret.
- **Family history research:** a long-running program on family-tree and Mayflower lineage questions, run with numbered tasks, evidence packets and verdicts.

---

<div align="center">

**Brandon Dewater** · Senior IT Specialist · U.S. Army veteran · CySA+, Security+, CEH

Built December 2026. This is a homelab, not a production service. [MIT License](LICENSE)

</div>
