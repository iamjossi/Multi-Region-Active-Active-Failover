variable "domain_name" {
  type = string
}

variable "www_domain_name" {
  type = string
}

variable "use1_alb_dns_name" {
  type = string
}

variable "use1_alb_zone_id" {
  type = string
}

variable "euw2_alb_dns_name" {
  type = string
}

variable "euw2_alb_zone_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}