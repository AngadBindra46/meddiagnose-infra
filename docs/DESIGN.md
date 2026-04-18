# MedDiagnose: Patient-Centric vs Doctor-Centric Design

This document outlines the dual design approach for MedDiagnose: a **patient-centric** experience focused on self-care and empowerment, and a **doctor-centric** experience focused on clinical workflow and validation.

---

## 1. Patient-Centric Design

### Philosophy
- **Goal:** Empower patients to understand their health, take action, and collaborate with their care team
- **Tone:** Warm, reassuring, jargon-free; avoid medical intimidation
- **Flow:** Task-oriented, guided, minimal friction

### Information Architecture

```
Patient Portal
├── Home (My Health)
│   ├── Health alerts summary
│   ├── Recent diagnoses
│   └── Quick actions (New diagnosis, View medications)
│
├── Get Diagnosis
│   └── New Diagnosis (upload report, symptoms, AI analysis)
│
├── My Health
│   ├── My Diagnoses (history, details, medications)
│   ├── Health Tracker (vitals, symptoms, trends)
│   └── Fitness Tracker (activity, goals)
│
├── Medications & Care
│   ├── Medication Lookup (search, interactions)
│   ├── Find Pharmacy (nearby, hours)
│   └── Insurance & Claims (claims status, coverage)
│
└── Settings
    └── Profile, preferences
```

### Key UX Principles

| Principle | Implementation |
|-----------|----------------|
| **Simplicity** | One primary action per screen; clear CTAs |
| **Guidance** | Step-by-step flows; inline help; sample data for testing |
| **Reassurance** | Plain-language summaries; “When to see a doctor” always visible |
| **Privacy** | Minimal data collection; clear consent for sharing |
| **Accessibility** | Large touch targets; clear hierarchy; readable fonts |

### Patient Dashboard Content
- **Health alerts** (if any) – prominent, actionable
- **My diagnoses** – recent 3–5 with quick actions
- **Quick actions** – New diagnosis, Find pharmacy, View medications
- **Health snapshot** – vitals trend, last check-in

### Patient-Specific Features
- **New Diagnosis** – upload report → AI analysis → medications → next steps
- **My Diagnoses** – only own diagnoses; filter by date, severity
- **Health Tracker** – personal vitals, symptoms, alerts
- **Insurance & Claims** – own claims only

---

## 2. Doctor-Centric Design

### Philosophy
- **Goal:** Support clinicians in reviewing AI outputs, managing patients, and validating diagnoses
- **Tone:** Professional, efficient, data-dense; clinical terminology
- **Flow:** List → detail → action; keyboard-first where possible

### Information Architecture

```
Doctor Portal
├── Dashboard (Clinical Overview)
│   ├── Pending reviews
│   ├── Patient cohort summary
│   ├── Severity distribution
│   └── Recent activity
│
├── Patients
│   ├── Patient list (search, filter)
│   ├── Patient detail (diagnoses, vitals, history)
│   └── New diagnosis (on behalf of patient)
│
├── Diagnoses
│   ├── All diagnoses (filter, sort)
│   ├── Pending review
│   ├── Diagnosis detail (review, approve, edit)
│   └── Bulk actions
│
├── Clinical Tools
│   ├── Medication Lookup
│   ├── Find Pharmacy / Hospital
│   └── Analytics (disease trends, confidence)
│
└── Settings
    └── Profile, preferences
```

### Key UX Principles

| Principle | Implementation |
|-----------|----------------|
| **Efficiency** | Tables, filters, bulk actions; quick search |
| **Context** | Patient info always visible in diagnosis detail |
| **Validation** | Clear approve/reject workflow; confidence scores |
| **Audit** | Timestamps, user attribution, change history |
| **Clinical** | ICD codes, severity, urgency, drug interactions |

### Doctor Dashboard Content
- **Pending reviews** – diagnoses awaiting validation
- **Patient cohort** – total patients, active this week
- **Severity distribution** – mild / moderate / severe / critical
- **Recent diagnoses** – last 10 with quick review

### Doctor-Specific Features
- **Patients** – full patient list with search, filters, diagnosis history
- **Diagnoses** – all diagnoses; filter by patient, severity, status
- **Review workflow** – approve, reject, add notes
- **New diagnosis (on behalf of patient)** – select patient, attach report
- **Analytics** – disease distribution, confidence trends, top medications

---

## 3. Shared vs Role-Specific

### Shared (All Roles)
| Feature | Patient View | Doctor View |
|---------|--------------|-------------|
| Dashboard | Personal health summary | Clinical overview |
| Diagnoses | Own only | All (filterable) |
| Medication Lookup | Same | Same |
| Find Pharmacy | Same | Same |

### Patient-Only
- New Diagnosis (self)
- Health Tracker (personal)
- Fitness Tracker (personal)
- Insurance & Claims (own)

### Doctor-Only
- Patients list & detail
- Diagnoses review (approve/reject)
- New diagnosis (on behalf of patient)
- Analytics (admin-level)

### Admin-Only
- User Management
- System Monitoring

---

## 4. Routing & Layout

### Route Structure

```
/                    → Dashboard (role-aware)
/login                → Login
/register             → Register

# Patient routes
/new-diagnosis        → New Diagnosis (patient)
/medication-lookup    → Shared
/find-pharmacy        → Shared
/health-tracker       → Patient + Doctor
/fitness-tracker      → Patient + Doctor
/insurance            → Patient + Doctor
/diagnoses            → My Diagnoses (patient) / All Diagnoses (doctor)

# Doctor routes
/patients             → Patient list (doctor, admin)
/diagnoses            → All diagnoses (doctor sees all)

# Admin routes
/users                → User Management
/analytics            → Analytics (admin, doctor)
/monitoring           → System Monitoring
```

### Layout Differentiation

| Element | Patient | Doctor |
|---------|---------|--------|
| **Branding** | “MedDiagnose – Patient Portal” | “MedDiagnose – Doctor Portal” |
| **Primary color** | Blue (calm, trust) | Teal / Emerald (clinical) |
| **Nav order** | Home → Get Diagnosis → My Health → Care | Dashboard → Patients → Diagnoses → Tools |
| **Sidebar** | Compact, icons + labels | Dense, more items |

---

## 5. Implementation Checklist

- [x] Role-based navigation (filter by role)
- [x] Role-aware dashboard (patient vs admin/doctor cards)
- [x] Separate nav configs for patient vs doctor (clearer grouping)
- [x] Patient-specific Diagnoses page ("My Diagnoses", own only)
- [x] Doctor-specific Diagnoses page (all diagnoses, review)
- [x] Visual theme differentiation (patient=blue, doctor=emerald, admin=violet)
- [ ] Doctor-specific Dashboard (pending reviews, cohort) – future
- [ ] Review workflow (approve/reject) – future
