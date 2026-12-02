#!/usr/bin/env python3
"""Act 10 status page: shows the certificate Vault Agent keeps on this VM.

Standard library only. Reads /opt/fleet-app/tls/tls.crt (never the key),
asks openssl for its fields, and renders a page that auto-refreshes so the
ALB hops between VMs and the countdown is visible.
"""
import html
import json
import subprocess
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

CERT = "/opt/fleet-app/tls/tls.crt"
INFO = json.load(open("/opt/fleet-app/instance.json"))
SEEN_SERIALS = []  # certificates this VM has had since the page started


def cert_fields():
    try:
        out = subprocess.run(
            ["openssl", "x509", "-in", CERT, "-noout", "-subject", "-issuer", "-serial", "-enddate"],
            capture_output=True, text=True, timeout=5,
        )
    except Exception:
        return None
    if out.returncode != 0:
        return None
    f = {}
    for line in out.stdout.splitlines():
        k, _, v = line.partition("=")
        f[k.strip()] = v.strip()
    end = datetime.strptime(f["notAfter"], "%b %d %H:%M:%S %Y %Z").replace(tzinfo=timezone.utc)
    f["not_after"] = end
    f["remaining"] = int((end - datetime.now(timezone.utc)).total_seconds())
    if f.get("serial") and (not SEEN_SERIALS or SEEN_SERIALS[-1] != f["serial"]):
        SEEN_SERIALS.append(f["serial"])
    return f


def page():
    c = cert_fields()
    if c is None:
        state, color, detail = "NO CERTIFICATE", "#6b7280", (
            "<p>Vault Agent is running and logged in with this VM's AWS identity, "
            "but Vault hasn't granted it permission to issue a certificate.</p>")
    elif c["remaining"] <= 0:
        state, color = "EXPIRED", "#dc2626"
        detail = ("<p>Vault Agent could not renew this certificate: this VM is no longer "
                  "allowed to issue one, so it expired on its own.</p>")
    else:
        state, color = "VALID", "#16a34a"
        detail = ""
    rows = ""
    if c is not None:
        rows = f"""
        <tr><th>Subject</th><td>{html.escape(c.get('subject', ''))}</td></tr>
        <tr><th>Issuer</th><td>{html.escape(c.get('issuer', ''))}</td></tr>
        <tr><th>Serial</th><td><code>{html.escape(c.get('serial', ''))}</code></td></tr>
        <tr><th>Valid until</th><td style="color:{color};font-weight:700">{c['not_after']:%H:%M:%S} UTC
            ({abs(c['remaining'])}s {'left' if c['remaining'] > 0 else 'past expiry'})</td></tr>
        <tr><th>Certificates on this VM</th><td>{len(SEEN_SERIALS)} since the page started</td></tr>"""
    return f"""<!doctype html><html><head><meta charset="utf-8">
<meta http-equiv="refresh" content="3"><title>Vault certificate fleet</title>
<style>
 body{{font-family:-apple-system,Segoe UI,Arial,sans-serif;background:#0f1115;color:#e5e7eb;margin:0;padding:40px}}
 .card{{max-width:760px;margin:auto;background:#181b22;border-radius:12px;padding:28px 32px}}
 h1{{font-size:20px;margin:0 0 4px}} .sub{{color:#9ca3af;margin-bottom:20px}}
 .state{{display:inline-block;padding:6px 14px;border-radius:999px;background:{color};color:#fff;font-weight:700;letter-spacing:.5px}}
 table{{width:100%;border-collapse:collapse;margin-top:18px}} th,td{{text-align:left;padding:8px 6px;border-top:1px solid #2a2f3a;vertical-align:top}}
 th{{color:#9ca3af;font-weight:500;width:34%}} code{{font-size:12px}}
</style></head><body><div class="card">
<h1>{html.escape(INFO['customer'].title())} app fleet &middot; VM {html.escape(INFO['instance_id'])}</h1>
<div class="sub">{html.escape(INFO['hostname'])} &middot; {html.escape(INFO['az'])} &middot; refreshes every 3s, may land on a different VM</div>
<span class="state">{state}</span>{detail}
<table>{rows}</table></div></body></html>"""


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/health"):
            body, ctype = b"ok\n", "text/plain"
        else:
            body, ctype = page().encode(), "text/html; charset=utf-8"
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
