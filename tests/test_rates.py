import io
import json
import os
import stat
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import omaquickcalc_rates as rates


def provider_payload(**overrides):
    payload = {
        "result": "success",
        "provider": rates.PROVIDER_URL,
        "base_code": "USD",
        "time_last_update_unix": 1_790_000_000,
        "time_next_update_unix": 1_790_086_400,
        "time_eol_unix": 0,
        "rates": {"USD": 1, "ILS": 3.3, "RUB": 80},
    }
    payload.update(overrides)
    return payload


class FakeResponse(io.BytesIO):
    status = 200
    headers: dict[str, str] = {}

    def __init__(self, payload, url=rates.API_URL):
        super().__init__(json.dumps(payload).encode("utf-8"))
        self.url = url

    def geturl(self):
        return self.url


class DailyRateTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        environment = patch.dict(os.environ, {"XDG_CACHE_HOME": directory.name})
        environment.start()
        self.addCleanup(environment.stop)

    def test_refresh_stores_a_private_validated_cache(self):
        with patch.object(rates, "urlopen", return_value=FakeResponse(provider_payload())):
            rates.refresh()
        self.assertEqual(stat.S_IMODE(rates.cache_path().stat().st_mode), 0o600)
        self.assertEqual(rates.load_cache()["rates"]["ILS"], 3.3)

    def test_redirected_or_invalid_responses_keep_the_old_cache(self):
        with patch.object(rates, "urlopen", return_value=FakeResponse(provider_payload())):
            rates.refresh()
        for response in (
            FakeResponse(provider_payload(), url="https://example.invalid/latest"),
            FakeResponse(provider_payload(rates={"USD": 1, "ILS": -1, "RUB": 80})),
            FakeResponse(provider_payload(result="error")),
        ):
            with patch.object(rates, "urlopen", return_value=response):
                with self.assertRaises(ValueError):
                    rates.refresh()
        self.assertEqual(rates.load_cache()["rates"]["ILS"], 3.3)

    def test_a_cache_with_an_impossible_date_is_ignored(self):
        with patch.object(rates, "urlopen", return_value=FakeResponse(provider_payload())):
            rates.refresh()
        path = Path(rates.cache_path())
        value = json.loads(path.read_text(encoding="utf-8"))
        value["lastUpdateUnix"] = 10 ** 30
        path.write_text(json.dumps(value), encoding="utf-8")
        self.assertIsNone(rates.load_cache())


if __name__ == "__main__":
    unittest.main()
