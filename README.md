# ☁️ CloudServe: IT Service Desk with a Complete AWS DevOps Pipeline

> A ticketing web app for reporting and tracking IT issues, built to demonstrate the full path from `git push` to a running service on AWS: **Docker → Amazon ECR → AWS Systems Manager → EC2**, driven by **Jenkins** and **GitHub Actions (OIDC)**, with all infrastructure defined in **Terraform**.

![Python](https://img.shields.io/badge/Python-3.11-3776AB?logo=python&logoColor=white)
![Flask](https://img.shields.io/badge/Flask-3.1-000000?logo=flask&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?logo=docker&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-EC2%20%7C%20ECR%20%7C%20SSM%20%7C%20IAM%20%7C%20CloudWatch-FF9900?logo=amazonaws&logoColor=white)
![Jenkins](https://img.shields.io/badge/Jenkins-CI%2FCD-D24939?logo=jenkins&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-OIDC-2088FF?logo=githubactions&logoColor=white)
![Kubernetes](https://img.shields.io/badge/k3s-Kubernetes-326CE5?logo=kubernetes&logoColor=white)
![Tests](https://img.shields.io/badge/tests-24%20pytest-brightgreen?logo=pytest&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-blue)

<p align="center">
  <img src="docs/screenshots/01-home.png" alt="CloudServe landing page" width="100%">
</p>

> ### 🟡 About the live demo
> CloudServe was deployed and ran on AWS EC2. **The instance is intentionally stopped to avoid idle cloud charges**, so there is no clickable demo link. Everything is documented instead: [screenshots of the running app](#-screenshots), [evidence from the pipeline and AWS console](#-deployment-evidence), and all the code that produced it. [Why there is no live link](#-why-there-is-no-live-demo-link) explains the reasoning, and the app also runs locally with a [single Docker command](#-run-it-locally).

---

## Table of Contents

- [Overview](#overview)
- [Why there is no live demo link](#-why-there-is-no-live-demo-link)
- [Screenshots](#-screenshots)
- [Features](#features)
- [Architecture](#architecture)
- [CI/CD pipelines](#cicd-pipelines)
- [Safe deployments and rollback](#safe-deployments-and-rollback)
- [Infrastructure as Code](#infrastructure-as-code)
- [Containers and Kubernetes](#containers-and-kubernetes)
- [Deployment evidence](#-deployment-evidence)
- [Security design](#security-design)
- [Cost control](#cost-control)
- [Tech stack](#tech-stack)
- [Project structure](#project-structure)
- [Run it locally](#-run-it-locally)
- [Reproduce the AWS deployment](#reproduce-the-aws-deployment)
- [Tests](#tests)
- [Verification results](#verification-results)
- [Limitations and roadmap](#limitations-and-roadmap)
- [Skills demonstrated](#skills-demonstrated)

---

## Overview

Employees report technical problems by email or chat, and nobody can see who is handling what. **CloudServe** is a small IT service desk: users raise tickets, follow them through *Open → In Progress → Resolved → Closed*, and talk to the administrator handling them. Administrators see the whole queue, assign tickets and change status and priority, and every change is logged.

The application is deliberately simple. The **engineering focus of this project is the delivery platform around it**: how a code change becomes a running, versioned, monitored service on AWS without manual steps.

| | |
|---|---|
| **Application** | Python / Flask ticketing app, SQLite storage, server-rendered UI, gunicorn |
| **Packaging** | Docker image (`python:3.11-slim`, non-root user), stored in a private **Amazon ECR** repo and tagged with the Git commit SHA |
| **CI/CD** | Two independent pipelines for the same flow: a **Jenkins** pipeline (webhook-triggered) and a **GitHub Actions** workflow (keyless **OIDC** login to AWS) |
| **Deployment** | **AWS Systems Manager** sends a deploy command to EC2, so no SSH, no open port 22 and no stored AWS keys |
| **Infrastructure** | **Terraform**, split into `network`, `compute` and `monitoring` modules (VPC, subnet, IGW, routes, security group, EC2, IAM, SNS, CloudWatch alarm) |
| **Orchestration** | The same image was also run on a single-node **k3s** Kubernetes cluster on EC2 |
| **Region** | AWS Asia Pacific (Mumbai), `ap-south-1` |

---

## 🟡 Why there is no live demo link

A portfolio project does not need to run 24/7, and leaving cloud resources on while nobody is using them is an avoidable bill. So the environment follows a cost-aware workflow:

1. **Provision on demand.** The whole environment is Terraform code (`terraform apply` rebuilds it; `terraform plan` showed *"No changes. Your infrastructure matches the configuration."*).
2. **Stop when idle.** `scripts/stop-ec2.ps1` and `scripts/start-ec2.ps1` switch the server off and on with one command each, via the AWS CLI.
3. **Deploy by pushing.** Once the instance is up, a push to `main` rebuilds and redeploys the app automatically.

That is how real teams treat dev and test environments, and the project is built so it costs nothing while stopped. Instead of a link that may point to a cold or dead server, this README gives you checkable evidence:

| You want to verify... | Where to look |
|---|---|
| The app works end to end | [Screenshots](#-screenshots): sign-up, login, ticket creation, ticket detail with activity log, dashboard |
| A push really triggers the pipeline | [Jenkins](#-deployment-evidence) job with 14 builds (build #14 started by a GitHub push, 37 s) and the [GitHub Actions run](#-deployment-evidence) |
| Images are versioned in a private registry | [ECR screenshot](#-deployment-evidence): 24 images tagged by commit SHA plus `latest` |
| The infrastructure is code, not console clicks | [`terraform/`](terraform) plus the [init / plan / apply evidence](#infrastructure-as-code) |
| The server is locked down | [Security group](#-deployment-evidence): only ports 80 and 443 inbound, no SSH |
| It ran on Kubernetes too | [`kubectl` output](#containers-and-kubernetes): node `Ready`, deployment `1/1`, pod `Running` |

Account IDs, IP addresses, resource IDs, domain names and usernames are **redacted** in all screenshots. A live walkthrough can be arranged on request.

---

## 📸 Screenshots

Captured from the running EC2 deployment.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/02-login.png" alt="Login page"><br><sub><b>Login:</b> clean, two-panel auth screen with show/hide password</sub></td>
    <td width="50%"><img src="docs/screenshots/03-register.png" alt="Registration page"><br><sub><b>Sign-up:</b> input validation and a live password-strength meter (10+ characters)</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/04-dashboard-empty.png" alt="Empty dashboard"><br><sub><b>Dashboard:</b> personal workspace with ticket counters by status</sub></td>
    <td width="50%"><img src="docs/screenshots/07-dashboard-tickets.png" alt="Dashboard with tickets"><br><sub><b>Ticket list:</b> status distribution bar, filters, search</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/05-new-ticket.png" alt="New ticket form"><br><sub><b>Report an issue:</b> category, priority guide and optional attachment (PNG, JPG, PDF, TXT, LOG up to 5 MB)</sub></td>
    <td width="50%"><img src="docs/screenshots/06-ticket-detail.png" alt="Ticket detail with timeline"><br><sub><b>Ticket detail:</b> progress tracker, activity log and conversation thread</sub></td>
  </tr>
</table>

<details>
<summary>Landing page after an automated pipeline deployment</summary>
<br>
A code change (commit message "demo") changed the hero text. It went through the pipeline with no manual step and appeared on the server.
<br><br>
<img src="docs/screenshots/08-home-after-pipeline-deploy.png" alt="Landing page after a pipeline deployment" width="100%">
</details>

---

## Features

**For users**
- Register and log in (passwords hashed with Werkzeug, minimum length 10).
- Create tickets with a title, description, category (Hardware, Software, Network, Account Access, Other) and priority (Low to Critical), plus one optional attachment.
- Follow each ticket through four statuses and reply in a per-ticket conversation.
- Dashboard with status counters, filtering and search. Tickets are **private**: users only see their own.

**For administrators**
- See the full queue, assign tickets to an administrator, and change status and priority.
- A built-in **audit trail** records every status, priority and assignee change with who and when.
- The first admin account is bootstrapped from environment variables supplied at deploy time, never from code.

**Platform features**
- `/health` endpoint used by the deploy script to verify a release before it takes traffic.
- Dark and light themes, responsive layout, no front-end framework.

---

## Architecture

<p align="center">
  <img src="docs/architecture/cicd-architecture.png" alt="CI/CD architecture: GitHub to Jenkins or GitHub Actions, Docker build, ECR, SSM, EC2" width="90%">
</p>

```mermaid
flowchart LR
    Dev([Developer]) -- git push main --> GH[(GitHub repository)]
    GH -- webhook --> J[Jenkins pipeline]
    GH -- push event --> GA[GitHub Actions workflow]

    J --> B1[Build Docker image]
    GA -- OIDC role, no stored keys --> B2[Build Docker image]
    B1 --> ECR[(Amazon ECR<br/>tag = commit SHA)]
    B2 --> ECR

    J --> SSM{{AWS Systems Manager<br/>Run Command}}
    GA --> SSM
    SSM --> EC2

    subgraph AWS["AWS ap-south-1 (provisioned by Terraform)"]
        direction TB
        subgraph VPC["VPC / public subnet"]
            EC2["EC2 t3.micro<br/>nginx :80 → Docker container :5000"]
        end
        PS[(SSM Parameter Store<br/>secrets)]
        CW[CloudWatch high-CPU alarm] --> SNS[SNS alerts topic]
    end

    ECR -. pull image .-> EC2
    PS -. secrets at deploy time .-> EC2
    Users([Users]) -- HTTP --> EC2
```

**How a release flows**

1. A push to `main` starts the pipeline: the Jenkins job through a GitHub webhook, and the GitHub Actions workflow directly (it ignores changes outside `app/**`, the deploy script and the workflow file).
2. The pipeline builds the Docker image and pushes it to a private **ECR** repository, tagged with the full **commit SHA** so every running version is traceable to code.
3. It prepares a deployment command and sends it to the instance with **SSM Run Command**. The deploy script is downloaded from the exact commit and byte-compared with the checked-out copy, so what runs is what was reviewed.
4. On the instance, the script pulls the image from ECR, starts it, and **health-checks it before switching traffic**.

---

## CI/CD pipelines

The same delivery flow is implemented twice, which makes the trade-offs easy to compare.

| | **Jenkins** (`Jenkinsfile`) | **GitHub Actions** (`.github/workflows/deploy.yml`) |
|---|---|---|
| Trigger | GitHub webhook to the Jenkins server | `push` to `main` (path-filtered) and manual `workflow_dispatch` |
| AWS access | AWS CLI credentials configured on the Jenkins server (identity is verified in its own stage; the account ID is read from it at run time, so nothing is hardcoded) | **OIDC**: assumes an IAM role for the job duration, no long-lived keys |
| Stages | Checkout → Validate tools and AWS identity → **Run tests** → Build image → Push to ECR → Prepare deployment → Deploy through SSM → Post actions | **Test job (pytest)**, then: Configure AWS (OIDC) → ECR login → Build and push → Prepare command → Deploy via SSM → Clean up |
| Targeting | Instance ID from a Jenkins environment variable | Instances selected by tag (`Project=cloudserve`, `Environment=dev`) |
| Observed run time | ~37 s (build #14) | ~1 min 13 s (run #4) |
| Server needed | Yes, a separate EC2 host that must be patched and secured | No |

Other details worth noting:
- **Tests gate the deploy:** both pipelines run the [pytest suite](#tests) first, and a failing test stops the release before any image is built or pushed.
- **Concurrency control:** Jenkins has `disableConcurrentBuilds`, and the Actions workflow uses a `concurrency` group, so two deployments can never overlap.
- **Deployment polling:** both pipelines wait for the SSM command to finish and fail the build with the remote output if it fails or times out.
- **Least privilege:** the workflow requests only `contents: read` and `id-token: write`.
- The execution screenshots in [Deployment evidence](#-deployment-evidence) were captured before the test stage was added, so they show the earlier seven-stage Jenkins flow.
- The Jenkins history shows failed builds early on (last failure: **#5**) followed by a stable run of passing builds (**#10 to #14**), the usual shape of real pipeline debugging.

---

## Safe deployments and rollback

[`scripts/deploy-on-ec2.sh`](scripts/deploy-on-ec2.sh) runs on the server and does more than `docker run`:

```mermaid
flowchart TD
    A[Fetch secrets from SSM Parameter Store<br/>write 600-permission env file] --> B[docker pull image from ECR]
    B --> C[Start candidate container on 127.0.0.1:5001]
    C --> D{GET /health OK<br/>within 60 s?}
    D -- No --> X[Remove candidate and abort<br/>existing service untouched]
    D -- Yes --> E[Stop current container<br/>keep it renamed as previous]
    E --> F[Start new container on 127.0.0.1:5000<br/>restart=unless-stopped]
    F --> G{GET /health OK?}
    G -- Yes --> H[Deployment succeeded]
    G -- No --> R[Roll back: restore previous container]
```

- A **candidate container is tested first** on a different port, so a broken image never replaces a working one.
- If the new container fails its health check, the script **automatically rolls back** to the previous container.
- Application secrets (secret key, admin credentials) come from **SSM Parameter Store** with decryption at deploy time and are written to a temporary `600` env file that is deleted on exit, so nothing sensitive is stored in the repo or the image.
- The container is only published on `127.0.0.1`. **nginx** on the host is the single public entry point.

---

## Infrastructure as Code

<p align="center">
  <img src="docs/architecture/iac-architecture.png" alt="Infrastructure automation architecture with Terraform modules" width="90%">
</p>

All AWS resources live in [`terraform/`](terraform) as three reusable modules called from a root configuration:

| Module | Resources |
|---|---|
| `network` | VPC (`10.20.0.0/16`), public subnet, internet gateway, route table and association, web security group (inbound 80 and 443 only) |
| `compute` | Amazon Linux 2023 AMI lookup, EC2 `t3.micro`, IAM role with `AmazonSSMManagedInstanceCore` and `AmazonEC2ContainerRegistryReadOnly`, instance profile, bootstrap script that installs Docker and an nginx reverse proxy |
| `monitoring` | SNS alerts topic and a CloudWatch alarm on average CPU above 80% for two 5-minute periods |

Hardening applied in code: **IMDSv2 required**, **encrypted gp3 root volume**, **no SSH ingress and no key pair** (the instance is managed through SSM), and provider `default_tags` (`Project`, `Environment`, `ManagedBy`) on every resource, which the GitHub Actions workflow also uses to find its deployment target.

A documented, safe teardown procedure (`plan -destroy` first, state backup, post-checks) is in [`TERRAFORM_TEARDOWN.md`](TERRAFORM_TEARDOWN.md).

<table>
  <tr>
    <td width="50%"><img src="docs/iac/terraform-init.png" alt="terraform init"><br><sub><b><code>terraform init</code></b> initialises modules and the AWS provider</sub></td>
    <td width="50%"><img src="docs/iac/terraform-apply-and-describe.png" alt="terraform apply and AWS CLI describe-instances"><br><sub><b><code>terraform apply</code></b> completes, and the AWS CLI confirms the instance is <i>running</i></sub></td>
  </tr>
</table>

<p align="center">
  <img src="docs/iac/terraform-plan.png" alt="terraform plan showing no changes" width="85%">
  <br><sub><b><code>terraform plan</code></b> refreshes every resource and reports <i>"No changes. Your infrastructure matches the configuration."</i> (resource IDs redacted)</sub>
</p>

---

## Containers and Kubernetes

[`app/Dockerfile`](app/Dockerfile): `python:3.11-slim`, dependencies installed in a cached layer, application copied in, a dedicated **non-root `appuser`**, persistent data and upload directories under `/var/lib/cloudserve`, served by **gunicorn** (2 workers) on port 5000.

The registry holds a commit-tagged image for each build (about 48 MB compressed), which is what makes rollback and traceability possible. The same image was also deployed to a **single-node k3s (Kubernetes) cluster** on EC2 as a separate exercise: node `Ready` on containerd, `cloudserve` Deployment `1/1` available, pod `Running`.

<p align="center">
  <img src="docs/architecture/container-architecture.png" alt="Container architecture: Docker on EC2 and k3s on EC2, both pulling from ECR" width="85%">
</p>

<p align="center">
  <img src="docs/deployment/k3s-kubectl.png" alt="kubectl output: node Ready, pod Running, deployment 1/1" width="100%">
  <br><sub><code>kubectl</code>: node, pod and deployment status (hostnames and IPs redacted). The pod's 4 earlier restarts show Kubernetes self-healing.</sub>
</p>

---

## 🔍 Deployment evidence

Screenshots from the live environment (identifiers redacted).

### Jenkins

<table>
  <tr>
    <td width="50%"><img src="docs/deployment/jenkins-job.png" alt="Jenkins job with build history"><br><sub><b>Job overview:</b> last successful build #14; earlier failures (#5) fixed along the way</sub></td>
    <td width="50%"><img src="docs/deployment/jenkins-stage-view.png" alt="Jenkins stage view for build 14"><br><sub><b>Build #14 stage view:</b> started by a GitHub push; all seven stages green in 37 s</sub></td>
  </tr>
</table>

### GitHub Actions (OIDC)

<img src="docs/deployment/github-actions-run.png" alt="GitHub Actions run with OIDC login, ECR push and SSM deployment" width="100%">

<sub>Every step passed: AWS credentials via <b>OIDC</b>, ECR login, build and push, and deployment through <b>AWS Systems Manager</b>.</sub>

### Amazon ECR: versioned images

<img src="docs/deployment/ecr-repository.png" alt="ECR repository with 24 commit-tagged images" width="100%">

<sub>24 images, each tagged with its Git commit SHA, plus <code>latest</code>. The <i>Last pulled at</i> column shows the EC2 host pulling them for deployment.</sub>

### Amazon EC2 and network access

<img src="docs/deployment/ec2-instance.png" alt="EC2 instance summary: running, t3.micro, Mumbai region, IAM role attached" width="100%">

<sub>Instance <code>cloudserve-dev-server</code> (t3.micro, Mumbai) in a Terraform-created VPC and subnet, with the SSM instance role attached and IMDSv2 required.</sub>

<img src="docs/deployment/ec2-security-group.png" alt="Security group: inbound 80 and 443 only" width="100%">

<sub>Security group: <b>only HTTP (80) and HTTPS (443) inbound</b>. There is no SSH rule.</sub>

### Cost control

<p align="center">
  <img src="docs/iac/stop-ec2-script.png" alt="stop-ec2.ps1 moving the instance from running to stopping" width="70%">
  <br><sub><code>scripts/stop-ec2.ps1</code> moves the instance from <i>running</i> to <i>stopping</i> with a single command</sub>
</p>

---

## Security design

| Area | What is implemented |
|---|---|
| **Cloud access** | OIDC federation for GitHub Actions, SSM instead of SSH, an IAM instance role with two managed policies, IMDSv2 required |
| **Network** | Security group allows only 80 and 443 inbound; the container listens on loopback only, behind nginx |
| **Secrets** | Stored in SSM Parameter Store (SecureString), injected at deploy time into a `600` file that is removed afterwards; `.gitignore` excludes state files, `.env` files and keys |
| **Authentication** | Hashed passwords, session cookies with `HttpOnly` and `SameSite=Lax` (and a `Secure` switch for HTTPS), role-based access (`user` / `admin`) |
| **Request safety** | CSRF protection on all forms (Flask-WTF), strict input validation, parameterised SQL, 5 MB request cap |
| **Uploads** | Extension allow-list **and** file-signature check (PNG, JPEG, PDF magic bytes, no binary in text/log files), random UUID file names on disk, access limited to the ticket owner and admins |
| **Container** | Runs as a non-root user, slim base image, `.dockerignore` |

---

## Cost control

- **Small footprint:** one `t3.micro` application server, one alarm and one SNS topic. The VPC, subnet, route table and internet gateway carry no direct charge.
- **Stop when idle:** CLI scripts stop and start the server. A stopped instance costs only its EBS volume.
- **Nothing extra to pay for deployment access:** SSM Run Command and OIDC have no additional service fee.
- **One-command cleanup:** everything Terraform created can be removed after a demo (`terraform destroy`; see the teardown guide).

---

## Tech stack

| Layer | Technology |
|---|---|
| **Backend** | Python 3.11, Flask 3.1, Flask-WTF (CSRF), gunicorn, SQLite |
| **Frontend** | Jinja2 templates, custom CSS (dark and light themes), vanilla JavaScript |
| **Containers** | Docker, Amazon ECR, k3s (Kubernetes) with containerd |
| **Testing** | pytest |
| **CI/CD** | Jenkins (declarative pipeline), GitHub Actions with OIDC |
| **Deployment** | AWS Systems Manager Run Command and Parameter Store, bash deploy script with health check and rollback, nginx |
| **IaC** | Terraform (AWS provider, modular layout) |
| **AWS** | EC2, VPC, IAM, ECR, SSM, CloudWatch, SNS |
| **Automation** | AWS CLI, PowerShell scripts |

---

## Project structure

```
cloudserve2/
├── app/
│   ├── app.py                 # Flask app: routes, auth, tickets, history, uploads, /health
│   ├── Dockerfile             # Production image (non-root, gunicorn)
│   ├── requirements.txt
│   ├── requirements-dev.txt   # Adds pytest for CI
│   ├── tests/                 # 24 pytest tests (auth, tickets, access control, uploads)
│   ├── templates/             # Jinja2 pages (landing, auth, dashboard, ticket views)
│   └── static/                # style.css, app.js
├── terraform/
│   ├── main.tf  variables.tf  outputs.tf  providers.tf  versions.tf
│   └── modules/
│       ├── network/           # VPC, subnet, IGW, routes, security group
│       ├── compute/           # EC2, IAM role and profile, bootstrap (Docker + nginx)
│       └── monitoring/        # SNS topic, CloudWatch CPU alarm
├── scripts/
│   ├── deploy-on-ec2.sh       # Pull, health-check candidate, swap, roll back on failure
│   ├── start-ec2.ps1          # Start the instances (found by tag) through the AWS CLI
│   └── stop-ec2.ps1           # Stop the instances (found by tag) through the AWS CLI
├── .github/workflows/deploy.yml   # GitHub Actions: OIDC → ECR → SSM
├── Jenkinsfile                # Jenkins pipeline
├── TERRAFORM_TEARDOWN.md      # Safe teardown runbook
└── LICENSE                    # MIT
```

---

## 🚀 Run it locally

**With Docker (recommended)**

```bash
git clone https://github.com/omkrve/cloudserve2.git
cd cloudserve2

docker build -t cloudserve ./app

docker run --rm -p 5000:5000 \
  -e SECRET_KEY="$(python3 -c 'import secrets; print(secrets.token_hex(32))')" \
  -e ADMIN_USERNAME=admin \
  -e ADMIN_EMAIL=admin@example.com \
  -e ADMIN_PASSWORD='choose-a-long-password' \
  cloudserve
```

Open **http://localhost:5000**, register a user, raise a ticket, then log in as the admin to manage it. The three `ADMIN_*` variables are optional and create the first administrator account. `SECRET_KEY` is required.

**Without Docker**

```bash
cd app
python -m venv venv && source venv/bin/activate     # Windows: venv\Scripts\activate
pip install -r requirements.txt
export SECRET_KEY="change-me"                        # Windows: $env:SECRET_KEY="change-me"
python app.py
```

Health check: `curl http://localhost:5000/health` returns `{"service": "cloudserve", "status": "healthy"}`.

**Run the tests**

```bash
cd app
pip install -r requirements-dev.txt
python -m pytest
```

---

## Reproduce the AWS deployment

Prerequisites: an AWS account, AWS CLI and Terraform installed, and a GitHub repository fork.

1. **Provision infrastructure**
   ```bash
   cd terraform
   terraform init
   terraform plan
   terraform apply
   ```
2. **Create the ECR repository** named `cloudserve` in `ap-south-1`.
3. **Create the application secrets** in SSM Parameter Store: `/cloudserve/dev/secret-key` (SecureString), `/cloudserve/dev/admin-username`, `/cloudserve/dev/admin-email`, `/cloudserve/dev/admin-password` (SecureString).
4. **GitHub Actions:** create an IAM role named `CloudServeGitHubActionsRole`, trusted by GitHub's OIDC provider for your repo (permissions: ECR push and SSM `SendCommand`/read). Then add a repository **variable** `AWS_ACCOUNT_ID` under *Settings → Secrets and variables → Actions → Variables*. No account IDs are stored in the repo.
5. **Jenkins (optional):** run a Jenkins server with Docker and the AWS CLI, create a pipeline job from the `Jenkinsfile`, and add a GitHub push webhook. Add a global environment variable `CLOUDSERVE_INSTANCE_ID` (the app server's instance ID); the account ID is read from the AWS identity at run time.
6. **Deploy:** push to `main`. The workflow builds, pushes to ECR and deploys through SSM. The app is then served on the instance's public IP, port 80.
7. **Stop to save cost:** `./scripts/stop-ec2.ps1` finds the tagged instance and stops it (`./scripts/start-ec2.ps1` brings it back). Pass `-InstanceIds` to target other instances, such as the Jenkins server.

---

## Tests

`app/tests/` holds **24 pytest tests** that run against the real Flask app with a throw-away SQLite database. They need no AWS access and run in about 3 seconds, locally and as the first stage of both pipelines.

| Area | What is covered |
|---|---|
| Health and pages | `/health` payload, landing page, 404 handling |
| Registration and login | Password length and username rules, duplicate users, wrong password, password stored as a hash, protected routes redirect to login |
| Tickets | Creating and viewing, validation of title, description, category and priority, audit-trail entry on creation, comments |
| Access control | A user cannot read or comment on another user's ticket, regular users cannot manage tickets, admins can view and update any ticket, status changes are logged, invalid status is rejected, dashboards show only your own tickets |
| Uploads | Fake PNG rejected by file signature, disallowed extension rejected, attachment download limited to the owner and admins |
| Security settings | CSRF enforced on forms, session cookie flags |

---

## Verification results

Results recorded while building the project:

| Area | Check | Result |
|---|---|---|
| Source control | Code, pipelines and Terraform in one repository | ✅ Pass |
| Automation | Push to GitHub starts the Jenkins build ("Started by GitHub push") | ✅ Pass |
| Build | Docker image builds in the pipeline | ✅ Pass |
| Registry | Image pushed to ECR and tagged by commit | ✅ Pass (24 tagged images) |
| Deployment | Image deployed through SSM, success message printed | ✅ Pass |
| Secure access | GitHub Actions authenticates through OIDC | ✅ Pass |
| IaC | `terraform init` / `plan`: no drift between code and AWS | ✅ Pass |
| IaC | VPC, subnet, gateway, route table, security group, IAM role, SNS topic, CloudWatch alarm exist | ✅ Pass |
| Server | EC2 running, 3/3 status checks, Systems Manager *Online* | ✅ Pass |
| Operations | Stop script (running → stopping) and start script (stopped → pending) | ✅ Pass |
| Containers | Docker 25 active, container running gunicorn on port 5000 | ✅ Pass |
| Kubernetes | k3s node Ready, Deployment 1/1, Pod Running | ✅ Pass |
| Application | Home page loads from the server's public IP | ✅ Pass |
| Tests | 24 pytest tests pass (auth, tickets, access control, uploads) | ✅ Pass (run locally; the pipeline stages that run them are new and not yet exercised on AWS) |

---

## Limitations and roadmap

Honest about where this is a demo rather than production:

- **Single instance, no high availability:** one EC2 server runs the app (and a separate one runs Jenkins).
- **HTTP only:** TLS is not yet terminated (the `Secure` cookie flag is off for that reason). Next step: ALB or CloudFront with an ACM certificate.
- **SQLite on one disk:** fine for a demo, but a managed database (RDS) would be needed to scale.
- **Test coverage is functional, not exhaustive:** the 24 tests cover the core flows and access control, but there are no load tests or browser-level tests.
- **Terraform state is local:** it should move to an S3 backend with locking, and the Jenkins host should be brought under Terraform too.
- **Rollback is script-level:** the previous container is restored automatically on a failed health check, but redeploying an older ECR tag is manual.

**Roadmap**

- [ ] Add a lint step and an image vulnerability scan (for example Trivy) to both pipelines
- [ ] HTTPS via ALB and ACM, with the app moved to an Auto Scaling group
- [ ] Remote Terraform state (S3 and DynamoDB locking) and separate `dev` / `staging` environments
- [ ] Move to Amazon ECS or EKS, with RDS for persistence
- [ ] ECR lifecycle policy for old images, and CloudWatch Logs and dashboards for the container

---

## Skills demonstrated

| Area | Evidence in this project |
|---|---|
| **CI/CD** | Two working pipelines (Jenkins and GitHub Actions), webhook and path-filtered triggers, concurrency control, deployment polling |
| **Infrastructure as Code** | Modular Terraform, plan/apply workflow, drift check, tagging strategy, documented teardown |
| **AWS** | EC2, VPC networking, IAM roles and OIDC federation, ECR, Systems Manager (Run Command and Parameter Store), CloudWatch, SNS |
| **Containers** | Production Dockerfile, commit-tagged registry workflow, Docker host deployment, k3s Kubernetes deployment |
| **Reliability** | Health-checked candidate deployments with automatic rollback, restart policies, CPU alarm |
| **Security** | Keyless cloud auth, no SSH, least-privilege permissions, secrets management, CSRF, validated uploads |
| **Testing** | pytest suite with access-control and upload-security tests, wired into both pipelines as a release gate |
| **Cost awareness** | Small footprint, stop/start automation, reproducible environment that can be destroyed and rebuilt |
| **Application development** | Flask app with auth, role-based access, audit trail and file handling, plus a polished responsive UI |
