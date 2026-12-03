# Задание 5. Управление трафиком внутри кластера Kubernetes

## Решение

В namespace разворачиваются четыре сервиса на Nginx. У каждого есть метка-роль: `front-end`, `back-end-api`, `admin-front-end`, `admin-back-end-api`.

Сетевые политики в файле `non-admin-api-allow.yaml` работают по принципу «запрещено всё, что не разрешено»:

1. `default-deny-ingress` запрещает весь входящий трафик ко всем подам namespace.
2. `back-end-api-allow-from-front-end` и `front-end-allow-from-back-end-api` разрешают трафик в обе стороны между `front-end` и `back-end-api`.
3. `admin-back-end-api-allow-from-admin-front-end` и `admin-front-end-allow-from-admin-back-end-api` разрешают трафик в обе стороны между `admin-front-end` и `admin-back-end-api`.

В результате административные сервисы изолированы от пользовательских и от любых других подов.

| Откуда \ Куда | front-end | back-end-api | admin-front-end | admin-back-end-api |
|---|---|---|---|---|
| front-end | — | ✅ | ❌ | ❌ |
| back-end-api | ✅ | — | ❌ | ❌ |
| admin-front-end | ❌ | ❌ | — | ✅ |
| admin-back-end-api | ❌ | ❌ | ✅ | — |
| другой под | ❌ | ❌ | ❌ | ❌ |

## Команды

### 1. Запуск кластера

```
minikube start
```

Запускает Minikube.

### 2. Развёртывание сервисов

```
kubectl run front-end-app --image=nginx --labels role=front-end --expose --port 80
kubectl run back-end-api-app --image=nginx --labels role=back-end-api --expose --port 80
kubectl run admin-front-end-app --image=nginx --labels role=admin-front-end --expose --port 80
kubectl run admin-back-end-api-app --image=nginx --labels role=admin-back-end-api --expose --port 80
```

Каждая команда создаёт под с образом Nginx и одноимённый Service:

- `--image=nginx` — образ контейнера;
- `--labels role=...` — метка-роль, по которой сетевые политики выбирают поды;
- `--expose --port 80` — создаёт Service на порту 80, чтобы к поду можно было обращаться по имени (например, `http://back-end-api-app`).

```
kubectl get pods --show-labels
```

Показывает поды и их метки — проверка, что все четыре сервиса запущены и метки назначены правильно.

### 3. Применение сетевых политик

```
kubectl apply -f non-admin-api-allow.yaml
```

Создаёт в кластере пять сетевых политик из файла.

```
kubectl get networkpolicy
```

Показывает список применённых политик и поды, к которым каждая относится.

### 4. Проверка трафика

Проверка выполняется из временного пода `alpine`. Сетевые политики выбирают поды по метке, поэтому тестовый под с меткой `role=front-end` получает те же сетевые права, что и сам `front-end`.

Параметры команды `kubectl run`:

- `--rm` — удалить под после выхода;
- `-i -t` — интерактивная консоль;
- `--image=alpine` — лёгкий образ, в котором есть `wget`;
- `--labels role=...` — роль, от имени которой проверяем доступ;
- `-- sh` — запустить оболочку внутри пода.

Команда `wget -qO- --timeout=2 http://<сервис>` выполняет запрос к сервису: `-q` — без служебного вывода, `-O-` — вывести ответ в консоль, `--timeout=2` — ждать не больше 2 секунд. Если доступ разрешён, выводится HTML-страница Nginx. Если запрещён — `wget: download timed out`.

**Пользовательская пара:** под с ролью `front-end` получает доступ к `back-end-api`, но не к административному API.

```
kubectl run test-1 --rm -i -t --image=alpine --labels role=front-end -- sh
/ # wget -qO- --timeout=2 http://back-end-api-app          # ответ Nginx — разрешено
/ # wget -qO- --timeout=2 http://admin-back-end-api-app    # timeout — запрещено
/ # exit
```

**Административная пара:** под с ролью `admin-front-end` получает доступ к `admin-back-end-api`, но не к пользовательскому API.

```
kubectl run test-2 --rm -i -t --image=alpine --labels role=admin-front-end -- sh
/ # wget -qO- --timeout=2 http://admin-back-end-api-app    # ответ Nginx — разрешено
/ # wget -qO- --timeout=2 http://back-end-api-app          # timeout — запрещено
/ # exit
```

**Посторонний под:** под без метки не получает доступ ни к одному сервису — срабатывает `default-deny-ingress`.

```
kubectl run test-3 --rm -i -t --image=alpine -- sh
/ # wget -qO- --timeout=2 http://back-end-api-app          # timeout — запрещено
/ # wget -qO- --timeout=2 http://admin-back-end-api-app    # timeout — запрещено
/ # exit
```

Проверено на кластере Minikube с kindnet: политики применяются, разрешённый трафик проходит, запрещённый блокируется.
