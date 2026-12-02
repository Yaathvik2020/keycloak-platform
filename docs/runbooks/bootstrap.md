# Runbook: bootstrap a new AWS account or environment

One-time steps, in order.

1. **State bucket:** create the S3 bucket `example-tfstate-<account>` with versioning and encryption,
   and block public access.
2. **GitHub OIDC provider:** create the IAM OIDC provider `token.actions.githubusercontent.com`
   (audience `sts.amazonaws.com`) in the account.
3. **AWS infra** (platform admin, from a laptop or admin pipeline):
   ```bash
   cd terraform/aws-infra
   terraform init -backend-config=env/dev.backend.hcl
   terraform plan -var-file=env/dev.tfvars -out=tfplan && terraform apply tfplan
   ```
   Do dev first: it creates the shared ECR repo and the ECR push role.
4. **Put outputs into helmfile values:** `aurora_writer_endpoint` → `deploy/environments/<env>.yaml: keycloak.db.host`,
   and `external_secrets_role_arn` → `aws.externalSecretsRoleArn`.
5. **First image:** push the tag `v26.8.2-r1` (release-image workflow).
6. **First deploy:** Actions → deploy → env, tag. The operator creates the
   `keycloak-initial-admin` secret with a temporary admin.
7. **Create the Terraform service client** (the only manual Keycloak step):
   - Log in with the initial admin over port-forward:
     `kubectl -n iam port-forward svc/keycloak-service 8080`
   - In the master realm, create client `terraform`: client authentication ON, service accounts ON,
     standard flow OFF, direct access grants OFF.
   - Service account roles: `admin` (or `create-realm` plus per-realm `realm-admin`).
   - Copy the secret into SSM:
     `aws ssm put-parameter --name /keycloak/<env>/terraform-client-secret --type SecureString --overwrite --value '<secret>'`
   - Create named break-glass admin users with MFA, then **delete the temporary initial admin**.
8. **GitHub:** create environments `dev`, `stage` and `prod` (stage/prod: required reviewers, and
   protect `prod` to the `main` branch only). Add repo variables `AWS_ACCOUNT_ID` and `ECR_PUSH_ROLE_ARN`.
9. **Keycloak config:** merge any change under `terraform/keycloak-config`, or run the workflow
   manually for stage and prod.
