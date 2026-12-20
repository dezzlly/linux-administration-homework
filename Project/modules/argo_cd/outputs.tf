output "access" {
  value = "kubectl -n argocd port-forward svc/argocd-server 8081:443"
}
