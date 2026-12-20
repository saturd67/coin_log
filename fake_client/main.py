"""Fake phone client: sends transaction screenshots to the server and prints what it extracted.

Edit the constants below, then run:

    python fake_client/main.py
"""

import json
import mimetypes
import os
import socket
import sys
import threading
from pathlib import Path

import httpx
from dotenv import load_dotenv
from zeroconf import ServiceBrowser, ServiceListener, Zeroconf

load_dotenv(Path(__file__).parent / ".env")

# One of API_KEYS in the server's .env, read from fake_client/.env (kept out of git).
API_KEY = os.environ.get("API_KEY")
if not API_KEY:
    sys.exit("API_KEY is not set: copy fake_client/.env.example to fake_client/.env and set it.")
# Base API URL of the server. None = find it on the Wi-Fi with mDNS, like the phone app does
# (mDNS usually does not reach from WSL to the Windows host).
API_URL: str | None = "http://127.0.0.1:8000/api"
WALLET_TYPE = "grab-pay-wallet" # "tng-ewallet" or "grab-pay-wallet"
IMAGE_PATH = Path(__file__).parent / "sources" / "grab" # "sources/tng" or "sources/grab"

MDNS_TIMEOUT_SECONDS = 5.0
REQUEST_TIMEOUT_SECONDS = 120.0  # OCR is slow on the first request while its models load

SERVICE_TYPE = "_coinlog._tcp.local."
IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".webp"}


class FirstServiceListener(ServiceListener):
    """Remembers the first service found and signals that browsing can stop."""

    def __init__(self) -> None:
        self.service_name: str | None = None
        self.found_event = threading.Event()

    def add_service(self, zeroconf: Zeroconf, service_type: str, name: str) -> None:
        if self.service_name is None:
            self.service_name = name
            self.found_event.set()

    def update_service(self, zeroconf: Zeroconf, service_type: str, name: str) -> None:
        pass

    def remove_service(self, zeroconf: Zeroconf, service_type: str, name: str) -> None:
        pass


def discover_api_url(timeout_seconds: float) -> str:
    """Base API URL (e.g. http://192.168.1.10:8000/api) of the first server found with mDNS."""
    zeroconf = Zeroconf()
    try:
        first_service_listener = FirstServiceListener()
        ServiceBrowser(zeroconf, SERVICE_TYPE, first_service_listener)
        if not first_service_listener.found_event.wait(timeout_seconds):
            raise SystemExit(
                f"No {SERVICE_TYPE} server found with mDNS within {timeout_seconds:g}s. "
                "Is the server running on this network? Set API_URL to skip discovery."
            )

        service_info = zeroconf.get_service_info(SERVICE_TYPE, first_service_listener.service_name)
        if service_info is None or not service_info.addresses:
            raise SystemExit(f"Found {first_service_listener.service_name} but could not resolve its address.")

        ip_address = socket.inet_ntoa(service_info.addresses[0])
        api_path = service_info.properties.get(b"path", b"/api").decode()
        print(f"Found {service_info.name} at {ip_address}:{service_info.port}", file=sys.stderr)
        return f"http://{ip_address}:{service_info.port}{api_path}"
    finally:
        zeroconf.close()


def find_image_paths(image_path: Path) -> list[Path]:
    if image_path.is_file():
        return [image_path]
    if not image_path.is_dir():
        raise SystemExit(f"IMAGE_PATH {image_path} does not exist.")

    image_paths = sorted(path for path in image_path.rglob("*") if path.suffix.lower() in IMAGE_SUFFIXES)
    if not image_paths:
        raise SystemExit(f"No images found in {image_path}.")
    return image_paths


def send_image(http_client: httpx.Client, api_url: str, wallet_type: str, image_path: Path) -> None:
    content_type = mimetypes.guess_type(image_path.name)[0] or "application/octet-stream"
    with image_path.open("rb") as image_file:
        response = http_client.post(
            f"{api_url}/transaction/{wallet_type}/extract-image",
            files={"upload_file": (image_path.name, image_file, content_type)},
        )

    print(f"== {image_path.name}: HTTP {response.status_code}")
    try:
        print(json.dumps(response.json(), indent=2, ensure_ascii=False))
    except ValueError:
        print(response.text)


def main() -> None:
    image_paths = find_image_paths(IMAGE_PATH)
    api_url = (API_URL or discover_api_url(MDNS_TIMEOUT_SECONDS)).rstrip("/")

    with httpx.Client(headers={"X-API-Key": API_KEY}, timeout=REQUEST_TIMEOUT_SECONDS) as http_client:
        for image_path in image_paths:
            try:
                send_image(http_client, api_url, WALLET_TYPE, image_path)
            except httpx.TransportError as transport_error:
                raise SystemExit(f"Could not reach {api_url}: {transport_error!r}")


if __name__ == "__main__":
    main()
