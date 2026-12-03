# Создаёт пользователей: ключ -> CSR -> подпись через Kubernetes CSR API -> kubeconfig-контекст
# Группа пользователя задаётся полем O= в сертификате.
# Ключи генерируются средствами .NET (нужен PowerShell 7+) или через openssl, если он установлен.
param([string]$Cluster = "minikube")
$ErrorActionPreference = "Continue"

$OutDir = Join-Path $PSScriptRoot "users"
$ExpirationSeconds = 30 * 24 * 3600   # 30 дней
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$users = [ordered]@{
    "anna.analyst"            = "propdev:viewers"
    "oleg.ops"                = "propdev:cluster-operators"
    "sergey.sales-dev"        = "propdev:sales-developers"
    "tanya.tenant-devops"     = "propdev:tenant-devops"
    "max.smarthome-dev"       = "propdev:smart-home-developers"
    "nikita.smarthome-devops" = "propdev:smart-home-devops"
    "fedor.finance-devops"    = "propdev:finance-devops"
    "irina.security"          = "propdev:security-admins"
}

function ConvertTo-Pem([byte[]]$bytes, [string]$label) {
    $b64 = [Convert]::ToBase64String($bytes)
    $lines = for ($i = 0; $i -lt $b64.Length; $i += 64) { $b64.Substring($i, [Math]::Min(64, $b64.Length - $i)) }
    "-----BEGIN $label-----`n" + ($lines -join "`n") + "`n-----END $label-----`n"
}

$useDotNet = $PSVersionTable.PSVersion.Major -ge 7
$openssl = Get-Command openssl -ErrorAction SilentlyContinue
if (-not $openssl -and (Test-Path "C:\Program Files\Git\usr\bin\openssl.exe")) {
    $openssl = "C:\Program Files\Git\usr\bin\openssl.exe"
}
if (-not $useDotNet -and -not $openssl) {
    throw "Нужен PowerShell 7 (winget install Microsoft.PowerShell) или openssl (входит в Git for Windows)"
}

foreach ($user in $users.Keys) {
    $group = $users[$user]
    $keyPath = Join-Path $OutDir "$user.key"
    $csrPath = Join-Path $OutDir "$user.csr"
    $crtPath = Join-Path $OutDir "$user.crt"
    Write-Host "==> $user ($group)" -ForegroundColor Cyan

    if ($useDotNet) {
        $rsa = [System.Security.Cryptography.RSA]::Create(2048)
        $subject = [System.Security.Cryptography.X509Certificates.X500DistinguishedName]::new("CN=$user, O=$group")
        $req = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new(
            $subject, $rsa,
            [System.Security.Cryptography.HashAlgorithmName]::SHA256,
            [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
        [IO.File]::WriteAllText($keyPath, (ConvertTo-Pem $rsa.ExportPkcs8PrivateKey() "PRIVATE KEY"))
        [IO.File]::WriteAllText($csrPath, (ConvertTo-Pem $req.CreateSigningRequest() "CERTIFICATE REQUEST"))
    } else {
        & $openssl genrsa -out $keyPath 2048 2>$null
        & $openssl req -new -key $keyPath -out $csrPath -subj "/CN=$user/O=$group"
    }

    $csrB64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($csrPath))
    kubectl delete csr $user --ignore-not-found | Out-Null

    @"
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: $user
spec:
  request: $csrB64
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: $ExpirationSeconds
  usages:
    - client auth
"@ | kubectl apply -f -

    kubectl certificate approve $user | Out-Null

    $cert = ""
    for ($i = 0; $i -lt 20 -and -not $cert; $i++) {
        $cert = kubectl get csr $user -o jsonpath='{.status.certificate}'
        if (-not $cert) { Start-Sleep -Seconds 1 }
    }
    if (-not $cert) { Write-Warning "Сертификат для $user не выпущен"; continue }
    [IO.File]::WriteAllBytes($crtPath, [Convert]::FromBase64String($cert))

    kubectl config set-credentials $user --client-certificate="$crtPath" --client-key="$keyPath" --embed-certs=true | Out-Null
    kubectl config set-context "$user@$Cluster" --cluster=$Cluster --user=$user | Out-Null
}

Write-Host "Готово. Контексты: kubectl config get-contexts" -ForegroundColor Green
