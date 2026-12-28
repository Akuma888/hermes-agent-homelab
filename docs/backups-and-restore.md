# Backups and Restore

[Back to README](../README.md)

## Design

| Copy | Location | Protection |
|---|---|---|
| Live data | Docker named volume | Container isolation |
| Local archive | Restricted folder on the laptop | Folder permissions, checksum |
| Second copy | Home NAS | `age` encryption, least-privilege account |

This is three copies on two devices. It doesn't meet the 3-2-1 rule yet, because no copy is off-site.

## The daily job

A scheduled task runs the [backup script](../scripts/backup-agent.example.ps1) at 3:30 AM:

1. Wait up to 10 minutes for Docker, in case the host has just started.
2. Pause the agent, archive the volume from a read-only mount, then resume. The pause has lasted 2 to 7 seconds.
3. Read the whole archive back and confirm that key files are present.
4. Save a SHA-256 checksum and a copy of the Compose file.
5. Encrypt the archive with an `age` public key, copy it to the NAS, and compare hashes.
6. Apply retention.

| Exit code | Meaning |
|---|---|
| 0 | Everything succeeded |
| 1 | The local backup failed |
| 2 | The local backup is good, but a NAS step failed |

**Failure handling:** a NAS problem never affects the local backup. I tested an unreachable NAS, a bad encryption key and a refused folder. Each failed cleanly and left nothing behind.

## Retention

- Archives are kept for 30 days in both places.
- The newest archive is always kept, even if it's older than that.
- Old files are deleted only after a new backup has been verified.
- Files whose names don't match the backup pattern are ignored.
- `-RetentionDryRun` lists what would be deleted without deleting anything.

## Restore tests

| Source | Files | Databases passing integrity checks | Config and auth files |
|---|---|---|---|
| Local archive | 620 | 5 of 5 | Identical to live |
| Encrypted NAS copy | 622 | 6 of 6 | Identical to live |

Both went into a temporary volume. I didn't start a second agent from them, because two instances would compete for the same bot.

### What the restore test caught

The first attempt to decrypt the NAS copy failed: `no identity matched any of the recipients`. The key generator had been run more than once, so the saved private key didn't match the public key in the script. Every backup until then had looked successful. I derived the public key from the saved private key, made a new backup, and the restore passed.

A backup job can report success for months while producing files nobody can open.

## Restore runbook

You need Docker, `age`, the private key, an encrypted archive and `docker-compose.yml`.

**1. Decrypt the archive.** The script prompts for the private key and doesn't save it.

```powershell
pwsh -NoProfile -File scripts/decrypt-backup.example.ps1 -Encrypted <path-to-archive.tar.gz.age> -OutFolder <restore-folder>
```

**2. Restore into a new volume**, never over the live one.

```powershell
docker volume create hermes-restore
docker run --rm --network none --user 0 --entrypoint tar -v hermes-restore:/dst -v "<restore-folder>:/backup:ro" nousresearch/hermes-agent:stable -C /dst --numeric-owner -xpzf /backup/<archive.tar.gz>
```

**3. Check the main database.** It should print `ok`.

```powershell
docker run --rm --network none --user 0 --entrypoint python3 -v hermes-restore:/d nousresearch/hermes-agent:stable -c "import sqlite3; print(sqlite3.connect('/d/state.db').execute('pragma integrity_check').fetchone()[0])"
```

**4. Switch over.** Stop the old agent if it's still running. Set the volume's `name:` in `docker-compose.yml` to `hermes-restore`, then run `docker compose up -d`.

**5. Clean up.** Delete the decrypted archive, because it contains secrets.

Steps 1 to 3 have been tested. Step 4 hasn't been run as a real recovery.
