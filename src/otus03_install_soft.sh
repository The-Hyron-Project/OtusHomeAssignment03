#!/bin/bash
#Устанавливаем докер
apt update -y
apt install -y ca-certificates curl
install -y -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
apt update -y
apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl start docker
systemctl enable docker

#Добавляем текущему пользователю группу docker
usermod -aG docker "$SUDO_USER"

#Устанавливаем ssh
sudo apt update -y
sudo apt install -y openssh-server
sudo apt install -y sshpass

#Устанавливаем Ансибл
sudo apt update -y
sudo apt install -y software-properties-common
sudo add-apt-repository --yes --update ppa:ansible/ansible
sudo apt install -y ansible

#Создаём папку для отчётов и даём её права
mkdir /allure_report
chmod 777 /allure_report

echo "Для применения изменений, пожалуйста, перезагрузите компьтер."