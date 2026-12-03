# Поднимает пустой Minikube с включённым RBAC
param([string]$MinikubeProfile = "minikube")
$ErrorActionPreference = "Stop"

minikube start -p $MinikubeProfile --driver=docker --extra-config=apiserver.authorization-mode=Node,RBAC
if ($LASTEXITCODE -ne 0) { throw "Minikube не запустился" }

kubectl config use-context $MinikubeProfile
kubectl get nodes
Write-Host "Minikube запущен, контекст: $MinikubeProfile" -ForegroundColor Green
