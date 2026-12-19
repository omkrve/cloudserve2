import itertools
import os
import sys
import tempfile
from pathlib import Path

import pytest

_TMP = tempfile.mkdtemp(prefix="cloudserve-tests-")
os.environ["SECRET_KEY"] = "test-secret-key-not-for-production"
os.environ["CLOUDSERVE_DATA_DIR"] = str(Path(_TMP) / "data")
os.environ["CLOUDSERVE_UPLOAD_DIR"] = str(Path(_TMP) / "uploads")
os.environ["ADMIN_USERNAME"] = "testadmin"
os.environ["ADMIN_EMAIL"] = "admin@test.example"
os.environ["ADMIN_PASSWORD"] = "admin-password-123"

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import app as cloudserve  # noqa: E402

_counter = itertools.count(1)
PASSWORD = "a-long-test-password"


@pytest.fixture(scope="session")
def flask_app():
    cloudserve.app.config.update(TESTING=True, WTF_CSRF_ENABLED=False)
    return cloudserve.app


@pytest.fixture()
def client(flask_app):
    return flask_app.test_client()


def register(client, username, email, password=PASSWORD):
    return client.post(
        "/register",
        data={"username": username, "email": email, "password": password},
        follow_redirects=True,
    )


def login(client, identity, password=PASSWORD):
    return client.post(
        "/login",
        data={"identity": identity, "password": password},
        follow_redirects=True,
    )


@pytest.fixture()
def make_user(flask_app):
    """Create a registered, logged-in client with a unique username."""

    def _make():
        n = next(_counter)
        username = f"user{n}"
        c = flask_app.test_client()
        register(c, username, f"{username}@test.example")
        login(c, username)
        return c, username

    return _make


@pytest.fixture()
def admin_client(flask_app):
    c = flask_app.test_client()
    login(c, "testadmin", "admin-password-123")
    return c


def create_ticket(client, title="Printer is broken", **overrides):
    data = {
        "title": title,
        "description": "The office printer shows an error and will not print.",
        "category": "Hardware",
        "priority": "Medium",
    }
    data.update(overrides)
    return client.post("/tickets/new", data=data, follow_redirects=False)


def ticket_id_from(response):
    return int(response.headers["Location"].rstrip("/").split("/")[-1])
