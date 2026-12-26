#!/usr/bin/env python3
"""Throwaway localhost HTTP relay for Flathub AppStream.

Mirrors USTC for cache hits. For objects where USTC answers 302 to
dl.flathub.org (not cached yet), fetches the upstream object with parallel
HTTP Range requests to work around the ~15 KB/s single-connection speed.
Binds 127.0.0.1:8899 only; used temporarily for `flatpak update --appstream`.
"""
import concurrent.futures
import sys
import threading
import time
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler

UP = "https://mirrors.ustc.edu.cn"
PORT = 8899
WORKERS = 16
CHUNK = 512 * 1024
LOG = open("/tmp/flathub-proxy.log", "a", buffering=1)
lock = threading.Lock()


def log(*a):
    with lock:
        print(time.strftime("%H:%M:%S"), *a, file=LOG, flush=True)


class NoRedir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


op = urllib.request.build_opener(NoRedir)
op_follow = urllib.request.build_opener()
UA = "flatpak/1.18.6"


def head_size(url):
    req = urllib.request.Request(url, headers={"Range": "bytes=0-0", "User-Agent": UA})
    r = op_follow.open(req, timeout=30)
    data = r.read(16)
    cr = r.headers.get("Content-Range", "")
    total = None
    if "/" in cr:
        try:
            total = int(cr.rsplit("/", 1)[1])
        except Exception:
            pass
    if total is None and r.headers.get("Content-Length") and r.status == 200:
        total = int(r.headers["Content-Length"])
    r.close()
    return total


def fetch_range(url, start, end):
    want = end - start + 1
    last = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={
                "Range": "bytes=%d-%d" % (start, end), "User-Agent": UA})
            r = op_follow.open(req, timeout=90)
            data = bytearray()
            while len(data) < want:
                b = r.read(min(65536, want - len(data)))
                if not b:
                    break
                data += b
            r.close()
            if len(data) == want:
                return bytes(data)
            last = RuntimeError("short read %d/%d" % (len(data), want))
        except Exception as e:
            last = e
        time.sleep(1 + attempt)
    raise last


class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def _upstream(self):
        path = self.path
        req = urllib.request.Request(UP + path, headers={
            "User-Agent": UA, "Accept": "*/*"})
        try:
            return op.open(req, timeout=30)
        except urllib.error.HTTPError as e:
            return e

    def do_HEAD(self):
        try:
            r = self._upstream()
            code = r.status
            if code in (301, 302, 303, 307, 308):
                loc = r.headers.get("Location")
                r.close()
                r = op_follow.open(urllib.request.Request(loc, method="HEAD",
                                                          headers={"User-Agent": UA}), timeout=30)
            self.send_response(r.status)
            for h in ("Content-Length", "Content-Type", "ETag"):
                if r.headers.get(h):
                    self.send_header(h, r.headers[h])
            self.send_header("Connection", "close")
            self.end_headers()
            r.close()
        except Exception as e:
            log("HEAD ERR", self.path, repr(e))
            try: self.send_error(502)
            except Exception: pass

    def do_GET(self):
        t0 = time.time()
        r = self._upstream()
        code = r.status
        if code == 200:
            # USTC cache hit: pass through directly
            self.send_response(200)
            for h in ("Content-Length", "Content-Type", "ETag", "Last-Modified", "Accept-Ranges"):
                if r.headers.get(h):
                    self.send_header(h, r.headers[h])
            self.send_header("Connection", "close")
            self.end_headers()
            n = 0
            try:
                while True:
                    b = r.read(262144)
                    if not b: break
                    self.wfile.write(b); n += len(b)
            except Exception as e:
                log("passthrough write err", self.path, repr(e))
            finally:
                r.close()
            log("PASS", code, self.path, n, "%.1fs" % (time.time()-t0))
            return
        if code in (301, 302, 303, 307, 308):
            loc = r.headers.get("Location")
            r.close()
            try:
                total = head_size(loc)
            except Exception as e:
                log("head_size ERR", loc, repr(e)); self.send_error(502); return
            if not total:
                log("no total size for", loc); self.send_error(502); return
            self.send_response(200)
            self.send_header("Content-Length", str(total))
            self.send_header("Content-Type", "application/octet-stream")
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Connection", "close")
            self.end_headers()
            done = 0
            group = WORKERS * CHUNK
            try:
                for gs in range(0, total, group):
                    ge = min(total, gs + group) - 1
                    spans = []
                    s = gs
                    while s <= ge:
                        e = min(s + CHUNK - 1, ge)
                        spans.append((s, e)); s = e + 1
                    with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as ex:
                        futs = [ex.submit(fetch_range, loc, s, e) for s, e in spans]
                        for f in futs:
                            data = f.result()
                            self.wfile.write(data); self.wfile.flush(); done += len(data)
                    log("FAST", self.path, "%d/%d" % (done, total), "%.1fs" % (time.time()-t0))
                log("FASTDONE", self.path, total, "%.1fs" % (time.time()-t0))
            except Exception as e:
                log("FAST ERR", self.path, repr(e), "after", done)
            return
        # other status: pass through body
        try:
            body = r.read()
            self.send_response(code)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Connection", "close")
            self.end_headers(); self.wfile.write(body)
            log("OTHER", code, self.path, len(body))
        except Exception as e:
            log("OTHER ERR", self.path, repr(e))
        finally:
            r.close()


if __name__ == "__main__":
    log("proxy starting on 127.0.0.1:%d" % PORT)
    ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
