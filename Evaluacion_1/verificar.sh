#!/bin/bash
# Verificación rápida antes de desplegar en otro PC

echo "════════════════════════════════════════════════════════════════"
echo "  CHECKLIST PRE-DESPLIEGUE - EVALUACION 1"
echo "════════════════════════════════════════════════════════════════"
echo ""

# 1. Verificar archivos esenciales
echo "1. Verificando archivos esenciales..."
FILES=("main.tf" "variables.tf" "ansible/playbook.yml" "ansible/inventory.yml" "config/cloud_init.cfg" "config/network_config.cfg")
for file in "${FILES[@]}"; do
    if [ -f "$file" ]; then
        echo "   ✓ $file"
    else
        echo "   ✗ $file (FALTA!)"
    fi
done

echo ""
echo "2. Verificando archivos de configuración de Ansible..."
if [ -f "ansible/keepalived-node1.conf" ]; then
    echo "   ✓ keepalived-node1.conf"
else
    echo "   ✗ keepalived-node1.conf (FALTA!)"
fi

if [ -f "ansible/keepalived-node2.conf" ]; then
    echo "   ✓ keepalived-node2.conf"
else
    echo "   ✗ keepalived-node2.conf (FALTA!)"
fi

if [ -f "ansible/templates/galera.cnf.j2" ]; then
    echo "   ✓ templates/galera.cnf.j2"
else
    echo "   ✗ templates/galera.cnf.j2 (FALTA!)"
fi

if [ -f "ansible/templates/haproxy.cfg.j2" ]; then
    echo "   ✓ templates/haproxy.cfg.j2"
else
    echo "   ✗ templates/haproxy.cfg.j2 (FALTA!)"
fi

echo ""
echo "3. Verificando comandos necesarios..."
COMMANDS=("terraform" "ansible" "ssh" "virsh")
for cmd in "${COMMANDS[@]}"; do
    if command -v $cmd &> /dev/null; then
        echo "   ✓ $cmd instalado"
    else
        echo "   ✗ $cmd NO INSTALADO (instálalo antes de continuar)"
    fi
done

echo ""
echo "4. Verificando libvirt..."
if sudo systemctl is-active --quiet libvirtd; then
    echo "   ✓ libvirtd está corriendo"
else
    echo "   ✗ libvirtd NO está corriendo (sudo systemctl start libvirtd)"
fi

if virsh pool-list | grep -q default; then
    echo "   ✓ Pool 'default' existe en libvirt"
else
    echo "   ⚠️  Pool 'default' no existe (créalo manualmente)"
fi

echo ""
echo "5. Verificando SSH..."
if [ -f ~/.ssh/id_ed25519.pub ] || [ -f ~/.ssh/id_rsa.pub ]; then
    echo "   ✓ Clave SSH encontrada"
else
    echo "   ✗ NO HAY CLAVE SSH (ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519)"
fi

echo ""
echo "6. Verificando configuración en variables.tf..."
if grep -q "vicenterog" variables.tf; then
    echo "   ⚠️  ADVERTENCIA: Aún contiene ruta del usuario original"
    echo "      Edita variables.tf y cambia '/home/vicenterog' por tu usuario"
fi

if grep -q "/home/.*vmstore/" variables.tf; then
    IMAGE_PATH=$(grep -oP "/home/.*ubuntu.*\.img" variables.tf | head -1)
    if [ -z "$IMAGE_PATH" ]; then
        echo "   ✗ path_to_image no está configurada"
    else
        if [ -f "$IMAGE_PATH" ]; then
            echo "   ✓ Imagen Ubuntu encontrada en: $IMAGE_PATH"
        else
            echo "   ✗ Imagen Ubuntu NO ENCONTRADA en: $IMAGE_PATH"
            echo "      Descárgala primero: https://cloud-images.ubuntu.com/jammy/current/"
        fi
    fi
fi

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "  ✓ CHECKLIST COMPLETADO"
echo "════════════════════════════════════════════════════════════════"
echo ""
echo "Próximos pasos:"
echo "  1. Lee CONFIGURACION_INICIAL.txt"
echo "  2. Edita variables.tf según tus rutas"
echo "  3. Ejecuta: terraform init"
echo "  4. Ejecuta: terraform apply -auto-approve"
echo ""
