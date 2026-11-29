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
| POST | `/devices` | Enroll a device. Body: `device_name`, `device_id`, `status`. | `201`; `422` if invalid |
| GET | `/devices/{device}` | View one device. Owner only. | `200`; `403` for other users |
| DELETE | `/devices/{device}` | Revoke (delete) a device. Owner only. | `200`; `403` for other users |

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
| POST | `/sessions` | any authenticated user | Request a session. Body: `device_id`. |
| GET | `/sessions/{session}` | requester or device owner | View a session |
| POST | `/sessions/{session}/accept` | device owner | Accept a `requested` session |
| POST | `/sessions/{session}/deny` | device owner | Deny a `requested` session |
| POST | `/sessions/{session}/end` | device owner | End an `active` session |
| DELETE | `/sessions/{session}` | requester | Cancel. Currently a hard delete (see [PROJECT_STATUS.md](PROJECT_STATUS.md)). |

Request, accept, deny, end, and device actions each write an `AuditEvent`.
