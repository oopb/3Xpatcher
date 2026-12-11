#!/usr/bin/env bash
set -euo pipefail

SRC=${1:-}
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
[[ -n "$SRC" && -f "$SRC/go.mod" ]] || { echo "Usage: $0 /path/to/3x-ui-source" >&2; exit 2; }
if ! grep -q '^module github.com/mhsanaei/3x-ui/v3$' "$SRC/go.mod"; then
  echo "Refusing to patch: target is not current 3x-ui v3 source." >&2
  exit 1
fi

modified=(
  internal/database/model/model.go
  internal/web/service/inbound.go
  internal/web/service/inbound_tuic.go
  internal/web/service/inbound_node.go
  internal/web/service/server.go
  internal/web/service/client_crud.go
  internal/web/service/client_inbound_apply.go
  internal/web/service/inbound_clients.go
  internal/web/service/xray.go
  internal/web/web.go
  internal/web/controller/server.go
  internal/web/runtime/local.go
  internal/sub/service.go
  internal/sub/host_sub.go
  internal/sub/json_service.go
  internal/sub/clash_service.go
  internal/sub/controller.go
  internal/sub/json_service.go
  internal/sub/clash_service.go
  internal/sub/service.go
  internal/web/service/xray.go
  frontend/src/schemas/protocols/stream/xhttp.ts
  frontend/src/pages/inbounds/form/transport/xhttp.tsx
  frontend/src/lib/xray/inbound-form-adapter.ts
  frontend/src/lib/xray/stream-wire-normalize.ts
  frontend/src/lib/xray/inbound-link.ts
  frontend/src/schemas/forms/inbound-form.ts
  frontend/src/schemas/primitives/protocol.ts
  frontend/src/schemas/protocols/inbound/index.ts
  frontend/src/schemas/protocols/inbound/tuic.ts
  frontend/src/schemas/protocols/security/tls.ts
  frontend/src/lib/xray/inbound-defaults.ts
  frontend/src/lib/xray/protocol-capabilities.ts
  frontend/src/lib/xray/inbound-link.ts
  frontend/src/pages/inbounds/InboundsPage.tsx
  frontend/src/pages/inbounds/form/protocols/index.ts
  frontend/src/pages/inbounds/form/protocols/tuic.tsx
  frontend/src/pages/inbounds/form/InboundFormModal.tsx
  frontend/src/pages/inbounds/form/security/tls.tsx
  frontend/src/pages/inbounds/info/helpers.ts
  frontend/src/pages/inbounds/info/InboundInfoModal.tsx
  frontend/src/pages/inbounds/list/helpers.ts
  frontend/src/pages/inbounds/list/RowActions.tsx
  frontend/src/pages/inbounds/list/types.ts
  frontend/src/pages/inbounds/list/useInboundColumns.tsx
  frontend/src/pages/inbounds/useInbounds.ts
  frontend/src/pages/clients/ClientFormModal.tsx
  frontend/src/pages/clients/ClientBulkAddModal.tsx
)
# Sponsor UI/API changes must be included in the rollback snapshot on v3.9+.
if [[ -f "$SRC/internal/web/service/panel/sponsor.go" ]]; then
  modified+=(
    internal/web/controller/index.go
    frontend/src/pages/index/IndexPage.tsx
    frontend/src/pages/login/LoginPage.tsx
    frontend/src/layouts/AppSidebar.tsx
    frontend/src/components/command-palette/CommandPalette.tsx
    frontend/src/routes.tsx
  )
  if [[ -f "$SRC/frontend/src/routes/panelRoutes.tsx" ]]; then
    modified+=(frontend/src/routes/panelRoutes.tsx)
  fi
fi

# v3.10 removed the old standalone QR modal.
if [[ -f "$SRC/frontend/src/pages/inbounds/qr/QrCodeModal.tsx" ]]; then
  modified+=(frontend/src/pages/inbounds/qr/QrCodeModal.tsx)
fi
# Preserve transactional conflict checker only where upstream supplies it.
if [[ -f "$SRC/internal/web/service/port_conflict.go" ]]; then
  modified+=(internal/web/service/port_conflict.go)
fi
if [[ -f "$SRC/internal/web/service/panel_listener.go" ]]; then
  modified+=(internal/web/service/panel_listener.go)
fi
for f in "${modified[@]}"; do
  [[ -n "$f" ]] || continue
  [[ -f "$SRC/$f" ]] || { echo "Refusing to patch: missing upstream file $f" >&2; exit 1; }
done

backup="$SRC/.dualcore-backup-$(date +%Y%m%d-%H%M%S)"
for f in "${modified[@]}"; do
  mkdir -p "$backup/$(dirname "$f")"
  cp "$SRC/$f" "$backup/$f"
done

mkdir -p "$SRC/internal/singbox" "$SRC/internal/mieru" "$SRC/internal/database/model" "$SRC/internal/sub" "$SRC/internal/web/controller" "$SRC/internal/web/job" "$SRC/internal/web/service" "$SRC/frontend/src/schemas/protocols/inbound" "$SRC/frontend/src/pages/inbounds/form/protocols" "$SRC/frontend/src/lib/xray"
cp "$ROOT/internal/singbox/config.go" "$SRC/internal/singbox/config.go"
cp "$ROOT/internal/singbox/runtime.go" "$SRC/internal/singbox/runtime.go"
cp "$ROOT/overlay/internal/singbox/integrated.go" "$SRC/internal/singbox/integrated.go"
cp "$ROOT/overlay/internal/singbox/reality.go" "$SRC/internal/singbox/reality.go"
cp "$ROOT/overlay/internal/singbox/selfsigned.go" "$SRC/internal/singbox/selfsigned.go"
cp "$ROOT/overlay/internal/singbox/selfsigned_util.go" "$SRC/internal/singbox/selfsigned_util.go"
cp "$ROOT/overlay/internal/singbox/stats.go" "$SRC/internal/singbox/stats.go"
cp "$ROOT/internal/mieru/config.go" "$SRC/internal/mieru/config.go"
cp "$ROOT/internal/mieru/runtime.go" "$SRC/internal/mieru/runtime.go"
cp "$ROOT/overlay/internal/mieru/integrated.go" "$SRC/internal/mieru/integrated.go"
cp "$ROOT/overlay/internal/mieru/stats.go" "$SRC/internal/mieru/stats.go"
cp "$ROOT/overlay/internal/database/model/singbox_protocols.go" "$SRC/internal/database/model/singbox_protocols.go"
cp "$ROOT/overlay/internal/sub/singbox_links.go" "$SRC/internal/sub/singbox_links.go"
cp "$ROOT/overlay/internal/sub/singbox_links_test.go" "$SRC/internal/sub/singbox_links_test.go"
cp "$ROOT/overlay/internal/sub/singbox_clash.go" "$SRC/internal/sub/singbox_clash.go"
cp "$ROOT/overlay/internal/sub/tuic_runtime.go" "$SRC/internal/sub/tuic_runtime.go"
cp "$ROOT/overlay/internal/sub/mieru_links.go" "$SRC/internal/sub/mieru_links.go"
cp "$ROOT/overlay/internal/sub/mieru_clash.go" "$SRC/internal/sub/mieru_clash.go"
cp "$ROOT/overlay/internal/sub/xhttp_download.go" "$SRC/internal/sub/xhttp_download.go"
cp "$ROOT/overlay/internal/web/service/xhttp_managed_gateway.go" "$SRC/internal/web/service/xhttp_managed_gateway.go"
cp "$ROOT/overlay/internal/web/controller/singbox_cert.go" "$SRC/internal/web/controller/singbox_cert.go"
cp "$ROOT/overlay/internal/web/job/supplemental_traffic_job.go" "$SRC/internal/web/job/supplemental_traffic_job.go"
cp "$ROOT/overlay/internal/web/service/supplemental_online.go" "$SRC/internal/web/service/supplemental_online.go"
cp "$ROOT/overlay/internal/web/service/supplemental_tls.go" "$SRC/internal/web/service/supplemental_tls.go"
cp "$ROOT/overlay/frontend/src/schemas/protocols/inbound/singbox.ts" "$SRC/frontend/src/schemas/protocols/inbound/singbox.ts"
cp "$ROOT/overlay/frontend/src/pages/inbounds/form/protocols/singbox.tsx" "$SRC/frontend/src/pages/inbounds/form/protocols/singbox.tsx"
cp "$ROOT/overlay/frontend/src/lib/xray/supplemental-links.ts" "$SRC/frontend/src/lib/xray/supplemental-links.ts"

# v3.10 MASQUE migration shim (older upstream remains unchanged).
is_310=0
if grep -q 'amneziawg tuic masque' "$SRC/internal/database/model/model.go"; then
  is_310=1
  python3 "$ROOT/scripts/v24-310-compat.py" "$SRC" pre
fi
python3 "$ROOT/scripts/apply-v2.py" "$SRC"
python3 "$ROOT/scripts/v3-patch.py" "$SRC"
python3 "$ROOT/scripts/v5-patch.py" "$SRC"
python3 "$ROOT/scripts/v6-patch.py" "$SRC"
python3 "$ROOT/scripts/v7-patch.py" "$SRC"
python3 "$ROOT/scripts/v8-patch.py" "$SRC"
python3 "$ROOT/scripts/v9-patch.py" "$SRC"
python3 "$ROOT/scripts/v10-patch.py" "$SRC"
python3 "$ROOT/scripts/v11-patch.py" "$SRC"
python3 "$ROOT/scripts/v11-final-patch.py" "$SRC"
python3 "$ROOT/scripts/v12-patch.py" "$SRC"
python3 "$ROOT/scripts/v13-patch.py" "$SRC"
python3 "$ROOT/scripts/v14-patch.py" "$SRC"
python3 "$ROOT/scripts/v16-hotfix.py" "$SRC"
python3 "$ROOT/scripts/v17-shadowtls-stats.py" "$SRC"
python3 "$ROOT/scripts/v18-tuic-cert-mieru.py" "$SRC"
python3 "$ROOT/scripts/v19-tuic-native-cert-form.py" "$SRC"
python3 "$ROOT/scripts/v20-dynamic-badges-security.py" "$SRC"
python3 "$ROOT/scripts/v22-tuic-native-ui-polish.py" "$SRC"
if [[ "$is_310" == 1 ]]; then python3 "$ROOT/scripts/v24-310-compat.py" "$SRC" post; fi
python3 "$ROOT/scripts/disable-sponsors.py" "$SRC"
python3 "$ROOT/scripts/v26-xhttp-download-settings.py" "$SRC"
python3 "$ROOT/scripts/v27-xhttp-managed-gateway.py" "$SRC"
python3 "$ROOT/scripts/v28-xhttp-managed-listener-fix.py" "$SRC"
python3 "$ROOT/scripts/v29-xhttp-port-conflict.py" "$SRC"
python3 "$ROOT/scripts/v30-xhttp-security-context.py" "$SRC"
python3 "$ROOT/scripts/v31-xhttp-managed-lifecycle.py" "$SRC"

gofmt -w "$SRC/internal/singbox"/*.go "$SRC/internal/mieru"/*.go "$SRC/internal/database/model"/*.go "$SRC/internal/web/controller/server.go" "$SRC/internal/web/controller/index.go" "$SRC/internal/web/controller/singbox_cert.go" "$SRC/internal/web/job/supplemental_traffic_job.go" "$SRC/internal/web/service/supplemental_online.go" "$SRC/internal/web/service/supplemental_tls.go" "$SRC/internal/web/service/inbound_node.go" "$SRC/internal/web/service/server.go" "$SRC/internal/web/service/inbound.go" "$SRC/internal/web/service/inbound_tuic.go" "$SRC/internal/web/service/client_crud.go" "$SRC/internal/web/service/client_inbound_apply.go" "$SRC/internal/web/service/inbound_clients.go" "$SRC/internal/web/service/xray.go" "$SRC/internal/web/web.go" "$SRC/internal/web/runtime/local.go" "$SRC/internal/sub/service.go" "$SRC/internal/sub/host_sub.go" "$SRC/internal/sub/json_service.go" "$SRC/internal/sub/clash_service.go" "$SRC/internal/sub/controller.go" "$SRC/internal/sub/singbox_links.go" "$SRC/internal/sub/singbox_links_test.go" "$SRC/internal/sub/singbox_clash.go" "$SRC/internal/sub/tuic_runtime.go" "$SRC/internal/sub/mieru_links.go" "$SRC/internal/sub/mieru_clash.go" "$SRC/internal/sub/xhttp_download.go" "$SRC/internal/web/service/xhttp_managed_gateway.go"

if [[ -f "$SRC/internal/web/service/port_conflict.go" ]]; then gofmt -w "$SRC/internal/web/service/port_conflict.go"; fi
if [[ -f "$SRC/internal/web/service/panel_listener.go" ]]; then gofmt -w "$SRC/internal/web/service/panel_listener.go"; fi

echo "3Xpatcher V27 overlay applied."
echo "Backup: $backup"
echo "UI: native /panel/inbounds + native TUIC form with per-inbound Native / sing-box runtime selector"
echo "Security: generated self-signed TLS uses the same native TUIC certificate/private-key fields; ShadowTLS handshake controls use a dedicated Security tab"
echo "Stats: Xray / sing-box / Mieru fold into native 3x-ui traffic + merged online state; ShadowTLS payload stats fold from the inner transport"
echo "TUIC: Native rows stay on the upstream TUIC manager (in-process on 3x-ui v3.9+); sing-box rows reuse native TUIC settings/client/link shapes and are excluded from the native manager"
echo "SS2022: server/client keys auto-generate, heal legacy invalid rows, and Clash export is guarded"
echo "Snell: v5 one-client compatibility mode; canonical client password is the PSK; Mihomo export includes UDP"
echo "Mieru: complete v3.36 server config coverage; default DNS dual-stack preference is PREFER_IPv4"
echo "Compatibility: supplemental inbound badges are derived from stored transport/security configuration; no protocol-version badges"
echo "Runtime: Xray / native TUIC / supplemental sing-box / official Mieru mita are isolated by ownership"
echo "Sponsors: dashboard/login/sidebar advertisements and remote sponsor API fetches disabled on v3.9+; earlier releases unchanged"
