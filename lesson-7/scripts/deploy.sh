#!/usr/bin/env bash
# Run from lesson-7 after Terraform apply, in Linux / WSL / AWS CloudShell.
set -euo pipefail
export AWS_REGION="${AWS_REGION:-us-west-2}"
repository=$(terraform output -raw ecr_repository_url)
cluster=$(terraform output -raw cluster_name)
tag=$(git rev-parse --short=12 HEAD)
aws eks update-kubeconfig --region "$AWS_REGION" --name "$cluster"
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "${repository%%/*}"
if ! aws ecr describe-images --repository-name "${repository#*/}" --image-ids "imageTag=$tag" --region "$AWS_REGION" >/dev/null 2>&1; then
  docker build --platform linux/amd64 -t "$repository:$tag" ..
  docker push "$repository:$tag"
fi
python3 scripts/create-secret.py
helm upgrade --install notes charts/django-app --namespace lesson-7 \
  --set-string image.repository="$repository" --set-string image.tag="$tag" \
  --wait --timeout 15m
kubectl get deployment,service,hpa,configmap,pods -n lesson-7
