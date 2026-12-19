import io

from .conftest import (PASSWORD, create_ticket, login, register,
                       ticket_id_from)


# ---------- health and basic pages ----------

def test_health_endpoint(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"service": "cloudserve", "status": "healthy"}


def test_landing_page_loads(client):
    assert client.get("/").status_code == 200


def test_unknown_page_returns_404(client):
    assert client.get("/no-such-page").status_code == 404


# ---------- registration and login ----------

def test_register_rejects_short_password(client):
    response = register(client, "shortpw", "shortpw@test.example", "short")
    assert b"Password must be between 10 and 128" in response.data


def test_register_rejects_invalid_username(client):
    response = register(client, "bad name!", "bad@test.example")
    assert b"Username must be 3" in response.data


def test_register_rejects_duplicate_user(client):
    register(client, "dupuser", "dup@test.example")
    response = register(client, "dupuser", "dup2@test.example")
    assert b"already registered" in response.data


def test_login_success_and_wrong_password(client):
    register(client, "loginuser", "loginuser@test.example")
    bad = login(client, "loginuser", "not-the-password")
    assert b"Invalid username/email or password" in bad.data
    good = login(client, "loginuser")
    assert b"My workspace" in good.data


def test_password_is_stored_hashed(flask_app):
    import app as cloudserve
    c = flask_app.test_client()
    register(c, "hashcheck", "hashcheck@test.example")
    import sqlite3
    db = sqlite3.connect(cloudserve.DATABASE)
    stored = db.execute(
        "SELECT password_hash FROM users WHERE username = 'hashcheck'"
    ).fetchone()[0]
    db.close()
    assert PASSWORD not in stored
    assert stored.startswith(("scrypt:", "pbkdf2:"))


def test_dashboard_requires_login(client):
    response = client.get("/dashboard")
    assert response.status_code == 302
    assert "/login" in response.headers["Location"]


# ---------- tickets ----------

def test_create_ticket_and_view_it(make_user):
    client, _ = make_user()
    response = create_ticket(client)
    assert response.status_code == 302
    detail = client.get(f"/tickets/{ticket_id_from(response)}")
    assert detail.status_code == 200
    assert b"Printer is broken" in detail.data


def test_ticket_history_records_creation(make_user):
    client, _ = make_user()
    tid = ticket_id_from(create_ticket(client))
    detail = client.get(f"/tickets/{tid}")
    assert b"Ticket created" in detail.data


def test_ticket_validation(make_user):
    client, _ = make_user()
    assert b"Title is required" in create_ticket(client, title="").data
    assert b"Description must be" in create_ticket(client, description="short").data
    assert b"valid category" in create_ticket(client, category="Nonsense").data
    assert b"valid category" in create_ticket(client, priority="Urgent!!").data


def test_comment_is_added(make_user):
    client, _ = make_user()
    tid = ticket_id_from(create_ticket(client))
    client.post(f"/tickets/{tid}/comment", data={"body": "Any update on this?"})
    assert b"Any update on this?" in client.get(f"/tickets/{tid}").data


# ---------- access control ----------

def test_user_cannot_view_another_users_ticket(make_user):
    owner, _ = make_user()
    other, _ = make_user()
    tid = ticket_id_from(create_ticket(owner))
    assert other.get(f"/tickets/{tid}").status_code == 403
    assert other.post(f"/tickets/{tid}/comment", data={"body": "hi"}).status_code == 403


def test_admin_can_view_any_ticket(make_user, admin_client):
    owner, _ = make_user()
    tid = ticket_id_from(create_ticket(owner))
    assert admin_client.get(f"/tickets/{tid}").status_code == 200


def test_regular_user_cannot_manage_tickets(make_user):
    client, _ = make_user()
    tid = ticket_id_from(create_ticket(client))
    response = client.post(
        f"/tickets/{tid}/manage",
        data={"status": "Resolved", "priority": "Low"},
    )
    assert response.status_code == 403


def test_admin_can_change_status_and_it_is_logged(make_user, admin_client):
    owner, _ = make_user()
    tid = ticket_id_from(create_ticket(owner))
    admin_client.post(
        f"/tickets/{tid}/manage",
        data={"status": "In Progress", "priority": "High", "assigned_to": ""},
    )
    detail = owner.get(f"/tickets/{tid}")
    assert b"Status changed" in detail.data
    assert b"In Progress" in detail.data


def test_admin_rejects_invalid_status(make_user, admin_client):
    owner, _ = make_user()
    tid = ticket_id_from(create_ticket(owner))
    response = admin_client.post(
        f"/tickets/{tid}/manage",
        data={"status": "Hacked", "priority": "Low"},
        follow_redirects=True,
    )
    assert b"Invalid status or priority" in response.data


def test_dashboard_only_lists_own_tickets(make_user):
    a, _ = make_user()
    b, _ = make_user()
    create_ticket(a, title="Ticket owned by A")
    assert b"Ticket owned by A" not in b.get("/dashboard").data
    assert b"Ticket owned by A" in a.get("/dashboard").data


# ---------- attachments ----------

def test_attachment_with_wrong_signature_is_rejected(make_user):
    client, _ = make_user()
    response = client.post(
        "/tickets/new",
        data={
            "title": "Fake image", "category": "Software", "priority": "Low",
            "description": "This file is not really a PNG image at all.",
            "attachment": (io.BytesIO(b"this is not a png"), "fake.png"),
        },
        content_type="multipart/form-data",
    )
    assert b"does not appear to be a valid PNG" in response.data


def test_disallowed_extension_is_rejected(make_user):
    client, _ = make_user()
    response = client.post(
        "/tickets/new",
        data={
            "title": "Script upload", "category": "Software", "priority": "Low",
            "description": "Trying to upload an executable script file.",
            "attachment": (io.BytesIO(b"#!/bin/sh\n"), "run.sh"),
        },
        content_type="multipart/form-data",
    )
    assert b"Use a PNG, JPG" in response.data


def test_attachment_download_is_restricted_to_owner_and_admin(make_user, admin_client):
    owner, _ = make_user()
    other, _ = make_user()
    response = owner.post(
        "/tickets/new",
        data={
            "title": "Log attached", "category": "Software", "priority": "Low",
            "description": "Application log attached for troubleshooting.",
            "attachment": (io.BytesIO(b"line one\nline two\n"), "app.log"),
        },
        content_type="multipart/form-data",
    )
    tid = ticket_id_from(response)
    assert owner.get(f"/tickets/{tid}/attachment").status_code == 200
    assert admin_client.get(f"/tickets/{tid}/attachment").status_code == 200
    assert other.get(f"/tickets/{tid}/attachment").status_code == 403


# ---------- security settings ----------

def test_csrf_is_enforced_when_enabled(flask_app):
    flask_app.config["WTF_CSRF_ENABLED"] = True
    try:
        response = flask_app.test_client().post(
            "/login", data={"identity": "x", "password": "y"}
        )
        assert response.status_code == 400
    finally:
        flask_app.config["WTF_CSRF_ENABLED"] = False


def test_session_cookie_flags(flask_app):
    assert flask_app.config["SESSION_COOKIE_HTTPONLY"] is True
    assert flask_app.config["SESSION_COOKIE_SAMESITE"] == "Lax"
