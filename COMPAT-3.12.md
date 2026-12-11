# 3x-ui v3.12.0 compatibility candidate

This migration is a compatibility candidate until CI passes, not a production release. It retains
the managed inbound XHTTP gateway, TLS/REALITY metadata separation, the
upstream outbound download editor and upstream validation.

The legacy overlay pipeline is fail-closed: changed anchors must be reviewed
rather than silently ignored. Run Validate XHTTP download split and the full
prebuild before advertising a supported binary. Also verify
native TUIC, sing-box/Mieru, sponsor removal, port collisions, lifecycle,
and both legacy and upstream-native XHTTP configurations. In particular,
independent native download paths and the new request-shape handling need
end-to-end verification. No Shadowrocket-specific encoding is added.
