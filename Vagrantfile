ENV["LC_ALL"] = "en_US.UTF-8"

NODES = {
  "infra"   => { cpus: 2, memory: 4096, ip: "192.168.218.10",  mac: "52:54:00:01:00:10" },
  "cp1"     => { cpus: 4, memory: 6144, ip: "192.168.218.141", mac: "52:54:00:01:01:41" },
  "cp2"     => { cpus: 4, memory: 6144, ip: "192.168.218.142", mac: "52:54:00:01:01:42" },
  "cp3"     => { cpus: 4, memory: 6144, ip: "192.168.218.143", mac: "52:54:00:01:01:43" },
  "w1"      => { cpus: 4, memory: 6144, ip: "192.168.218.144", mac: "52:54:00:01:01:44" },
  "w2"      => { cpus: 4, memory: 6144, ip: "192.168.218.145", mac: "52:54:00:01:01:45" },
}

Vagrant.configure("2") do |config|
  config.vm.box = "cloud-image/rocky-10"
  config.vm.box_check_update = false

  config.vm.provider :libvirt do |lv|
    lv.driver = "kvm"
    lv.storage_pool_name = "default"
    lv.mgmt_attach = false
  end

  NODES.each do |name, params|
    config.vm.define name, primary: (name == "cp1") do |node|
      node.vm.hostname = name

      node.vm.network :private_network,
        ip:                    params[:ip],
        libvirt__network_name: "k8s-net",
        libvirt__dhcp_enabled: true,
        libvirt__dhcp_start:   "192.168.218.10",
        libvirt__dhcp_stop:    "192.168.218.200",
        libvirt__host:         params[:ip],
        libvirt__mac:          params[:mac]

      node.vm.provider :libvirt do |lv|
        lv.cpus   = params[:cpus]
        lv.memory = params[:memory]
        lv.disk_bus = "virtio"
        lv.storage :file, size: "32G", type: "qcow2"
      end

      # Infra-specific provisioning
      if name == "infra"
        node.vm.provision "shell", inline: %q{
          cat > /etc/sysctl.d/99-disable-ipv6.conf <<'EOF'
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
net.ipv6.conf.lo.disable_ipv6 = 1
EOF
          sysctl --system
        }

        node.vm.provision "shell", path: "profile.sh", args: "--full", privileged: false

        node.vm.provision "shell", inline: %q{
          dnf install -y dnsmasq bind-utils
          cat > /etc/dnsmasq.conf <<'DNSCONF'
port=53
listen-address=127.0.0.1
listen-address=192.168.218.10
no-resolv
server=8.8.8.8
server=8.8.4.4
domain=local.lan
local=/local.lan/
address=/infra.local.lan/192.168.218.10
address=/cp1.local.lan/192.168.218.141
address=/cp2.local.lan/192.168.218.142
address=/cp3.local.lan/192.168.218.143
address=/w1.local.lan/192.168.218.144
address=/w2.local.lan/192.168.218.145
address=/kube-api.local.lan/192.168.218.140
cache-size=1000
DNSCONF
          systemctl enable dnsmasq
          systemctl restart dnsmasq
          echo "nameserver 127.0.0.1" > /etc/resolv.conf
        }

        node.vm.provision "shell", inline: %q{
          dnf install -y nfs-utils
          mkdir -p /srv/nfs/data
          chmod 0777 /srv/nfs /srv/nfs/data
          chown nobody:nobody /srv/nfs /srv/nfs/data
          cat > /etc/exports <<'EXPORTSCONF'
/srv/nfs *(rw,sync,no_subtree_check,no_root_squash)
/srv/nfs/data *(rw,sync,no_subtree_check,no_root_squash)
EXPORTSCONF
          systemctl enable nfs-server
          systemctl restart nfs-server
          exportfs -a
        }

        node.vm.provision "shell", inline: %q{
          dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
          dnf install -y docker-ce docker-ce-cli containerd.io
          systemctl enable docker
          systemctl restart docker
          usermod -aG docker vagrant || true
        }
      else
        # K8s nodes: disable IPv6
        node.vm.provision "shell", inline: %q{
          cat > /etc/sysctl.d/99-disable-ipv6.conf <<'EOF'
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
net.ipv6.conf.lo.disable_ipv6 = 1
EOF
          sysctl --system
        }

        # K8s nodes: disable NetworkManager and configure DNS
        node.vm.provision "shell", inline: %q{
          dnf install -y bind-utils

          # Disable and remove NetworkManager
          systemctl stop NetworkManager || true
          systemctl disable NetworkManager || true
          # dnf remove -y NetworkManager || true

          # Set static DNS
          cat > /etc/resolv.conf <<'RESOLV'
search local.lan
nameserver 192.168.218.10
nameserver 8.8.8.8
options use-vc
RESOLV
          chmod 644 /etc/resolv.conf
        }
      end
    end
  end
end
