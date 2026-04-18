# Keycloak Onboarding Architecture

This document describes the onboarding flow for **Patient** and **Doctor** portals using Keycloak for authentication and registration.

---

## Overview

| Role | Registration | Onboarding | Auth |
|------|--------------|------------|------|
| **Patient** | Keycloak self-registration (patient client) | App profile completion after first login | Keycloak OIDC |
| **Doctor** | Keycloak self-registration (doctor client) | App profile completion after first login | Keycloak OIDC |
| **Admin** | Admin-created only | N/A | Keycloak OIDC |

---

## Flow Diagrams

### Patient Onboarding

```
┌─────────────┐     ┌──────────────┐     ┌─────────────┐     ┌──────────────┐     ┌─────────────┐
│   Login     │     │   Keycloak   │     │   Keycloak   │     │   Keycloak   │     │   App       │
│   Page      │     │   Login      │     │   Register   │     │   Callback   │     │   Onboard   │
└──────┬──────┘     └──────┬──────┘     └──────┬──────┘     └──────┬──────┘     └──────┬──────┘
       │                   │                   │                   │                   │
       │ 1. Select Patient │                   │                   │                   │
       │ 2. Sign in with  │                   │                   │                   │
       │    Keycloak      │                   │                   │                   │
       │─────────────────>│                   │                   │                   │
       │ 302 redirect     │                   │                   │                   │
       │  (client=patient)│                   │                   │                   │
       │  (kc_locale=...) │                   │                   │                   │
       │                  │                   │                   │                   │
       │                  │ 3a. Existing user: login form         │                   │
       │                  │ 3b. New user: "Register" link         │                   │
       │                  │     → registration form (email, pwd,   │                   │
       │                  │        name)                          │                   │
       │                  │                   │                   │                   │
       │                  │ 4. Auth success   │                   │                   │
       │                  │───────────────────┼──────────────────>│                   │
       │                  │ 302 redirect with │                   │                   │
       │                  │                   │                   │ code              │
       │                  │                   │                   │                   │
       │                  │                   │                   │ 5. Exchange code  │
       │                  │                   │                   │    Create/update │
       │                  │                   │                   │    user in app DB │
       │                  │                   │                   │                   │
       │                  │                   │                   │ 6. Redirect to    │
       │                  │                   │                   │    frontend:      │
       │                  │                   │                   │    - /login?      │
       │                  │                   │                   │      access_token │
       │                  │                   │                   │      &onboarding=1 │
       │                  │                   │                   │      (if new)     │
       │<─────────────────────────────────────────────────────────────────────────────│
       │                  │                   │                   │                   │
       │ 7. loginWithToken│                   │                   │                   │
       │ 8. If onboarding=1 → navigate to /onboarding/patient     │                   │
       │─────────────────────────────────────────────────────────────────────────────>│
       │                  │                   │                   │                   │
       │                  │                   │                   │ 9. Patient fills │
       │                  │                   │                   │    DOB, blood grp │
       │                  │                   │                   │    allergies, etc. │
       │                  │                   │                   │                   │
       │                  │                   │                   │ 10. PATCH /me    │
       │                  │                   │                   │     onboarding_   │
       │                  │                   │                   │     completed=true│
       │                  │                   │                   │                   │
       │                  │                   │                   │ 11. Redirect to  │
       │                  │                   │                   │     dashboard     │
       │<─────────────────────────────────────────────────────────────────────────────│
```

### Doctor Onboarding

Same flow as patient, but:

- **Entry**: `/login` → select Doctor → "Sign in with Keycloak" → `client=doctor`
- **Keycloak**: Uses `meddiagnose-doctor` client; new registrations get `doctor` realm role (via default role for new users in doctor registration flow)
- **App onboarding**: `/onboarding/doctor` → professional profile (name, phone, etc.) → PATCH /me

---

## Keycloak Configuration

### Realm Settings

| Setting | Value | Purpose |
|---------|-------|---------|
| `registrationAllowed` | `true` | Enable self-registration |
| `registrationEmailAsUsername` | `true` | Use email as username |
| `verifyEmail` | `true` | Require email verification |

### Required Actions

| Action | Default | Purpose |
|--------|---------|---------|
| `VERIFY_EMAIL` | Optional | Send verification email on registration |
| `UPDATE_PASSWORD` | Optional | Force password change on first login (if needed) |

### Client-Specific Roles

- **Patient client** (`meddiagnose-patient`): New registrations via this client → default realm role `patient`
- **Doctor client** (`meddiagnose-doctor`): New registrations via this client → default realm role `doctor`

Keycloak does not natively support "default role per client" for registration. Options:

1. **Single registration flow**: Use one registration form; user selects role (patient/doctor)
2. **Custom authenticator**: Keycloak extension assigns role based on `client_id`
3. **App-hosted doctor registration**: Doctor registration form in app → backend creates user in Keycloak via Admin API with `doctor` role

For simplicity, this implementation uses **option 2** via realm default roles: new users from patient client get `patient`, from doctor client get `doctor`. This requires configuring Keycloak realm roles per client (or using a custom registration flow).

**Simpler approach**: Use Keycloak's default realm role for new users = `patient`. Doctors are invited by admin (sync script or admin creates in Keycloak). Doctor "onboarding" = first-time login after admin invite → complete profile.

---

## App Data Model

### User

| Field | Type | Purpose |
|-------|------|---------|
| `onboarding_completed` | `bool` | `false` = redirect to onboarding after login |

### Onboarding Logic

- **New user** (from Keycloak callback): `onboarding_completed = false`
- **Existing user** (email/password or Keycloak): `onboarding_completed = true` (legacy users)
- **PATCH /auth/me** with onboarding data: set `onboarding_completed = true`

---

## API Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/auth/keycloak/login?client=patient\|doctor` | Redirect to Keycloak |
| `GET` | `/auth/keycloak/callback` | Exchange code, create/update user, redirect with token |
| `GET` | `/auth/me` | Current user (includes `onboarding_completed`) |
| `PATCH` | `/auth/me` | Update profile (onboarding completion) |

---

## Frontend Routes

| Path | Purpose |
|------|---------|
| `/login` | Role selection, Keycloak login, email/password login |
| `/register` | Legacy app registration (patient only) |
| `/onboarding/patient` | Patient profile completion |
| `/onboarding/doctor` | Doctor profile completion |

---

## Redirect Logic

```
Keycloak callback:
  if user.onboarding_completed:
    redirect → /login?access_token=...&refresh_token=...
  else:
    redirect → /login?access_token=...&refresh_token=...&onboarding=1

Frontend (Login page, after loginWithToken):
  if searchParams.get('onboarding') === '1':
    navigate → /onboarding/{user.role}  // patient or doctor
  else:
    navigate → /
```

---

## Security Considerations

- **Email verification**: Required for new registrations
- **Role assignment**: Patient vs doctor determined by Keycloak client used for login
- **Onboarding bypass**: Users with `onboarding_completed=false` cannot access protected routes until they complete onboarding
