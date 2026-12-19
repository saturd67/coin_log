# Fake client

Stands in for the phone app, to try the backend with sample screenshots.

## Features

- Sends `IMAGE_PATH` (one image, or every image in a directory) to the backend's
  `/transaction/{wallet_type}/extract-image` and prints the JSON response.
- With `API_URL = None`, finds the server on the Wi-Fi with mDNS, like the phone app does
  (this usually does not work from WSL to the Windows host).

## Run

Install the dependencies in `fake_client/requirements.txt` (versions match the backend's, so the backend's
virtual environment works too):

```powershell
$env:SKIP_CYTHON = "1"   # zeroconf as pure Python; see backend/README.md
pip install -r fake_client/requirements.txt
```

Set `API_KEY` (one of `API_KEYS` in `backend/.env`) in `fake_client/.env`:

```powershell
copy fake_client\.env.example fake_client\.env
```

Set `API_URL`, `WALLET_TYPE` and `IMAGE_PATH` at the top of `main.py`, start the backend, then from the repository
root run:

```powershell
python fake_client/main.py
```

## Project structure

```
main.py          # the client
.env.example     # template for .env (API_KEY); .env is ignored by git
sources/tng/     # TNG eWallet screenshots   (WALLET_TYPE = "tng-ewallet")
sources/grab/    # Grab screenshots          (WALLET_TYPE = "grab-pay-wallet")
```
