# Admin access

An admin is a Firebase email/password account whose sign-in token carries the
custom claim `admin: true`. `firestore.rules` checks that claim. Only someone
with a service-account key can set it, so the app itself cannot grant it.

**The old built-in login stops working once the new rules are deployed.** App
versions from before this change can no longer open the admin data at all, and
campaign requests sent from them are refused, so release the new app first or
at the same time.

## Set up the first admin

Do these in order. Finish step 4 before step 6, or nobody has admin access in
between.

1. Firebase console → Authentication → Sign-in method → enable
   **Email/Password**. Keep **Anonymous** enabled; every normal device uses it.
2. Authentication → Users → **Add user**. Use a long, unique password.
3. Project settings → Service accounts → **Generate new private key**. Save the
   file outside this repository. It gives full access to the project.
4. Grant the claim. The first command only shows what would change:

   ```bash
   pip install firebase-admin
   python tools/admin_access.py --key /path/key.json grant someone@example.org
   python tools/admin_access.py --key /path/key.json --apply grant someone@example.org
   ```

5. Install the new app version on the admin's phone.
6. Test the rules, then put them live. The test runs in a local emulator and
   cannot reach the real project (needs Node 20+ and Java 21+):

   ```bash
   (cd test/rules && npm install && npm test)
   firebase deploy --only firestore:rules
   ```

   Or paste `firestore.rules` into the console under Firestore Database →
   Rules. Keep a copy of the rules that were there: pasting them back undoes
   this step.
7. Move names and phone numbers out of campaign documents made by older
   versions. Until this is done, already approved ones still show them to every
   signed-in device:

   ```bash
   python tools/admin_access.py --key /path/key.json move-contacts
   python tools/admin_access.py --key /path/key.json --apply move-contacts
   ```

8. In the app: Settings → long-press **Knowledge Base Version** → sign in with
   the email and password.

## What the rules and the app version need from each other

| | Rules from before | These rules |
| --- | --- | --- |
| **This app version** | Reports and warnings work. Admins cannot broadcast, decide or export; photos, AI answer reports and the counts are refused. | Everything works. |
| **Older app versions** | As before. | Reports and warnings work, but a broadcast for some districts is shown to everyone. Admins can read but not broadcast or decide. |

So do steps 5 and 6 right after each other, at a quiet moment: in between, that
admin cannot send a broadcast.

## The admin log

Every broadcast, decision and export is written to `audit_log`, with the
admin's email address and the time. The rules refuse a broadcast or a decision
without its entry, and nobody can change an entry from an app. Granting and
removing admin rights is logged by `tools/admin_access.py`. Someone with the
service-account key or access to the Firebase console can still change
anything, so keep that group small.

## Remove an admin

```bash
python tools/admin_access.py --key /path/key.json --apply revoke someone@example.org
```

A token already on the phone stays valid for up to one hour. To shut someone
out sooner, tighten the rules for that hour as well.

## If sign-in fails

- *Wrong email or password*, but they are right: check that Email/Password is
  enabled (step 1) and the account is not disabled.
- *This account does not have admin access*: the claim is missing (step 4).

Signing in replaces the phone's anonymous identity, and signing out creates a
new one. Damage reports filed from that phone earlier stay in Firestore but no
longer appear under "my reports", so avoid using a citizen's phone for admin
work.
