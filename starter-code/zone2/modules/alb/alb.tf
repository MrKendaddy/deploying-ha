resource "aws_lb_target_group" "udacity" {
  name        = "udacity-lb-tg"
  port        = 80
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = var.vpc_id

  health_check {
    path    = "/metrics"
    matcher = "200"
  }
}

resource "aws_lb_target_group_attachment" "udacity" {
  count            = length(var.ec2)
  target_group_arn = aws_lb_target_group.udacity.arn
  target_id        = var.ec2[count.index].id
  port             = 80
}

resource "aws_lb" "udacity" {
  name                       = "udacity-lb-tf"
  internal                   = false
  load_balancer_type         = "application"
  security_groups            = [var.ec2_sg]
  subnets                    = var.subnet_id
  enable_deletion_protection = false
}

resource "aws_lb_listener" "udacity" {
  load_balancer_arn = aws_lb.udacity.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.udacity.arn
  }
}
