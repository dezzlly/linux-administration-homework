resource "helm_release" "this" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  atomic           = true
  timeout          = 900
  values           = [file("${path.module}/values.yaml")]
}
resource "helm_release" "applications" {
  name      = "gitops-apps"
  chart     = "${path.module}/charts"
  namespace = "argocd"
  values = [yamlencode({
    applications = [{
      name = "django-notes", repoURL = var.gitops_repo_url, targetRevision = "main"
      path = "charts/django-app", namespace = "lesson-8-9", releaseName = "notes"
    }]
    repositories = [{ name = "django-gitops", url = var.gitops_repo_url }]
  })]
  depends_on = [helm_release.this]
}
