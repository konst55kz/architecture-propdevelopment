# Привязывает роли к группам пользователей
$ErrorActionPreference = "Continue"
$Label = "app.kubernetes.io/part-of=propdev-rbac"

function Bind-Cluster($name, $role, $group) {
    kubectl create clusterrolebinding $name --clusterrole=$role --group=$group --dry-run=client -o yaml | kubectl apply -f -
    kubectl label clusterrolebinding $name $Label --overwrite | Out-Null
}

function Bind-Namespace($ns, $name, $role, $group) {
    kubectl create rolebinding $name -n $ns --clusterrole=$role --group=$group --dry-run=client -o yaml | kubectl apply -f -
    kubectl label rolebinding $name -n $ns $Label --overwrite | Out-Null
}

# --- Роли на весь кластер ---
Bind-Cluster "propdev-viewers"           "propdev-viewer"           "propdev:viewers"
Bind-Cluster "propdev-cluster-operators" "propdev-cluster-operator" "propdev:cluster-operators"
Bind-Cluster "propdev-security-admins"   "propdev-security-admin"   "propdev:security-admins"
# Аварийный доступ: группа пустая, пользователя добавляют временно по заявке
Bind-Cluster "propdev-break-glass"       "cluster-admin"            "propdev:break-glass"

# --- Доменные роли (по организационной структуре) ---
foreach ($ns in "sales", "tenant", "finance", "data") {
    Bind-Namespace $ns "$ns-developers" "propdev-ns-developer" "propdev:$ns-developers"
    Bind-Namespace $ns "$ns-devops"     "propdev-ns-devops"    "propdev:$ns-devops"
}

# «Умный дом»: разработчики только читают, деплоит DevOps домена
Bind-Namespace "smart-home" "smart-home-developers" "propdev-ns-reader" "propdev:smart-home-developers"
Bind-Namespace "smart-home" "smart-home-devops"     "propdev-ns-devops" "propdev:smart-home-devops"

# Платформа ИБ (Keycloak, Vault): только специалисты ИБ, отдельных доменных групп нет

kubectl get clusterrolebindings -l $Label
kubectl get rolebindings -A -l $Label
