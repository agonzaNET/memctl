# Host memctl on a server

This guide runs one notes folder on a Linux server and makes it reachable
over the network, so that MCP clients on other machines can use it. memctl
itself stays a stdio program: it has no HTTP transport (ADR-0023, deferred).
[agentgateway](https://agentgateway.dev) listens for MCP over HTTP and starts
`memctl mcp` as a child process for each request.

Authentication is out of scope here. The setup below has **none**: anyone
who can reach the gateway's port can read, write and delete notes. Use it on
a network you trust, behind a firewall rule or a VPN, or add authentication
in agentgateway (its `mcpAuthentication` policy) before you expose it any
further.

Checked with memctl 0.1.0 and agentgateway 1.8.1 on Ubuntu (amd64), behind
a Traefik reverse proxy, with `curl` and with Claude Desktop through
mcp-remote as clients.

## How it fits together

```text
MCP client (Claude Code, or Claude Desktop through a stdio bridge)
   │  HTTPS
   ▼
reverse proxy (optional; TLS with a public certificate)  notes.example.org
   │  HTTPS (self-signed) or HTTP
   ▼
agentgateway  :3000, path /mcp, statefulMode: stateless
   │  stdio, one process per request
   ▼
memctl mcp --root /var/lib/memctl/notes
   │
   ▼
git commit per write (never pushed)
```

- **Stateless mode is required.** In agentgateway's default stateful mode,
  the process that serves the notes folder ends with the session that
  started it, and every other open session then fails until its client
  reconnects (finding G1 in the
  [2026-11-22 check](../design/verification/2026-11-22-agentgateway-stdio-check.md)).
  With `statefulMode: stateless` each request gets its own short-lived
  `memctl mcp`, and requests that overlap share one index through memctl's
  shared instance ([Several clients on one notes folder](../../README.md#several-clients-on-one-notes-folder)).
- **Each request loads the notes folder.** A short-lived process builds its
  index from the files when it starts, so a very large folder makes every
  request slower.
- **One git author.** Every tool write is committed with memctl's
  `--git-author` (default `memctl <memctl@localhost>`), whoever the client is.

## 1. Install

On the server, as a user with sudo. Set the architecture once
(`amd64` or `arm64`):

```sh
ARCH=$(dpkg --print-architecture)
sudo apt-get update && sudo apt-get install -y git ca-certificates curl openssl
cd /tmp
```

memctl, from its [releases](https://github.com/agonzaNET/memctl/releases),
checked against `SHA256SUMS`:

```sh
V=0.1.0
curl -LO https://github.com/agonzaNET/memctl/releases/download/v$V/memctl_${V}_linux_${ARCH}.tar.gz
curl -LO https://github.com/agonzaNET/memctl/releases/download/v$V/SHA256SUMS
sha256sum -c --ignore-missing SHA256SUMS
tar xzf memctl_${V}_linux_${ARCH}.tar.gz memctl
sudo install -m 0755 memctl /usr/local/bin/memctl
```

agentgateway, from its
[releases](https://github.com/agentgateway/agentgateway/releases). Its
`.sha256` file names the file with a path prefix, so compare the hash only:

```sh
AG=v1.8.1
curl -LO https://github.com/agentgateway/agentgateway/releases/download/$AG/agentgateway-linux-${ARCH}
curl -LO https://github.com/agentgateway/agentgateway/releases/download/$AG/agentgateway-linux-${ARCH}.sha256
echo "$(cut -d' ' -f1 agentgateway-linux-${ARCH}.sha256)  agentgateway-linux-${ARCH}" | sha256sum -c
sudo install -m 0755 agentgateway-linux-${ARCH} /usr/local/bin/agentgateway
```

## 2. A user and a notes folder

A system user owns the notes folder; the gateway and every memctl process
run as that user.

```sh
sudo useradd --system --create-home --home-dir /var/lib/memctl --shell /usr/sbin/nologin memctl
sudo -u memctl git init -q /var/lib/memctl/notes
sudo -u memctl git -C /var/lib/memctl/notes \
  -c user.name=memctl -c user.email=memctl@localhost commit -q --allow-empty -m init
```

To serve an existing notes folder instead, clone or copy it to
`/var/lib/memctl/notes` and give it to the user (`chown -R memctl:memctl`).
To have edits made on the server outside memctl committed under your name,
set `user.name` and `user.email` in that repository (see
[Git](../../README.md#git)).

## 3. Configure agentgateway

`/etc/agentgateway-memctl/config.yaml`:

```yaml
config:
  session:
    key: disabled
gateways:
  default:
    port: 3000
routes:
- matches:
  - path: {exact: /mcp}
  policies:
    timeout:
      backendRequestTimeout: 30s
  backends:
  - mcp:
      statefulMode: stateless
      targets:
      - name: memctl
        stdio:
          cmd: /usr/local/bin/memctl
          args: [mcp, --root, /var/lib/memctl/notes]
```

Add memctl's other flags to `args` as needed, for example
`--scope "Team runbooks. No personal notes."` or `--log-level debug` while
you test. `session.key: disabled` turns off the session key, which stateless
mode does not use.

Since agentgateway 1.8, a request to a stdio target that has not answered
after 10 seconds fails with `504`. Every request starts a new `memctl mcp`,
which first builds its index from the notes folder, so `backendRequestTimeout`
raises the limit to leave room for a large folder or a slow disk. Check that
the gateway applied it:

```sh
curl -s http://127.0.0.1:15000/config_dump | grep backendRequestTimeout
```

The gateway listens on all interfaces. To listen on one address only, set
`bindAddress` on the gateway, for example `bindAddress: 192.0.2.10`.

### TLS on the gateway

When a reverse proxy in front terminates TLS, the hop from the proxy to the
gateway can stay plain HTTP on a trusted network. To encrypt that hop too,
agentgateway serves TLS itself; no other server is needed. With a
self-signed certificate:

```sh
sudo mkdir -p /etc/agentgateway-memctl/tls
sudo openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 365 \
  -keyout /etc/agentgateway-memctl/tls/key.pem \
  -out /etc/agentgateway-memctl/tls/cert.pem \
  -subj "/CN=memctl-host.example.org" \
  -addext "subjectAltName=DNS:memctl-host.example.org,IP:192.0.2.10"
sudo chown memctl /etc/agentgateway-memctl/tls/key.pem
sudo chmod 600 /etc/agentgateway-memctl/tls/key.pem
```

and in the config:

```yaml
gateways:
  default:
    port: 3000
    tls:
      cert: /etc/agentgateway-memctl/tls/cert.pem
      key: /etc/agentgateway-memctl/tls/key.pem
```

The proxy in front must then either trust `cert.pem` or skip certificate
verification for this backend (in Traefik, a `serversTransport` with
`insecureSkipVerify: true` or `rootCAs`).

## 4. Run it with systemd

`/etc/systemd/system/agentgateway-memctl.service`:

```ini
[Unit]
Description=agentgateway + memctl
After=network-online.target
Wants=network-online.target

[Service]
User=memctl
Environment=HOME=/var/lib/memctl
ExecStart=/usr/local/bin/agentgateway -f /etc/agentgateway-memctl/config.yaml
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
ReadWritePaths=/var/lib/memctl
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now agentgateway-memctl
ss -ltnp | grep -E ':3000|:15000|:15020|:15021'
```

Port 3000 serves MCP. agentgateway also opens its admin UI on
`127.0.0.1:15000` (loopback only), and its stats (15020) and readiness
(15021) endpoints on all interfaces; block those at the network if they
should not be reachable, or move them with `adminAddr`, `statsAddr` and
`readinessAddr` in the config's `config` section, for example
`statsAddr: 127.0.0.1:15020`.

### Several notes folders on one server

Each notes folder gets its own gateway: a user, a notes folder, a config
directory, a systemd unit and a port of its own, set up as above with other
names. The user keeps the folders apart at file-permission level, and one
gateway restarts without the other. Only one process can hold each of the
admin, stats and readiness ports, so every gateway after the first needs
other addresses for them, or it does not start:

```yaml
config:
  session:
    key: disabled
  adminAddr: 127.0.0.1:15100
  statsAddr: 127.0.0.1:15120
  readinessAddr: 127.0.0.1:15121
gateways:
  default:
    port: 3001
```

## 5. Check it

On the server (drop `-k` and use `http://` without TLS on the gateway):

```sh
H=(-H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream')
curl -sk "${H[@]}" https://localhost:3000/mcp \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"curl","version":"0"}}}'
curl -sk "${H[@]}" https://localhost:3000/mcp -d '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'
```

The first answer names `memctl` and its version in `serverInfo`; the second
lists the eight tools. No `Mcp-Session-Id` header is needed: in stateless
mode every request stands alone. The journal shows memctl's log lines for
each request:

```sh
journalctl -u agentgateway-memctl -f
```

Run the same requests from a client machine against the public URL, for
example `https://notes.example.org/mcp`, to check the reverse proxy.

## 6. Connect a client

Claude Code speaks MCP over HTTP:

```sh
claude mcp add --transport http notes https://notes.example.org/mcp
```

Claude Desktop's own configuration starts local stdio servers, so it reaches
the server through a stdio bridge such as
[mcp-remote](https://www.npmjs.com/package/mcp-remote) (needs Node.js),
in `claude_desktop_config.json`:

```json
{
  "mcpServers": {
    "notes": {
      "command": "npx",
      "args": ["-y", "mcp-remote@0.18.0", "https://notes.example.org/mcp",
               "--transport", "http-only", "--no-oauth"]
    }
  }
}
```

`--no-oauth` keeps mcp-remote from starting a browser sign-in; drop it once
the gateway requires authentication. To install the bridge as a Claude
Desktop extension instead, pack mcp-remote into a Node.js extension of your
own and keep it in `local/` (ADR-0030); the project's `memctl` extension
runs memctl locally and does not connect to a server.

Claude's custom connectors on claude.ai call the server from Anthropic's
cloud, not from your machine, so they need a server reachable from the
internet, and therefore authentication. That is out of scope here.

After a write from a client, the commit is in the server's notes folder a
few seconds later:

```sh
sudo -u memctl git -C /var/lib/memctl/notes log --stat -3
```

## Operating it

- **Backups.** memctl commits but never pushes. Copy the notes folder off
  the host: a scheduled `git push` to a private remote (see
  [Back up a notes folder](backup.md); on Linux, a cron job or systemd timer
  runs the same `git push`), or the host's own backup.
- **Upgrades.** Replace `/usr/local/bin/memctl`; the next request runs the
  new version. Pending commits of running processes are flushed when they
  exit. To upgrade agentgateway, read its release notes for changed
  defaults, keep the old binary, replace `/usr/local/bin/agentgateway` and
  restart every unit that runs it: the `config` section is read only at
  start.
- **Editing on the server.** Edits made in the folder outside memctl are
  picked up by the next request and committed as `memory: external change`.
- **Removing it.** `sudo systemctl disable --now agentgateway-memctl`; the
  notes folder and its history stay in `/var/lib/memctl/notes`.
