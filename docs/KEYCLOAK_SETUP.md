# Keycloak Setup for MedDiagnose

## Quick Start

### 1. Start Keycloak

```bash
# From project root
docker compose -f docker-compose.keycloak.yml up -d

# Wait ~60 seconds for Keycloak to start and import the realm
```

### 2. Verify

- **Keycloak Admin**: http://localhost:8080
  - Login: `admin` / `admin`
  - Realm `meddiagnose` is auto-imported
  - **3 clients**: `meddiagnose-admin`, `meddiagnose-doctor`, `meddiagnose-patient`
  - **Realm roles**: admin, doctor, patient
  - **Test users** (one-to-many: each doctor has many patients; patients have `linked_doctor_email`):

| User | Email | Password | Role | Linked to |
|------|-------|----------|------|-----------|
| Admin | keycloak.admin@meddiagnose.demo | Admin@123 | admin | — |
| Doctor 1 | doctor@meddiagnose.demo | Doctor@123 | doctor | — |
| Doctor 2 | doctor2@meddiagnose.demo | Doctor@123 | doctor | — |
| Patients 1–10 | sarah.johnson@…, michael.chen@…, etc. | *@2024 | patient | Dr. Sarah Mitchell |
| Patients 11–20 | emily.davis@…, robert.martinez@…, etc. | *@2024 | patient | Dr. Arjun Patel |

### 3. Backend is already configured

The `backend/.env` has Keycloak settings. Restart the backend if it was running:

```bash
cd backend && venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8001 --reload
```

### 4. Test Keycloak login

Open in browser (use `?client=` for portal-specific login):

```
http://localhost:8001/api/v1/auth/keycloak/login              # patient (default)
http://localhost:8001/api/v1/auth/keycloak/login?client=doctor
http://localhost:8001/api/v1/auth/keycloak/login?client=admin
```

You'll be redirected to Keycloak login → sign in → redirected back to the app with a JWT.

---

## What's configured

| Item | Value |
|------|-------|
| Realm | `meddiagnose` |
| Clients | `meddiagnose-admin`, `meddiagnose-doctor`, `meddiagnose-patient` |
| Redirect URI | `http://localhost:8001/api/v1/auth/keycloak/callback` |
| Patient–Doctor | Many-to-one: patients have `linked_doctor_email` attribute → app sets `linked_doctor_id` on first login |

---

## Onboarding (Patient & Doctor)

New users who register via Keycloak are redirected to an **onboarding** page to complete their profile before accessing the dashboard.

- **Patient**: DOB, gender, blood group, allergies, phone, weight
- **Doctor**: Phone (professional contact)

See [KEYCLOAK_ONBOARDING_ARCHITECTURE.md](./KEYCLOAK_ONBOARDING_ARCHITECTURE.md) for the full flow.

**Default role for new registrations**: The realm import JSON includes `"defaultRoles": ["patient"]`, so new self-registrations automatically receive the patient role. Doctors are typically invited by admin. If you re-imported before this was added, delete the realm and re-import, or manually add `patient` in Keycloak Admin → Realm Settings → Roles → Default roles.

---

## Syncing seeded users to Keycloak

If you've run `seed_mimic_patients.py` and want those users to log in via Keycloak, run:

```bash
cd backend
.venv/bin/python scripts/sync_users_to_keycloak.py
```

This pushes users from the app DB into Keycloak with matching email, name, password, and realm role. Patients with `linked_doctor_id` get the `linked_doctor_email` attribute set.

- **Prerequisites**: Keycloak running, app DB seeded
- **Dry run**: `python scripts/sync_users_to_keycloak.py --dry-run`
- **Password mapping**: Uses the same credentials as `seed_mimic_patients.py` (doctor, patients). Users not in that mapping are skipped.

---

## Adding more users manually

1. Go to http://localhost:8080
2. Login as `admin` / `admin`
3. Select realm **meddiagnose**
4. **Users** → **Add user**
5. Set username, email, first/last name
6. **Credentials** tab → **Set password**

---

## Re-import realm (e.g. after config changes)

If Keycloak already has the `meddiagnose` realm, delete it in Admin Console (Realm settings → Delete), then:

```bash
docker compose -f docker-compose.keycloak.yml down
docker compose -f docker-compose.keycloak.yml up -d
```

---

## Production

- Change client secrets in Keycloak and `backend/.env`
- Use HTTPS for Keycloak URL and redirect URIs
- Update `KEYCLOAK_REDIRECT_URI` and `FRONTEND_URL` for your domain
