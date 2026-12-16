name           = "osypenko-aurora-postgres"
use_aurora     = true
engine         = "postgres"
engine_version = null
instance_class = "db.t4g.medium"
multi_az       = false
# Disposable homework only; production defaults retain deletion protection and snapshot.
deletion_protection     = false
skip_final_snapshot     = true
apply_immediately       = true
backup_retention_period = 1
