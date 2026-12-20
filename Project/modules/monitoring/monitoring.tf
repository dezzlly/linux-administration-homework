resource "helm_release" "this" {
  name             = "monitoring"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.chart_version
  namespace        = "monitoring"
  create_namespace = true
  wait             = true
  atomic           = true
  timeout          = 1200
  values           = [file("${path.module}/values.yaml")]
}
