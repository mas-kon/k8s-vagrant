# Kubernetes Cluster Lab

Учебный проект: создание и обслуживание кластера Kubernetes на Rocky Linux 10 с Kubespray.

**Цель:** практика в развертывании, конфигурировании и управлении K8s кластером, работа с хранилищем (NFS), Ansible, DNS.

## Топология кластера

| Нода  | IP              | Роль             | CPU | RAM  | Диск |
|-------|-----------------|------------------|-----|------|------|
| infra | 192.168.218.10  | DNS, NFS, Docker | 2   | 4 GB | 32G  |
| cp1   | 192.168.218.141 | Control Plane    | 4   | 6 GB | 32G  |
| cp2   | 192.168.218.142 | Control Plane    | 4   | 6 GB | 32G  |
| cp3   | 192.168.218.143 | Control Plane    | 4   | 6 GB | 32G  |
| w1    | 192.168.218.144 | Worker           | 4   | 6 GB | 32G  |
| w2    | 192.168.218.145 | Worker           | 4   | 6 GB | 32G  |

**ОС:** Rocky Linux 10 (cloud-image)

**Сеть:** `k8s-net`, 192.168.218.0/24, DNS зона `local.lan`, DHCP с резервированными IP.

## Требования к хосту

- **Виртуализация:** включена поддержка KVM (`kvm-ok`)
- **Vagrant:** установлен с провайдером libvirt
- **libvirt/KVM:** установлены и запущены
- **Ресурсы:** минимум 32 GB RAM для комфортной работы всех нод
- **Ansible:** для управления нодами и развертывания K8s

## Установка зависимостей

### Vagrant и KVM (Ubuntu/Debian)

```bash
# Установка KVM и libvirt
sudo apt update
sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients \
    bridge-utils virt-manager cpu-checker

# Проверить поддержку аппаратной виртуализации
kvm-ok
# Ожидаемый вывод: "KVM acceleration can be used"

# Добавить пользователя в группы
sudo usermod -aG libvirt,kvm $USER
newgrp libvirt   # применить без перелогина

# Запустить libvirtd
sudo systemctl enable --now libvirtd
```

### Vagrant

```bash
# Добавить репозиторий HashiCorp
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor \
    -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
    https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
    | sudo tee /etc/apt/sources.list.d/hashicorp.list

# Установить Vagrant
sudo apt update && sudo apt install -y vagrant
```

### Плагин Vagrant для libvirt

```bash
# Нужны dev-зависимости для сборки gem
sudo apt install -y ruby-dev libvirt-dev pkg-config gcc make

# Установить плагин
vagrant plugin install vagrant-libvirt
```

### Kubespray

```bash
git clone https://github.com/kubernetes-sigs/kubespray.git
cp -r kubespray/inventory/sample kubespray/inventory/mycluster
cp inventory.ini kubespray/inventory/mycluster/inventory.ini
cd kubespray
```

## Развертывание кластера

### Шаг 1: Поднять виртуальные машины

```bash
bash start.sh
```

Это займет 20–30 минут. Скрипт:
- Создаст libvirt сеть 192.168.218.0/24 (k8s-net)
- Поднимет infra ВМ с dnsmasq, NFS, Docker
- Подождёт, пока DNS станет доступен
- Поднимет 5 K8s нод (cp1-3, w1-2) с DNS настройкой

После завершения все ВМ будут готовы к развёртыванию Kubernetes.

### Шаг 2: Развернуть Kubernetes

```bash
cd kubespray
ansible-playbook -i ../inventory.ini cluster.yml
```

Это займет 15–25 минут. Playbook:
- Установит Kubernetes компоненты (kubelet, kube-proxy, etcd, etc.)
- Настроит control-plane ноды (cp1-3)
- Присоединит worker ноды (w1-2) к кластеру
- Установит CNI (Calico)
- Использует dnsmasq на infra для разрешения имён

### Шаг 3: Проверить статус

```bash
# Скопировать kubeconfig
mkdir -p ~/.kube
ssh -i .vagrant/machines/cp1/libvirt/private_key vagrant@192.168.218.141 \
    "sudo cat /etc/kubernetes/admin.conf" > ~/.kube/config

# Проверить ноды
kubectl get nodes

# Ожидаемый результат: все ноды со статусом Ready
```

## NFS Хранилище

### Назначение

NFS сервер на infra ВМ (192.168.218.10) предоставляет общее хранилище для PersistentVolume в Kubernetes.

### Автоматическая настройка

NFS инфраструктура настраивается автоматически во время `bash start.sh`:
- **На infra (192.168.218.10):** установлен и запущен nfs-kernel-server, экспортируется `/srv/nfs` и `/srv/nfs/data`
- **Клиентская поддержка:** автоматически доступна на всех K8s нодах (встроена в Rocky Linux)

Проверка:
```bash
# NFS сервер работает
vagrant ssh infra -c "sudo systemctl status nfs-server"

# Экспорт активен
vagrant ssh infra -c "sudo exportfs -v"

# Тест монтирования с worker
vagrant ssh w1 -c "sudo mount -t nfs 192.168.218.10:/srv/nfs /mnt && ls /mnt && sudo umount /mnt"
```

### Установка NFS Provisioner через Helm

#### 1. Установить Helm

```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

#### 2. Добавить репозиторий

```bash
helm repo add nfs-subdir-external-provisioner \
    https://kubernetes-sigs.github.io/nfs-subdir-external-provisioner/
helm repo update
```

#### 3. Установить provisioner

```bash
helm install nfs-provisioner \
  nfs-subdir-external-provisioner/nfs-subdir-external-provisioner \
  --namespace nfs-provisioner \
  --create-namespace \
  --set nfs.server=192.168.218.10 \
  --set nfs.path=/srv/nfs/data \
  --set storageClass.name=nfs
```

#### 4. Проверить установку

```bash
kubectl get pods -n nfs-provisioner
kubectl get storageclass
```

### Использование в K8s

#### Создать PersistentVolumeClaim

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: my-pvc
spec:
  accessModes:
    - ReadWriteMany
  storageClassName: nfs
  resources:
    requests:
      storage: 10Gi
```

Применить:
```bash
kubectl apply -f my-pvc.yaml
```

#### Использовать PVC в Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: test-pod
spec:
  containers:
  - name: app
    image: nginx
    volumeMounts:
    - mountPath: /data
      name: storage
  volumes:
  - name: storage
    persistentVolumeClaim:
      claimName: my-pvc
```

## Управление кластером

### Основные команды

```bash
# Ноды
kubectl get nodes
kubectl describe node control-plane

# Поды
kubectl get pods -A
kubectl logs -n default pod-name

# Хранилище
kubectl get pv
kubectl get pvc
kubectl get storageclass

# Services и Ingress
kubectl get svc -A
kubectl get ingress -A
```

### SSH доступ к нодам

```bash
vagrant ssh cp1        # control-plane 1
vagrant ssh cp2        # control-plane 2
vagrant ssh cp3        # control-plane 3
vagrant ssh w1         # worker 1
vagrant ssh w2         # worker 2
vagrant ssh infra      # DNS, NFS, Docker
```

## Troubleshooting

### Стенд не поднялся

**Проверить статус ВМ:**
```bash
vagrant status
```

**Если какая-то ВМ не запустилась:**
```bash
vagrant up cp1  # поднять конкретную ВМ
```

### Проблема с DNS на К8s нодах

**Проверить, что infra работает:**
```bash
vagrant ssh infra -c "sudo systemctl status dnsmasq"
```

**Проверить конфиг DNS:**
```bash
vagrant ssh cp1 -c "cat /etc/resolv.conf"
```

**Тест разрешения имён:**
```bash
vagrant ssh cp1 -c "getent hosts cp1.local.lan"
```

### Проблема с NFS

**На infra:**
```bash
vagrant ssh infra
sudo systemctl status nfs-server
sudo exportfs -v
```

**На worker (тест монтирования):**
```bash
vagrant ssh w1
sudo mount -t nfs 192.168.218.10:/srv/nfs/data /mnt
ls -la /mnt
sudo umount /mnt
```

### Ноды не подходят в K8s кластер

**Проверить SSH доступность:**
```bash
ansible all -i inventory.ini -m ping
```

**Проверить конфиг ansible:**
```bash
cat inventory.ini
```

### Etcd не работает

**Пересоздать etcd:**
```bash
cd kubespray
ansible-playbook -i ../inventory.ini cluster.yml --tags etcd
```

## Остановка и удаление

```bash
# Остановить все ВМ
bash stop.sh

# Полностью удалить ВМ
vagrant destroy -f
rm -rf .vagrant/

# Удалить старые файлы (если переходите со старого стенда)
rm -rf playbooks/ kubespray/
```

Kubespray не требует явной очистки — просто переразверните при следующем `bash start.sh`.
