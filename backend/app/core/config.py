from functools import lru_cache
from typing import Annotated

from pydantic import field_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Coin Log Transaction Activities Reader"
    app_version: str = "0.1.0"
    debug: bool = False
    api_prefix: str = "/api"
    # Comma-separated in .env, one key per phone: API_KEYS=key-for-phone-1,key-for-phone-2
    api_keys: Annotated[list[str], NoDecode] = []

    # mDNS: lets phones on the same Wi-Fi find the server without knowing its IP.
    mdns_enabled: bool = True
    mdns_hostname: str = "coin-log-reader"          # -> http://coin-log-reader.local:<port>
    mdns_instance_name: str = "Coin Log Reader"     # name shown when a phone browses the service
    mdns_port: int = 8000                           # must match the port the server runs on
    mdns_ip_address: str | None = None              # None = detect the Wi-Fi/LAN IP automatically

    @field_validator("api_keys", mode="before")
    @classmethod
    def split_api_keys(cls, value: object) -> object:
        if isinstance(value, str):
            return [api_key.strip() for api_key in value.split(",") if api_key.strip()]
        return value


@lru_cache
def get_settings() -> Settings:
    return Settings()
