locals {
  #   ecr_policy = [
  #     {
  #       actions = [
  #         "ecr:GetAuthorizationToken",
  #         "ecr:BatchCheckLayerAvailability",
  #         "ecr:GetDownloadUrlForLayer",
  #         "ecr:GetRepositoryPolicy",
  #         "ecr:DescribeRepositories",
  #         "ecr:ListImages",
  #         "ecr:DescribeImages",
  #         "ecr:BatchGetImage",
  #         "ecr:GetLifecyclePolicy",
  #         "ecr:GetLifecyclePolicyPreview",
  #         "ecr:ListTagsForResource",
  #         "ecr:DescribeImageScanFindings",
  #         "ecr:InitiateLayerUpload",
  #         "ecr:UploadLayerPart",
  #         "ecr:CompleteLayerUpload",
  #         "ecr:PutImage"
  #       ]
  #       resources = []
  #     },
  #     {
  #       actions   = ["ecr:GetAuthorizationToken"]
  #       resources = ["*"]
  #     }
  #   ]

  ecr_repos = [
    {
      name            = "teehr-hub/jupyter-driver"
      max_image_count = 6
    },
    {
      name            = "teehr-hub/spark-executor"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/teehr-prefect"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/panel-dashboards"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/teehr-api"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/teehr-dashboards"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/teehr-frontend"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/keycloak-theme"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/db-backup"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/xpublish-api"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/teehr-control-plane"
      max_image_count = 5
    },
    {
      # The control plane plus teehr-icechunk: gridded runs' jobs (teehr-cloud-core control-plane/garden.yaml).
      name            = "teehr-hub/teehr-control-plane-icechunk"
      max_image_count = 5
    },
    {
      name            = "teehr-hub/teehr-prefect-v1"
      max_image_count = 5
    },
    {
      # teehr-prefect-v1 plus teehr-icechunk: the v1 gridded ingests (teehr-hub prefect-workflows/v1/Dockerfile).
      name            = "teehr-hub/teehr-prefect-v1-icechunk"
      max_image_count = 5
    },
    {
      # The lean TEEHR v1 notebook image (teehr-cloud-core jupyterhub-docker/Dockerfile.jupyter-v1).
      name            = "teehr-hub/jupyter-v1"
      max_image_count = 5
    },
    {
      # The hosted MCP server (teehr-cloud-core mcp/Dockerfile).
      name            = "teehr-hub/teehr-mcp"
      max_image_count = 5
    }
  ]
}
