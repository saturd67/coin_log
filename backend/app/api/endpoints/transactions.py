from functools import lru_cache
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, UploadFile, status
from fastapi.concurrency import run_in_threadpool

from app.dtos.transaction import TransactionExtractionResponseDto, WalletType
from app.services.transaction_extractors import (
    GrabPayWalletTransactionExtractor,
    ImageDecodeError,
    TngEWalletTransactionExtractor,
    TransactionExtractor,
)

api_router = APIRouter(prefix="/transaction", tags=["transaction"])

TRANSACTION_EXTRACTOR_CLASSES: dict[WalletType, type[TransactionExtractor]] = {
    WalletType.TNG_EWALLET: TngEWalletTransactionExtractor,
    WalletType.GRAB_PAY_WALLET: GrabPayWalletTransactionExtractor,
}


@lru_cache
def get_transaction_extractor(wallet_type: WalletType) -> TransactionExtractor:
    # Loading the OCR models is slow, so each wallet's extractor is created once and shared by all requests.
    return TRANSACTION_EXTRACTOR_CLASSES[wallet_type]()


@api_router.post("/{wallet_type}/extract-image", response_model=TransactionExtractionResponseDto)
async def extract_transactions(
    wallet_type: WalletType,
    upload_file: UploadFile,
    transaction_extractor: Annotated[TransactionExtractor, Depends(get_transaction_extractor)],
) -> TransactionExtractionResponseDto:
    if not (upload_file.content_type or "").startswith("image/"):
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail="File must be an image.",
        )

    image_bytes = await upload_file.read()
    try:
        transactions = await run_in_threadpool(transaction_extractor.extract, image_bytes)
    except ImageDecodeError as image_decode_error:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(image_decode_error))

    return TransactionExtractionResponseDto(
        filename=upload_file.filename or "",
        wallet_type=wallet_type,
        transactions=transactions,
    )
