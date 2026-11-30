# Terraform AWS DevOps Tools

## Descripción

Este proyecto de Terraform automatiza el despliegue de un servidor DevOps completo en AWS EC2 con múltiples herramientas preconfiguradas, utilizando Ansible para el aprovisionamiento automatizado.

## Arquitectura

El proyecto despliega una instancia EC2 Ubuntu con las siguientes herramientas DevOps:

- **Jenkins** - Servidor de integración y entrega continua (CI/CD)
- **Docker** - Plataforma de contenedores
- **SonarQube Community** - Análisis de calidad de código (opcional)
- **Artifactory OSS** - Repositorio de artefactos (opcional)
- **Nexus OSS** - Gestor de repositorios (opcional)
- **Minikube** - Kubernetes local (opcional)
- **Observability Stack** - OpenTelemetry, Prometheus, Grafana (opcional)
- **Vault** - Gestión de secretos (opcional)
- **Dependency-Track** - Análisis de vulnerabilidades en dependencias (opcional)

## Requisitos Previos

- [Terraform](https://www.terraform.io/downloads.html) >= 1.0
- Cuenta de AWS con credenciales configuradas
- AWS CLI configurado con las credenciales apropiadas
- Par de claves SSH (`aws-keypair.pem`) para acceso a la instancia

## Configuración

### 1. Credenciales de AWS

Asegúrate de tener configurados el perfil y la región de AWS CLI:

```bash
aws configure
aws configure get region
```

El provider de Terraform usa la configuración del perfil de AWS CLI o las variables de entorno `AWS_REGION`/`AWS_DEFAULT_REGION` y las credenciales de AWS. Terraform no carga automáticamente el `.env`; la línea `AWS_REGION` que pueda existir ahí no configura el provider. En Windows, también puedes definir `AWS_REGION` en el entorno del proceso antes de ejecutar Terraform.

### 2. Par de Claves SSH

Coloca tu archivo de clave privada `aws-keypair.pem` en el directorio raíz del proyecto con los permisos correctos:

```bash
chmod 400 aws-keypair.pem
```

### 3. Contraseña de administrador de Jenkins

Genera el hash localmente para no enviar la contraseña a una página externa. En PowerShell, instala la biblioteca y ejecuta:

```powershell
py -m pip install bcrypt
py -c "import bcrypt,getpass; p=getpass.getpass('Nueva contraseña: ').encode('utf-8'); print('#jbcrypt:' + bcrypt.hashpw(p, bcrypt.gensalt(rounds=12, prefix=b'2a')).decode('ascii'))"
```

El comando solicita la contraseña sin mostrarla y genera un hash con el prefijo `$2a$` y costo `12`. Copia toda la salida, incluido `#jbcrypt:`, directamente en el campo `password` de `ansible/jenkins/jcasc.yaml`:

```yaml
password: "#jbcrypt:$2a$12$<hash generado completo>"
```

El texto entre `<...>` es solo un marcador: reemplázalo por el hash que imprimió el comando. Al iniciar sesión en Jenkins como `admin`, usa la contraseña original, no el hash. Jenkins requiere `$2a$` y admite costos entre `01` y `18`; hashes `$2y$` o `$2b$` no son aceptados. No reutilices contraseñas débiles ni compartas la contraseña o el hash. El hash es una credencial: no publiques ni hagas commit de tu `jcasc.yaml` con el valor real.

### 4. AMI de Ubuntu

Terraform consulta el parámetro público de Canonical para obtener la AMI más reciente de Ubuntu 26.04 LTS (amd64, EBS gp3) en la región indicada por `AWS_REGION` en `.env`. No es necesario copiar un ID de AMI entre regiones.

## Estructura del Proyecto

```
terraform-aws-devops-tools/
├── provider.tf                 # Configuración del provider de AWS
├── resources.tf                # Definición de recursos (EC2, Security Groups)
├── outputs.tf                  # Outputs de Terraform (IP pública)
├── aws-keypair.pem            # Clave privada SSH (no incluir en Git)
└── ansible/                    # Playbooks y configuraciones de Ansible
    ├── docker/                 # Instalación de Docker
    ├── jenkins/                # Configuración de Jenkins
    ├── sonarqube-community/    # SonarQube Community Edition
    ├── artifactory-oss/        # JFrog Artifactory OSS
    ├── nexus-oss/              # Nexus Repository OSS
    ├── minikube/               # Kubernetes local
    ├── observability/          # Stack de observabilidad
    ├── vault/                  # HashiCorp Vault
    └── dependency-track/       # OWASP Dependency-Track
```

## Uso

### Inicializar Terraform

```bash
terraform init
```

### Planificar el Despliegue

```bash
terraform plan
```

### Aplicar la Configuración

```bash
terraform apply
```

Confirma con `yes` cuando se te solicite.

Los archivos de Ansible se aplican mediante provisioners cuando Terraform crea la instancia; un `terraform apply` normal no vuelve a ejecutarlos solo porque cambien el `.env` o los playbooks. Para corregir únicamente Jenkins, conserva la EC2 y vuelve a ejecutar manualmente su playbook con el hash nuevo. Destruir o reemplazar la instancia puede borrar los datos del disco raíz; respáldalos y revisa `terraform plan` antes de hacerlo.

Versiones contrastadas el 2026-11-30 (las publicaciones pueden cambiar):

- Jenkins se instala sin fijar una versión desde el repositorio `debian-stable`; la LTS publicada al revisar era 2.580.3. Jenkins 2.592 es una versión semanal, no la LTS que instala este playbook.
- Java 25 es la LTS más reciente; Maven 3.10.2 era la publicación más reciente.
- SonarQube está fijado en 26.10.0.133078 con Community Branch Plugin 26.10.0. Existe SonarQube 26.11.0.134175, pero el plugin de ramas aún no publica una versión 26.11; no se debe actualizar el servidor sin comprobar compatibilidad.
- Los servicios opcionales están fijados en Vault 2.2.2, OpenTelemetry Collector 0.166.0, Prometheus 3.16.0, Grafana 13.3.2, Dependency-Track 5.2.2, Nexus 3.98.3 y Artifactory OSS 7.161.26. La versión self-managed de Artifactory publicada más recientemente era 7.173.27, pero su archivo OSS no está disponible en la ruta usada por este playbook; no se afirma que 7.161.26 sea la última versión OSS disponible. PostgreSQL usa la etiqueta flotante `18-alpine`, no una revisión fijada.
- Docker/Compose, Ansible, kubectl, Minikube y los plugins de Jenkins se resuelven desde sus canales de publicación al aprovisionar; sus versiones exactas pueden variar. El proveedor AWS de Terraform está fijado en 6.74.0, que era la última versión publicada al revisar.

### Obtener la IP Pública

Una vez completado el despliegue, Terraform mostrará la IP pública de la instancia:

```bash
terraform output jenkins_public_ip
```

## Acceso a las Herramientas

Una vez desplegado, puedes acceder a las siguientes herramientas usando la IP pública de la instancia:

| Herramienta | URL | Puerto |
|-------------|-----|--------|
| Jenkins | `http://<IP_PUBLICA>:8080` | 8080 |
| Docker API | `http://<IP_PUBLICA>:2375-2376` | 2375-2376 |
| SonarQube* | `http://<IP_PUBLICA>:9000` | 9000 |
| Artifactory* | `http://<IP_PUBLICA>:8081-8082` | 8081-8082 |
| Nexus* | `http://<IP_PUBLICA>:8081` | 8081 |
| Prometheus* | `http://<IP_PUBLICA>:9090` | 9090 |
| Grafana* | `http://<IP_PUBLICA>:3000` | 3000 |
| Vault* | `http://<IP_PUBLICA>:8200` | 8200 |
| Dependency-Track* | `http://<IP_PUBLICA>:9090-9091` | 9090-9091 |

*Herramientas opcionales (actualmente comentadas en el código)

### Acceso SSH

```bash
ssh -i aws-keypair.pem ubuntu@<IP_PUBLICA>
```

### Credenciales Iniciales de Jenkins

Jenkins está instalado como servicio del sistema operativo y se configura con JCasC. Inicia sesión con el usuario `admin` y la contraseña original correspondiente al hash bcrypt del `.env`. El hash no es la contraseña que se escribe en la pantalla de inicio de sesión.

```bash
sudo systemctl status jenkins --no-pager
sudo journalctl -u jenkins -b -n 150 --no-pager
```

## Recursos de AWS

Este proyecto crea los siguientes recursos:

### EC2 Instance
- **Tipo**: m7i-flex.large (2 vCPU, 8 GiB RAM)
- **AMI**: Ubuntu 26.04 LTS (AMI de Canonical, resuelta por región)
- **Almacenamiento**: 40 GB gp3
- **Tag**: Name = "jenkins"

### Security Group (jenkins-sg)

**Ingress Rules:**
- SSH (22) - Acceso SSH
- 8080-8083 - Jenkins y herramientas web
- 2375-2376 - Docker API
- 9000-9003 - SonarQube y servicios relacionados
- 8001 - Servicios adicionales
- 9966 - Servicios adicionales
- 80 - HTTP
- 9090-9093 - Prometheus, Alertmanager, Grafana
- 30000-32767 - NodePort de Kubernetes
- 3000 - Grafana
- 8200 - Vault

**Egress Rules:**
- Todo el tráfico saliente permitido

## Habilitar Herramientas Opcionales

Para habilitar herramientas adicionales, descomenta las secciones correspondientes en el bloque `provisioner "remote-exec"` del archivo `resources.tf`:

1. SonarQube Community: Líneas 168-172
2. Artifactory OSS: Líneas 174-178
3. Nexus OSS: Líneas 180-183
4. Minikube: Líneas 185-187
5. Observability Stack: Líneas 189-194
6. Vault: Líneas 196-199
7. Dependency-Track: Líneas 201-207

## Costos Estimados

- El costo de `m7i-flex.large` y EBS depende de la región y debe verificarse en AWS Pricing Calculator.
- **Transferencia de datos**: Variable

**Total estimado**: ~$63-70/mes (puede variar según región y uso)

## Destruir la Infraestructura

Para eliminar todos los recursos creados:

```bash
terraform destroy
```

Confirma con `yes` cuando se te solicite.

## Seguridad

⚠️ **ADVERTENCIAS DE SEGURIDAD**:

1. El Security Group permite acceso desde cualquier IP (0.0.0.0/0)
2. En producción, restringe el acceso a IPs específicas
3. No compartas el archivo `aws-keypair.pem`
4. Agrega `aws-keypair.pem` a `.gitignore`
5. Considera usar AWS Systems Manager Session Manager en lugar de SSH directo
6. Implementa autenticación multi-factor para Jenkins y otras herramientas

## Troubleshooting

### Error: "Error launching source instance"
- Verifica que la AMI esté disponible en tu región
- Verifica que tienes permisos suficientes en AWS

### Error: "Permission denied (publickey)"
- Verifica que `aws-keypair.pem` tenga los permisos correctos (400)
- Asegúrate de que el nombre de la clave en AWS coincida con "aws-keypair"

### Ansible no se ejecuta correctamente
- Conéctate por SSH a la instancia
- Revisa los logs: `sudo journalctl -u cloud-init -f`
- Ejecuta manualmente los playbooks desde `/home/ubuntu/ansible/`

## Contribuciones

Las contribuciones son bienvenidas. Por favor, crea un issue o pull request para mejoras.

## Licencia

Este proyecto es de código abierto y está disponible bajo la licencia MIT.

## Contacto

Para preguntas o soporte, por favor crea un issue en el repositorio del proyecto.
