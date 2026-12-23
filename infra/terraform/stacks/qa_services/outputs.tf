output "api_url" {
  description = "Public HTTPS URL of the API."
  value       = module.api.api_url
}

output "jwt_issuer" {
  description = "Issuer URL for KEYCLOAK_ISSUER_URI in the service secrets."
  value       = module.api.jwt_issuer
}

output "keycloak_alb_url" {
  description = "Private Keycloak URL used by Identity for the admin API."
  value       = "http://${module.keycloak.load_balancer_dns_name}"
}

output "identity_alb_url" {
  description = "Private Identity URL used by Catalog."
  value       = "http://${module.identity.load_balancer_dns_name}"
}

output "catalog_alb_url" {
  value = "http://${module.catalog.load_balancer_dns_name}"
}

output "keycloak_instance_id" {
  value = module.keycloak.instance_id
}

output "environment_names" {
  value = {
    identity  = "${var.name_prefix}-identity-service-env"
    catalog   = "${var.name_prefix}-catalog-service-env"
    config    = "${var.name_prefix}-config-service-env"
    inventory = "${var.name_prefix}-inventory-service-env"
  }
}
