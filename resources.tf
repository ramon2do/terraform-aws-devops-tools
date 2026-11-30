data "aws_ssm_parameter" "ubuntu_ami" {
  name = "/aws/service/canonical/ubuntu/server/26.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_instance" "jenkins" {
  ami           = data.aws_ssm_parameter.ubuntu_ami.value # Latest Ubuntu 26.04 LTS AMI in AWS_REGION
  instance_type = "m7i-flex.large"                        # 2 vCPU, 8 GB RAM
  key_name      = "aws-keypair"                           # Key pair for SSH access

  tags = {
    Name = "jenkins"
  }

  vpc_security_group_ids = [aws_security_group.jenkins_sg.id]

  root_block_device {
    volume_size = 40 # HDD size in GB
    volume_type = "gp3"
  }

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file("aws-keypair.pem")
    host        = self.public_ip
  }

  # Provisioning files for Docker

  provisioner "file" {
    source      = "ansible/docker/site-docker.yml"
    destination = "/home/ubuntu/site-docker.yml"
  }

  # Provisioning files for Jenkins

  provisioner "file" {
    source      = "ansible/jenkins/site-jenkins.yml"
    destination = "/home/ubuntu/site-jenkins.yml"
  }

  provisioner "file" {
    source      = "ansible/jenkins/plugins.txt"
    destination = "/home/ubuntu/plugins.txt"
  }

  provisioner "file" {
    source      = "ansible/jenkins/jcasc.yaml"
    destination = "/home/ubuntu/jcasc.yaml"
  }

  # Provisioning files for SonarQube

  provisioner "file" {
    source      = "ansible/sonarqube-community/site-sonarqube-community.yml"
    destination = "/home/ubuntu/site-sonarqube-community.yml"
  }

  provisioner "file" {
    source      = "ansible/sonarqube-community/docker-compose.sonarqube-community.yml"
    destination = "/home/ubuntu/docker-compose.sonarqube-community.yml"
  }

  provisioner "file" {
    source      = "ansible/sonarqube-community/conf/sonar.properties"
    destination = "/home/ubuntu/sonar.properties"
  }

  # Provisioning files for Artifactory OSS

  provisioner "file" {
    source      = "ansible/jfrog-artifactory/site-artifactory-oss.yml"
    destination = "/home/ubuntu/site-artifactory-oss.yml"
  }

  # Provisioning files for Nexus

  provisioner "file" {
    source      = "ansible/nexus-oss/nexus-oss.yml"
    destination = "/home/ubuntu/nexus-oss.yml"
  }

  provisioner "file" {
    source      = "ansible/nexus-oss/docker-compose.nexus-oss.yml"
    destination = "/home/ubuntu/docker-compose.nexus-oss.yml"
  }

  # Provisioning files for Kubernetes Minikube

  provisioner "file" {
    source      = "ansible/minikube/site-minikube.yml"
    destination = "/home/ubuntu/site-minikube.yml"
  }

  # Provisioning files for observability stack

  provisioner "file" {
    source      = "ansible/observability/otel-collector-config.yaml"
    destination = "/home/ubuntu/otel-collector-config.yaml"
  }

  provisioner "file" {
    source      = "ansible/observability/prometheus.yaml"
    destination = "/home/ubuntu/prometheus.yaml"
  }

  provisioner "file" {
    source      = "ansible/observability/docker-compose.observability.yaml"
    destination = "/home/ubuntu/docker-compose.observability.yaml"
  }

  provisioner "file" {
    source      = "ansible/observability/site-observability.yml"
    destination = "/home/ubuntu/site-observability.yml"
  }

  # Provisioning files for Vault

  provisioner "file" {
    source      = "ansible/vault/docker-compose.vault.yaml"
    destination = "/home/ubuntu/docker-compose.vault.yaml"
  }

  provisioner "file" {
    source      = "ansible/vault/site-vault.yml"
    destination = "/home/ubuntu/site-vault.yml"
  }

  # Provisioning files for Dependency-Track

  provisioner "file" {
    source      = "ansible/dependency-track/docker-compose.dependency-track.yaml"
    destination = "/home/ubuntu/docker-compose.dependency-track.yaml"
  }

  provisioner "file" {
    source      = "ansible/dependency-track/.env"
    destination = "/home/ubuntu/.env"
  }

  provisioner "file" {
    source      = "ansible/dependency-track/site-dependency-track.yml"
    destination = "/home/ubuntu/site-dependency-track.yml"
  }

  provisioner "local-exec" {
    command = "echo 'AWS EC2 Public IP: ${self.public_ip}'"
  }

  provisioner "remote-exec" {
    inline = [
      "cloud-init status --wait",

      "sudo apt update",
      "sudo apt install ansible -y",
      "ansible --version",
      "ansible-playbook --version",
      "export ANSIBLE_HOST_KEY_CHECKING=False",

      "mkdir -p /home/ubuntu/ansible/docker",
      "mv /home/ubuntu/site-docker.yml /home/ubuntu/ansible/docker/site-docker.yml",
      "ansible-playbook /home/ubuntu/ansible/docker/site-docker.yml",
    ]
  }

  provisioner "remote-exec" {
    inline = [
      "mkdir -p /home/ubuntu/ansible/jenkins",
      "mv /home/ubuntu/site-jenkins.yml /home/ubuntu/ansible/jenkins/site-jenkins.yml",
      "mv /home/ubuntu/plugins.txt /home/ubuntu/ansible/jenkins/plugins.txt",
      "mv /home/ubuntu/jcasc.yaml /home/ubuntu/ansible/jenkins/jcasc.yaml",
      "ansible-playbook /home/ubuntu/ansible/jenkins/site-jenkins.yml --extra-vars 'public_ip=${self.public_ip}'",

      "mkdir -p /home/ubuntu/ansible/sonarqube-community/conf",
      "mv /home/ubuntu/docker-compose.sonarqube-community.yml /home/ubuntu/ansible/sonarqube-community/docker-compose.sonarqube-community.yml",
      "mv /home/ubuntu/sonar.properties /home/ubuntu/ansible/sonarqube-community/conf/sonar.properties",
      "mv /home/ubuntu/site-sonarqube-community.yml /home/ubuntu/ansible/sonarqube-community/site-sonarqube-community.yml",
      "ansible-playbook /home/ubuntu/ansible/sonarqube-community/site-sonarqube-community.yml",

      # "mkdir -p /home/ubuntu/ansible/jfrog-artifactory",
      # "mv /home/ubuntu/site-artifactory-oss.yml /home/ubuntu/ansible/jfrog-artifactory/site-artifactory-oss.yml",
      # "ansible-playbook /home/ubuntu/ansible/jfrog-artifactory/site-artifactory-oss.yml",

      # "mkdir -p /home/ubuntu/ansible/nexus-oss",
      # "mv /home/ubuntu/docker-compose.nexus-oss.yml /home/ubuntu/ansible/nexus-oss/docker-compose.nexus-oss.yml",
      # "mv /home/ubuntu/nexus-oss.yml /home/ubuntu/ansible/nexus-oss.yml",
      # "ansible-playbook /home/ubuntu/ansible/nexus-oss.yml",

      # "mkdir -p /home/ubuntu/ansible/minikube",
      #   "mv /home/ubuntu/site-minikube.yml /home/ubuntu/ansible/minikube/site-minikube.yml",
      # "ansible-playbook /home/ubuntu/ansible/minikube/site-minikube.yml",

      # "mkdir -p /home/ubuntu/ansible/vault",
      #   "mv /home/ubuntu/docker-compose.vault.yaml /home/ubuntu/ansible/vault/docker-compose.vault.yaml",
      #   "mv /home/ubuntu/site-vault.yml /home/ubuntu/ansible/vault/site-vault.yml",
      # "ansible-playbook /home/ubuntu/ansible/vault/site-vault.yml",

      # "mkdir -p /home/ubuntu/ansible/dependency-track",
      #   "mv /home/ubuntu/docker-compose.dependency-track.yaml /home/ubuntu/ansible/dependency-track/docker-compose.dependency-track.yaml",
      #   "mv /home/ubuntu/.env /home/ubuntu/ansible/dependency-track/.env",
      #   "mv /home/ubuntu/site-dependency-track.yml /home/ubuntu/ansible/dependency-track/site-dependency-track.yml",
      # "ansible-playbook /home/ubuntu/ansible/dependency-track/site-dependency-track.yml --extra-vars 'public_ip=${self.public_ip}'",

      # "mkdir -p /home/ubuntu/ansible/observability",
      #   "mv /home/ubuntu/otel-collector-config.yaml /home/ubuntu/ansible/observability/otel-collector-config.yaml",
      #   "mv /home/ubuntu/prometheus.yaml /home/ubuntu/ansible/observability/prometheus.yaml",
      #   "mv /home/ubuntu/docker-compose.observability.yaml /home/ubuntu/ansible/observability/docker-compose.observability.yaml",
      #   "mv /home/ubuntu/site-observability.yml /home/ubuntu/ansible/observability/site-observability.yml",
      # "ansible-playbook /home/ubuntu/ansible/observability/site-observability.yml",
    ]
  }
}

resource "aws_security_group" "jenkins_sg" {
  name        = "jenkins-sg"
  description = "Security group for Jenkins"

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
