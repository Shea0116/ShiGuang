from datetime import timedelta

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..database import get_db
from ..dependencies import get_current_user
from ..models import RefreshToken, User, utc_now
from ..schemas import (
    LoginRequest,
    LogoutRequest,
    RefreshRequest,
    TokenResponse,
    UserOut,
)
from ..security import (
    create_access_token,
    new_refresh_token,
    refresh_token_hash,
    verify_password,
)

router = APIRouter(prefix="/auth", tags=["auth"])


def _issue_tokens(db: Session, user: User) -> TokenResponse:
    raw_refresh_token = new_refresh_token()
    settings = get_settings()
    db.add(
        RefreshToken(
            user_id=user.id,
            token_hash=refresh_token_hash(raw_refresh_token),
            expires_at=utc_now() + timedelta(days=settings.refresh_token_days),
        )
    )
    db.commit()
    return TokenResponse(
        access_token=create_access_token(user.id),
        refresh_token=raw_refresh_token,
        user=UserOut.model_validate(user),
    )


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    identifier = payload.identifier.strip().lower()
    user = db.scalar(
        select(User).where(or_(User.username == identifier, User.email == identifier))
    )
    if (
        user is None
        or not user.is_active
        or not verify_password(payload.password, user.password_hash)
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="用户名或密码错误",
        )
    return _issue_tokens(db, user)


@router.post("/refresh", response_model=TokenResponse)
def refresh(payload: RefreshRequest, db: Session = Depends(get_db)) -> TokenResponse:
    token = db.scalar(
        select(RefreshToken).where(
            RefreshToken.token_hash == refresh_token_hash(payload.refresh_token)
        )
    )
    if (
        token is None
        or token.revoked_at is not None
        or token.expires_at <= utc_now()
        or not token.user.is_active
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="登录已失效，请重新登录",
        )
    token.revoked_at = utc_now()
    db.commit()
    return _issue_tokens(db, token.user)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
def logout(
    payload: LogoutRequest,
    _: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> None:
    token = db.scalar(
        select(RefreshToken).where(
            RefreshToken.token_hash == refresh_token_hash(payload.refresh_token)
        )
    )
    if token is not None and token.revoked_at is None:
        token.revoked_at = utc_now()
        db.commit()
