"""App settings, read from environment / .env (see .env.example and contract C7)."""
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str = ""
    supabase_url: str = ""
    supabase_service_key: str = ""
    jwt_secret: str = "dev-secret-change-me"
    demo_mode: bool = True
    openweather_api_key: str = ""
    weather_mode: str = "demo"          # demo | live
    sms_provider: str = "console"       # console | twilio | exotel
    twilio_account_sid: str = ""
    twilio_auth_token: str = ""
    twilio_from_number: str = ""
    public_base_url: str = "http://localhost:8000"


settings = Settings()
