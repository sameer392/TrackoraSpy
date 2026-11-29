# API reference

Base URL in local development: `http://127.0.0.1:8000/api`. Requests and responses are JSON. Send `Accept: application/json`.

Authenticated endpoints need `Authorization: Bearer <token>`. Sanctum issues the token on register and login.

## Authentication

| Method | Path | Auth | Purpose | Responses |
|---|---|---|---|---|
| POST | `/register` | none | Create an account. Body: `name`, `email`, `password`, `password_confirmation`. | `201` with user; `422` on validation errors |
| POST | `/login` | none | Get a token. Body: `email`, `password`. | `200` with `token`; `401` for bad credentials; `422` if fields are missing |
| POST | `/logout` | token | Revoke the current token. | `200` |
| GET | `/user` | token | Current user. | `200`; `401` without a valid token |

## Devices

| Method | Path | Purpose | Responses |
|---|---|---|---|
| GET | `/devices` | List the caller's devices. | `200` |
| GET | `/devices/{device}` | View one device. Owner only. | `200`; `403` for other users |
| DELETE | `/devices/{device}` | Revoke (delete) a device. Owner only. | `200`; `403` for other users |

### Pairing a monitored device

A device is added by pairing, not by typing its details into the owner's app:

1. The owner creates a code: `POST /api/pairing-codes` (account token). Returns `code` (e.g. `7KQ2-M9XB`) and `expires_at`. Codes expire after 10 minutes.
2. The monitored phone registers with the code: `POST /api/devices/register` with `pairing_code` and `device_name`. No token is needed. Returns a device `token` and the new `device` (with its `device_id`). Codes work once; `422` if the code is wrong, expired, or used.
3. The monitored phone sends `POST /api/devices/heartbeat` with its device token once a minute. This sets `last_seen_at` for the owner to see.

Device tokens are refused on account endpoints (sessions, devices, pairing codes) with `403`. Account tokens are refused on the heartbeat with `403`.

## Camera sessions

A session moves through these states:

```
requested ──accept──▶ active ──end──▶ ended
    │
    └──deny──▶ denied
```

| Method | Path | Who | Purpose |
|---|---|---|---|
| GET | `/sessions` | requester or device owner | List visible sessions |
| POST | `/sessions` | any authenticated user | Request a session. Body: `device_code` (the device's shareable ID, e.g. `DEV-7KQ2M9XB`), or `device_id` (numeric database ID). `404` if the device is not found; `422` if the code is unknown. |
| GET | `/sessions/{session}` | requester or device owner | View a session |
| POST | `/sessions/{session}/accept` | device owner | Accept a `requested` session |
| POST | `/sessions/{session}/deny` | device owner | Deny a `requested` session |
| POST | `/sessions/{session}/end` | device owner | End an `active` session |
| DELETE | `/sessions/{session}` | requester | Cancel a `requested` session. It is kept with status `ended`, not deleted. |

Request, accept, deny, end, and device actions each write an `AuditEvent`.
