provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "images" {
  bucket = "2025-07-23-s3-bucket-11234"
}

resource "aws_s3_bucket_public_access_block" "images" {
  bucket                  = aws_s3_bucket.images.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_instance" "app" {
  ami                    = "ami-0df8c184d5f6ae949"
  instance_type          = "t2.micro"
  vpc_security_group_ids = [aws_security_group.app.id]

  user_data = base64encode(<<-EOF
              #!/bin/bash -x
              sudo dnf install docker -y
              service docker start
              docker pull mrsoftwire/image-upload-app:latest
              docker run -d -p 5000:80 mrsoftwire/image-upload-app:latest
              EOF
  )

  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name

  tags = {
    Name = "image-upload-app"
  }
}

resource "aws_iam_role" "ec2_role" {
  name = "ec2_app_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "s3_access" {
  name = "s3_access"
  role = aws_iam_role.ec2_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:*"
        ]
        Resource = [
          "${aws_s3_bucket.images.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "ec2_app_profile"
  role = aws_iam_role.ec2_role.name
}

resource "aws_security_group" "app" {
  name        = "app-security-group"
  description = "Security group for image upload app"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
