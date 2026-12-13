# Проверка лабы №13 в Yandex Cloud

13 декабря 2026 года, зона `ru-central1-a`.

## Шаг 1. Сборка образа

Вывод `packer build`.

```text
==> yandex.ubuntu: Using as source image: fd8n24anq74mi1p5ln3h (name: "ubuntu-24-04-lts-v20261207", family: "ubuntu-2404-lts")
==> yandex.ubuntu: default                    : ok=10   changed=8    unreachable=0    failed=0    skipped=0    rescued=0    ignored=0
==> yandex.ubuntu: Instance has been deleted!
==> yandex.ubuntu: Disk has been deleted!
--> yandex.ubuntu: A disk image was created: lab13-ami-usatov-20261213112526 (id: fd86ds631e9qhqoqa935) with family name lab13-ami-usatov-ubuntu2404
```

## Шаг 2. Создание ВМ и запуск приложения

В первом запуске Ansible создал ВМ. При подключении по SSH первый публичный IP не отдавал ответ. После замены динамического IP Ansible продолжил работу с той же ВМ и загрузочным диском. Выдержки из двух запусков.

```text
TASK [Create the VM and its boot disk from the Packer image]
changed: [localhost]
"msg": "VM lab13-ami-usatov-app (fhmqdmma43hvod4hac5v), boot image fd86ds631e9qhqoqa935, IP 84.201.174.240"
changed: [lab13-ami-usatov-app] => (item=lab13-flask.service)
changed: [lab13-ami-usatov-app] => (item=nginx.service)
```

API Yandex Cloud подтвердил источник загрузочного диска.

```text
VM ID:           fhmqdmma43hvod4hac5v
Boot disk ID:    fhmjfa5mc5gbum5j5hd9
source_image_id: fd86ds631e9qhqoqa935
auto_delete:     true
```

## Шаг 3. Проверка повторного запуска и перезагрузки

Повторный запуск playbook показал `changed=0` на управляющем хосте и ВМ. Число ВМ лабы до и после запуска — 1 и 1. ID ВМ сохранился.

```text
lab13-ami-usatov-app       : ok=8    changed=0    unreachable=0    failed=0    skipped=1    rescued=0    ignored=0
localhost                  : ok=11   changed=0    unreachable=0    failed=0    skipped=2    rescued=0    ignored=0
```

Для проверки автозапуска playbook перезагрузил ВМ. ID загрузки поменялся с `c1909657-43dd-47d5-ad8f-5ca9bff8c176` на `f748dafb-002d-4342-9432-af5133403876`. Службы Flask и Nginx после загрузки были активны и включены.

```json
{
  "boot_id": "f748dafb-002d-4342-9432-af5133403876",
  "enabled": [
    "enabled",
    "enabled"
  ],
  "http_status": 200,
  "nginx": "nginx/1.24.0 (Ubuntu)",
  "os": "Ubuntu 24.04.5 LTS",
  "services": [
    "active",
    "active"
  ]
}
```

Фактический ответ `curl -i http://89.169.155.42/` после перезагрузки.

```http
HTTP/1.1 200 OK
Server: nginx/1.24.0 (Ubuntu)
Date: Sun, 13 Dec 2026 11:34:58 GMT
Content-Type: text/html; charset=utf-8
Content-Length: 52
Connection: keep-alive

<h1>Cloud Lab 13</h1><p>Pavel Usatov · AMI 232C</p>
```

## Очистка

Проверил списки ресурсов через `yc`. ВМ, её загрузочный диск, образ и группа безопасности лабы удалены. Динамический публичный IP освобождён при удалении ВМ.
