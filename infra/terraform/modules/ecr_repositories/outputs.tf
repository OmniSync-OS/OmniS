output "repositories" {
  description = "Repository names, URLs and ARNs keyed by service."
  value = {
    for service, repository in aws_ecr_repository.service : service => {
      name = repository.name
      url  = repository.repository_url
      arn  = repository.arn
    }
  }
}
