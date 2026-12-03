# Запуск в PowerShell (Windows)

## Установка (один раз)

```powershell
winget install Kubernetes.minikube Kubernetes.kubectl Microsoft.PowerShell
```

Также нужен запущенный **Docker Desktop**. После установки перезапустите окно терминала.

Скрипты работают в PowerShell 7 (`pwsh`). В Windows PowerShell 5.1 тоже работают, если установлен Git for Windows: openssl берётся из него.

Если Windows блокирует запуск скриптов, выполните один раз:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
Get-ChildItem *.ps1 | Unblock-File
```

## Запуск

```powershell
.\00-start-minikube.ps1
.\01-create-namespaces.ps1
.\02-create-users.ps1
.\03-create-roles.ps1
.\04-bind-roles.ps1
.\05-check-access.ps1
```

В конце должно быть `Итого: OK=28 FAIL=0`.

Проверка вручную под пользователем:

```powershell
kubectl config use-context anna.analyst@minikube
kubectl get pods -A            # сработает
kubectl get secrets -n sales   # Forbidden
kubectl config use-context minikube
```

Удалить всё созданное: `.\99-cleanup.ps1`.
