# Synchronization Engine Architecture — P&O Clinical Studio

## 1. Local-First Guarantee

1. Every user action writes to the local Drift SQLite database inside a transaction.
2. In the **same transaction**, an outbox entry is inserted into `sync_operations` with a fresh UUID `operation_id` and `idempotency_key`.
3. UI confirms the save immediately upon local commit — **never** waiting for network connectivity or server response.

## 2. Outbox Queue (`sync_operations`)

| Field | Description |
| --- | --- |
| `id` | UUIDv4 operation identifier |
| `idempotency_key` | Unique key preventing duplicate records during network retries |
| `entity_type` | Normalized table/entity name (e.g., `patients`, `cases`, `measurements`) |
| `entity_id` | UUID of the affected record |
| `operation_type` | `insert`, `update`, `soft_delete` |
| `base_revision` | Local revision before mutation (used for optimistic concurrency) |
| `payload_json` | Delta or canonical record snapshot |
| `sync_state` | `pending`, `in_progress`, `synced`, `failed`, `conflict` |
| `retry_count` | Backoff retry counter |
| `last_error` | Sanitized failure summary for diagnostics |
| `created_at` / `updated_at` | UTC timestamps |

## 3. Synchronization Sequence (Phase 9)

1. **Connectivity check:** Verify active network interface and backend reachability.
2. **Authentication check:** Verify valid session token in `FlutterSecureStorage`. Refresh silently or prompt re-auth if expired.
3. **Push pending outbox:** Send batched operations ordered chronologically with `idempotency_key`.
4. **Validate response:** Mark accepted ops `synced` and update local `sync_state` + server `revision`. Mark transient failures for exponential backoff retry.
5. **Pull remote deltas:** Fetch server records modified after the cursor stored in `sync_metadata`.
6. **Conflict detection:** Compare remote `revision` against local `base_revision`.
7. **Apply safe merges / preserve conflicts:** Never silently overwrite clinical measurements or notes.
8. **Update sync metadata:** Persist `last_synced_at` and emit updated counts to the UI.

## 4. Conflict Resolution Policy

- **Non-clinical metadata / disjoint fields:** May be merged deterministically while writing an audit log entry.
- **Clinical records (measurements, assessments, histories, notes):** Optimistic concurrency detects competing revisions. Both versions are preserved with author, timestamp, and conflicting field diff. Authorized clinicians resolve conflicts explicitly; prior values remain in `measurement_revisions` / `audit_logs`.

## 5. File & Photograph Upload Queue

Photographs and 3D scans (`STL`/`OBJ`) synchronize through a dedicated media queue:

- Client-side compression for clinical photos (retaining clinical clarity) and thumbnail generation.
- SHA-256 checksum recorded before upload for deduplication and integrity verification.
- Resumable chunked uploads where supported by Supabase Storage.
- **Retention rule:** Local originals are never purged before remote upload integrity is verified.

## 6. Execution Triggers & OS Constraints

Synchronization triggers:
- Application launch.
- Connectivity restoration (`connectivity_plus` event).
- Foreground resume.
- Manual user tap (`Sync now` on Dashboard / Settings).
- Scheduled background jobs (`workmanager` where permitted by Android Doze / iOS BGTaskScheduler).

## 7. Phase 0–1 State

In Phases 0–1, `SyncQueue` is fully operational against local SQLite (`sync_operations`), and `DashboardDao` reactively displays live pending/failed counts. Remote transport executes in **offline/local-only mode** until Supabase backend credentials and RLS policies are configured in **Phase 8–9**.
