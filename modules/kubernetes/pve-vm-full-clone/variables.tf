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