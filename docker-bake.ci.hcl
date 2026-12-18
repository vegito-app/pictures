variable "VERSION" {
  default = "latest"
}
variable "VEGITO_DOCKER_PUBLIC_REPOSITORY" {
  default = "registry-public.vegito.app/vegito-app"
}
variable "VEGITO_DOCKER_CACHE_REPOSITORY" {
  default = "registry-cache.vegito.app/vegito-app"
}
variable "VEGITO_PICTURES_PUBLIC_IMAGES_BASE_NAME" {
  default = "${VEGITO_DOCKER_PUBLIC_REPOSITORY}/vegito-pictures"
}
variable "VEGITO_PICTURES_CACHE_IMAGES_BASE_NAME" {
  default = "${VEGITO_DOCKER_CACHE_REPOSITORY}/vegito-pictures"
}
variable "USE_REGISTRY_CACHE" {
  type = bool
  default = false
}
variable "ENABLE_LOCAL_CACHE" {
  type = bool
  default = false
}
variable "VEGITO_PICTURES_BUILDX_LOCAL_CACHE_DIR" {
  default = ".containers/buildx-cache"
}
variable "platforms" {
  default = ["linux/amd64", "linux/arm64"]
}
