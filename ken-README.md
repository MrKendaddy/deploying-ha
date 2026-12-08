# Deploying Highly Available Infrastructure on AWS

This Udacity SRE project deploys a Flask API in two AWS regions using Terraform. The primary region serves the application, and the standby region has its own application stack and an Aurora MySQL read replica. I also deployed monitoring in the primary region and wrote a runbook for manual regional recovery.

## Architecture

| Component | Zone 1 — Ohio (`us-east-2`) | Zone 2 — N. California (`us-west-1`) |
| --- | --- | --- |
| Availability Zones | `us-east-2a`, `us-east-2b` | `us-west-1a`, `us-west-1c` |
| Network | VPC with public and private subnets | Separate VPC with public and private subnets |
| Application | Three Ubuntu EC2 instances running Nginx and Flask behind an Application Load Balancer | Same application layout using a regional AMI |
| Kubernetes | EKS cluster with two workers | EKS cluster with two workers |
| Database | Aurora MySQL primary `udacity-db-cluster` with two instances | Aurora MySQL read replica `udacity-db-cluster-s` with two instances and five-day backup retention |
| Monitoring | Prometheus, Grafana, and Blackbox Exporter | Standby deployment target |

Each region has its own Terraform state in S3. Zone 2 reads the primary database ARN from Zone 1 state and references the IAM roles and policies managed by Zone 1. Within each region, the ALB routes traffic to the EC2 application tier. Regional database recovery requires manual replica promotion and a traffic cutover.

## Deploy the lab

Use AWS credentials authorized to provision the lab, the AWS CLI, Terraform, kubectl, and Helm. Prepare the S3 state backends and configure an application AMI in each region.

1. From the project root, enter `starter-code/zone1`. Run `terraform init`, review the plan with `terraform plan`, and apply it with `terraform apply`.
2. From `starter-code/zone2`, repeat the Terraform deployment after the Zone 1 stack is available. The West Aurora cluster uses the East cluster as its replication source.
3. Use explicit kubectl contexts to verify the two EKS clusters. In Zone 1, deploy the `prometheus` and `blackbox-exporter` Helm releases in the `monitoring` namespace. Configure Prometheus to scrape Flask metrics and use Grafana to display the application SLIs.

## Monitoring

| Panel | Measurement |
| --- | --- |
| Availability | Percentage of Flask requests returning HTTP 2xx over five minutes |
| Remaining error budget | Percentage of the configured failure allowance remaining over five minutes |
| Successful throughput | HTTP 2xx responses per second across the Flask instances |
| Request latency | Estimated p90 from the Flask request duration histogram, displayed in milliseconds |

A 99% availability objective implies a 1% allowable failure rate. The saved error-budget query uses a 20% allowance, equivalent to an 80% availability objective if applied to the same requests and measurement window. Use the same objective and allowance when interpreting the two panels together.

## What I verified

- All three West ALB targets were healthy across two Availability Zones. The target group checks `/metrics` for HTTP 200.
- Both West EKS workers were Ready, with one worker in each Availability Zone. Zone 1 also reported two Ready workers.
- AWS reported the West Aurora cluster as Available with two DB instances, five-day backup retention, and the East cluster as its replication source.

## Screenshots

All required screenshots are available as PDFs in the project folder.

## Disaster recovery

The [DR plan](dr_plan.md) covers incident declaration, stopping writes in the affected region, promoting the West Aurora replica, validating the application against the new writer, and redirecting traffic to the West ALB. It also documents how to restore replication coverage after recovery.

## Teardown

1. Destroy Zone 2 first so its dependencies on Zone 1 remain available during cleanup. AWS blocked deletion of the last West DB instance while it was a read replica. I promoted the West cluster, confirmed that the replication source had cleared, and applied a fresh destroy plan. Terraform removed the eight remaining resources, and the West state list was empty.
2. Uninstall `blackbox-exporter` and `prometheus` from the East EKS cluster before destroying it. I verified that both releases were gone and reviewed the Zone 1 destroy plan for 53 resources, including the primary Aurora cluster. That was the last verified Zone 1 teardown milestone.
3. After the East destroy completes, check that its Terraform state is empty. Check separately for manually created lab assets, including S3 buckets and AMI copies. Keep the Terraform state backends available until both stacks have been verified.
