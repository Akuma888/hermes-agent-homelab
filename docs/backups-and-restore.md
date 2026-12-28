# Backups and Restore

[Back to README](../README.md)

## Design

| Copy | Location | Protection |
|---|---|---|
| Live data | Docker named volume | Container isolation |
| Local archive | Restricted folder on the laptop | Folder permissions, checksum |
| Second copy | Home NAS | `age` encryption, least-privilege account |
| Off-site copy | Private cloud storage folder | `age` encryption, visible only to the owner |

This meets the 3-2-1 rule: at least three copies, on two kinds of storage, with one off-site. The cloud provider can see file names, sizes and dates, but not the contents.

## The daily job

A scheduled task runs the backup script at 3:30 AM:

1. Wait up to 10 minutes for Docker, in case the host has just started.
2. Pause the agent, archive the volume from a read-only mount, then resume. The pause has lasted 2 to 7 seconds. Downloaded speech models are left out, because they can be fetched again.
3. Read the whole archive back and confirm that key files are present.
4. Save a SHA-256 checksum and a copy of the Compose file.
5. Encrypt the archive with an `age` public key, copy it to the NAS, and compare hashes.
6. Encrypt the archive again, copy it to the cloud storage folder, and wait for the provider to confirm the upload.
7. Apply retention.

The [published example script](../scripts/backup-agent.example.ps1) covers the local and NAS copies. It doesn't include the off-site step or the speech model exclusion.

| Exit code | Meaning |
|---|---|
| 0 | Everything succeeded |
| 1 | The local backup failed |
| 2 | The local backup is good, but a NAS or off-site step failed |

**Failure handling:** a NAS or cloud problem never affects the local backup, and the two copies run independently. For the NAS, I tested an unreachable device, a bad encryption key and a refused folder. For the cloud copy, I tested the sync app not running, a missing folder, a bad key and an upload that was never confirmed. Each failed cleanly and left nothing behind.

## Retention

- Archives are kept for 30 days on the laptop and NAS, and 7 days off-site to fit the storage quota.
- The newest archive is always kept, even if it's older than that.
- Old files are deleted only after a new backup has been verified.
- Files whose names don't match the backup pattern are ignored.
- `-RetentionDryRun` lists what would be deleted without deleting anything.

## Restore tests

| Source | Files | Databases passing integrity checks | Config and auth files |
|---|---|---|---|
| Local archive | 620 | 5 of 5 | Identical to live |
| Encrypted NAS copy | 622 | 6 of 6 | Identical to live |
| Encrypted off-site copy | 685 | 7 of 7 | Identical to live |

The off-site test used a file downloaded from the cloud provider, not the copy on the laptop. Each restore went into a temporary volume. I didn't start a second agent from them, because two instances would compete for the same bot.

### What the restore tests caught

**A mismatched key.** The first attempt to decrypt the NAS copy failed: `no identity matched any of the recipients`. The key generator had been run more than once, so the saved private key didn't match the public key in the script. Every backup until then had looked successful. I derived the public key from the saved private key, made a new backup, and the restore passed.

A backup job can report success for months while producing files nobody can open.

**A missing key, caught by a drill.** The backup job was reporting success for all three copies. I ran a restore test on the off-site copy anyway, and it stopped at the first step: the private key wasn't where I thought it was. The note I had saved held only the public key. In a real disaster, every encrypted copy would have been useless.

Because it was a drill, the live system and local archives were intact and no agent data was lost. I replaced the key pair and added a rule: a new key isn't used until every saved copy has unlocked a test file. I then restored the off-site copy in full: 685 files and 7 of 7 databases.

The process for a new key:

1. Save the private key in two separate places.
2. Unlock a test file using each saved copy.
3. Only then switch the backup job to the new public key.
4. Run a real backup, then restore from it.

Encrypted copies made before the change can't be opened, and will be removed as they age out. An encrypted backup is only as good as the saved key.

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
