# Telemt Telegram MTProto + WEB proxy (Docker Swarm + Traefik)
* Repo → [Github](https://github.com/telemt/telemt)
* Image → [ghcr.io/telemt/telemt](https://github.com/telemt/telemt/pkgs/container/telemt)

One public host, one domain, one user. Traefik listens on 80/443:
* `HostSNI(${TELEMT_TLS_DOMAIN})` → TCP passthrough to telemt `:443` (MTProto fake TLS, PROXY protocol v2).
* `Host(${TELEMT_DOMAIN})` → telemt `:18080` (WEB proxy, decoy page `web/index.html`).
* `https://${TELEMT_DOMAIN}/traefik/dashboard/` → Traefik dashboard (basic auth).

Certificate for `TELEMT_DOMAIN`: Let's Encrypt, HTTP-01 on port 80 (Traefik resolver `le`).

## Config
`config.toml` → swarm config (`template_driver: golang`), mounted to `/app/config.toml`. Values `{{ env "..." }}` come from the service environment.
`web/index.html` → swarm config, mounted to `/app/web/index.html`: decoy page of the WEB proxy.
`traefik/_general.yaml` → swarm config for the Traefik file provider: `proxyprotocolv2` servers transport.
Config names end with `${TELEMT_CONFIG_VERSION}`: sha256 of the three files (set by `telemt.sh`).

## Links
Printed in the telemt log at start (`telemt::links`):
* `tg://webproxy?server=${TELEMT_DOMAIN}&secret=dd...`

## Environment
### Required
`TELEMT_DOMAIN` → your domain, A record to the host public IP (MTProto links, WEB proxy, Traefik dashboard)
`TELEMT_WEB_PUBLIC_ADDR` → public `IP:443` of `TELEMT_DOMAIN`
`TELEMT_TLS_DOMAIN` → any real external HTTPS site to mimic (fake TLS SNI), not your domain
`TELEMT_USER_HEX` → user secret, 32 hex chars: `openssl rand -hex 16`
`TRAEFIK_AUTH` → basic auth for the dashboard: `htpasswd -nbB admin 'password'` (export it in single quotes, no `$$` escaping)
### Defaults
`PROJECT`=`telemt`
`TAG_TELEMT`=`3.5.17`
`TAG_TRAEFIK`=`3.7.20`
`TELEMT_RUST_LOG`=`warn,telemt::maestro=info,telemt::network=info,telemt::links=info,telemt::config=info` → [env_logger](https://docs.rs/env_logger/latest/env_logger/)
### Debug mode
`SYSTEM_DEBUG`=`true`

## Deploy
```bash
docker swarm init   # once
export TELEMT_DOMAIN=proxy.example.com TELEMT_WEB_PUBLIC_ADDR=203.0.113.10:443 \
  TELEMT_TLS_DOMAIN=www.example.org TELEMT_USER_HEX=$(openssl rand -hex 16) \
  TRAEFIK_AUTH='admin:$2y$05$...'
./telemt.sh telemtInstall
./telemt.sh telemtUninstall
```
