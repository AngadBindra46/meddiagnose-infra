#!/usr/bin/env python3
"""
MedDiagnose Demo: Patient flow via API
- Login as patient
- Upload report & get AI diagnosis
- Get prescribed medications
- Find nearest pharmacy
- Use insurance: add bill, file claim
"""
import sys
from pathlib import Path

import httpx

BASE = "http://localhost:8000"
API = f"{BASE}/api/v1"


def main():
    print("=" * 60)
    print("MEDDIAGNOSE DEMO - Patient Flow")
    print("=" * 60)

    with httpx.Client(timeout=90.0) as client:
        # 1. Login
        print("\n1. LOGIN as patient1@gmail.com")
        r = client.post(f"{API}/auth/login", json={
            "email": "patient1@gmail.com",
            "password": "Patient@123",
        })
        if r.status_code != 200:
            print(f"   FAILED: {r.status_code} - {r.text[:300]}")
            print("   Ensure backend is running: uvicorn app.main:app --port 8000")
            sys.exit(1)
        token = r.json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}
        user = r.json().get("user", {})
        print(f"   OK - Logged in as {user.get('full_name', 'patient1')}")

        # 2. Insurance policies
        print("\n2. INSURANCE - My policies")
        r = client.get(f"{API}/insurance/policies", headers=headers)
        policies = []
        if r.status_code == 200:
            policies = r.json()
            if policies:
                for p in policies:
                    print(f"   - {p.get('provider_name')} | Policy: {p.get('policy_number')} | ₹{p.get('sum_insured') or 'N/A'}")
            else:
                print("   No policies. Adding LIC...")
                r2 = client.post(f"{API}/insurance/policies", headers=headers, json={
                    "provider_type": "private",
                    "provider_name": "LIC (Jeevan Arogya)",
                    "policy_number": "LIC-DEMO-12345",
                    "member_id": "BEN001",
                    "sum_insured": 500000,
                })
                if r2.status_code == 201:
                    policies = [r2.json()]
                    print("   Added: LIC-DEMO-12345")
        if not policies:
            print("   (No policy - will add bill without policy link)")

        # 3. AI Diagnosis
        print("\n3. DIAGNOSIS - Upload report & get AI analysis")
        demo_file = Path(__file__).parent / "demo_report.txt"
        demo_file.write_text("Blood Report\nPatient: Demo\nHb: 12.5\nFBS: 98\nWBC: 7500")

        with open(demo_file, "rb") as f:
            content = f.read()
        data = {
            "symptoms": "fever, fatigue, body ache for 3 days",
            "clinical_notes": "Blood sugar slightly elevated",
        }
        files = {"files": ("report.txt", content, "text/plain")}
        r = client.post(f"{API}/diagnoses/analyze", headers=headers, data=data, files=files)

        med_names = ["Paracetamol", "Cetirizine", "ORS"]
        if r.status_code == 201:
            diag = r.json()
            print(f"   Diagnosis: {diag.get('ai_diagnosis', 'N/A')}")
            meds = diag.get("ai_medications") or []
            if meds:
                med_names = [m.get("name", str(m)) if isinstance(m, dict) else str(m) for m in meds[:5]]
                print(f"   Medications: {', '.join(med_names)}")
            else:
                print("   (Using sample meds for pharmacy)")
        else:
            print(f"   API {r.status_code} - using sample meds: {med_names}")

        # 4. Find nearest pharmacy
        print("\n4. PHARMACY - Find nearest store with medicines")
        r = client.post(f"{API}/pharmacies/nearby", headers=headers, json={
            "medications": med_names,
            "radius_km": 50,
        })
        if r.status_code == 200:
            data = r.json()
            pharms = data.get("pharmacies", [])
            if pharms:
                p = pharms[0]
                print(f"   Nearest: {p.get('name')} - {p.get('address')}")
                avail = p.get("available_medications", [])
                print(f"   Available: {', '.join(avail[:5]) if avail else 'N/A'}")
            else:
                print("   No pharmacies in radius")
        else:
            print(f"   Pharmacy API: {r.status_code}")

        # 5. Insurance: add bill & file claim
        print("\n5. INSURANCE - Add bill & file claim (treatment at hospital)")
        policy_id = policies[0]["id"] if policies else None
        if policy_id:
            bill_r = client.post(f"{API}/insurance/bills", headers=headers, json={
                "policy_id": policy_id,
                "bill_date": "2025-03-15",
                "hospital_name": "City General Hospital",
                "treatment_description": "Fever, blood tests, prescribed medications",
                "amount_total": 2500,
            })
            if bill_r.status_code == 201:
                bill = bill_r.json()
                print(f"   Bill: ₹{bill['amount_total']} - {bill['hospital_name']}")

                claim_r = client.post(f"{API}/insurance/claims", headers=headers, json={
                    "policy_id": policy_id,
                    "bill_id": bill["id"],
                    "claim_type": "reimbursement",
                })
                if claim_r.status_code == 201:
                    claim = claim_r.json()
                    sub_r = client.post(f"{API}/insurance/claims/{claim['id']}/submit", headers=headers)
                    if sub_r.status_code == 200:
                        sub = sub_r.json()
                        print(f"   Claim submitted: Ref {sub.get('reference_number')} | Status: {sub.get('status')}")
                    else:
                        print(f"   Submit: {sub_r.status_code}")
                else:
                    print(f"   Create claim: {claim_r.status_code}")
            else:
                print(f"   Add bill: {bill_r.status_code}")
        else:
            print("   No policy - skipping claim")

    print("\n" + "=" * 60)
    print("DEMO COMPLETE")
    print("=" * 60)


if __name__ == "__main__":
    main()
