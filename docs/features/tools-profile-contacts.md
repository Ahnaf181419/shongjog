# Tools, User Profile & Emergency Contacts

## 1. Where the Tools Are

There is no separate tools tab. Each tool sits where it is needed:

| Tool | Route | Opened from |
|---|---|---|
| Family disaster planner | `/planner` | Family tab, end of onboarding |
| Emergency kit | `/kit` | Family tab |
| Risk assessment | `/risk` | Family tab |
| Damage scanner | `/damage_scanner` | Help tab |
| Situation summary | `/situation_summary` | Coordinator console |

Every button navigates using `pushNamedSafe`, ensuring that tapping multiple cards rapidly during an emergency does not corrupt the navigation stack.

---

## 2. User Profile & Behavioral Intelligence

User profile state is managed across three specialized layers:

### A. Personal Identity Profile (`UserProfileData`)
- **File Location**: [`lib/features/profile/profile_screen.dart`](../../lib/features/profile/profile_screen.dart)
- **Fields**: Name, phone number, photo path, blood group, and home district.
- **District Taxonomy**: Mapped against all 64 districts across the 8 administrative divisions of Bangladesh using [`assets/data/districts.json`](../../assets/data/districts.json).
- **Emergency Injection**: The user's name, phone, and district are automatically injected into the SOS SMS message template and live safety reports.

### B. Household (`HouseholdProfile`)
- **File Location**: `lib/features/household/household_models.dart`, stored by `household_store.dart` in the encrypted store.
- **Fields**: Named members, people known only as a number, home type and floor, river and coast nearby, pets, illnesses not tied to one member, and the risk-check answers.
- **Consumption**: The only source for the planner, kit, risk check, warning steps, medical card and the assistant's household block. The planner's old `family_*` preferences are folded in on the first read and deleted once the household reads back with them.

### C. Behavioral Intelligence Engine (`UserProfile`)
- **File Location**: [`lib/features/intelligence/user_profile.dart`](../../lib/features/intelligence/user_profile.dart)
- **Role**: Lightweight in-memory behavioral tracker.
- **Mechanics**: Tracks search query frequencies and detected topics (`showsCycloneInterest`, `showsFloodInterest`, `showsMedicalInterest`).
- **Proactive Advisories**: Triggers proximity notifications and contextual home suggestions when a user's geographic area or recent query pattern matches an incoming GDACS/NASA hazard alert.

---

## 3. Emergency Contacts System

The Contacts feature ([`lib/features/contacts/`](../../lib/features/contacts)) gives immediate access to national crisis lifelines and trusted personal contacts.

### Directory Merging
The `ContactsRepository` merges two sources of numbers:
1. **22 Bundled National Hotlines** (`assets/emergency/directory.json`):
   - National Emergency Service: `999`
   - National Disaster Helpline: `1090`
   - Fire Service & Civil Defence: `102`
   - Women & Child Abuse Prevention: `109`
   - Bangladesh Red Crescent Society (BDRCS) Headquarters
   - Cyclone Preparedness Programme (CPP) Coastal Control Rooms
2. **Custom User Contacts**:
   - Family members, local doctors, and neighbors added by the user.
   - Persisted locally as JSON within `SharedPreferences` (`custom_contacts`).

### Contact Categorization (`ContactCategory`)
Contacts are filtered across 7 semantic categories:
- `police`: Local police stations and metropolitan patrol desks.
- `fire`: Fire stations and search & rescue teams.
- `ambulance`: Hospital ambulance dispatch lines.
- `disaster`: CPP units, flood control centers, meteorological office.
- `redCrescent`: BDRCS disaster response teams.
- `health`: Government civil surgeon offices and upazila health complexes.
- `other`: Local community leaders and neighborhood rescue volunteers.
