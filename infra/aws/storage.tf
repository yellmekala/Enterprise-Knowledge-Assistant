data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "files" {
  #checkov:skip=CKV_AWS_21:Versioning off: demo uploads, cost
  #checkov:skip=CKV_AWS_144:No cross-region replication for a demo
  #checkov:skip=CKV_AWS_18:No access logging bucket for a demo
  #checkov:skip=CKV_AWS_145:SSE-S3 is enough; a CMK adds cost
  #checkov:skip=CKV2_AWS_62:No event notifications are used
  bucket        = "${var.name}-files-${data.aws_caller_identity.current.account_id}-${var.region}"
  force_destroy = !var.keep_data_on_destroy
}

resource "aws_s3_bucket_public_access_block" "files" {
  bucket                  = aws_s3_bucket.files.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "files" {
  bucket = aws_s3_bucket.files.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "files" {
  bucket = aws_s3_bucket.files.id

  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 3
    }
  }
}
