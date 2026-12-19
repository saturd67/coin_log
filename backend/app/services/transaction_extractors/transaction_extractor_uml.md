# Transaction extractors: UML class diagram

`TransactionExtractor` is the parent. Its `extract()` decodes the uploaded image, then calls `_extract_transactions()`,
which each child implements with its own crop → OCR → group → build steps. The children share nothing else: each has
its own `RapidOCR` instance and its own text classes. The API picks the child for the request's `wallet_type` in
[transactions.py](../../api/endpoints/transactions.py).

Notation: `+` public, `#` internal (leading `_`), *italic* = abstract, underlined = static.
Parameters are shown by name only; the names follow their types (`text_boxes` is a `list[TextBox]`, images are
`ndarray`).

```mermaid
classDiagram
    direction LR

    class TransactionExtractor {
        <<abstract>>
        +extract(image_bytes) list[TransactionDto]
        #_extract_transactions(image)* list[TransactionDto]
        #_decode_image(image_bytes)$ ndarray
    }

    class TngEWalletTransactionExtractor {
        #_rapid_ocr: RapidOCR
        #_lock: Lock
        #_extract_transactions(image) list[TransactionDto]
        #_crop_transaction_activity(image) ndarray
        #_find_tab_indicator_bottom(image)$ int
        #_find_date_range_bottom(gray_image, top)$ int
        #_find_navigation_bar_top(gray_image)$ int
        #_find_separator_tops(gray_image, top, bottom)$ list[int]
        #_read_text_boxes(image) list[TextBox]
        #_group_texts(text_boxes) list[TransactionTextGroup]
        #_group_into_rows(text_boxes)$ list[TextRow]
        #_group_into_transactions(text_rows)$ list[TransactionTextGroup]
        #_build_transactions(transaction_text_groups)$ list[TransactionDto]
    }

    class GrabPayWalletTransactionExtractor {
        #_rapid_ocr: RapidOCR
        #_lock: Lock
        #_extract_transactions(image) list[TransactionDto]
        #_crop_transaction_activity(image) ndarray
        #_find_header_bottom(gray_image)$ int
        #_find_navigation_bar_top(gray_image)$ int
        #_read_text_boxes(image) list[TextBox]
        #_find_ink_hue(box_image, box_hsv_image)$ int | None
        #_group_into_transactions(text_boxes, image_width)$ list[TransactionTextGroup]
        #_build_transactions(transaction_text_groups, image) list[TransactionDto]
        #_find_type(image, first_description_text_box)$ str
    }

    class ImageDecodeError {
        <<exception>>
    }

    class TransactionDto {
        <<DTO>>
        +transacted_at: datetime
        +description: str
        +type: str
        +amount: Decimal
        +confidence: float
    }

    class RapidOCR {
        <<library>>
    }

    TransactionExtractor <|-- TngEWalletTransactionExtractor
    TransactionExtractor <|-- GrabPayWalletTransactionExtractor
    TransactionExtractor ..> ImageDecodeError : raises
    TransactionExtractor ..> TransactionDto : returns
    TngEWalletTransactionExtractor *-- RapidOCR : own instance
    GrabPayWalletTransactionExtractor *-- RapidOCR : own instance
```

## Text classes of each child

Both child modules define a `TextBox` and a `TransactionTextGroup`. They share the names but are separate classes,
shaped for each app's screen layout.

### TngEWalletTransactionExtractor

```mermaid
classDiagram
    class TngEWalletTransactionExtractor

    class TransactionTextGroup {
        <<dataclass>>
        +year: int
        +text_rows: list[TextRow]
    }

    class TextRow {
        <<dataclass>>
        +text_boxes: list[TextBox]
        +text: str «property»
    }

    class TextBox {
        <<dataclass>>
        +text: str
        +score: float
        +left: float
        +top: float
        +bottom: float
        +center_y: float «property»
        +height: float «property»
    }

    TngEWalletTransactionExtractor ..> TransactionTextGroup : uses
    TransactionTextGroup o-- TextRow
    TextRow o-- TextBox
```

### GrabPayWalletTransactionExtractor

```mermaid
classDiagram
    class GrabPayWalletTransactionExtractor

    class TransactionTextGroup {
        <<dataclass>>
        +date_time_text_box: TextBox
        +amount_text_box: TextBox | None
        +description_text_boxes: list[TextBox]
    }

    class TextBox {
        <<dataclass>>
        +text: str
        +score: float
        +left: float
        +top: float
        +bottom: float
        +ink_hue: int | None
        +center_y: float «property»
        +height: float «property»
    }

    GrabPayWalletTransactionExtractor ..> TransactionTextGroup : uses
    TransactionTextGroup o-- TextBox
```
