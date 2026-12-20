from datetime import datetime
from decimal import Decimal
from enum import StrEnum

from pydantic import BaseModel, Field


class WalletType(StrEnum):
    """The wallet app a transaction activity screenshot comes from."""

    TNG_EWALLET = "tng-ewallet"
    GRAB_PAY_WALLET = "grab-pay-wallet"


class TransactionDto(BaseModel):
    transacted_at: datetime
    description: str
    type: str = Field(description="TNG eWallet: e.g. DuitNow QR, Payment, Transfer to Wallet. "
                                  "GrabPay Wallet: Food, Transport, Top-up or Other")
    amount: Decimal = Field(description="Negative for money out, positive for money in")
    confidence: float = Field(description="Lowest OCR score (0-1) among the transaction's text")


class TransactionExtractionResponseDto(BaseModel):
    filename: str
    wallet_type: WalletType
    transactions: list[TransactionDto]
