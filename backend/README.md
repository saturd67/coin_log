# Coin Log Transaction Activities Reader

FastAPI service that reads transactions from screenshots of wallet apps' transaction activity.

## Features

- **Extract transactions from a screenshot**: `POST /api/transaction/{wallet_type}/extract-image` returns each
  transaction's date and time, description, type, amount (negative for money out) and OCR confidence.
- **Supported wallets** (`wallet_type`), each read by its own extractor class:

  | `wallet_type` | Screenshot | Extractor |
  |---|---|---|
  | `tng-ewallet` | TNG eWallet, Activity > Transaction | `TngEWalletTransactionExtractor` |
  | `grab-pay-wallet` | Grab, Activity (type: Food, Transport, Top-up or Other) | `GrabPayWalletTransactionExtractor` |

- **Connection test**: `GET /api/connection/test` returns the server's name, version and supported wallets. It needs the API key
  like every other route, so the phone app uses it to test both that the server is reachable and that its key works
  (`200` = OK, `401` = wrong key).
- **API key**: every request needs an `X-API-Key` header with one of the keys in `.env`.
- **mDNS discovery**: the server announces itself on the Wi-Fi as `_coinlog._tcp`, so phones find it without its IP.

## Run

From this `backend/` directory:

```powershell
py -3.13 -m venv .venv   # 3.15 lacks wheels for some deps (e.g. pyyaml)
.venv\Scripts\Activate.ps1
$env:SKIP_CYTHON = "1"   # zeroconf as pure Python: Windows Smart App Control blocks its prebuilt .pyd files
pip install -r ../requirements.txt   # shared with fake_client, at the repository root
copy .env.example .env   # then set API_KEYS, one key per phone
python -m fastapi dev app/main.py   # "python -m": Smart App Control blocks the fastapi.exe launcher
```

API docs: http://127.0.0.1:8000/docs (click **Authorize** and paste an API key).

For phones on the same Wi-Fi, listen on all network interfaces, and allow the port and mDNS through Windows Firewall
(once, in an Administrator PowerShell):

```powershell

python -m fastapi dev app/main.py --host 0.0.0.0 --port 8000

or

python -m uvicorn app.main:app --host 0.0.0.0 --port 8000

or

python -m uvicorn app.main:app \
--host 0.0.0.0 \
--port 8000 \
--ssl-keyfile /etc/ssl/myapp/server.key \
--ssl-certfile /etc/ssl/myapp/server.crt

New-NetFirewallRule -DisplayName "Coin Log Reader 8000" -Direction Inbound -Protocol TCP -LocalPort 8000 -RemoteAddress LocalSubnet -Action Allow -Profile Any
New-NetFirewallRule -DisplayName "Coin Log Reader mDNS" -Direction Inbound -Protocol UDP -LocalPort 5353 -RemoteAddress LocalSubnet -Action Allow -Profile Any
```

## Project structure

```
app/
  main.py                          # app factory + ASGI entrypoint; starts the mDNS announcement
  core/config.py                   # settings (env / .env)
  core/security.py                 # X-API-Key check
  api/router.py                    # aggregates route modules
  api/endpoints/connection.py      # connection test endpoint, for the app's "Test connection"
  api/endpoints/transactions.py    # extract-image endpoint; picks the extractor for the wallet_type
  dtos/connection.py               # connection test response DTO
  dtos/transaction.py              # Pydantic request/response models (DTOs), WalletType
  services/
    mdns_advertiser.py             # mDNS announcement
    transaction_extractors/
      transaction_extractor.py                   # TransactionExtractor: parent, decodes the uploaded image
      tng_ewallet_transaction_extractor.py       # TngEWalletTransactionExtractor
      grab_pay_wallet_transaction_extractor.py   # GrabPayWalletTransactionExtractor
```
