import uuid
from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator


class UserOut(BaseModel):
    id: uuid.UUID
    username: str
    email: str | None

    model_config = ConfigDict(from_attributes=True)


class LoginRequest(BaseModel):
    identifier: str = Field(min_length=1, max_length=320)
    password: str = Field(min_length=8, max_length=256)


class RefreshRequest(BaseModel):
    refresh_token: str


class LogoutRequest(BaseModel):
    refresh_token: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: Literal["bearer"] = "bearer"
    user: UserOut


class NotePayload(BaseModel):
    title: str = Field(min_length=1, max_length=300)
    content: str = Field(default="", max_length=200_000)
    color: Literal["butter", "rose", "mint", "sky", "lavender"] = "butter"
    is_pinned: bool = False


class EventPayload(BaseModel):
    title: str = Field(min_length=1, max_length=300)
    date: datetime
    kind: Literal["countdown", "anniversary"]
    icon: str = Field(default="✨", min_length=1, max_length=32)
    description: str = Field(default="", max_length=10_000)

    @field_validator("date")
    @classmethod
    def require_naive_calendar_time(cls, value: datetime) -> datetime:
        if value.tzinfo is not None:
            return value.replace(tzinfo=None)
        return value


class PushOperation(BaseModel):
    operation_id: uuid.UUID
    entity_type: Literal["note", "event"]
    entity_id: uuid.UUID
    action: Literal["upsert", "delete"]
    base_version: int = Field(default=0, ge=0)
    payload: dict[str, Any] | None = None


class PushRequest(BaseModel):
    operations: list[PushOperation] = Field(max_length=200)


class OperationResult(BaseModel):
    operation_id: uuid.UUID
    status: Literal["accepted", "conflict"]
    entity_type: Literal["note", "event"]
    entity: dict[str, Any]
    revision: int | None = None


class PushResponse(BaseModel):
    results: list[OperationResult]


class PullChange(BaseModel):
    revision: int
    entity_type: Literal["note", "event"]
    entity: dict[str, Any]


class PullResponse(BaseModel):
    changes: list[PullChange]
    next_cursor: int
    has_more: bool
