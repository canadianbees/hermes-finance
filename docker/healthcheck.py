"""Docker HEALTHCHECK: the server answers on loopback. Any HTTP status counts as up (a login wall is a 401 or a redirect);
only a refused or timed-out connection is down. Reads nothing and sends no credentials."""
import sys
import urllib.error
import urllib.request

try:
    urllib.request.urlopen("http://127.0.0.1:8765/", timeout=3)
except urllib.error.HTTPError:
    pass                      # the server answered
except OSError:
    sys.exit(1)
