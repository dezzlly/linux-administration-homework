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
      name = "django-notes", repoURL = var.gitops_repo_url, targetRevision = "final-gitops"
      path = "Project/charts/django-app", namespace = "final-project", releaseName = "notes"
      values = {
        config = { POSTGRES_HOST = var.database_host }
        image  = { repository = var.ecr_repository_url }
      }
    }]
    repositories = [{ name = "django-gitops", url = var.gitops_repo_url }]
  })]
  depends_on = [helm_release.this]
}
