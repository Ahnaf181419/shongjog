#!/usr/bin/env python3
"""Owner-only Firestore admin jobs. Nothing is written without --apply.

    pip install firebase-admin

    # Dry run. To write, put --apply before the job: ... --apply grant someone@
    # Give an existing account the admin claim
    python tools/admin_access.py --key /path/key.json grant someone@example.org
    # Take it away and end the account's sessions
    python tools/admin_access.py --key /path/key.json revoke someone@example.org
    # Move names and phone numbers out of campaign documents from older versions
    python tools/admin_access.py --key /path/key.json move-contacts

The key file is a Firebase service-account key. Keep it outside this repository.
Steps: docs/operations/admin-access.md
"""
import argparse


def with_admin(claims, grant):
    """New claims, keeping any that are not ours (setting claims replaces all)."""
    rest = {k: v for k, v in (claims or {}).items() if k != "admin"}
    return {**rest, "admin": True} if grant else rest


def contact_of(doc):
    """The contact document for an old campaign, or None if already moved."""
    if "userName" not in doc and "userPhone" not in doc:
        return None
    return {
        "ownerUid": str(doc.get("ownerUid") or doc.get("userId") or ""),
        "userName": str(doc.get("userName") or ""),
        "userPhone": str(doc.get("userPhone") or ""),
    }


def log_entry(email, grant, now):
    """What the admin log keeps. firestore.rules refuses these from the app."""
    return {"actorUid": "", "actor": "tools/admin_access.py",
            "action": "role_granted" if grant else "role_revoked",
            "target": email, "at": now}


def set_claim(auth, firestore, email, grant, apply):
    user = auth.get_user_by_email(email)
    before, after = user.custom_claims or {}, with_admin(user.custom_claims, grant)
    print(f"account found, disabled={user.disabled}")
    print(f"admin claim: {before.get('admin', False)} -> {after.get('admin', False)}")
    if apply:
        auth.set_custom_user_claims(user.uid, after)
        if not grant:
            auth.revoke_refresh_tokens(user.uid)
        firestore.client().collection("audit_log").add(
            log_entry(email, grant, firestore.SERVER_TIMESTAMP))


def move_contacts(firestore, apply):
    db, moved = firestore.client(), 0
    for snap in db.collection("campaigns").stream():
        contact = contact_of(snap.to_dict())
        if contact is None:
            continue
        moved += 1
        if apply:
            # One atomic batch per document, so a contact is never lost. It
            # fails if the document changed since it was read; run it again.
            batch = db.batch()
            batch.set(db.collection("campaign_contacts").document(snap.id), contact)
            batch.update(
                snap.reference,
                {"userName": firestore.DELETE_FIELD, "userPhone": firestore.DELETE_FIELD},
                option=db.write_option(last_update_time=snap.update_time),
            )
            batch.commit()
    print(f"campaign documents with an inline contact: {moved}")


def self_test():
    assert with_admin(None, True) == {"admin": True}
    assert with_admin({"x": 1, "admin": True}, False) == {"x": 1}
    assert with_admin({"x": 1}, True) == {"x": 1, "admin": True}
    assert contact_of({"status": 1}) is None
    assert contact_of({"userId": "u", "userPhone": "1", "userName": None}) == {
        "ownerUid": "u", "userName": "", "userPhone": "1"}
    assert log_entry("a@b", False, 0)["action"] == "role_revoked"
    print("self-test ok")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--key", help="path to the service-account key file")
    p.add_argument("--apply", action="store_true", help="really write (default: dry run)")
    sub = p.add_subparsers(dest="job", required=True)
    for job in ("grant", "revoke"):
        sub.add_parser(job).add_argument("email")
    sub.add_parser("move-contacts")
    sub.add_parser("self-test")
    a = p.parse_args()
    if a.job == "self-test":
        return self_test()
    if not a.key:
        p.error("--key is required")
    try:
        import firebase_admin
        from firebase_admin import auth, credentials, firestore
    except ImportError:
        p.error("firebase-admin is missing: pip install firebase-admin")
    app = firebase_admin.initialize_app(credentials.Certificate(a.key))
    print(f"project: {app.project_id}")
    if a.job == "move-contacts":
        move_contacts(firestore, a.apply)
    else:
        set_claim(auth, firestore, a.email, a.job == "grant", a.apply)
    print("done" if a.apply else "dry run, nothing written; add --apply to write")


if __name__ == "__main__":
    main()
