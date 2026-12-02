# ===========================================================================
# ACT 10 (infra) — EC2 Auto Scaling group behind an ALB, Vault Agent per VM
#
# Each VM: Ubuntu 24.04, Vault Agent (AWS IAM auto-auth) rendering its own
# cert to /opt/fleet-app/tls, and a tiny Python page on :8080 that shows that
# VM's certificate and turns red when it expires. The ALB round-robins, so
# every refresh of fleet_app_url can land on a different VM.
# ===========================================================================

# ── IAM: the instance profile that Vault trusts ──────────────────────────────
resource "aws_iam_role" "fleet" {
  count = local.act10 ? 1 : 0
  name  = "${local.name_prefix}-fleet"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = local.common_tags
}

# SSM for live troubleshooting (journalctl -u vault-agent). Nothing else -
# sts:GetCallerIdentity, which Vault's IAM login relies on, needs no grant.
resource "aws_iam_role_policy_attachment" "fleet_ssm" {
  count      = local.act10 ? 1 : 0
  role       = aws_iam_role.fleet[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "fleet" {
  count = local.act10 ? 1 : 0
  name  = "${local.name_prefix}-fleet"
  role  = aws_iam_role.fleet[0].name
}

# ── Networking ───────────────────────────────────────────────────────────────
resource "aws_security_group" "fleet_alb" {
  count       = local.act10 ? 1 : 0
  name        = "${local.name_prefix}-fleet-alb"
  description = "Act 10 fleet app - HTTP in from the demo audience"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.fleet_allowed_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = local.common_tags
}

resource "aws_security_group" "fleet_vm" {
  count       = local.act10 ? 1 : 0
  name        = "${local.name_prefix}-fleet-vm"
  description = "Act 10 fleet VMs - app port from the ALB only"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.fleet_alb[0].id]
  }

  egress {
    description = "Vault (HCP), AWS STS/SSM, package downloads"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = local.common_tags
}

resource "aws_lb" "fleet" {
  count              = local.act10 ? 1 : 0
  name               = substr("${var.customer_name}-vault-fleet", 0, 32)
  load_balancer_type = "application"
  security_groups    = [aws_security_group.fleet_alb[0].id]
  subnets            = data.aws_subnets.default.ids
  tags               = local.common_tags
}

resource "aws_lb_target_group" "fleet" {
  count    = local.act10 ? 1 : 0
  name     = substr("${var.customer_name}-vault-fleet", 0, 32)
  port     = 8080
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id

  # Healthy as soon as the page is up - with or without a certificate, since
  # "no certificate yet" is the demo's starting point.
  health_check {
    path                = "/health"
    matcher             = "200"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  deregistration_delay = 5
  tags                 = local.common_tags
}

resource "aws_lb_listener" "fleet" {
  count             = local.act10 ? 1 : 0
  load_balancer_arn = aws_lb.fleet[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.fleet[0].arn
  }
}

# ── The fleet ────────────────────────────────────────────────────────────────
resource "aws_launch_template" "fleet" {
  count         = local.act10 ? 1 : 0
  name_prefix   = "${local.name_prefix}-fleet-"
  image_id      = data.aws_ami.ubuntu_2404["amd64"].id
  instance_type = var.fleet_instance_type

  iam_instance_profile {
    arn = aws_iam_instance_profile.fleet[0].arn
  }

  network_interfaces {
    associate_public_ip_address = true # default VPC, no NAT: needed to reach HCP Vault
    security_groups             = [aws_security_group.fleet_vm[0].id]
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required" # IMDSv2
  }

  user_data = base64encode(templatefile("${path.module}/templates/fleet/fleet_userdata.sh.tpl", {
    customer_name = var.customer_name
    vault_version = var.vault_version
    app_py_b64    = filebase64("${path.module}/templates/fleet/fleet_app.py")
    agent_hcl = templatefile("${path.module}/templates/fleet/agent.hcl.tpl", {
      vault_addr      = var.vault_addr
      vault_namespace = var.vault_namespace
      aws_auth_mount  = vault_auth_backend.aws[0].path
      aws_auth_role   = vault_aws_auth_backend_role.fleet[0].role
      pki_issue_path  = "${vault_mount.pki_int.path}/issue/${local.fleet_pki_role}"
    })
  }))

  tag_specifications {
    resource_type = "instance"
    tags = merge(local.common_tags, {
      Name = "${local.name_prefix}-fleet"
      Act  = "10-cert-fleet"
    })
  }

  tags = local.common_tags
}

resource "aws_autoscaling_group" "fleet" {
  count               = local.act10 ? 1 : 0
  name                = "${local.name_prefix}-fleet"
  desired_capacity    = var.fleet_size
  min_size            = 0
  max_size            = var.fleet_size
  vpc_zone_identifier = data.aws_subnets.default.ids
  target_group_arns   = [aws_lb_target_group.fleet[0].arn]
  health_check_type   = "EC2"

  launch_template {
    id      = aws_launch_template.fleet[0].id
    version = aws_launch_template.fleet[0].latest_version
  }

  # A template change (e.g. a new agent config) rolls the fleet.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 0
    }
  }

  # The entity alias must exist before the first VM logs in, or Vault
  # auto-creates a separate entity for that alias and the group toggle
  # would not reach the fleet.
  depends_on = [
    vault_identity_entity_alias.fleet,
    vault_identity_group.fleet,
    vault_pki_secret_backend_role.fleet,
  ]

  dynamic "tag" {
    for_each = merge(local.common_tags, { Act = "10-cert-fleet" })
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = false
    }
  }
}
