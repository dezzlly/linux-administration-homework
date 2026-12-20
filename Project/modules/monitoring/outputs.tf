output "access" {
  value = {
    grafana    = "kubectl -n monitoring port-forward svc/grafana 3000:80"
    prometheus = "kubectl -n monitoring port-forward svc/monitoring-kube-prometheus-prometheus 9090:9090"
  }
}
