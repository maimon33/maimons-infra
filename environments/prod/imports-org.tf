import {
  id = "92a1c8a20c71677cd317fdb47533b46d/5f510bf9c7992a935126ae1c9ca2af01"
  to = cloudflare_dns_record.mosar_org
}

# Import DNS records from maimons.dev zone
import {
  id = "6f74b16f5d9fbaa7ec6c57253dc321e8/76fef552ee0309a42c63d4751b9e7679"
  to = module.cloudflare.cloudflare_dns_record.site["dmarcer"]
}

import {
  id = "6f74b16f5d9fbaa7ec6c57253dc321e8/52d74ca080af39bb2744f7524e0b2e54"
  to = module.cloudflare.cloudflare_dns_record.site["kubeman"]
}

import {
  id = "6f74b16f5d9fbaa7ec6c57253dc321e8/a9fa10be32af76d936dad7dccac574fb"
  to = module.cloudflare.cloudflare_dns_record.site["notes"]
}

import {
  id = "6f74b16f5d9fbaa7ec6c57253dc321e8/a67316fca5d7102a01053396541215ad"
  to = module.cloudflare.cloudflare_dns_record.site["monitoring"]
}
