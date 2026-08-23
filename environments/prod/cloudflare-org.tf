# Cloudflare configuration for maimons.org zone (mosar service)
# Note: mosar Access applications are managed separately and left as-is
provider "cloudflare" {
  alias     = "org"
  api_token = var.cloudflare_api_token
}

data "cloudflare_zero_trust_tunnel_cloudflared" "mosar_tunnel" {
  account_id = var.cloudflare_account_id
  tunnel_id  = "c2831ffb-2e97-4237-a86e-5ef2e0c3c10e"
}

resource "cloudflare_dns_record" "mosar_org" {
  provider = cloudflare.org

  zone_id = var.cloudflare_org_zone_id
  name    = "mosar"
  type    = "CNAME"
  content = "${data.cloudflare_zero_trust_tunnel_cloudflared.mosar_tunnel.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}
