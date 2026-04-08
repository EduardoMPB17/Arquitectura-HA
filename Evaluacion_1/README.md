# Clúster de Base de Datos en Alta Disponibilidad (HA) con Galera MariaDB

## ⚠️ ADVERTENCIAS IMPORTANTES PARA OTROS PC

### 1. **Requisitos Previos**
- **Sistema Operativo**: Linux (Ubuntu 22.04 recomendado)
- **KVM/libvirt**: Debe estar instalado y configurado
- **Terraform**: v1.0+
- **Ansible**: v2.9+
- **SSH**: Configurar clave pública en los hosts
- **Espacio en disco**: Mínimo 30GB para 3 VMs

### 2. **CAMBIOS NECESARIOS ANTES DE EJECUTAR**

#### **En `variables.tf`:**

```hcl
# ❌ CAMBIAR ESTO:
variable "path_to_image" {
  default = "/home/vicenterog/vmstore/ubuntu-22.04-server-cloudimg-amd64.img"
}

# ✓ POR ESTO (tu ruta):
variable "path_to_image" {
  default = "/home/TU_USUARIO/vmstore/ubuntu-22.04-server-cloudimg-amd64.img"
}

# ❌ CAMBIAR ESTO:
variable "ssh_key_path" {
  default = "~/.ssh/id_ed25519.pub"
}

# ✓ POR ESTO (si tu clave es diferente):
variable "ssh_key_path" {
  default = "~/.ssh/id_rsa.pub"  # O tu clave pública
}
```

#### **En `ansible/inventory.yml`:**

```yaml
# Verificar que las IPs coincidan con las del main.tf
# Por defecto: 192.168.100.11, 192.168.100.12, 192.168.100.13
# Si las cambias en variables.tf, actualiza aquí también
```

---

## 🚀 PASOS PARA DESPLEGAR

### **Paso 1: Inicializar Terraform**
```bash
cd Evaluacion_1
terraform init
```

### **Paso 2: Crear la Infraestructura**
```bash
terraform apply -auto-approve
```
Esto creará 3 VMs basadas en Ubuntu con IPs estáticas.

### **Paso 3: Configurar con Ansible**
```bash
ansible-playbook -i ansible/inventory.yml ansible/playbook.yml
```
Instala MariaDB, Galera, HAProxy y Keepalived automáticamente.

### **Paso 4: Inicializar el Cluster Galera**

**IMPORTANTE**: El Playbook intenta hacerlo automáticamente, pero si falla, ejecuta manualmente:

```bash
# Limpiar estado anterior
ssh ubuntu@192.168.100.11 "sudo rm -f /var/lib/mysql/grastate.dat"
ssh ubuntu@192.168.100.12 "sudo rm -f /var/lib/mysql/grastate.dat"
ssh ubuntu@192.168.100.13 "sudo rm -f /var/lib/mysql/grastate.dat"

# Bootstrap node1
ssh ubuntu@192.168.100.11 "sudo galera_new_cluster"

# Iniciar node2 y node3
sleep 3
ssh ubuntu@192.168.100.12 "sudo systemctl start mariadb"
ssh ubuntu@192.168.100.13 "sudo systemctl start mariadb"
```

### **Paso 5: Verificar que funciona**
```bash
ssh ubuntu@192.168.100.11 "sudo mysql -u root -e 'SHOW STATUS LIKE \"wsrep_cluster_size\";'"
```
Debe mostrar: `wsrep_cluster_size = 3`

---

## 📊 ARQUITECTURA

```
┌──────────────────────────────────┐
│   HOST ANFITRIÓN                 │
│  Puerto 3306: VIP (192.168.100.200) │
│  Puerto 3307: HAProxy            │
└──────────────────────────────────┘
         │
    ┌────┴────┬────────┬────────┐
    ▼         ▼        ▼        ▼
┌────────┐ ┌────────┐ ┌────────┐
│ Node 1 │ │ Node 2 │ │ Node 3 │
│192.168 │ │192.168 │ │192.168 │
│ .100.11│ │.100.12 │ │.100.13 │
├────────┤ ├────────┤ ├────────┤
│MariaDB │ │MariaDB │ │MariaDB │
│Galera  │ │Galera  │ │Galera  │
│HAProxy │ │Keeper- │ │        │
│Keeper- │ │alived  │ │        │
│alived  │ │        │ │        │
└────────┘ └────────┘ └────────┘
    │         │         │
    └─────────┼─────────┘
        Galera Cluster
      (Replicación Síncrona)
```

---

## 🔧 SERVICIOS Y PUERTOS

| Servicio | Puerto | Node | Descripción |
|----------|--------|------|-------------|
| MariaDB (directo) | 3306 | Todos | Acceso directo a cada nodo |
| HAProxy | 3307 | Node1 | Balanceador de carga (round-robin) |
| VIP (Keepalived) | 3306 | Node1 (MASTER) | IP virtual con failover automático |
| HAProxy Stats | 8404 | Node1 | Panel de estadísticas (http) |

---

## 🧪 PRUEBAS BÁSICAS

### **Conexión a través de la VIP:**
```bash
mysql -h 192.168.100.200 -u root -e "SELECT VERSION();"
```

### **Conexión a través del balanceador:**
```bash
mysql -h 192.168.100.11 -P 3307 -u root -e "SELECT @@hostname;"
```

### **Ver estado del cluster:**
```bash
ssh ubuntu@192.168.100.11 "sudo mysql -u root -e 'SHOW STATUS LIKE \"wsrep%\";'"
```

### **Panel de estadísticas de HAProxy:**
```
http://192.168.100.11:8404
```

---

## ⚠️ PROBLEMAS COMUNES

### **Error: `grastate.dat` no es seguro**
```
ERROR: It may not be safe to bootstrap the cluster from this node
```
**Solución:**
```bash
ssh ubuntu@192.168.100.11 "sudo rm -f /var/lib/mysql/grastate.dat"
```

### **Error: Host no permitido para conectar**
```
ERROR 1130: Host '...' is not allowed to connect
```
**Solución:**
```bash
ssh ubuntu@192.168.100.11 "sudo mysql -u root -e \"GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION; FLUSH PRIVILEGES;\""
```

### **HAProxy marca todos los nodos como DOWN**
Espera 5-10 segundos y verifica que MariaDB está corriendo:
```bash
ssh ubuntu@192.168.100.11 "sudo systemctl status mariadb"
```

---

## 🛑 LIMPIAR Y DESTRUIR

### **Eliminar todo (VMs, red, discos):**
```bash
terraform destroy -auto-approve
```

### **Eliminar solo Terraform:**
```bash
rm -rf .terraform/ terraform.tfstate*
```

---

## 📝 NOTAS IMPORTANTES

1. **Las IPs son estáticas**: Cambiar `network_config.cfg` si necesitas otras IPs
2. **SSH sin contraseña**: Asegúrate que tu clave pública está en `variables.tf`
3. **Proveedor libvirt**: Solo funciona en Linux con KVM/libvirt instalado
4. **Pool de discos**: El proyecto usa el pool "default" de libvirt
5. **Red NAT**: Las VMs usan una red privada 192.168.100.0/24

---

## 🔗 REFERENCIAS

- [Terraform Libvirt Provider](https://github.com/dmacvicar/terraform-provider-libvirt)
- [MariaDB Galera Cluster](https://mariadb.com/docs/reference/galera-cluster/)
- [HAProxy Documentation](http://www.haproxy.org/#docs)
- [Keepalived](https://www.keepalived.org/)

---

**Versión**: 1.0  
**Fecha**: Abril 2026  
**Autor**: Evaluación 1 - Sistema Distribuido HA
