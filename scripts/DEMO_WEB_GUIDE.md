# MedDiagnose – Web Demo Guide

Run the full patient flow in your browser.

---

## 1. Start the app

**Terminal 1 – Backend:**
```bash
cd backend && python -m uvicorn app.main:app --host 0.0.0.0 --port 8001
```
*(Port 8001 used if 8000 is occupied by Docker)*

**Terminal 2 – Frontend:**
```bash
cd web-dashboard && npm run dev
```

Open: **http://localhost:5173**

---

## 2. Demo flow (in browser)

### Step 1: Login as patient
- Go to **http://localhost:5173/login**
- Email: `patient1@gmail.com`
- Password: `Patient@123`
- Click **Sign In**

---

### Step 2: Upload report & get diagnosis
- Click **New Diagnosis** in the sidebar
- Symptoms: `fever, fatigue, body ache for 3 days`
- Clinical notes: `Blood sugar slightly elevated`
- Upload a report (PDF, image, or text) or use any sample file
- Click **Get AI Diagnosis**
- Review diagnosis, medications, and lab values

---

### Step 3: Find nearest pharmacy
- After diagnosis, click **Find nearest pharmacy with these medicines**
- Or go to **Find Pharmacy** in the sidebar
- Medications are pre-filled from the diagnosis
- Click **Search** to see nearby pharmacies with availability

---

### Step 4: Insurance – add policy (if needed)
- Go to **Insurance** in the sidebar
- **Policies** tab → **Add Policy**
- Example: LIC (Jeevan Arogya), Policy `LIC-DEMO-12345`, Sum insured `500000`
- Save

---

### Step 5: Add bill & file claim
- **Insurance** → **Bills** tab → **Add Bill**
- Select policy, date, hospital (e.g. City General Hospital)
- Treatment: `Fever, blood tests, prescribed medications`
- Amount: `2500`
- Save
- **Claims** tab → **Create Claim** → select the bill
- Submit claim (status: submitted)

---

## Test users

| Role   | Email                  | Password   |
|--------|------------------------|------------|
| Patient | patient1@gmail.com    | Patient@123 |
| Patient | patient2@gmail.com    | Patient@123 |
| Doctor | doctor@meddiagnose.com | Doctor@123 |
| Admin  | admin@meddiagnose.com  | Admin@123  |

---

## Seed data (first-time setup)

If users don’t exist:
```bash
cd backend && python seed_data.py
```
