# Проверяет права групп через kubectl auth can-i (выполнять под администратором minikube)
$ErrorActionPreference = "Continue"
$script:pass = 0
$script:fail = 0

function Check($user, $group, $expected, $verb, $resource, $ns = "") {
    $res = $resource; $sub = ""
    if ($resource -like "*/*") { $res, $sub = $resource -split "/", 2 }

    $kargs = @("auth", "can-i", $verb, $res, "--as=$user", "--as-group=$group")
    if ($sub) { $kargs += "--subresource=$sub" }
    if ($ns)  { $kargs += @("-n", $ns) } else { $kargs += "--all-namespaces" }

    $got = (& kubectl @kargs 2>$null | Select-Object -First 1)
    if ($got) { $got = $got.Trim() }
    $scope = if ($ns) { $ns } else { "*" }
    $line = "{0,-24} {1,-7} {2,-22} {3,-11} -> {4}" -f $user, $verb, $resource, $scope, $got

    if ($got -eq $expected) {
        Write-Host "OK    $line" -ForegroundColor Green; $script:pass++
    } else {
        Write-Host "FAIL  $line (ожидалось $expected)" -ForegroundColor Red; $script:fail++
    }
}

Write-Host "== Только просмотр"
Check anna.analyst propdev:viewers yes list pods
Check anna.analyst propdev:viewers yes list nodes
Check anna.analyst propdev:viewers no  get  secrets sales
Check anna.analyst propdev:viewers no  create deployments sales

Write-Host "== Настройка кластера"
Check oleg.ops propdev:cluster-operators yes create namespaces
Check oleg.ops propdev:cluster-operators yes patch  nodes
Check oleg.ops propdev:cluster-operators yes create networkpolicies tenant
Check oleg.ops propdev:cluster-operators no  get    secrets finance
Check oleg.ops propdev:cluster-operators no  create clusterrolebindings

Write-Host "== Разработчик продаж"
Check sergey.sales-dev propdev:sales-developers yes create deployments sales
Check sergey.sales-dev propdev:sales-developers no  get    secrets sales
Check sergey.sales-dev propdev:sales-developers no  create pods/exec sales
Check sergey.sales-dev propdev:sales-developers no  list   pods finance

Write-Host "== DevOps ЖКУ"
Check tanya.tenant-devops propdev:tenant-devops yes get    secrets tenant
Check tanya.tenant-devops propdev:tenant-devops yes create pods/exec tenant
Check tanya.tenant-devops propdev:tenant-devops no  get    secrets smart-home
Check tanya.tenant-devops propdev:tenant-devops no  create rolebindings tenant

Write-Host "== Разработчик «Умного дома»"
Check max.smarthome-dev propdev:smart-home-developers yes list   pods smart-home
Check max.smarthome-dev propdev:smart-home-developers no  create deployments smart-home
Check max.smarthome-dev propdev:smart-home-developers no  get    secrets smart-home

Write-Host "== DevOps «Умного дома»"
Check nikita.smarthome-devops propdev:smart-home-devops yes create deployments smart-home
Check nikita.smarthome-devops propdev:smart-home-devops yes get    secrets smart-home
Check nikita.smarthome-devops propdev:smart-home-devops no  get    secrets tenant

Write-Host "== DevOps финансов"
Check fedor.finance-devops propdev:finance-devops yes get  secrets finance
Check fedor.finance-devops propdev:finance-devops no  list pods sales

Write-Host "== Специалист по ИБ (привилегированная группа)"
Check irina.security propdev:security-admins yes get    secrets
Check irina.security propdev:security-admins yes create clusterrolebindings
Check irina.security propdev:security-admins no  create deployments sales

Write-Host ""
$color = if ($script:fail -eq 0) { "Green" } else { "Red" }
Write-Host "Итого: OK=$($script:pass) FAIL=$($script:fail)" -ForegroundColor $color
