from fastapi.testclient import TestClient


def test_login_and_refresh(client: TestClient) -> None:
    login = client.post(
        "/auth/login",
        json={
            "identifier": "owner@example.com",
            "password": "correct-horse-battery-staple",
        },
    )
    assert login.status_code == 200
    tokens = login.json()
    assert tokens["user"]["username"] == "owner"

    refreshed = client.post(
        "/auth/refresh",
        json={"refresh_token": tokens["refresh_token"]},
    )
    assert refreshed.status_code == 200
    assert refreshed.json()["refresh_token"] != tokens["refresh_token"]

    reused = client.post(
        "/auth/refresh",
        json={"refresh_token": tokens["refresh_token"]},
    )
    assert reused.status_code == 401


def test_wrong_password_is_rejected(client: TestClient) -> None:
    response = client.post(
        "/auth/login",
        json={"identifier": "owner", "password": "this-is-the-wrong-password"},
    )
    assert response.status_code == 401
