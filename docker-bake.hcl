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

group "default" {
  targets = ["vegito-pictures"]
}
group "vegito-pictures" {
  targets = ["vegito-pictures-server"]
}
target "vegito-pictures-server-base" {
  context = "."
  dockerfile = "Dockerfile"
  contexts = {
    immich-upstream = "docker-image://ghcr.io/immich-app/immich-server:v4.0.0"
  }
  args = {
    SERVER_BASE = "immich-upstream"
  }
  cache-from = concat(
    USE_REGISTRY_CACHE ? ["type=registry,ref=${VEGITO_PICTURES_CACHE_IMAGES_BASE_NAME}:server"] : [],
    ENABLE_LOCAL_CACHE ? ["type=local,src=${VEGITO_PICTURES_BUILDX_LOCAL_CACHE_DIR}/server"] : []
  )
}
target "vegito-pictures-server" {
  inherits = ["vegito-pictures-server-base"]
  tags = ["${VEGITO_PICTURES_PUBLIC_IMAGES_BASE_NAME}:server-${VERSION}"]
  cache-to = ENABLE_LOCAL_CACHE ? ["type=local,mode=max,dest=${VEGITO_PICTURES_BUILDX_LOCAL_CACHE_DIR}/server"] : []
}
