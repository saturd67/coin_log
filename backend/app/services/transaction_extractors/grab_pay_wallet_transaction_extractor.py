"""Extract transactions from a Grab "Activity" screenshot (GrabPay Wallet).

The flow:
    1. crop  - OpenCV keeps the area between the "Activity" header and the bottom navigation bar
    2. OCR   - RapidOCR reads the text boxes in the cropped area; each box also records the colour of its text
    3. group - each date/time box closes a transaction; the description lines and amount above it belong to it
    4. build - each group becomes a TransactionDto

Each transaction in the list looks like this (the description may wrap onto several rows):

    [icon]  Burger King - Caltex            RM21.90     <- description and amount
            Cheras                    +11 GrabCoins
            20 Nov 2026, 07:09 PM                       <- date and time (includes the year)
            Reorder ->                                  <- optional blue link

Some details are only shown as colour, so they are read from the image:
    - The amount has no sign: money in (e.g. a top-up) is green, money out is black.
    - The type is only shown by the icon: food (has orange), transport (green car), top-up (teal wallet).
    - The blue "Reorder"/"Rebook" links and the red "Cancelled" label are not part of the description.
"""

import re
import statistics
import threading
from dataclasses import dataclass, field
from datetime import datetime
from decimal import Decimal

import cv2
import numpy as np
from rapidocr import RapidOCR

from app.dtos.transaction import TransactionDto
from app.services.transaction_extractors.transaction_extractor import TransactionExtractor

MONTH_ABBREVIATIONS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

DATE_TIME_PATTERN = re.compile(
    r"^(\d{1,2})\s*([A-Za-z]{3})\s*(\d{4}),?\s*(\d{1,2})[:.](\d{2})\s*([AaPp][Mm])$"         # 24 Nov 2026, 03:36 PM
)
AMOUNT_PATTERN = re.compile(r"^([+-])?\s*RM\s*([\d,]+\.\d{2})$")                               # RM21.90

# OCR text scoring below this is ignored.
MIN_OCR_SCORE = 0.5
# Description rows start at the same x as the date/time row, within this fraction of the image width.
DESCRIPTION_COLUMN_TOLERANCE = 0.03

# OpenCV hue is 0-179. Pixels below these saturation/value levels count as black, gray or white.
MIN_COLOUR_SATURATION = 80
MIN_COLOUR_VALUE = 60
# Measured on the sample screenshots: egg yolk ~13, transport icon and money-in amount ~73, top-up icon ~81.
# Green and teal are close, so they split at the midpoint.
ORANGE_HUES = range(5, 30)
GREEN_HUES = range(40, 78)
TEAL_HUES = range(78, 100)

FOOD_TYPE = "Food"
TRANSPORT_TYPE = "Transport"
TOP_UP_TYPE = "Top-up"
OTHER_TYPE = "Other"


@dataclass
class TextBox:
    text: str
    score: float
    left: float
    top: float
    bottom: float
    ink_hue: int | None   # hue of the text colour, or None for black/gray text

    @property
    def center_y(self) -> float:
        return (self.top + self.bottom) / 2

    @property
    def height(self) -> float:
        return self.bottom - self.top


@dataclass
class TransactionTextGroup:
    """The text boxes of one transaction."""

    date_time_text_box: TextBox
    amount_text_box: TextBox | None
    description_text_boxes: list[TextBox] = field(default_factory=list)


class GrabPayWalletTransactionExtractor(TransactionExtractor):
    def __init__(self) -> None:
        self._rapid_ocr = RapidOCR(params={"Global.log_level": "warning"})
        self._lock = threading.Lock()

    def _extract_transactions(self, image: np.ndarray) -> list[TransactionDto]:
        cropped_image = self._crop_transaction_activity(image)
        text_boxes = self._read_text_boxes(cropped_image)
        transaction_text_groups = self._group_into_transactions(text_boxes, cropped_image.shape[1])
        return self._build_transactions(transaction_text_groups, cropped_image)

    # --- 1. crop ------------------------------------------------------------

    def _crop_transaction_activity(self, image: np.ndarray) -> np.ndarray:
        """Crop from below the "Activity" header down to the top of the bottom navigation bar.

        A transaction cut off at the top or bottom is dropped later, when its amount or date is missing.
        """
        gray_image = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
        header_bottom = self._find_header_bottom(gray_image)
        navigation_bar_top = self._find_navigation_bar_top(gray_image)
        return image[header_bottom:navigation_bar_top, :]

    @staticmethod
    def _find_header_bottom(gray_image: np.ndarray) -> int:
        """Bottom of the "Activity" title: the second band of dark rows, after the status bar.

        Returns 0 if there are not two bands.
        """
        height, width = gray_image.shape
        top_area = gray_image[:height // 4, int(width * 0.04):int(width * 0.96)]
        has_text = top_area.min(axis=1) < 150
        band_count = 0
        for y in range(1, len(has_text)):
            if has_text[y - 1] and not has_text[y]:
                band_count += 1
                if band_count == 2:
                    return y
        return 0

    @staticmethod
    def _find_navigation_bar_top(gray_image: np.ndarray) -> int:
        """Top of the bottom navigation bar: a full-width, evenly light gray line in the lower half."""
        height = gray_image.shape[0]
        for y in range(height // 2, height):
            row = gray_image[y]
            if row.min() > 200 and row.max() < 248 and row.std() < 3:
                return y
        return height

    # --- 2. OCR -------------------------------------------------------------

    def _read_text_boxes(self, image: np.ndarray) -> list[TextBox]:
        if image.size == 0:
            return []
        with self._lock:
            rapid_ocr_output = self._rapid_ocr(image)
        if rapid_ocr_output.boxes is None:
            return []

        hsv_image = cv2.cvtColor(image, cv2.COLOR_BGR2HSV)
        text_boxes = []
        for box, text, score in zip(rapid_ocr_output.boxes, rapid_ocr_output.txts, rapid_ocr_output.scores):
            if score < MIN_OCR_SCORE:
                continue
            xs = [point[0] for point in box]
            ys = [point[1] for point in box]
            left, top, right, bottom = (int(min(xs)), int(min(ys)), int(max(xs)), int(max(ys)))
            ink_hue = self._find_ink_hue(image[top:bottom, left:right], hsv_image[top:bottom, left:right])
            text_boxes.append(TextBox(str(text).strip(), float(score), left, top, bottom, ink_hue))
        return text_boxes

    @staticmethod
    def _find_ink_hue(box_image: np.ndarray, box_hsv_image: np.ndarray) -> int | None:
        """Hue of the text strokes in a box, or None if the text is black or gray."""
        if box_image.size == 0:
            return None
        is_ink = cv2.cvtColor(box_image, cv2.COLOR_BGR2GRAY) < 200
        ink_hsv_pixels = box_hsv_image[is_ink]
        if len(ink_hsv_pixels) == 0:
            return None
        is_coloured = (ink_hsv_pixels[:, 1] >= MIN_COLOUR_SATURATION) & (ink_hsv_pixels[:, 2] >= MIN_COLOUR_VALUE)
        if is_coloured.mean() < 0.5:
            return None
        return int(np.median(ink_hsv_pixels[is_coloured, 0]))

    # --- 3. group -----------------------------------------------------------

    @staticmethod
    def _group_into_transactions(text_boxes: list[TextBox], image_width: int) -> list[TransactionTextGroup]:
        """A date/time box closes a transaction; the boxes between it and the previous date/time belong to it.

        Of those boxes, the description is the black text in the date/time column (which leaves out the icon
        area, the blue links, the red "Cancelled" label and other cards), and the amount is the first "RM..." box.
        """
        date_time_text_boxes = sorted(
            (text_box for text_box in text_boxes if DATE_TIME_PATTERN.match(text_box.text)),
            key=lambda text_box: text_box.top,
        )
        if not date_time_text_boxes:
            return []
        description_column_left = statistics.median(text_box.left for text_box in date_time_text_boxes)
        description_column_tolerance = image_width * DESCRIPTION_COLUMN_TOLERANCE

        transaction_text_groups = []
        previous_date_time_bottom = float("-inf")
        for date_time_text_box in date_time_text_boxes:
            above_text_boxes = sorted(
                (text_box for text_box in text_boxes
                 if previous_date_time_bottom <= text_box.center_y < date_time_text_box.top),
                key=lambda text_box: text_box.top,
            )
            amount_text_boxes = [
                text_box for text_box in above_text_boxes
                if AMOUNT_PATTERN.match(text_box.text) and text_box.left > description_column_left
            ]
            description_text_boxes = [
                text_box for text_box in above_text_boxes
                if abs(text_box.left - description_column_left) <= description_column_tolerance
                and text_box.ink_hue is None
                and text_box not in amount_text_boxes
            ]
            transaction_text_groups.append(TransactionTextGroup(
                date_time_text_box=date_time_text_box,
                amount_text_box=amount_text_boxes[0] if amount_text_boxes else None,
                description_text_boxes=description_text_boxes,
            ))
            previous_date_time_bottom = date_time_text_box.bottom
        return transaction_text_groups

    # --- 4. build -----------------------------------------------------------

    def _build_transactions(
        self, transaction_text_groups: list[TransactionTextGroup], image: np.ndarray,
    ) -> list[TransactionDto]:
        """Groups without an amount (cancelled, or cut off at the top of the screenshot) are skipped."""
        transactions = []
        for transaction_text_group in transaction_text_groups:
            amount_text_box = transaction_text_group.amount_text_box
            description_text_boxes = transaction_text_group.description_text_boxes
            if amount_text_box is None or not description_text_boxes:
                continue
            transacted_at = _parse_date_time(transaction_text_group.date_time_text_box.text)
            amount_match = AMOUNT_PATTERN.match(amount_text_box.text)
            if transacted_at is None or not amount_match:
                continue

            amount = Decimal(amount_match[2].replace(",", ""))
            is_money_in = amount_match[1] == "+" or (
                amount_match[1] is None and amount_text_box.ink_hue in GREEN_HUES
            )
            used_text_boxes = [transaction_text_group.date_time_text_box, amount_text_box, *description_text_boxes]

            transactions.append(TransactionDto(
                transacted_at=transacted_at,
                description=_join_description(description_text_boxes),
                type=self._find_type(image, description_text_boxes[0]),
                amount=amount if is_money_in else -amount,
                confidence=round(min(text_box.score for text_box in used_text_boxes), 3),
            ))
        return transactions

    @staticmethod
    def _find_type(image: np.ndarray, first_description_text_box: TextBox) -> str:
        """Type from the colours of the icon left of the description's first row."""
        icon_top = max(int(first_description_text_box.top - first_description_text_box.height * 0.5), 0)
        icon_bottom = int(first_description_text_box.top + first_description_text_box.height * 2.5)
        icon_right = max(int(first_description_text_box.left) - 10, 0)
        icon_image = image[icon_top:icon_bottom, :icon_right]
        if icon_image.size == 0:
            return OTHER_TYPE

        icon_hsv_pixels = cv2.cvtColor(icon_image, cv2.COLOR_BGR2HSV).reshape(-1, 3)
        is_coloured = (icon_hsv_pixels[:, 1] >= MIN_COLOUR_SATURATION) & (icon_hsv_pixels[:, 2] >= MIN_COLOUR_VALUE)
        coloured_hues = icon_hsv_pixels[is_coloured, 0]
        if coloured_hues.size < icon_image.shape[0] * icon_image.shape[1] * 0.02:
            return OTHER_TYPE

        orange_ratio = np.isin(coloured_hues, ORANGE_HUES).mean()
        green_ratio = np.isin(coloured_hues, GREEN_HUES).mean()
        teal_ratio = np.isin(coloured_hues, TEAL_HUES).mean()
        if orange_ratio > 0.1:
            return FOOD_TYPE
        if green_ratio > 0.5:
            return TRANSPORT_TYPE
        if teal_ratio > 0.5:
            return TOP_UP_TYPE
        return OTHER_TYPE


def _parse_date_time(text: str) -> datetime | None:
    """"24 Nov 2026, 03:36 PM" -> datetime(2026, 11, 24, 15, 36)."""
    date_time_match = DATE_TIME_PATTERN.match(text)
    if not date_time_match:
        return None
    abbreviation = date_time_match[2].title()
    if abbreviation not in MONTH_ABBREVIATIONS:
        return None
    hour = int(date_time_match[4]) % 12 + (12 if date_time_match[6].upper() == "PM" else 0)
    try:
        return datetime(
            int(date_time_match[3]),
            MONTH_ABBREVIATIONS.index(abbreviation) + 1,
            int(date_time_match[1]),
            hour,
            int(date_time_match[5]),
        )
    except ValueError:
        return None


def _join_description(description_text_boxes: list[TextBox]) -> str:
    """Join the wrapped rows; a row ending with "/" (e.g. "PPUM/" + "UMMC)") continues without a space."""
    description = ""
    for text_box in sorted(description_text_boxes, key=lambda text_box: (text_box.center_y, text_box.left)):
        separator = "" if not description or description.endswith("/") else " "
        description += separator + text_box.text
    return description
