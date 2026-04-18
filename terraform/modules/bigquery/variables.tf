variable "project_id" { type = string }
variable "location" { type = string }
variable "environment" { type = string }

variable "dataset_id" {
  type    = string
  default = "meddiagnose_analytics"
}
