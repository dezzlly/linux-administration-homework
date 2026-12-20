locals {
  ebs_role_arn = var.existing_ebs_role_arn != null ? var.existing_ebs_role_arn : aws_iam_role.ebs[0].arn
  pod_identity_trust = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow", Principal = { Service = "pods.eks.amazonaws.com" }
      Action = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}
resource "aws_iam_role" "ebs" {
  count              = var.existing_ebs_role_arn == null ? 1 : 0
  name               = "${var.cluster_name}-ebs-csi"
  assume_role_policy = local.pod_identity_trust
}
resource "aws_iam_role_policy_attachment" "ebs" {
  count      = var.existing_ebs_role_arn == null ? 1 : 0
  role       = aws_iam_role.ebs[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}
resource "aws_eks_pod_identity_association" "ebs" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"
  role_arn        = local.ebs_role_arn
}
data "aws_eks_addon_version" "ebs" {
  addon_name         = "aws-ebs-csi-driver"
  kubernetes_version = var.kubernetes_version
  most_recent        = true
}
resource "aws_eks_addon" "ebs" {
  cluster_name  = aws_eks_cluster.this.name
  addon_name    = "aws-ebs-csi-driver"
  addon_version = data.aws_eks_addon_version.ebs.version
  depends_on    = [aws_eks_node_group.this, aws_iam_role_policy_attachment.ebs, aws_eks_pod_identity_association.ebs, aws_eks_addon.this]
}
resource "aws_iam_role" "jenkins_agent" {
  count              = var.ecr_token_auth ? 0 : 1
  name               = "${var.cluster_name}-jenkins-agent"
  assume_role_policy = local.pod_identity_trust
}
resource "aws_iam_role_policy" "jenkins_ecr" {
  count = var.ecr_token_auth ? 0 : 1
  name  = "ecr-push"
  role  = aws_iam_role.jenkins_agent[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["ecr:GetAuthorizationToken"], Resource = "*" },
      {
        Effect = "Allow", Resource = var.ecr_repository_arn
        Action = ["ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart", "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:DescribeImages"]
      }
    ]
  })
}
resource "aws_eks_pod_identity_association" "jenkins_agent" {
  count           = var.ecr_token_auth ? 0 : 1
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "jenkins"
  service_account = "jenkins-agent"
  role_arn        = aws_iam_role.jenkins_agent[0].arn
}
