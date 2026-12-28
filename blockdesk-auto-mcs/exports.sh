# Bind Telepath to a private Ethernet/Wi-Fi IPv4 address, never to all
# interfaces. Ignore VPNs and Docker bridges. Fail closed if LAN is down.
APP_BLOCKDESK_AUTO_MCS_LAN_IP="$(
  ip -o -4 addr show scope global 2>/dev/null | awk '
    $2 ~ /^(eth|en|wl)/ && $3 == "inet" {
      split($4, addr, "/")
      if (!lan && addr[1] ~ /^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)/) lan = addr[1]
    }
    END { if (lan) print lan }
  ' || true
)"
export APP_BLOCKDESK_AUTO_MCS_LAN_IP="${APP_BLOCKDESK_AUTO_MCS_LAN_IP:-127.0.0.1}"