locals {
  eks_node_group_defaults = {
    ami_type        = "AL2023_x86_64_STANDARD"
    use_name_prefix = false
    block_device_mappings = {
      xvda = {
        device_name = "/dev/xvda"
        ebs = {
          volume_size           = 80
          volume_type           = "gp3"
          iops                  = 3000
          throughput            = 150
          delete_on_termination = true
        }
      }
    }
    vpc_security_group_ids = [aws_security_group.efs-sg.id]
    subnet_ids             = [module.vpc.private_subnets[0]]
    iam_role_additional_policies = {
      ecr_power_user = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
    }
    metadata_options = {
      http_endpoint               = "enabled"
      http_tokens                 = "optional"
      http_put_response_hop_limit = 1
    }
  }

  # Node groups that run Spark executors need far more ephemeral storage than
  # the 80 GB default above. Spark puts SPARK_LOCAL_DIRS on an emptyDir backed
  # by the root volume, and r5.4xlarge has no instance store, so shuffle lands
  # on this disk.
  #
  # At 80 GB (~71 GiB allocatable) and a 20Gi per-executor request, disk capped
  # a node at 3 executors while its 16 vCPU allowed 8 and its memory allowed 6 --
  # so most of each instance was paid for and idle, and runs died when shuffle
  # exhausted the volume (executor evictions, then FetchFailed /
  # "Missing an output location for shuffle N"). A 2026-09-09 run wrote 1,243 GB
  # of shuffle, ~19.4 GB per executor against that 20Gi request.
  #
  # 300 GB lets memory become the binding constraint at 6 executors per node,
  # halving the node count for a given executor count. The extra 220 GB of gp3
  # costs roughly 3% of one instance-hour, so this is about half the money for
  # the same compute.
  #
  # Throughput is raised from the 150 MB/s default because denser nodes share
  # one volume: 6 executors writing ~113 GB per node is ~13 min of pure write
  # at 150 MB/s versus ~8 at 250. gp3 bills only the amount above 125 MB/s.
  spark_executor_block_device_mappings = {
    xvda = {
      device_name = "/dev/xvda"
      ebs = {
        volume_size           = 300
        volume_type           = "gp3"
        iops                  = 3000
        throughput            = 250
        delete_on_termination = true
      }
    }
  }

  # Generate project-specific nb-r5-xlarge node groups
  project_nb_r5_xlarge_node_groups = {
    for project_id in var.project_ids : "nb-r5-xlarge-${lower(project_id)}" => merge(local.eks_node_group_defaults, {
      name          = "nb-r5-xlarge-${lower(project_id)}"
      iam_role_name = "${local.cluster_name}-nb-xl-${lower(project_id)}"

      min_size     = 0
      max_size     = 400
      desired_size = 0

      instance_types = ["r5.xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "nb-r5-xlarge-${lower(project_id)}"
        "hub.jupyter.org/node-purpose"     = "user"
        "k8s.dask.org/node-purpose"        = "scheduler"
        "node.kubernetes.io/instance-type" = "r5.xlarge"
      }
      taints = {
        dedicated = {
          key    = "hub.jupyter.org/dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "hub.jupyter.org_dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                              = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/hub.jupyter.org/node-purpose"     = "user"
        "k8s.io/cluster-autoscaler/node-template/label/k8s.dask.org/node-purpose"        = "scheduler"
        "k8s.io/cluster-autoscaler/node-template/label/node.kubernetes.io/instance-type" = "r5.xlarge"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org/dedicated"        = "user:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org_dedicated"        = "user:NoSchedule"
        "teehr-hub/nodegroup-name"                                                       = "nb-r5-xlarge-${lower(project_id)}"
        "Project"                                                                        = "TEEHR-${upper(project_id)}"
      }
    })
  }

  # Generate project-specific nb-r5-4xlarge node groups
  project_nb_r5_4xlarge_node_groups = {
    for project_id in var.project_ids : "nb-r5-4xlarge-${lower(project_id)}" => merge(local.eks_node_group_defaults, {
      name          = "nb-r5-4xlarge-${lower(project_id)}"
      iam_role_name = "${local.cluster_name}-nb-4xl-${lower(project_id)}"

      min_size     = 0
      max_size     = 400
      desired_size = 0

      instance_types = ["r5.4xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "nb-r5-4xlarge-${lower(project_id)}"
        "hub.jupyter.org/node-purpose"     = "user"
        "k8s.dask.org/node-purpose"        = "scheduler"
        "node.kubernetes.io/instance-type" = "r5.4xlarge"
      }
      taints = {
        dedicated = {
          key    = "hub.jupyter.org/dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "hub.jupyter.org_dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                              = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/hub.jupyter.org/node-purpose"     = "user"
        "k8s.io/cluster-autoscaler/node-template/label/k8s.dask.org/node-purpose"        = "scheduler"
        "k8s.io/cluster-autoscaler/node-template/label/node.kubernetes.io/instance-type" = "r5.4xlarge"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org/dedicated"        = "user:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org_dedicated"        = "user:NoSchedule"
        "teehr-hub/nodegroup-name"                                                       = "nb-r5-4xlarge-${lower(project_id)}"
        "Project"                                                                        = "TEEHR-${upper(project_id)}"
      }
    })
  }

  # Generate project-specific spark-r5-4xlarge-spot node groups
  project_spark_r5_4xlarge_spot_node_groups = {
    for project_id in var.project_ids : "spark-r5-4xlarge-spot-${lower(project_id)}" => merge(local.eks_node_group_defaults, {
      name          = "spark-r5-4xlarge-spot-${lower(project_id)}"
      iam_role_name = "${local.cluster_name}-sp-4xl-s-${lower(project_id)}"

      capacity_type = "SPOT"

      min_size     = 0
      max_size     = 400
      desired_size = 0

      instance_types = ["r5.4xlarge", "r5a.4xlarge", "r5n.4xlarge"]
      labels = {
        "teehr-hub/nodegroup-name" = "spark-r5-4xlarge-spot-${lower(project_id)}"
      }
      taints = {
        dedicated = {
          key    = "teehr-hub/dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "teehr-hub_dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                                 = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                   = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/teehr-hub/node-purpose/node-purpose" = "worker"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub/dedicated"                 = "worker:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub_dedicated"                 = "worker:NoSchedule"
        "teehr-hub/nodegroup-name"                                                          = "spark-r5-4xlarge-spot-${lower(project_id)}"
        "Project"                                                                           = "TEEHR-${upper(project_id)}"
      }
    })
  }

  # Merge all project-specific node groups
  all_project_node_groups = merge(
    local.project_nb_r5_xlarge_node_groups,
    local.project_nb_r5_4xlarge_node_groups,
    local.project_spark_r5_4xlarge_spot_node_groups
  )
}


# Managed in global/ and shared by every regional cluster.
data "aws_iam_role" "teehr_hub_admin" {
  name = var.admin_role_name
}

# Terraform workflow roles, also managed in global/. Their access entries let
# the kubernetes/helm providers reach the cluster from GitHub Actions.
data "aws_iam_role" "github_terraform_plan" {
  name = var.terraform_plan_role_name
}

data "aws_iam_role" "github_terraform_apply" {
  name = var.terraform_apply_role_name
}

module "eks" {
  source = "terraform-aws-modules/eks/aws"
  # Module versions aren't locked, so pin to the line that works with the
  # locked aws provider (21.25+ needs aws >= 6.59). Bump together.
  version = "~> 21.24.0"

  name               = var.cluster_name
  kubernetes_version = var.cluster_version

  endpoint_public_access = true
  authentication_mode    = "API_AND_CONFIG_MAP"

  # Grants whoever applies cluster admin, so Terraform's kubernetes/helm
  # providers can reach a new cluster. Turn it off once the cluster is built:
  # it follows the caller, so applies by different identities (a dev, the CI
  # roles) would swap the entry.
  enable_cluster_creator_admin_permissions = var.cluster_creator_admin

  # Fixed, so the key policy doesn't follow whoever runs Terraform (the
  # module's default). Other admins manage the key through the default policy.
  kms_key_administrators = [data.aws_iam_role.teehr_hub_admin.arn]

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  iam_role_name            = "${local.cluster_name}-cluster-role"
  node_security_group_name = "${local.cluster_name}-node-security-group"
  security_group_name      = "${local.cluster_name}-cluster-security-group"

  access_entries = {
    admin = {
      principal_arn = data.aws_iam_role.teehr_hub_admin.arn
      type          = "STANDARD"
      policy_associations = {
        admin_policy = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
    # Read-only, including Secrets, which the helm provider reads for release state.
    github_terraform_plan = {
      principal_arn = data.aws_iam_role.github_terraform_plan.arn
      type          = "STANDARD"
      policy_associations = {
        admin_view_policy = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminViewPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
    github_terraform_apply = {
      principal_arn = data.aws_iam_role.github_terraform_apply.arn
      type          = "STANDARD"
      policy_associations = {
        admin_policy = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }

  addons = {
    coredns = {
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    # Nodes can't become Ready without these, and the module creates the
    # cluster without EKS's default add-ons, so a new cluster's node groups fail
    # unless they're installed first.
    kube-proxy = {
      before_compute              = true
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    vpc-cni = {
      before_compute              = true
      resolve_conflicts_on_update = "OVERWRITE"
      # IPv6 egress: pods get a private IPv6 address that the node translates on
      # the way out, so traffic to IPv6 destinations skips the NAT gateway.
      # Network policies: enforced by the node agent (local.vpc_cni_config).
      configuration_values = length(local.vpc_cni_config) > 0 ? jsonencode(local.vpc_cni_config) : null
    }
    aws-ebs-csi-driver = {
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
      service_account_role_arn    = aws_iam_role.ebs_csi_irsa.arn
    }
    aws-efs-csi-driver = {
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
      service_account_role_arn    = aws_iam_role.efs_csi_irsa.arn
    }
    # eks-pod-identity-agent = {
    #   resolve_conflicts_on_create = "OVERWRITE"
    #   resolve_conflicts_on_update = "OVERWRITE"
    # }
  }

  # Extend cluster security group rules
  security_group_additional_rules = {
    egress_all = {
      description      = "Cluster all egress"
      protocol         = "-1"
      from_port        = 0
      to_port          = 0
      type             = "egress"
      cidr_blocks      = ["0.0.0.0/0"]
      ipv6_cidr_blocks = ["::/0"]
    }
  }

  # Extend node-to-node security group rules
  node_security_group_additional_rules = merge({
    ingress_self_all = {
      description = "Node to node all ports/protocols"
      protocol    = "-1"
      from_port   = 0
      to_port     = 0
      type        = "ingress"
      self        = true
    }
    }, var.enable_ipv6_egress ? {
    # The module's own egress rule only covers ::/0 on IPv6 clusters.
    egress_ipv6_all = {
      description      = "Node all IPv6 egress"
      protocol         = "-1"
      from_port        = 0
      to_port          = 0
      type             = "egress"
      ipv6_cidr_blocks = ["::/0"]
    }
  } : {})

  eks_managed_node_groups = merge({
    core-a = merge(local.eks_node_group_defaults, {
      name          = "core-a"
      iam_role_name = "${local.cluster_name}-core"

      # min_size is 2, not 1, because the core services no longer fit on a
      # single node. After the 2026-09 right-sizing their memory requests total
      # ~31.5 GiB against ~30 GiB allocatable on one r5.xlarge, so dropping to
      # one node would leave pods Pending until the autoscaler reacted. CPU
      # requests (~4.5 cores of 7.84 across two nodes) are no longer the
      # binding constraint they were when this group sat at four nodes.
      #
      # desired_size is only honoured at creation -- the EKS module ignores
      # changes to it afterwards -- but it is kept >= min_size so a recreate
      # cannot fail on desired < min.
      min_size     = 2
      max_size     = 6
      desired_size = 2

      instance_types = ["r5.xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "core-a"
        "hub.jupyter.org/node-purpose"     = "core"
        "k8s.dask.org/node-purpose"        = "core"
        "node.kubernetes.io/instance-type" = "r5.xlarge"
      }
      taints = {}
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                              = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/hub.jupyter.org/node-purpose"     = "core"
        "k8s.io/cluster-autoscaler/node-template/label/k8s.dask.org/node-purpose"        = "core"
        "k8s.io/cluster-autoscaler/node-template/label/node.kubernetes.io/instance-type" = "r5.xlarge"
        "teehr-hub/nodegroup-name"                                                       = "core-a"
        "Project"                                                                        = "TEEHR"
      }
    })

    nb-r5-xlarge = merge(local.eks_node_group_defaults, {
      name          = "nb-r5-xlarge"
      iam_role_name = "${local.cluster_name}-nb-r5-xlarge"

      min_size     = 0
      max_size     = 400
      desired_size = 0

      instance_types = ["r5.xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "nb-r5-xlarge"
        "hub.jupyter.org/node-purpose"     = "user"
        "k8s.dask.org/node-purpose"        = "scheduler"
        "node.kubernetes.io/instance-type" = "r5.xlarge"
      }
      taints = {
        dedicated = {
          key    = "hub.jupyter.org/dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "hub.jupyter.org_dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                              = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/hub.jupyter.org/node-purpose"     = "user"
        "k8s.io/cluster-autoscaler/node-template/label/k8s.dask.org/node-purpose"        = "scheduler"
        "k8s.io/cluster-autoscaler/node-template/label/node.kubernetes.io/instance-type" = "r5.xlarge"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org/dedicated"        = "user:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org_dedicated"        = "user:NoSchedule"
        "teehr-hub/nodegroup-name"                                                       = "nb-r5-xlarge"
        "Project"                                                                        = "TEEHR"
      }
    })

    nb-r5-4xlarge = merge(local.eks_node_group_defaults, {
      name          = "nb-r5-4xlarge"
      iam_role_name = "${local.cluster_name}-nb-r5-4xlarge"

      block_device_mappings = local.spark_executor_block_device_mappings

      min_size     = 0
      max_size     = 400
      desired_size = 0

      instance_types = ["r5.4xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "nb-r5-4xlarge"
        "hub.jupyter.org/node-purpose"     = "user"
        "k8s.dask.org/node-purpose"        = "scheduler"
        "node.kubernetes.io/instance-type" = "r5.4xlarge"
      }
      taints = {
        dedicated = {
          key    = "hub.jupyter.org/dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "hub.jupyter.org_dedicated"
          value  = "user"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                              = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/hub.jupyter.org/node-purpose"     = "user"
        "k8s.io/cluster-autoscaler/node-template/label/k8s.dask.org/node-purpose"        = "scheduler"
        "k8s.io/cluster-autoscaler/node-template/label/node.kubernetes.io/instance-type" = "r5.4xlarge"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org/dedicated"        = "user:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/hub.jupyter.org_dedicated"        = "user:NoSchedule"
        "teehr-hub/nodegroup-name"                                                       = "nb-r5-4xlarge"
        "Project"                                                                        = "TEEHR"
      }
    })

    spark-r5-4xlarge = merge(local.eks_node_group_defaults, {
      name          = "spark-r5-4xlarge"
      iam_role_name = "${local.cluster_name}-spark-r5-4xlarge"

      block_device_mappings = local.spark_executor_block_device_mappings

      min_size     = 0
      max_size     = 400
      desired_size = 0

      instance_types = ["r5.4xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "spark-r5-4xlarge"
        "node.kubernetes.io/instance-type" = "r5.4xlarge"
      }
      taints = {
        dedicated = {
          key    = "teehr-hub/dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "teehr-hub_dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                                 = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                   = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/teehr-hub/node-purpose/node-purpose" = "worker"
        "k8s.io/cluster-autoscaler/node-template/label/node.kubernetes.io/instance-type"    = "r5.4xlarge"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub/dedicated"                 = "worker:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub_dedicated"                 = "worker:NoSchedule"
        "teehr-hub/nodegroup-name"                                                          = "spark-r5-4xlarge"
        "Project"                                                                           = "TEEHR"
      }
    })

    # Prefect driver node groups.
    #
    # Every Prefect flow used to request 4 CPU / 32Gi and pin to
    # spark-r5-4xlarge, an on-demand 16 vCPU / 128 GiB instance. Measuring 166
    # driver pods over 3 days (2026-09) showed that is wrong in both
    # directions: most drivers peak well under 2 CPU / 10 GiB, while a handful
    # running Spark in local mode peak at 5.5 CPU / 39 GiB.
    #
    # The expensive part was not the size but the duration. At least one
    # driver is running 100% of the time -- the hourly
    # ingest-nwps-rfc-streamflow-forecasts alone accounts for 59% of all driver
    # pod-hours -- so a $1.008/hr on-demand 4xlarge was pinned around the clock
    # to run a job needing ~1.2 cores. Average concurrency is 1.21 and only
    # 18.7% of the time is a second driver running.
    #
    # These stay ON-DEMAND. Spark drivers are not resilient to losing their
    # node mid-run, so spot is not an option for them the way it is for the
    # executors in spark-r5-4xlarge-spot.
    driver-r5-xlarge = merge(local.eks_node_group_defaults, {
      name          = "driver-r5-xlarge"
      iam_role_name = "${local.cluster_name}-driver-r5-xlarge"

      # Default 80 GB root volume. These drivers either only coordinate a Spark
      # cluster (no local shuffle) or run light local-mode work capped at 20Gi
      # of memory, so they do not need the 300 GB the executor nodes carry.

      min_size     = 0
      max_size     = 20
      desired_size = 0

      instance_types = ["r5.xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "driver-r5-xlarge"
        "node.kubernetes.io/instance-type" = "r5.xlarge"
      }
      taints = {
        dedicated = {
          key    = "teehr-hub/dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "teehr-hub_dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                                 = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                   = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/teehr-hub/node-purpose/node-purpose" = "worker"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub/dedicated"                 = "worker:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub_dedicated"                 = "worker:NoSchedule"
        "teehr-hub/nodegroup-name"                                                          = "driver-r5-xlarge"
        "Project"                                                                           = "TEEHR"
      }
    })

    driver-r5-2xlarge = merge(local.eks_node_group_defaults, {
      name          = "driver-r5-2xlarge"
      iam_role_name = "${local.cluster_name}-driver-r5-2xlarge"

      # Keeps the 300 GB volume the heavy drivers get today on
      # spark-r5-4xlarge. These run Spark in local mode, so shuffle lands on
      # this node's root disk rather than on executor nodes.
      block_device_mappings = local.spark_executor_block_device_mappings

      min_size     = 0
      max_size     = 20
      desired_size = 0

      instance_types = ["r5.2xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "driver-r5-2xlarge"
        "node.kubernetes.io/instance-type" = "r5.2xlarge"
      }
      taints = {
        dedicated = {
          key    = "teehr-hub/dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "teehr-hub_dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                                 = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                   = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/teehr-hub/node-purpose/node-purpose" = "worker"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub/dedicated"                 = "worker:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub_dedicated"                 = "worker:NoSchedule"
        "teehr-hub/nodegroup-name"                                                          = "driver-r5-2xlarge"
        "Project"                                                                           = "TEEHR"
      }
    })

    # Control-plane run jobs (evaluation runs, ADR-0017): one pod a node, with
    # their own taint so nothing else lands here and they never share nodes with
    # the platform's services or other jobs. On-demand: a run's pod losing its
    # node mid-shard costs a retry, and a spot reclaim takes every pod at once.
    runs-r5-2xlarge = merge(local.eks_node_group_defaults, {
      name          = "runs-r5-2xlarge"
      iam_role_name = "${local.cluster_name}-runs-r5-2xlarge"

      min_size     = 0
      max_size     = 20
      desired_size = 0

      instance_types = ["r5.2xlarge"]
      labels = {
        "teehr-hub/nodegroup-name"         = "runs-r5-2xlarge"
        "node.kubernetes.io/instance-type" = "r5.2xlarge"
      }
      taints = {
        dedicated = {
          key    = "teehr-hub/dedicated"
          value  = "runs"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "teehr-hub_dedicated"
          value  = "runs"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                                 = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                   = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/teehr-hub/node-purpose/node-purpose" = "runs"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub/dedicated"                 = "runs:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub_dedicated"                 = "runs:NoSchedule"
        "teehr-hub/nodegroup-name"                                                          = "runs-r5-2xlarge"
        "Project"                                                                           = "TEEHR"
      }
    })

    spark-r5-4xlarge-spot = merge(local.eks_node_group_defaults, {
      name          = "spark-r5-4xlarge-spot"
      iam_role_name = "${local.cluster_name}-spark-r5-4xlarge-spot"

      block_device_mappings = local.spark_executor_block_device_mappings

      capacity_type = "SPOT"

      min_size     = 0
      max_size     = 400
      desired_size = 0

      instance_types = ["r5.4xlarge", "r5a.4xlarge", "r5n.4xlarge"]
      labels = {
        "teehr-hub/nodegroup-name" = "spark-r5-4xlarge-spot"
      }
      taints = {
        dedicated = {
          key    = "teehr-hub/dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
        dedicated_alt = {
          key    = "teehr-hub_dedicated"
          value  = "worker"
          effect = "NO_SCHEDULE"
        }
      }
      tags = {
        "k8s.io/cluster-autoscaler/enabled"                                                 = "true"
        "k8s.io/cluster-autoscaler/${local.cluster_name}"                                   = "owned"
        "k8s.io/cluster-autoscaler/node-template/label/teehr-hub/node-purpose/node-purpose" = "worker"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub/dedicated"                 = "worker:NoSchedule"
        "k8s.io/cluster-autoscaler/node-template/taint/teehr-hub_dedicated"                 = "worker:NoSchedule"
        "teehr-hub/nodegroup-name"                                                          = "spark-r5-4xlarge-spot"
        "Project"                                                                           = "TEEHR"
      }
    })

    # Merge with project-specific node groups
  }, local.all_project_node_groups)

  tags = local.tags
}
# kube-proxy and vpc-cni became before_compute add-ons, which the module tracks
# under a different address. Rename in state rather than replace them.
moved {
  from = module.eks.aws_eks_addon.this["kube-proxy"]
  to   = module.eks.aws_eks_addon.before_compute["kube-proxy"]
}

moved {
  from = module.eks.aws_eks_addon.this["vpc-cni"]
  to   = module.eks.aws_eks_addon.before_compute["vpc-cni"]
}

locals {
  # The VPC CNI add-on's settings: IPv6 egress (var.enable_ipv6_egress) and
  # NetworkPolicy enforcement (var.enable_network_policy), in standard mode: a
  # new pod's traffic is allowed for the moment until its policies apply, and
  # pods no policy selects stay open (strict mode would deny those too, and
  # most of teehr-hub has no policies).
  vpc_cni_config = merge(concat(
    var.enable_ipv6_egress ? [{
      env  = { ENABLE_V6_EGRESS = "true" }
      init = { env = { ENABLE_V6_EGRESS = "true" } }
    }] : [],
    var.enable_network_policy ? [{ enableNetworkPolicy = "true" }] : [],
  )...)
}
