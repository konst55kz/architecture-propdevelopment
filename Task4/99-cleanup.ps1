# Удаляет созданные роли, привязки, пользователей и namespace
param([string]$Cluster = "minikube")
$ErrorActionPreference = "Continue"
$Label = "app.kubernetes.io/part-of=propdev-rbac"

kubectl delete rolebindings -A -l $Label
kubectl delete clusterrolebindings -l $Label
kubectl delete clusterroles -l $Label
kubectl delete namespace sales tenant smart-home finance data security --ignore-not-found

$users = "anna.analyst", "oleg.ops", "sergey.sales-dev", "tanya.tenant-devops",
         "max.smarthome-dev", "nikita.smarthome-devops", "fedor.finance-devops", "irina.security"
foreach ($u in $users) {
    kubectl delete csr $u --ignore-not-found
    kubectl config delete-context "$u@$Cluster" 2>$null | Out-Null
    kubectl config delete-user $u 2>$null | Out-Null
}

Remove-Item -Recurse -Force (Join-Path $PSScriptRoot "users") -ErrorAction SilentlyContinue
