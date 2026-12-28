# Build Log

[Back to README](../README.md)

December 27 and 28, 2026. Mistakes and corrections are included, because they shaped the result.

## How the work was split

Brandon directed the build and approved each change. Planning, hands-on execution, verification and documentation were split across AI agents working under written rules: Milo planned and verified, and Claude ran approved commands on the host. Results were reported back with exact output, and several corrections below came from one party checking another's claim. Only Brandon entered secrets or approved spending, deletions and publishing. More on the setup: [Multi-agent research team](../README.md#multi-agent-research-team).

## December 27: build day

### Host and runtime

- Chose a laptop I already owned over buying a mini PC or running the agent on the NAS. It has a discrete GPU, and the NAS keeps its storage role.
- Disabled sleep on AC power, set the lid to do nothing and capped battery charging at 80%.
- Installed Docker Desktop on WSL2.

### Agent

- Pulled the image, wrote the Compose file and validated it before starting anything.
- Moved agent data from a bind mount to a named volume before the first run.
- Chose a hosted model on tool-calling ability and price. Gemini 3.8 Flash was $0.83 in and $4.12 out per million tokens at the time.
- Added $10 of pay-as-you-go credit and a hard monthly cap on the API key.
- Connected a Telegram bot, limited to one user. The first message was answered at 9:55 AM.

### Notes, remote access and backups

- Set up two-way vault sync with the NAS, with on-demand files off so the container always sees full files.
- Mounted the vault and checked an agent-written note by hash on both sides.
- Updated Tailscale, enabled unattended mode, and reached the phone over Wi-Fi and mobile data.
- Built the daily backup, then restored it into a separate volume.
- Added `age` encryption, a scoped NAS account and 30-day retention.
- Restarted the container, then rebooted the host. Everything returned after sign-in.

## December 28: local model, recovery and notes

- The first unattended backup succeeded, both locally and on the NAS.
- Tested a local model, rejected it as primary and as a fallback, and restored the hosted model. See the [experiment](local-model-experiment.md).
- Found the agent's API server running and corrected the record. See [security](security.md#correction-the-api-server-was-on).
- Added an encrypted off-site copy, kept for 7 days.
- An off-site restore drill exposed a missing private key. Replaced the pair and proved both saved copies before switching. See [what the restore tests caught](backups-and-restore.md#what-the-restore-tests-caught).
- Downloaded the off-site copy and restored it in full.
- Archives grew from 21 MB to 89 MB after the agent downloaded a speech model. Left the model cache out, which brought them back to about 22 MB.
- Seeded the vault with curated notes, an index, a change log and a schema page that sets the rules agents follow.
- Built a color-coded graph and a canvas dashboard for the vault. Hashes confirmed that no note text changed.
- Compared the phone's notes with the synced copies and found two that had never left the phone. Uploaded them, then confirmed that a new file reached the phone.

## Corrections

| What I believed | What was true | What changed |
|---|---|---|
| Virtualization was off in the BIOS | A hypervisor was already running, which makes that Windows flag read false | No BIOS change; check a second signal before acting |
| A Windows folder was fine for agent data | SQLite WAL isn't safe across the VM boundary | Named volume, before first run |
| Windows Update would restart overnight | Active hours were set backwards, allowing daytime restarts | Corrected and read back |
| Docker Desktop started at sign-in | The setting was off | Turned on, then proved with a reboot |
| The agent could write to the vault | Its write restriction blocked the file tool, and it got around the block | Vault added to the allowed paths; restriction no longer treated as a boundary |
| The encrypted backups could be opened | The saved private key didn't match the public key | New backup with the right key, then a passed restore |
| The private key was safely saved | The saved note held only the public key | New key pair; each saved copy tested before use |
| Every note had synced | Two were only on the phone, including the rules page | Uploaded, then sync checked in both directions |
| Every filename had copied correctly | Dashes in three were garbled, which broke the links to them | Renamed with approval; note text matched by hash |
| The API server was off | The image turns it on | Kept internal to the container and documented |
| Speech features were off | Voice messages were transcribed and a spoken reply was generated, using outside services | Documentation corrected |
| The host ran Windows 10 | It runs Windows 11 Home (build 26300) | Documentation corrected |
| The local model had saved the note | It was in the wrong folder | No automatic fallback |

<details>
<summary>Versions</summary>

| Software | Version |
|---|---|
| Windows | 11 Home, build 26300 |
| Docker Desktop, Engine, Compose | 4.103.0, 29.10.2, v5.8.1 |
| Hermes Agent | v1.1.1 |
| Hermes image digest | `sha256:ddd4943cdf27b97202d3d045490bc4413cddfffd7d91ba7b04f06964b977ec6f` |
| Tailscale | 1.106.6 |
| age | 1.4.0 |
| Ollama | 0.40.26 |

</details>
