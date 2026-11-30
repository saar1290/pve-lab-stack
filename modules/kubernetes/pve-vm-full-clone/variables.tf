variable "template_vm_id" {
  description = "ID of the template VM to clone"
  type        = string
}

variable "name" {
  description = "Name of the cloned VM"
  type        = string
}

variable "description" {
  description = "Description of the cloned VM"
  type        = string
}

variable "ha_apart_from" {
  description = "HA resource IDs (e.g. \"vm:103\") to keep on different nodes than this VM. Empty = no rule. Ignored when HA is off."
  type        = list(string)
  default     = []
}