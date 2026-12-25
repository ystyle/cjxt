#!/usr/bin/env python3
import http.server
import json
import pathlib
import socketserver

ROOT = pathlib.Path(__file__).resolve().parent
LOG = ROOT / 'actions.log'

class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def do_POST(self):
        if self.path != '/action':
            self.send_error(404)
            return
        length = int(self.headers.get('content-length', '0'))
        body = self.rfile.read(length).decode('utf-8', 'replace')
        try:
            data = json.loads(body)
            line = json.dumps(data, ensure_ascii=False)
        except Exception:
            line = body
        with LOG.open('a', encoding='utf-8') as f:
            f.write(line + '\n')
        self.send_response(204)
        self.end_headers()

    def log_message(self, fmt, *args):
        pass

class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True

if __name__ == '__main__':
    Server(('127.0.0.1', 18081), Handler).serve_forever()
