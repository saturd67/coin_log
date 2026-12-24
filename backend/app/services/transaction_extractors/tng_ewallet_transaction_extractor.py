"""Extract transactions from a TNG eWallet "Activity > Transaction" screenshot.

The flow:
    1. crop  - OpenCV finds the transaction activity area of the screenshot
    2. OCR   - RapidOCR reads the text boxes in the cropped area
    3. group - text boxes are grouped into rows, and rows into transactions
    4. build - each group of rows becomes a TransactionDto

Each transaction in the list looks like this (the description may wrap onto
more than one row):

    01 Nov, 00:36                          <- date and time
    Exit Toll: PLAZA BATU 9    -RM1.30     <- description and amount
    PayDirect Payment                      <- type
    ------------------------------------   <- separator line
"""

import re
import threading
from dataclasses import dataclass, field
from datetime import datetime
from decimal import Decimal

import cv2
import numpy as np
from rapidocr import RapidOCR

import os
import subprocess
import sys
import tempfile

from app.dtos.transaction import TransactionDto
from app.services.transaction_extractors.transaction_extractor import TransactionExtractor

MONTH_ABBREVIATIONS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
MONTH_NAMES = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY",
               "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]

DATE_TIME_PATTERN = re.compile(r"^(\d{1,2})\s*([A-Za-z]{3}),?\s*(\d{1,2})[:.](\d{2})$")         # 31 Oct, 23:28
MONTH_HEADING_PATTERN = re.compile(r"^([A-Za-z]+)\s*(\d{2})$")                                    # OCTOBER 26
AMOUNT_PATTERN = re.compile(r"^([+-])\s*RM\s*([\d,]+\.\d{2})$")                                   # -RM17.25

# OCR text scoring below this is ignored.
MIN_OCR_SCORE = 0.5


@dataclass
class TextBox:
    text: str
    score: float
    left: float
    top: float
    bottom: float

    @property
    def center_y(self) -> float:
        return (self.top + self.bottom) / 2

    @property
    def height(self) -> float:
        return self.bottom - self.top


@dataclass
class TextRow:
    text_boxes: list[TextBox]

    @property
    def text(self) -> str:
        return " ".join(text_box.text for text_box in self.text_boxes)


@dataclass
class TransactionTextGroup:
    """The rows of one transaction, plus the year it belongs to."""

    year: int
    text_rows: list[TextRow] = field(default_factory=list)


class TngEWalletTransactionExtractor(TransactionExtractor):
    def __init__(self) -> None:
        self._rapid_ocr = RapidOCR(params={"Global.log_level": "warning"})
        self._lock = threading.Lock()

    def _extract_transactions(self, image: np.ndarray) -> list[TransactionDto]:
        cropped_image = self._crop_transaction_activity(image)

        self._debug_show_lines(cropped_image, [])

        text_boxes = self._read_text_boxes(cropped_image)
        transaction_text_groups = self._group_texts(text_boxes)
        return self._build_transactions(transaction_text_groups)

    # --- 1. crop ------------------------------------------------------------

    def _crop_transaction_activity(self, image: np.ndarray) -> np.ndarray:
        """Crop from below the date range filter down to the last separator line.

        The top keeps the month headings (they give the year).
        Ending at the last separator drops a transaction cut off by the navigation bar.
        """
        gray_image = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
        tab_indicator_bottom = self._find_tab_indicator_bottom(image)
        transaction_list_top = self._find_date_range_bottom(gray_image, tab_indicator_bottom)
        navigation_bar_top = self._find_navigation_bar_top(gray_image)

        # self._debug_show_lines(image, [
        #     ("tab_indicator_bottom", tab_indicator_bottom, (255, 0, 0)),
        #     ("transaction_list_top", transaction_list_top, (0, 160, 0)),
        #     ("navigation_bar_top", navigation_bar_top, (0, 128, 255)),
        #     *[("separator", separator_top, (0, 0, 255)) for separator_top in transaction_list_item_tops],
        # ])
        
        return image[transaction_list_top:navigation_bar_top, :]

    @staticmethod
    def _find_tab_indicator_bottom(image: np.ndarray) -> int:
        """Bottom edge of the blue bar under the selected "Transaction" tab, or 0 if not found."""
        height, width = image.shape[:2]
        hsv_image = cv2.cvtColor(image, cv2.COLOR_BGR2HSV)
        blue_mask = cv2.inRange(hsv_image, (100, 150, 150), (130, 255, 255))
        blue_mask[int(height * 0.3):] = 0
        contours, _ = cv2.findContours(blue_mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        bar_bottoms = [
            y + h
            for x, y, w, h in (cv2.boundingRect(contour) for contour in contours)
            if w >= h * 5 and w >= width * 0.05
        ]
        return max(bar_bottoms, default=0)

    @staticmethod
    def _find_date_range_bottom(gray_image: np.ndarray, top: int) -> int:
        """Bottom of the date range filter row ("03 Oct 26 - 01 Nov 26"): the first band of text below top.

        Returns top unchanged if no text band is found.
        """
        width = gray_image.shape[1]
        row_darkest = gray_image[top:, int(width * 0.04):int(width * 0.96)].min(axis=1)
        has_text = row_darkest < 200
        text_offsets = np.flatnonzero(has_text)
        if text_offsets.size == 0:
            return top
        blank_offsets_after_text = np.flatnonzero(~has_text[text_offsets[0]:])
        if blank_offsets_after_text.size == 0:
            return top
        return top + int(text_offsets[0] + blank_offsets_after_text[0])

    @staticmethod
    def _find_navigation_bar_top(gray_image: np.ndarray) -> int:
        """Top of the bottom navigation bar: its shadow is the lowest non-white row in the left margin."""
        height = gray_image.shape[0]
        margin = gray_image[:, :30].mean(axis=1)
        for y in range(height - 1, height // 2, -1):
            if margin[y] < 250:
                return y
        return height

    @staticmethod
    def _find_separator_tops(gray_image: np.ndarray, top: int, bottom: int) -> list[int]:
        """Top y of each thin light-gray line that closes a transaction."""
        width = gray_image.shape[1]
        center_band = gray_image[top:bottom, int(width * 0.1):int(width * 0.9)]
        is_separator_row = (
            (center_band.min(axis=1) > 190) & (center_band.max(axis=1) < 245) & (center_band.std(axis=1) < 6)
        )
        transaction_list_item_tops = []
        for offset, is_separator in enumerate(is_separator_row):
            if is_separator and (offset == 0 or not is_separator_row[offset - 1]):
                transaction_list_item_tops.append(top + offset)
        return transaction_list_item_tops

    # --- 2. OCR -------------------------------------------------------------

    def _read_text_boxes(self, image: np.ndarray) -> list[TextBox]:
        if image.size == 0:
            return []
        with self._lock:
            rapid_ocr_output = self._rapid_ocr(image)
        if rapid_ocr_output.boxes is None:
            return []

        text_boxes = []
        for box, text, score in zip(rapid_ocr_output.boxes, rapid_ocr_output.txts, rapid_ocr_output.scores):
            if score < MIN_OCR_SCORE:
                continue
            xs = [point[0] for point in box]
            ys = [point[1] for point in box]
            text_boxes.append(TextBox(str(text).strip(), float(score), min(xs), min(ys), max(ys)))
        return text_boxes

    # --- 3. group -----------------------------------------------------------

    def _group_texts(self, text_boxes: list[TextBox]) -> list[TransactionTextGroup]:
        text_rows = self._group_into_rows(text_boxes)
        return self._group_into_transactions(text_rows)

    @staticmethod
    def _group_into_rows(text_boxes: list[TextBox]) -> list[TextRow]:
        """Boxes whose vertical centres are close are on the same row, ordered left to right."""
        text_rows: list[TextRow] = []
        for text_box in sorted(text_boxes, key=lambda text_box: text_box.center_y):
            previous_text_box = text_rows[-1].text_boxes[-1] if text_rows else None
            if previous_text_box and abs(previous_text_box.center_y - text_box.center_y) < text_box.height * 0.5:
                text_rows[-1].text_boxes.append(text_box)
            else:
                text_rows.append(TextRow([text_box]))
        for text_row in text_rows:
            text_row.text_boxes.sort(key=lambda text_box: text_box.left)
        return text_rows

    @staticmethod
    def _group_into_transactions(text_rows: list[TextRow]) -> list[TransactionTextGroup]:
        """A date/time row starts a transaction; the following rows belong to it until the next one.

        Month headings set the year of the transactions below them.
        """
        transaction_text_groups: list[TransactionTextGroup] = []
        current_transaction_text_group: TransactionTextGroup | None = None
        heading_year = datetime.now().year   # until a month heading such as "OCTOBER 26" is found

        for text_row in text_rows:
            text = text_row.text
            if (month_heading_match := MONTH_HEADING_PATTERN.match(text)) and \
                    month_heading_match[1].upper() in MONTH_NAMES:
                heading_year = 2000 + int(month_heading_match[2])
                current_transaction_text_group = None
            elif (date_time_match := DATE_TIME_PATTERN.match(text)) and \
                    _month_from_abbreviation(date_time_match[2]):
                current_transaction_text_group = TransactionTextGroup(year=heading_year)
                current_transaction_text_group.text_rows.append(text_row)
                transaction_text_groups.append(current_transaction_text_group)
            elif current_transaction_text_group is not None:
                current_transaction_text_group.text_rows.append(text_row)

        return transaction_text_groups

    # --- 4. build -----------------------------------------------------------

    @staticmethod
    def _build_transactions(transaction_text_groups: list[TransactionTextGroup]) -> list[TransactionDto]:
        """Rows: date/time, description + amount, [more description...], type."""
        transactions = []
        for transaction_text_group in transaction_text_groups:
            text_rows = transaction_text_group.text_rows
            if len(text_rows) < 3:
                continue
            date_time_match = DATE_TIME_PATTERN.match(text_rows[0].text)
            amount_match = AMOUNT_PATTERN.match(text_rows[1].text_boxes[-1].text)
            if not date_time_match or not amount_match:
                continue

            try:
                transacted_at = datetime(
                    transaction_text_group.year,
                    _month_from_abbreviation(date_time_match[2]),
                    int(date_time_match[1]),
                    int(date_time_match[3]),
                    int(date_time_match[4]),
                )
            except ValueError:
                continue

            description_parts = [" ".join(text_box.text for text_box in text_rows[1].text_boxes[:-1])]
            description_parts += [text_row.text for text_row in text_rows[2:-1]]
            amount = Decimal(amount_match[2].replace(",", ""))

            transactions.append(TransactionDto(
                transacted_at=transacted_at,
                description=" ".join(part for part in description_parts if part),
                type=text_rows[-1].text,
                amount=amount if amount_match[1] == "+" else -amount,
                confidence=round(min(text_box.score for text_row in text_rows for text_box in text_row.text_boxes), 3),
            ))
        return transactions



    @staticmethod
    def _debug_show_lines(image: np.ndarray, lines: list[tuple[str, int, tuple[int, int, int]]]) -> None:
        """Draw each (label, y, BGR color) line on a copy of image and open it in the default image viewer."""


        debug_image = image.copy()   # a copy, so the lines do not end up in the OCR input
        height, width = debug_image.shape[:2]
        for label, y, color in lines:
            line_y = min(y, height - 1)
            cv2.line(debug_image, (0, line_y), (width - 1, line_y), color, 2)
            cv2.putText(debug_image, f"{label} y={y}", (10, max(line_y - 8, 25)),
                        cv2.FONT_HERSHEY_SIMPLEX, 0.8, color, 2)

        file_descriptor, debug_image_path = tempfile.mkstemp(prefix="tng_debug_", suffix=".png")
        os.close(file_descriptor)
        cv2.imwrite(debug_image_path, debug_image)
        if sys.platform == "win32":
            os.startfile(debug_image_path)
        else:   # WSL
            windows_path = subprocess.check_output(["wslpath", "-w", debug_image_path], text=True).strip()
            subprocess.run(["explorer.exe", windows_path])



def _month_from_abbreviation(abbreviation: str) -> int | None:
    abbreviation = abbreviation.title()
    return MONTH_ABBREVIATIONS.index(abbreviation) + 1 if abbreviation in MONTH_ABBREVIATIONS else None
