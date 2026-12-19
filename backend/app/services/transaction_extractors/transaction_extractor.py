"""Parent of the wallet-specific transaction extractors.

Each wallet app lays out its transaction activity screenshot differently, so every subclass owns its
whole way of reading the image: cropping, OCR, grouping the text and building the transactions.
The parent only decodes the uploaded bytes and defines the contract the API depends on.
"""

from abc import ABC, abstractmethod

import cv2
import numpy as np

from app.dtos.transaction import TransactionDto


class ImageDecodeError(ValueError):
    pass


class TransactionExtractor(ABC):
    def extract(self, image_bytes: bytes) -> list[TransactionDto]:
        decoded_image = self._decode_image(image_bytes)
        return self._extract_transactions(decoded_image)

    @abstractmethod
    def _extract_transactions(self, image: np.ndarray) -> list[TransactionDto]:
        """Read the transactions from a decoded BGR screenshot of the wallet's transaction activity."""

    @staticmethod
    def _decode_image(image_bytes: bytes) -> np.ndarray:
        buffer = np.frombuffer(image_bytes, dtype=np.uint8)
        image = cv2.imdecode(buffer, cv2.IMREAD_COLOR) if buffer.size else None
        if image is None:
            raise ImageDecodeError("Could not decode the image.")
        return image
