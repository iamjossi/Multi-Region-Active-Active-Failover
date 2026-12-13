variable "domain_name" {
  type = string
  default = "iamjossi.com"
}

variable "www_domain_name" {
  type = string
}

variable "zone_id" {
  type = string
}

variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}