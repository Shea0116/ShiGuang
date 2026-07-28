import uuid

from fastapi.testclient import TestClient


def note_operation(
    operation_id: uuid.UUID,
    entity_id: uuid.UUID,
    *,
    base_version: int,
    title: str,
) -> dict:
    return {
        "operation_id": str(operation_id),
        "entity_type": "note",
        "entity_id": str(entity_id),
        "action": "upsert",
        "base_version": base_version,
        "payload": {
            "title": title,
            "content": "正文",
            "color": "mint",
            "is_pinned": False,
        },
    }


def test_push_is_idempotent_and_pull_is_incremental(
    client: TestClient, auth_headers: dict[str, str]
) -> None:
    entity_id = uuid.uuid4()
    operation_id = uuid.uuid4()
    operation = note_operation(operation_id, entity_id, base_version=0, title="第一版")

    pushed = client.post(
        "/sync/push", headers=auth_headers, json={"operations": [operation]}
    )
    assert pushed.status_code == 200
    first = pushed.json()["results"][0]
    assert first["status"] == "accepted"
    assert first["entity"]["version"] == 1

    retried = client.post(
        "/sync/push", headers=auth_headers, json={"operations": [operation]}
    )
    assert retried.status_code == 200
    assert retried.json()["results"][0] == first

    pulled = client.get("/sync/pull?cursor=0", headers=auth_headers)
    assert pulled.status_code == 200
    body = pulled.json()
    assert len(body["changes"]) == 1
    assert body["changes"][0]["entity"]["title"] == "第一版"

    empty = client.get(f"/sync/pull?cursor={body['next_cursor']}", headers=auth_headers)
    assert empty.json()["changes"] == []


def test_stale_update_returns_server_record(
    client: TestClient, auth_headers: dict[str, str]
) -> None:
    entity_id = uuid.uuid4()
    create = note_operation(uuid.uuid4(), entity_id, base_version=0, title="服务器版本")
    client.post("/sync/push", headers=auth_headers, json={"operations": [create]})

    stale = note_operation(uuid.uuid4(), entity_id, base_version=0, title="离线旧版本")
    response = client.post(
        "/sync/push", headers=auth_headers, json={"operations": [stale]}
    )
    assert response.status_code == 200
    result = response.json()["results"][0]
    assert result["status"] == "conflict"
    assert result["entity"]["title"] == "服务器版本"
