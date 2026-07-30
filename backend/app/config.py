from functools import lru_cache

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    app_name: str = "拾光（Luma）API"
    environment: str = "development"
    database_url: str = "postgresql+psycopg://shiguang:shiguang@localhost:5432/shiguang"
    jwt_secret: str = "change-this-development-secret"
    access_token_minutes: int = 15
    refresh_token_days: int = 90
    allowed_origins: list[str] = []

    @field_validator("allowed_origins", mode="before")
    @classmethod
    def parse_origins(cls, value: object) -> object:
        if isinstance(value, str) and not value.startswith("["):
            return [origin.strip() for origin in value.split(",") if origin.strip()]
        return value

    @model_validator(mode="after")
    def validate_production_secrets(self) -> "Settings":
        if self.environment == "production" and (
            len(self.jwt_secret) < 32
            or self.jwt_secret == "change-this-development-secret"
        ):
            raise ValueError("生产环境 JWT_SECRET 必须是至少 32 位的随机字符串")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
