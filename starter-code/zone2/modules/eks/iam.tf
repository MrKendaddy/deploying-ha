# -------------  EKS API Server  ----------------------

  data "aws_iam_policy_document" "eks_assume_role_policy" {
   statement {
     actions = ["sts:AssumeRole"]

      principals {
       type        = "Service"
       identifiers = ["eks.amazonaws.com"]
     }
   }
 }

#   resource "aws_iam_role" "eks_cluster_role" {
#    name               = "app-${var.name}-eks-cluster-role"
#    assume_role_policy = data.aws_iam_policy_document.eks_assume_role_policy.json
#  }

  # --------- EKS NODE ---------------------

  data "aws_iam_policy_document" "eks_node_assume_role_policy" {
   statement {
     actions = ["sts:AssumeRole"]

      principals {
       type        = "Service"
       identifiers = ["ec2.amazonaws.com"]
     }
   }
 }

#   resource "aws_iam_role" "eks_node_cluster_role" {
#    name               = "app-${var.name}-eks-node-role"
#    assume_role_policy = data.aws_iam_policy_document.eks_node_assume_role_policy.json
#  }
