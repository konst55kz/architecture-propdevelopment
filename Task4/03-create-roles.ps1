# Создаёт роли PropDevelopment (описание ролей — в ..\roles.yaml)
$ErrorActionPreference = "Stop"

$rolesFile = Join-Path $PSScriptRoot "..\roles.yaml"
if (-not (Test-Path $rolesFile)) { $rolesFile = Join-Path $PSScriptRoot "roles.yaml" }

kubectl apply -f $rolesFile
kubectl get clusterroles -l app.kubernetes.io/part-of=propdev-rbac
