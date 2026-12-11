#!/usr/bin/env python3
"""Local-only server for the MT5 Battlestation Trade Evaluator dashboard."""

from __future__ import annotations

import argparse
import csv
import json
import os
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse


ROOT = Path(__file__).resolve().parent


def default_csv_path() -> Path:
    appdata = Path.home() / ".mt5" / "drive_c" / "users" / os.environ.get("USER", "joshua") / "AppData" / "Roaming"
    candidates = list(appdata.glob("MetaQuotes/Terminal/Common/Files/Battlestation/TradeEvaluator/trades.csv"))
    if candidates:
        return candidates[0]
    return appdata / "MetaQuotes/Terminal/Common/Files/Battlestation/TradeEvaluator/trades.csv"


class DashboardHandler(SimpleHTTPRequestHandler):
    csv_path: Path

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def end_headers(self) -> None:
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy", "default-src 'self'; style-src 'self'; script-src 'self'")
        super().end_headers()

    def do_GET(self) -> None:
        if urlparse(self.path).path == "/api/trades":
            self.serve_trades()
            return
        super().do_GET()

    def serve_trades(self) -> None:
        payload: dict[str, object]
        try:
            stat = self.csv_path.stat()
            with self.csv_path.open("r", encoding="utf-8-sig", newline="") as stream:
                rows = list(csv.DictReader(stream))
            payload = {
                "ok": True,
                "source": str(self.csv_path),
                "updated": stat.st_mtime,
                "trades": rows,
            }
            status = 200
        except FileNotFoundError:
            payload = {
                "ok": False,
                "error": "No evaluator export yet. Attach TradeEvaluator to an MT5 chart and wait for its first refresh.",
                "source": str(self.csv_path),
                "trades": [],
            }
            status = 404
        except (OSError, csv.Error) as exc:
            payload = {"ok": False, "error": str(exc), "source": str(self.csv_path), "trades": []}
            status = 500
        data = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, format: str, *args: object) -> None:
        print(f"[dashboard] {self.address_string()} - {format % args}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Run the local Trade Evaluator dashboard")
    parser.add_argument("--csv", type=Path, default=default_csv_path(), help="Path to TradeEvaluator trades.csv")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    DashboardHandler.csv_path = args.csv.expanduser().resolve()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), DashboardHandler)
    print(f"Trade Evaluator: http://127.0.0.1:{args.port}")
    print(f"Reading: {DashboardHandler.csv_path}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
