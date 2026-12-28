# Architecture

[Back to README](../README.md)

## Components

| Component | Role | Details |
|---|---|---|
| Host | Always-on laptop | Intel i7-10870H, RTX 2070 8 GB, 16 GB RAM, Windows 11 Home, wired Ethernet with a DHCP reservation |
| Runtime | Containers | Docker Desktop on WSL2, Engine 29.10.2, Compose v5.8.1 |
| Agent | Hermes Agent v1.1.1 | 4 GB memory limit, 2 GB shared memory for browser tools, `restart: unless-stopped` |
| Primary model | `google/gemini-3.8-flash` | Hosted, through Nous Portal; medium reasoning effort |
| Interface | Telegram bot | One allowlisted user; that direct chat is also the home channel |
| Notes | Obsidian vault | Mounted at `/vault`, synced both ways with a home NAS |
| Remote access | Tailscale | Unattended mode; key expiry disabled for the host |
| Local model | Ollama 0.40.26 with Qwen3.5-4B | Manual tests only |

### Host preparation

A laptop needs a few changes before it behaves like a server:

- Sleep and hibernate are off on AC power, and closing the lid does nothing.
- Battery charging is capped at 80%, because it stays plugged in.
- Windows Update active hours are 6 AM to midnight, so update restarts land overnight.

## Data flow

1. A Telegram message waits on Telegram's servers. The agent polls for it, so no inbound port is needed.
2. The agent checks the sender against the allowlist.
3. It sends the conversation and tool definitions to the hosted model.
4. The model requests tools such as web search or a file write. The agent runs them inside the container.
5. Notes written to `/vault` appear on the laptop and sync to the NAS.
6. Session history and configuration are saved in the named volume.

## Trust boundaries

```mermaid
flowchart TB
    subgraph internet["Internet: untrusted"]
        web["Web pages and search results"]
        tg["Telegram"]
        model["Model provider"]
    end
    subgraph host["Laptop"]
        subgraph container["Agent container"]
            agent["Agent and tools"]
            apisrv["API server<br/>container loopback only"]
        end
        vol[("Data volume<br/>secrets live here")]
        vault["Vault folder"]
        backups["Local archives<br/>restricted folder"]
    end
    cloud["Off-site encrypted archives<br/>cloud storage"]
    subgraph nas["Home NAS"]
        enc["Encrypted archives"]
    end
    offline["Private key<br/>kept off the host"]

    tg -- "allowlist" --> agent
    web -- "treated as data" --> agent
    agent -- "spend cap" --> model
    agent --- vol
    agent --- vault
    vol --> backups
    backups -- "public key only" --> cloud
    backups -- "public key only" --> enc
    offline -. "restore only" .-> cloud
    offline -. "restore only" .-> enc
```

| Boundary | Control |
|---|---|
| Telegram to agent | Allowlist of one user |
| Web content to agent | Approval checks on flagged commands, limited tool set |
| Agent to host | Container isolation and two mounts: the data volume and the vault |
| Agent to model provider | API key with a hard monthly cap |
| Host to NAS | Encryption before copying, and an account that can reach one folder |
| Host to cloud storage | Encryption before copying, and a folder visible only to the owner |

## Storage

| Data | Storage | Reason |
|---|---|---|
| Agent state | Named volume at `/opt/data` | SQLite in WAL mode relies on shared memory that isn't coherent across Docker Desktop's VM boundary |
| Notes vault | Bind mount at `/vault` | Plain Markdown with no database, and Windows needs direct access to sync it |

Review caught this before the first run, so there was nothing to migrate. No corruption was observed; the design avoids a documented risk.

## Startup behavior

| Event | Behavior |
|---|---|
| Container restart | Reconnected to Telegram in about 35 to 55 seconds |
| Host reboot | Docker Desktop, the agent, sync and VPN returned without manual steps **after sign-in** |
| Host reboot, nobody signed in | The agent stays down |
