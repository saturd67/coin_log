"""Announce the server on the local network with mDNS (Bonjour / Zeroconf).

A phone app on the same Wi-Fi browses for SERVICE_TYPE and gets back the
server's IP address, port and API prefix, so nobody has to type an IP.
The server is also reachable by name, e.g. http://coin-log-reader.local:8000.
"""

import logging
import socket

from zeroconf import IPVersion
from zeroconf.asyncio import AsyncServiceInfo, AsyncZeroconf

from app.core.config import Settings

SERVICE_TYPE = "_coinlog._tcp.local."

logger = logging.getLogger("uvicorn.error")


class MdnsAdvertiser:
    def __init__(self, settings: Settings) -> None:
        self._settings = settings
        self._async_zeroconf: AsyncZeroconf | None = None
        self._async_service_info: AsyncServiceInfo | None = None

    async def start(self) -> None:
        ip_address = self._settings.mdns_ip_address or find_lan_ip_address()
        if ip_address is None:
            logger.warning("mDNS: no network connection found, the server is not announced.")
            return

        self._async_service_info = AsyncServiceInfo(
            SERVICE_TYPE,
            f"{self._settings.mdns_instance_name}.{SERVICE_TYPE}",
            addresses=[socket.inet_aton(ip_address)],
            port=self._settings.mdns_port,
            server=f"{self._settings.mdns_hostname}.local.",
            properties={
                "path": self._settings.api_prefix,
                "version": self._settings.app_version,
                "auth": "X-API-Key",
            },
        )
        # Only announce on the Wi-Fi/LAN interface, not on virtual adapters (WSL, VirtualBox).
        self._async_zeroconf = AsyncZeroconf(interfaces=[ip_address], ip_version=IPVersion.V4Only)
        await self._async_zeroconf.async_register_service(self._async_service_info, allow_name_change=True)
        logger.info(
            "mDNS: announced %s as http://%s.local:%d (%s:%d)",
            self._async_service_info.name, self._settings.mdns_hostname, self._settings.mdns_port,
            ip_address, self._settings.mdns_port,
        )

    async def stop(self) -> None:
        if self._async_zeroconf is None:
            return
        if self._async_service_info is not None:
            await self._async_zeroconf.async_unregister_service(self._async_service_info)
        await self._async_zeroconf.async_close()
        self._async_zeroconf = None
        self._async_service_info = None


def find_lan_ip_address() -> str | None:
    """IP address of the interface used for the default route (the Wi-Fi/LAN one), or None if offline.

    Connecting a UDP socket sends no packets; it only makes the OS pick the outgoing interface.
    """
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp_socket:
        try:
            udp_socket.connect(("8.8.8.8", 80))
        except OSError:
            return None
        ip_address = udp_socket.getsockname()[0]
    return None if ip_address.startswith("127.") else ip_address
