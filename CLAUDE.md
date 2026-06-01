# Kubernetes Cluster Lab

Учебный проект: создание и управление кластером Kubernetes с Kubespray.

## Стек

- **Гипервизор:** KVM/libvirt + Vagrant
- **ОС нод:** Rocky Linux 10
- **K8s:** Kubespray (Ansible playbooks)
- **Управление:** Ansible, kubectl
- **Инфраструктура:** DNS (dnsmasq), NFS (nfs-subdir-external-provisioner), Docker

## Структура проекта

- `Vagrantfile` — конфигурация нод (ресурсы, сеть, провижининг)
- `profile.sh` — скрипт базовой настройки ОС каждой ноды
- `inventory.ini` — Ansible инвентарь (K8s кластер + NFS)
- `kubespray/` — подмодуль Kubespray

## Команды

```bash
# Запуск стенда
bash start.sh              # поднять всё (сеть + infra + K8s ноды)
bash stop.sh               # остановить все ВМ

# Отдельные ВМ
vagrant ssh infra          # DNS, NFS, Docker
vagrant ssh cp1            # control plane
vagrant ssh w1             # worker
vagrant halt
vagrant destroy -f

# Развертывание K8s (после bash start.sh)
cd kubespray
ansible-playbook -i ../inventory.ini cluster.yml

# Работа с кластером
kubectl get nodes
kubectl get pods -A
kubectl get pv,pvc
```

## Доступ к кластеру

- **Infra:** 192.168.218.10 (DNS, NFS, Docker)
- **Control-plane:** cp1-3 (192.168.218.141–143)
- **Workers:** w1-2 (192.168.218.144–145)
- **Сеть:** 192.168.218.0/24 (local.lan)

Скопировать kubeconfig:
```bash
mkdir -p ~/.kube
ssh -i .vagrant/machines/cp1/libvirt/private_key vagrant@192.168.218.141 \
    "sudo cat /etc/kubernetes/admin.conf" > ~/.kube/config
```
