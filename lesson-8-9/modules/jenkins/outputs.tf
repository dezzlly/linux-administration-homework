output "access" {
  value = "kubectl -n jenkins port-forward svc/jenkins 8080:8080"
}
