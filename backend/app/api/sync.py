import uuid
from typing import Any, Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..dependencies import get_current_user
from ..models import (
    MomentEvent,
    Note,
    ProcessedOperation,
    SyncChange,
    User,
    utc_now,
)
from ..schemas import (
    EventPayload,
    NotePayload,
    OperationResult,
    PullChange,
    PullResponse,
    PushOperation,
    PushRequest,
    PushResponse,
)

router = APIRouter(prefix="/sync", tags=["sync"])
EntityType = Literal["note", "event"]


def _serialize_note(note: Note) -> dict[str, Any]:
    return {
        "id": str(note.id),
        "title": note.title,
        "content": note.content,
        "updatedAt": note.updated_at.isoformat() + "Z",
        "color": note.color,
        "isPinned": note.is_pinned,
        "version": note.version,
        "deletedAt": (note.deleted_at.isoformat() + "Z" if note.deleted_at else None),
    }


def _serialize_event(event: MomentEvent) -> dict[str, Any]:
    return {
        "id": str(event.id),
        "title": event.title,
        "date": event.date.isoformat(),
        "kind": event.kind,
        "icon": event.icon,
        "description": event.description,
        "updatedAt": event.updated_at.isoformat() + "Z",
        "version": event.version,
        "deletedAt": (event.deleted_at.isoformat() + "Z" if event.deleted_at else None),
    }


def _serialize(entity_type: EntityType, entity: Note | MomentEvent) -> dict[str, Any]:
    if entity_type == "note":
        return _serialize_note(entity)  # type: ignore[arg-type]
    return _serialize_event(entity)  # type: ignore[arg-type]


def _get_entity(
    db: Session,
    user_id: uuid.UUID,
    entity_type: EntityType,
    entity_id: uuid.UUID,
    *,
    lock: bool = False,
) -> Note | MomentEvent | None:
    model = Note if entity_type == "note" else MomentEvent
    query = select(model).where(model.id == entity_id, model.user_id == user_id)
    if lock:
        query = query.with_for_update()
    return db.scalar(query)


def _save_note(
    db: Session, user: User, operation: PushOperation, existing: Note | None
) -> Note:
    payload = NotePayload.model_validate(operation.payload or {})
    now = utc_now()
    if existing is None:
        existing = Note(
            id=operation.entity_id,
            user_id=user.id,
            title=payload.title,
            content=payload.content,
            color=payload.color,
            is_pinned=payload.is_pinned,
            created_at=now,
            updated_at=now,
            version=1,
        )
        db.add(existing)
    else:
        existing.title = payload.title
        existing.content = payload.content
        existing.color = payload.color
        existing.is_pinned = payload.is_pinned
        existing.deleted_at = None
        existing.updated_at = now
        existing.version += 1
    return existing


def _save_event(
    db: Session,
    user: User,
    operation: PushOperation,
    existing: MomentEvent | None,
) -> MomentEvent:
    payload = EventPayload.model_validate(operation.payload or {})
    now = utc_now()
    if existing is None:
        existing = MomentEvent(
            id=operation.entity_id,
            user_id=user.id,
            title=payload.title,
            date=payload.date,
            kind=payload.kind,
            icon=payload.icon,
            description=payload.description,
            created_at=now,
            updated_at=now,
            version=1,
        )
        db.add(existing)
    else:
        existing.title = payload.title
        existing.date = payload.date
        existing.kind = payload.kind
        existing.icon = payload.icon
        existing.description = payload.description
        existing.deleted_at = None
        existing.updated_at = now
        existing.version += 1
    return existing


def _apply_operation(
    db: Session, user: User, operation: PushOperation
) -> OperationResult:
    existing = _get_entity(
        db, user.id, operation.entity_type, operation.entity_id, lock=True
    )
    current_version = existing.version if existing is not None else 0
    if operation.base_version != current_version:
        if existing is None:
            raise HTTPException(status_code=409, detail="同步版本不存在")
        return OperationResult(
            operation_id=operation.operation_id,
            status="conflict",
            entity_type=operation.entity_type,
            entity=_serialize(operation.entity_type, existing),
        )

    if operation.action == "delete":
        if existing is None:
            raise HTTPException(status_code=409, detail="不能删除不存在的数据")
        existing.deleted_at = utc_now()
        existing.updated_at = existing.deleted_at
        existing.version += 1
        entity = existing
    elif operation.entity_type == "note":
        entity = _save_note(db, user, operation, existing)  # type: ignore[arg-type]
    else:
        entity = _save_event(db, user, operation, existing)  # type: ignore[arg-type]

    db.flush()
    change = SyncChange(
        user_id=user.id,
        entity_type=operation.entity_type,
        entity_id=operation.entity_id,
    )
    db.add(change)
    db.flush()
    return OperationResult(
        operation_id=operation.operation_id,
        status="accepted",
        entity_type=operation.entity_type,
        entity=_serialize(operation.entity_type, entity),
        revision=change.id,
    )


@router.post("/push", response_model=PushResponse)
def push(
    payload: PushRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> PushResponse:
    results: list[OperationResult] = []
    for operation in payload.operations:
        processed = db.scalar(
            select(ProcessedOperation).where(
                ProcessedOperation.user_id == user.id,
                ProcessedOperation.operation_id == operation.operation_id,
            )
        )
        if processed is not None:
            results.append(OperationResult.model_validate(processed.result))
            continue

        result = _apply_operation(db, user, operation)
        db.add(
            ProcessedOperation(
                user_id=user.id,
                operation_id=operation.operation_id,
                result=result.model_dump(mode="json"),
            )
        )
        results.append(result)
    db.commit()
    return PushResponse(results=results)


@router.get("/pull", response_model=PullResponse)
def pull(
    cursor: int = Query(default=0, ge=0),
    limit: int = Query(default=200, ge=1, le=500),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> PullResponse:
    rows = list(
        db.scalars(
            select(SyncChange)
            .where(SyncChange.user_id == user.id, SyncChange.id > cursor)
            .order_by(SyncChange.id)
            .limit(limit + 1)
        )
    )
    has_more = len(rows) > limit
    rows = rows[:limit]
    changes: list[PullChange] = []
    for row in rows:
        entity_type: EntityType = row.entity_type  # type: ignore[assignment]
        entity = _get_entity(db, user.id, entity_type, row.entity_id)
        if entity is not None:
            changes.append(
                PullChange(
                    revision=row.id,
                    entity_type=entity_type,
                    entity=_serialize(entity_type, entity),
                )
            )
    return PullResponse(
        changes=changes,
        next_cursor=rows[-1].id if rows else cursor,
        has_more=has_more,
    )
