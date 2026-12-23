#!/usr/bin/env python3
"""Bounded, cached access to ExchangeRate-API's open daily rates."""

from __future__ import annotations

import json
import math
import os
import re
import stat
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


API_URL = "https://open.er-api.com/v6/latest/USD"
PROVIDER = "ExchangeRate-API"
PROVIDER_URL = "https://www.exchangerate-api.com"
MAX_RESPONSE_BYTES = 512 * 1024
MAX_CACHE_BYTES = 512 * 1024
MAX_RATES = 1000
MAX_UPDATE_UNIX = 4_102_444_800  # 2100-01-01: later values are corrupt


def cache_path() -> Path:
    cache_home = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache"))
    return cache_home / "omaquickcalc" / "exchange-rates.json"


def _number(value: object) -> float | None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    result = float(value)
    return result if math.isfinite(result) and result > 0 else None


def _validated_rates(value: object) -> dict[str, float]:
    if not isinstance(value, dict) or len(value) > MAX_RATES:
        raise ValueError("Invalid exchange-rate table")
    rates: dict[str, float] = {}
    for raw_code, raw_rate in value.items():
        code = str(raw_code)
        rate = _number(raw_rate)
        if not re.fullmatch(r"[A-Z]{3}", code) or rate is None:
            raise ValueError("Invalid exchange-rate entry")
        rates[code] = rate
    if rates.get("USD") != 1 or "ILS" not in rates or "RUB" not in rates:
        raise ValueError("The provider response is missing required currencies")
    return rates


def _cache_payload(provider: dict[str, object]) -> dict[str, object]:
    if provider.get("result") != "success" or provider.get("base_code") != "USD":
        raise ValueError("The exchange-rate provider returned an error")
    if provider.get("provider") != PROVIDER_URL:
        raise ValueError("Unexpected exchange-rate provider")

    last_update = provider.get("time_last_update_unix")
    next_update = provider.get("time_next_update_unix")
    eol = provider.get("time_eol_unix", 0)
    if any(isinstance(value, bool) or not isinstance(value, int)
           for value in (last_update, next_update, eol)):
        raise ValueError("Invalid exchange-rate timestamps")
    if last_update <= 0 or next_update <= last_update:
        raise ValueError("Invalid exchange-rate update window")
    if eol and eol <= int(datetime.now(timezone.utc).timestamp()):
        raise ValueError("The exchange-rate endpoint has been retired")

    return {
        "schema": 1,
        "provider": PROVIDER,
        "providerUrl": PROVIDER_URL,
        "fetchedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "lastUpdateUnix": last_update,
        "lastUpdateUtc": str(provider.get("time_last_update_utc", "")),
        "nextUpdateUnix": next_update,
        "nextUpdateUtc": str(provider.get("time_next_update_utc", "")),
        "timeEolUnix": eol,
        "rates": _validated_rates(provider.get("rates")),
    }


def _read_json(path: Path, limit: int) -> object:
    descriptor = os.open(path, os.O_RDONLY | os.O_CLOEXEC | os.O_NONBLOCK)
    try:
        metadata = os.fstat(descriptor)
        if not stat.S_ISREG(metadata.st_mode) or metadata.st_size > limit:
            raise ValueError("Exchange-rate cache is not a bounded regular file")
        with os.fdopen(descriptor, "rb") as stream:
            descriptor = -1
            data = stream.read(limit + 1)
    finally:
        if descriptor >= 0:
            os.close(descriptor)
    if len(data) > limit:
        raise ValueError("Exchange-rate data exceeds the size limit")
    return json.loads(data.decode("utf-8"))


def load_cache() -> dict[str, object] | None:
    try:
        value = _read_json(cache_path(), MAX_CACHE_BYTES)
        if not isinstance(value, dict) or value.get("schema") != 1:
            return None
        rates = _validated_rates(value.get("rates"))
        update_unix = value.get("lastUpdateUnix")
        if (isinstance(update_unix, bool) or not isinstance(update_unix, int)
                or not 0 < update_unix < MAX_UPDATE_UNIX):
            return None
        provider_url = value.get("providerUrl")
        if provider_url != PROVIDER_URL:
            return None
        return {**value, "rates": rates}
    except (OSError, UnicodeDecodeError, json.JSONDecodeError, ValueError, TypeError):
        return None


def refresh() -> dict[str, object]:
    request = Request(API_URL, headers={
        "Accept": "application/json",
        "User-Agent": "OmaQuickCalc/0.6 currency-rate refresh",
    })
    with urlopen(request, timeout=12) as response:
        if response.status != 200 or response.geturl() != API_URL:
            raise ValueError("Unexpected response from the exchange-rate provider")
        length = response.headers.get("Content-Length", "")
        if length.isdigit() and int(length) > MAX_RESPONSE_BYTES:
            raise ValueError("Exchange-rate response exceeds the size limit")
        raw = response.read(MAX_RESPONSE_BYTES + 1)
    if len(raw) > MAX_RESPONSE_BYTES:
        raise ValueError("Exchange-rate response exceeds the size limit")
    provider = json.loads(raw.decode("utf-8"))
    if not isinstance(provider, dict):
        raise ValueError("Invalid exchange-rate response")
    payload = _cache_payload(provider)
    destination = cache_path()
    destination.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    os.chmod(destination.parent, 0o700)
    descriptor, temporary = tempfile.mkstemp(prefix=".exchange-rates-", dir=destination.parent)
    try:
        os.fchmod(descriptor, 0o600)
        with os.fdopen(descriptor, "w", encoding="utf-8") as stream:
            json.dump(payload, stream, ensure_ascii=False, separators=(",", ":"))
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, destination)
    except BaseException:
        try:
            os.unlink(temporary)
        except OSError:
            pass
        raise
    return payload


def main() -> int:
    if sys.argv[1:] != ["refresh"]:
        print("Usage: omaquickcalc_rates.py refresh", file=sys.stderr)
        return 2
    try:
        payload = refresh()
    except (HTTPError, URLError, TimeoutError, OSError, ValueError,
            UnicodeDecodeError, json.JSONDecodeError) as error:
        print(f"Exchange-rate refresh failed: {error}", file=sys.stderr)
        return 1
    print(f"Updated {payload['provider']} rates for {payload['lastUpdateUtc']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
