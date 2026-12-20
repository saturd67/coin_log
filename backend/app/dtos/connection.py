from typing import Literal

from pydantic import BaseModel, Field

from app.dtos.transaction import WalletType


class ConnectionTestResponseDto(BaseModel):
    status: Literal["ok"] = "ok"
    app_name: str
    app_version: str
    wallet_types: list[WalletType] = Field(description="Wallets whose screenshots this server can read")
