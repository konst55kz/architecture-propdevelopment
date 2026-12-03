# Создаёт namespace по доменам компании и помечает их классом данных
$ErrorActionPreference = "Continue"

$namespaces = [ordered]@{
    "sales"      = "confidential"
    "tenant"     = "confidential"
    "smart-home" = "secret"
    "finance"    = "secret"
    "data"       = "confidential"
    "security"   = "secret"
}

foreach ($ns in $namespaces.Keys) {
    kubectl create namespace $ns --dry-run=client -o yaml | kubectl apply -f -
    kubectl label namespace $ns "domain=$ns" "data-class=$($namespaces[$ns])" "owner=propdevelopment" --overwrite | Out-Null
}

kubectl get namespaces -L domain,data-class
