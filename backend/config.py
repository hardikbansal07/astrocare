import os
from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    # Security Configuration
    SECRET_KEY: str = "astrocare_production_jwt_secret_key_change_me_immediately_in_prod"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24 * 30  # 30 days default for mobile apps

    # Astrology API Configuration
    ASTROLOGY_API_KEY: str = "ask_2dd4a3e938b7ca1349b99cf599b3d379c07428b29a086f6ad781287c45cc687a"

    # PostgreSQL Database Configuration
    # Fallback to local postgres standard database
    DATABASE_URL: str = "postgresql://postgres:postgres@localhost:5432/astrocare"

    # Cloudflare R2 / AWS S3 Configuration
    STORAGE_BUCKET_NAME: str = "astrocare-assets"
    STORAGE_ENDPOINT_URL: str = "https://your-account-id.r2.cloudflarestorage.com"
    STORAGE_ACCESS_KEY_ID: str = "your-access-key-id"
    STORAGE_SECRET_ACCESS_KEY: str = "your-secret-access-key"
    STORAGE_PUBLIC_URL: str = "https://assets.astrocare.com"

    # Redis Configuration
    REDIS_HOST: str = "localhost"
    REDIS_PORT: int = 6379

    # VideoSDK Configuration
    VIDEOSDK_API_KEY: str = "your_videosdk_api_key_here"
    VIDEOSDK_SECRET_KEY: str = "your_videosdk_secret_key_here"

    # Metered.ca TURN Configuration
    METERED_APP_NAME: str = "your_metered_app_name_here"
    METERED_API_KEY: str = "your_metered_api_key_here"

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore"
    )

settings = Settings()
