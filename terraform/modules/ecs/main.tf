# Cluster = a logical group for your services (Fargate = no servers to manage)
resource "aws_ecs_cluster" "this" {
  name = "${var.name}-cluster"
}

# Where the container's stdout (your log.Println) goes
resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${var.name}"
  retention_in_days = 7 # auto-delete old logs -> keeps cost down
}

# EXECUTION role = what ECS itself needs to START your container:
# pull the image from ECR + write logs to CloudWatch.
# (A TASK role would be for your app calling AWS APIs - the Go app doesn't, so none needed.)
resource "aws_iam_role" "execution" {
  name = "${var.name}-execution-role"

  # Trust policy: only the ECS tasks service may assume this role
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Task firewall: ONLY the ALB can reach port 8080. Internet can't hit the task directly.
resource "aws_security_group" "tasks" {
  name        = "${var.name}-tasks-sg"
  description = "Only the ALB may reach the app"
  vpc_id      = var.vpc_id

  ingress {
    description     = "App port from ALB only"
    from_port       = var.container_port
    to_port         = var.container_port
    protocol        = "tcp"
    security_groups = [var.alb_security_group_id] # source = another SG, not an IP range
  }

  egress {
    description = "Outbound to pull image from ECR + send logs"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Task definition = the "recipe" for running the container (like a docker run command, written down)
resource "aws_ecs_task_definition" "app" {
  family                   = var.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc" # each task gets its own network interface + IP (required for Fargate)
  cpu                      = 256      # 0.25 vCPU - smallest/cheapest
  memory                   = 512      # 0.5 GB
  execution_role_arn       = aws_iam_role.execution.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64" # image was built on a normal Windows PC = amd64
  }

  container_definitions = jsonencode([{
    name      = var.name
    image     = var.image
    essential = true # if this container dies, the whole task is stopped + replaced

    portMappings = [{
      containerPort = var.container_port
      protocol      = "tcp"
    }]

    # No container healthCheck: distroless has no shell/curl to run one.
    # The ALB's /health check does that job instead.

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "app"
      }
    }
  }])
}

# Service = keeps N copies of the task running forever + registers them with the ALB
resource "aws_ecs_service" "app" {
  name            = "${var.name}-service"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.tasks.id]
    assign_public_ip = true # needed to reach ECR because we have no NAT gateway
  }

  load_balancer {
    target_group_arn = var.target_group_arn
    container_name   = var.name
    container_port   = var.container_port
  }

  # If a new deployment keeps failing, stop and roll back to the last working version
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }
}
