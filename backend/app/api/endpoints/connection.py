from typing import Annotated

from fastapi import APIRouter, Depends

from app.core.config import Settings, get_settings
from app.dtos.connection import ConnectionTestResponseDto
from app.dtos.transaction import WalletType

api_router = APIRouter(prefix="/connection", tags=["connection"])


@api_router.get("/test", response_model=ConnectionTestResponseDto)
def test_connection(settings: Annotated[Settings, Depends(get_settings)]) -> ConnectionTestResponseDto:
    # Sits behind the API key check like every other route, so the phone app's "Test connection" also checks its key:
    # 200 = reachable and key accepted, 401 = reachable but key rejected, no response = not reachable.
    return ConnectionTestResponseDto(
        app_name=settings.app_name,
        app_version=settings.app_version,
        wallet_types=list(WalletType),
    )
