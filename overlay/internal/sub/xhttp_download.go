package sub

// XHTTP split-download client rendering. The stored inbound's downloadSettings
// is panel metadata and MUST NOT be passed to the Xray listener. The split
// endpoints must both reach the same XHTTP inbound/path; these helpers only
// describe client connections, never deploy a CDN, reverse proxy, or fallback.
import (
	"strings"
)

// xhttpClientDownload returns the Xray-core client-side nested downloadSettings
// object, retaining only documented outbound fields. Accept either the XHTTP
// transport object itself or nil. Invalid/incomplete settings are NOT exported.
func xhttpClientDownload(xhttp map[string]any) map[string]any {
	if xhttp == nil {
		return nil
	}
	raw, ok := xhttp["downloadSettings"].(map[string]any)
	if !ok || len(raw) == 0 {
		return nil
	}
	address, _ := raw["address"].(string)
	address = strings.TrimSpace(address)
	port := 0
	switch p := raw["port"].(type) {
	case float64:
		if p < 1 || p > 65535 || p != float64(int(p)) { return nil }
		port = int(p)
	case int:
		port = p
	}
	security, _ := raw["security"].(string)
	if address == "" || port < 1 || port > 65535 || (security != "none" && security != "tls" && security != "reality") {
		return nil
	}

	down := map[string]any{
		"address": address,
		"port": raw["port"],
		"network": "xhttp",
		"security": security,
	}
	xhttpDown := map[string]any{}
	// The download GET must use the listener's current session/padding shape.
	// Copy only these client request fields, never the managed listener object.
	for _, key := range []string{
		"sessionIDPlacement", "sessionIDKey", "sessionIDTable", "sessionIDLength",
		"seqPlacement", "seqKey", "xPaddingBytes", "xPaddingObfsMode", "xPaddingKey",
		"xPaddingHeader", "xPaddingPlacement", "xPaddingMethod",
	} {
		if value, ok := xhttp[key]; ok {
			xhttpDown[key] = value
		}
	}
	if path, ok := xhttp["path"].(string); ok && path != "" {
		// Same listener/path: never let a stale client override drift from
		// the inbound after the administrator changes its path.
		xhttpDown["path"] = path
	}
	if mode, ok := xhttp["mode"].(string); ok && mode != "" {
		xhttpDown["mode"] = mode
	}
	rawXHTTP, _ := raw["xhttpSettings"].(map[string]any)
	// Xray wrapped extra replaces the outer transport except host/path/mode.
	// Never copy the whole object: it may contain server-only metadata.
	request := rawXHTTP
	if inner, ok := rawXHTTP["extra"].(map[string]any); ok {
		request = inner
	}
	for _, key := range []string{"headers", "xmux"} {
		if value, ok := request[key]; ok { xhttpDown[key] = value }
	}
	managed, _ := raw["managedListener"].(map[string]any)
	managedEnabled, _ := managed["enabled"].(bool)
	if path, ok := rawXHTTP["path"].(string); ok && path != "" && !managedEnabled {
		// A native unmanaged endpoint can use a reverse proxy with a different
		// public path. Managed gateways still share the original listener path.
		xhttpDown["path"] = path
	}
	host, _ := rawXHTTP["host"].(string)

	if security == "tls" {
		rawTLS, _ := raw["tlsSettings"].(map[string]any)
		sni, _ := rawTLS["serverName"].(string)
		if strings.TrimSpace(sni) == "" && raw["network"] != "xhttp" && raw["method"] != "xhttp" {
			return nil
		}
		fingerprint, _ := rawTLS["fingerprint"].(string)
		if fingerprint == "" {
			fingerprint = "chrome"
		}
		tls := map[string]any{
			"serverName": sni,
			"fingerprint": fingerprint,
		}
		if alpn, ok := rawTLS["alpn"].([]any); ok && len(alpn) > 0 {
			tls["alpn"] = alpn
		} else {
			tls["alpn"] = []string{"h2"}
		}
		for _, key := range []string{"allowInsecure", "pinnedPeerCertSha256", "verifyPeerCertByName"} {
			if value, ok := rawTLS[key]; ok { tls[key] = value }
		}
		down["tlsSettings"] = tls
		if host == "" {
			host = sni
		}
	} else if security == "reality" {
		rawReality, _ := raw["realitySettings"].(map[string]any)
		sni, _ := rawReality["serverName"].(string)
		publicKey, _ := rawReality["password"].(string)
		if publicKey == "" {
			publicKey, _ = rawReality["publicKey"].(string)
		}
		if strings.TrimSpace(sni) == "" || strings.TrimSpace(publicKey) == "" {
			return nil
		}
		fp, _ := rawReality["fingerprint"].(string)
		if fp == "" {
			fp = "chrome"
		}
		reality := map[string]any{
			"serverName": sni,
			"publicKey": publicKey,
			"fingerprint": fp,
		}
		if short, ok := rawReality["shortId"].(string); ok {
			reality["shortId"] = short
		}
		down["realitySettings"] = reality
	}
	// Both transports must reach the same XHTTP listener. When the downstream
	// Host is not specified, retain the upstream Host used by that listener.
	if host == "" { host, _ = xhttp["host"].(string) }
	xhttpDown["host"] = host
	down["xhttpSettings"] = xhttpDown
	return down
}

// Mihomo's download-settings inherits fields from its parent VLESS proxy.
// A REALITY-to-TLS transition must clear the inherited REALITY public key;
// TLS-to-TLS must not introduce any REALITY option at all.
func xhttpDownloadMihomo(download map[string]any, upstreamSecurity ...string) map[string]any {
	if download == nil {
		return nil
	}
	out := map[string]any{
		"server": download["address"],
		"port": download["port"],
		"tls": download["security"] != "none",
	}
	xhttp, _ := download["xhttpSettings"].(map[string]any)
	if xhttp != nil {
		// Mihomo inherits omitted downlink fields from its uplink. An empty
		// Reality HTTP Host is intentional; omitting it leaks the CDN Host
		// into the Reality connection and breaks server-side XHTTP routing.
		if host, ok := xhttp["host"].(string); ok {
			out["host"] = host
		}
		if path, _ := xhttp["path"].(string); path != "" {
			out["path"] = path
		}
	}
	if download["security"] == "reality" {
		real, _ := download["realitySettings"].(map[string]any)
		// REALITY XHTTP supports H2, not HTTP/1.1 fallback inherited from
		// a CDN TLS upload's ALPN negotiation preferences.
		out["alpn"] = []string{"h2"}
		out["servername"] = real["serverName"]
		out["client-fingerprint"] = real["fingerprint"]
		out["reality-opts"] = map[string]any{
			"public-key": real["publicKey"],
			"short-id": real["shortId"],
		}
	} else if download["security"] == "tls" {
		tls, _ := download["tlsSettings"].(map[string]any)
		out["servername"] = tls["serverName"]
		out["client-fingerprint"] = tls["fingerprint"]
		if alpn, ok := tls["alpn"]; ok {
			out["alpn"] = alpn
		}
		// Only a REALITY uplink contributes a public key that needs clearing.
		// Do not synthesize a REALITY option for an all-TLS XHTTP route.
		if len(upstreamSecurity) > 0 && upstreamSecurity[0] == "reality" {
			out["reality-opts"] = map[string]any{"public-key": ""}
		}
	} else if len(upstreamSecurity) > 0 && upstreamSecurity[0] == "reality" {
		out["reality-opts"] = map[string]any{"public-key": ""}
	}
	return out
}
