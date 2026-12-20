from fastapi import APIRouter, Depends

from app.api.endpoints import connection, transactions
from app.core.security import verify_api_key

# dependency=[Depends(verify_api_key)] tells FastAPI to execute the verify_api_key function before processing each request.
api_router = APIRouter(dependencies=[Depends(verify_api_key)])
api_router.include_router(connection.api_router)
api_router.include_router(transactions.api_router)
