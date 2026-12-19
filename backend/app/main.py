from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.api.router import api_router
from app.core.config import get_settings
from app.services.mdns_advertiser import MdnsAdvertiser


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncIterator[None]:
    settings = get_settings()
    mdns_advertiser = MdnsAdvertiser(settings) if settings.mdns_enabled else None
    if mdns_advertiser is not None:
        await mdns_advertiser.start()
    yield
    if mdns_advertiser is not None:
        await mdns_advertiser.stop()


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(
        title=settings.app_name, 
        version=settings.app_version, 
        debug=settings.debug, 
        lifespan=lifespan)
    app.include_router(
        api_router, 
        prefix=settings.api_prefix)
    return app


app = create_app()
