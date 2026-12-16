resource "helm_release" "this" {
  name             = "jenkins"
  repository       = "https://charts.jenkins.io"
  chart            = "jenkins"
  version          = var.chart_version
  namespace        = "jenkins"
  create_namespace = true
  wait             = true
  atomic           = true
  timeout          = 1200
  values = [file("${path.module}/values.yaml"), yamlencode({
    persistence = { enabled = var.persistence_enabled }
    serviceAccountAgent = {
      create      = true, name = "jenkins-agent"
      annotations = {}
    }
    controller = {
      JCasC = {
        configScripts = {
          pipeline = yamlencode({
            jenkins = { globalNodeProperties = [{ envVars = { env = [
              { key = "AWS_REGION", value = var.aws_region },
              { key = "ECR_REPOSITORY", value = var.ecr_repository_url },
              { key = "GITOPS_REPO_URL", value = var.gitops_repo_url }
            ] } }] }
            credentials = { system = { domainCredentials = [{ credentials = [{ usernamePassword = {
              scope       = "GLOBAL", id = "gitops-github", username = "$${GITHUB_USER}", password = "$${GITHUB_TOKEN}"
              description = "GitOps repository Contents write token from Kubernetes Secret"
            } }] }] } }
            jobs = [{ script = <<-GROOVY
              pipelineJob('django-cicd') {
                description('Django → Kaniko → ECR → GitOps main → Argo CD')
                triggers { scm('H/2 * * * *') }
                definition {
                  cpsScm {
                    scm { git { remote { url('${var.source_repo_url}') }; branch('*/lesson-8-9') } }
                    scriptPath('lesson-8-9/Jenkinsfile')
                    lightweight(true)
                  }
                }
              }
            GROOVY
            }]
          })
        }
      }
    }
  })]
}
