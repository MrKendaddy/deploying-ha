# Infrastructure

## AWS Zones

| Stack | AWS region | Configured availability zones | Role |
|---|---|---|---|
| Zone 1 | `us-east-2` (Ohio) | `us-east-2a`, `us-east-2b` | Primary application and database |
| Zone 2 | `us-west-1` (N. California) | `us-west-1a`, `us-west-1c` | Standby application and cross-region database replica |

Terraform deployments completed in both Regions. Zone 1 has three registered web targets and two Ready EKS workers. Its Terraform configuration specifies two Aurora instances and five-day backup retention. In Zone 2, all three web targets were Healthy, two EKS workers were Ready across separate AZs, and `udacity-db-cluster-s` was Available with two DB members, five-day backup retention, and Zone 1 as its replication source.

## Servers and Clusters

### Table 1.1 Summary

| Asset | Purpose | Size | Qty | DR |
|---|---|---|---|---|
| VPC, subnets, and routes | Connect the regional application, workers, and database | Public and private subnets | 1 VPC across at least 2 AZs per region | Deploy independently in both regions using Terraform. |
| Internet and NAT gateways | Provide public connectivity and private-subnet egress | Managed gateways | 1 internet gateway and 1 NAT gateway per VPC in current code | Recreate in the standby region. For AZ-resilient egress, deploy a NAT gateway per AZ and route each private subnet through its local gateway. |
| Ubuntu-Web (EC2 and application AMIs) | Run Nginx and the Flask API | `t3.micro` | At least 3 instances per region across multiple AZs | Keep a tested application AMI copy in each region and rebuild instances from the regional image. |
| `udacity-lb-tf` (Application Load Balancer) | Distribute HTTP traffic on port 80 to healthy EC2 targets | N/A (managed service) | 1 ALB per region across multiple AZs | Predeploy the standby ALB, attach its three targets, and direct application traffic to it after recovery checks. |
| `udacity-cluster` (EKS and workers) | Run the monitoring workloads | Managed control plane and worker node group | 1 cluster and 2 workers per region | Spread workers across AZs and redeploy monitoring from versioned Helm settings. |
| Aurora MySQL primary and secondary (`udacity-db-cluster` / `udacity-db-cluster-s`) | Store application data | `db.t3.medium` | 1 cluster and 2 DB instances across multiple AZs per region | Replicate Zone 1 to Zone 2. Retain automated backups for 5 days on both clusters and test restore and promotion. |
| Prometheus, Grafana, and exporters | Scrape Flask and infrastructure metrics, probe endpoints, and display SLOs | Kubernetes workloads | 1 deployed in Zone 1. Zone 2 is a DR deployment target. | Redeploy Helm releases and scrape settings. Export dashboards and alert rules. Protect persisted metric history if it must survive a regional outage. |
| S3 Terraform state and source repository | Track infrastructure ownership and preserve rebuild instructions | Regional S3 backends and Git | 1 state bucket per stack and 1 source repository | Enable state versioning, protect access, and test recovery of a state version. Retain an encrypted recovery copy accessible during a regional outage. |
| IAM, security groups, and application secrets | Authorize services and control network and database access | Roles, policies, and regional configuration | Per service as required | Recreate policies and network rules from code. Make application secrets available securely in the standby region and validate emergency access. |
| Application DNS or client endpoint | Direct users to the active ALB | Application hostname or documented client endpoint | 1 active application endpoint | Prepare a DNS cutover or documented client endpoint switch. Record both ALB names and rehearse the switch. |

### Descriptions

- **VPC, subnets, and routes.** Each Region has a separate VPC with public and private subnets spanning multiple Availability Zones. Terraform rebuilds the network and routing in the standby Region.
- **Internet and NAT gateways.** The internet gateway provides public connectivity, and the NAT gateway provides private-subnet egress. The current single NAT gateway per VPC is a shared dependency for private workloads that need internet access.
- **Ubuntu-Web.** Three EC2 instances per Region run Nginx and Flask behind the regional ALB. The West instances are spread across two AZs. Regional AMI copies let Terraform rebuild the application tier during recovery.
- **`udacity-lb-tf`.** The regional ALB forwards HTTP port 80 traffic to healthy Ubuntu-Web targets across two AZs. The West target group uses `/metrics` with HTTP 200 as its health check. An authenticated API smoke test verifies application behavior before DNS failover.
- **`udacity-cluster`.** EKS runs the monitoring workloads. Each Region has a cluster configured for two workers. Both West workers were Ready, one in each AZ. Versioned Helm settings allow the monitoring workloads to be redeployed during recovery.
- **Aurora MySQL.** The Zone 1 writer replicates asynchronously to the Zone 2 read replica cluster. A reader in another AZ supports local failover in the primary Region. Zone 2 promotion restores write capability during regional recovery. Five-day automated retention supports point-in-time recovery.
- **Prometheus, Grafana, and exporters.** Prometheus, Grafana, and the exporters were deployed only in Zone 1. Prometheus collects metrics, and Grafana displays the SLO dashboard. Versioned Helm values, dashboard exports, and scrape settings support redeployment in the standby Region. Back up or remotely store historical metrics if they must survive a regional outage.
- **S3 Terraform state and source repository.** State tracks resource ownership, and Git preserves the deployment configuration. Versioned and encrypted state backups plus regional AMI copies support recovery if the primary Region is unavailable.
- **IAM, security groups, and application secrets.** Shared IAM attachments are managed in Zone 1 state and referenced by Zone 2. Regional security groups govern application and database access. Standby secrets must be available securely before failover. Destroying the Zone 1 stack could remove IAM permissions that Zone 2 uses.
- **Application DNS or client endpoint.** The public hostname directs clients to the active ALB. During failover, point its DNS record to the Zone 2 ALB after the API passes read and write tests against the promoted database.

## DR Plan

### Pre-Steps

1. Deploy the Terraform configuration for Zone 1 in `us-east-2` and Zone 2 in `us-west-1`. Verify that each stack has three EC2 instances, two EKS workers, a VPC spanning two AZs, and an ALB with three healthy targets.
2. Verify that Zone 2 Aurora uses the Zone 1 cluster as its replication source, has two instances across separate AZs, and retains automated backups for five days. Confirm the same retention on the primary. Write a uniquely named test event in Zone 1 and read it from the Zone 2 Aurora reader endpoint to confirm end-to-end replication. Record normal replication lag.
3. Verify standby AMI, IAM, secrets, database connectivity, ALB target health, and monitoring. Rehearse restoring a snapshot into an isolated cluster. Record the last restorable time and verify representative data.
4. Record the two ALB endpoints, the standby DB identifier, the application configuration required to switch writers, and who can approve a cutover. Agree on a recovery time objective (RTO) and a recovery point objective (RPO). The business requirements provide no numeric RTO or RPO. Measure both in a drill before making commitments.

### Steps

1. **Declare the incident.** Confirm the outage using external probes, ALB target health, and database status. For a single instance or AZ failure, use the surviving regional capacity and replace or recover the failed resources. Invoke regional DR when the primary region cannot meet the recovery objective.
2. **Prevent competing writes.** Stop or isolate Zone 1 writers, including background jobs. Record the last known replication position or lag. For a planned cutover, pause writes and wait for the replica to catch up. For an unplanned outage, record the potential data-loss window and obtain approval before promotion.
3. **Recover the database in Zone 2.** Promote the standby Aurora cluster and wait for its writer endpoint to become available. If replica recovery is unsuitable, restore the latest usable backup or snapshot into Zone 2 and verify its recovery point. Update Zone 2 application secrets or configuration to use the recovered writer endpoint and reconnect the application.
4. **Validate and shift traffic.** Confirm three healthy ALB targets, two Ready EKS workers, and a successful authenticated API read and write through the standby ALB. Update the application’s DNS record to point to the Zone 2 ALB DNS name. Verify the application through its public hostname. Watch request success, p90 latency, throughput, and error budget during the cutover.
5. **Restore DR coverage.** Record actual downtime and data loss. Keep Zone 2 as the sole writer until a replacement replica is seeded from it and verified. Reconcile Terraform with the promoted topology before applying further changes. If returning traffic to Zone 1, use a planned cutover with writes paused, replication caught up, and the same smoke checks.
