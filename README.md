# Доклад о выполнении лабараторной работы.

## Ресурсы

Выбран  Yandex Cloud как поставщик облачной VM. cloud.ru квоту до 0 срезали у меня по vCPU, SSD. Поддержки долго ждать.
Использована маленькая VM для экономии ресурсов.

## Стек

Использован Packer для сборки образа VM с зависимостями.
Использован Ansible для воспроизводимости установки. и конфигурации.
Не используем Terraform: Ansible позволяет управлять инфраструктурой и дальше выполнять deploy. Сама инфраструктура в лабе простая - 1 VM.

## Реализация

Packer использует HCL файлы для конфигурации.
Ресурсы удалены после выполнения лабараторной.

<details>
<summary>Подробности</summary>

# Практическая работа №13. Packer и Ansible

Pavel Usatov, AMI 232C

Платформа — Yandex Cloud Compute. Packer создаёт временную ВМ с Ubuntu 24.04 LTS. Ansible устанавливает Flask и Gunicorn, копирует приложение и unit systemd, настраивает Nginx и проверяет его конфигурацию. Перед созданием образа Packer очищает состояние cloud-init и временные SSH-ключи.

Второй playbook создаёт ВМ из указанного образа и по SSH запускает службы из образа. Nginx принимает запросы на порту 80 и проксирует их к Gunicorn на `127.0.0.1:8000`.

## Шаг 1. Сборка образа

Нужны Packer, Ansible Core, jq, авторизованный `yc`, каталог и подсеть Yandex Cloud. В зоне подсети должны быть доступны 2 vCPU, 2 ГБ RAM и 10 ГБ SSD. Для временной и итоговой ВМ используется одна группа безопасности с входящими TCP 22 с адреса запускающего playbook, TCP 80 и исходящим трафиком.

Пример создания группы безопасности в выбранной сети. Подставьте адрес, с которого подключаетесь по SSH.

```bash
export YC_FOLDER_ID='<ID каталога>'
export LAB_SUBNET_ID='<ID подсети в ru-central1-a>'
export LAB_NETWORK_ID='<ID сети подсети>'
export LAB_SSH_CIDR='<ваш публичный IPv4>/32'
mkdir -p .lab

yc vpc security-group create --folder-id "$YC_FOLDER_ID" \
  --network-id "$LAB_NETWORK_ID" --name lab13-ami-usatov-sg \
  --labels lab=lab13-ami-usatov \
  --rule "direction=ingress,protocol=tcp,port=22,v4-cidrs=[$LAB_SSH_CIDR]" \
  --rule 'direction=ingress,protocol=tcp,port=80,v4-cidrs=[0.0.0.0/0]' \
  --rule 'direction=egress,protocol=any,port=any,v4-cidrs=[0.0.0.0/0]' \
  --format json > .lab/yandex-sg.json

export LAB_SG_ID="$(jq -er .id .lab/yandex-sg.json)"
export YC_TOKEN="$(yc iam create-token)"
packer init .
packer validate -var "subnet_id=$LAB_SUBNET_ID" -var "security_group_id=$LAB_SG_ID" .
packer build -var "subnet_id=$LAB_SUBNET_ID" -var "security_group_id=$LAB_SG_ID" .
unset YC_TOKEN
```

Packer печатает идентификатор образа в конце сборки и удаляет временную ВМ и её диск.

## Шаг 2. Создание ВМ и запуск приложения

```bash
ssh-keygen -t ed25519 -N '' -f .lab/deploy
cp ansible/vars.example.yml .lab/vars.yml
```

Укажите в `.lab/vars.yml` каталог, подсеть, группу безопасности и `image_id` из вывода Packer. Выберите ту же зону, в которой находится подсеть. Затем выполните команды из корня репозитория.

```bash
ansible-playbook -i ansible/inventory.yml ansible/deploy.yml -e @.lab/vars.yml
```

Playbook сверяет `source_image_id` загрузочного диска в API через `yc compute disk get`. Вывод содержит ID ВМ, ID исходного образа и публичный IP.

## Шаг 3. Проверка

Отправьте HTTP-запрос на адрес из вывода playbook. Затем повторите обычный запуск и проверьте работу после перезагрузки.

```bash
curl -i "http://<публичный IP>/"
ansible-playbook -i ansible/inventory.yml ansible/deploy.yml -e @.lab/vars.yml
ansible-playbook -i ansible/inventory.yml ansible/deploy.yml -e @.lab/vars.yml \
  -e '{"lab_reboot":true}'
```

При повторном запуске playbook использует существующую ВМ с тем же именем и образом. При проверке с перезагрузкой playbook включает службы перед перезагрузкой и после неё проверяет статусы systemd и HTTP-ответ.

## Результат проверки

Образ, собранный для работы, — `fd86ds631e9qhqoqa935` (`lab13-ami-usatov-20261213112526`). В [журнале проверки](evidence/verification.md) приведены вывод сборки, идентификатор загрузочного образа, проверка HTTP и результаты повторного запуска и перезагрузки. Для нового развёртывания соберите образ и укажите полученный ID.

## Удаление ресурсов

После проверки удалите ВМ, затем образ и созданную для лабы группу безопасности. Загрузочный диск итоговой ВМ создаётся с `auto-delete=true`. Публичный IP назначается динамически.

```bash
yc compute instance delete --id '<ID итоговой ВМ>'
yc compute image delete --id '<ID образа Packer>'
yc vpc security-group delete --id "$LAB_SG_ID"
```

</details>
