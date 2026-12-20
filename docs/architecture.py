from diagrams import Cluster, Diagram, Edge
from diagrams.aws.compute import EC2, ECS
from diagrams.aws.integration import Eventbridge, SQS
from diagrams.aws.ml import Bedrock
from diagrams.aws.network import CloudFront, ELB
from diagrams.aws.management import SSM
from diagrams.aws.storage import EBS, S3
from diagrams.onprem.client import Users
from diagrams.onprem.database import PostgreSQL

graph_attr = {
    "fontsize": "16",
    "bgcolor": "white",
    "pad": "0.5",
    "nodesep": "0.8",
    "ranksep": "1.0",
    "splines": "ortho",
}

with Diagram(
    "Finnish-Bias-Tracker (AWS Cost-Optimized)",
    filename="fbt_aws_arch",
    outformat="png",
    show=False,
    direction="LR",
    graph_attr=graph_attr,
):
    users = Users("Users / Browser")
    cf = CloudFront("CloudFront\n(HTTPS / Static)")
    ingress = ELB("ALB or\nCloudflare Tunnel")

    with Cluster("AWS VPC (Single-AZ, no NAT GW)"):
        with Cluster("EC2 t4g (ARM64, ECS-Optimized)"):
            with Cluster("ECS Cluster (EC2 launch type)"):
                web_tasks = [
                    ECS("fbt-web\ntask 1"),
                    ECS("fbt-web\ntask 2"),
                ]
                pg_task = PostgreSQL("fbt-postgres\n(pgvector, 1 task)")
            ebs = EBS("gp3 EBS\n/mnt/pgdata")

    ssm = SSM("SSM Parameter Store\n& Session Manager")
    eb = Eventbridge("EventBridge\nSchedule")
    sqs = SQS("SQS Queue\n+ DLQ")
    bedrock = Bedrock("Amazon Bedrock\n(Mistral / Converse API)")
    s3_backup = S3("S3 Backup Bucket\n(nightly pg_dump)")

    users >> cf >> ingress >> web_tasks
    web_tasks >> Edge(label="127.0.0.1:5432") >> pg_task
    pg_task >> Edge(style="dashed", label="bind mount") >> ebs

    ssm >> Edge(style="dotted", label="secrets / no SSH") >> web_tasks
    eb >> sqs >> Edge(label="async batch") >> web_tasks
    web_tasks >> Edge(label="IAM role\nInvokeModel") >> bedrock
    pg_task >> Edge(style="dashed", label="cron / dump") >> s3_backup