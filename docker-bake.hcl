group "default" {
  targets = ["vegito-pictures"]
}
group "vegito-pictures" {
  targets = ["vegito-pictures-server"]
}
group "vegito-pictures-ci" {
  targets = ["vegito-pictures-server-version-ci", "vegito-pictures-server-latest-ci"]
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
target "vegito-pictures-server-version-ci" {
  inherits = ["vegito-pictures-server-base"]
  tags = ["${VEGITO_PICTURES_PUBLIC_IMAGES_BASE_NAME}:server-${VERSION}"]
  platforms = platforms
}
target "vegito-pictures-server-latest-ci" {
  inherits = ["vegito-pictures-server-base"]
  tags = ["${VEGITO_PICTURES_PUBLIC_IMAGES_BASE_NAME}:server-latest"]
  platforms = platforms
  cache-to = concat(
    USE_REGISTRY_CACHE ? ["type=registry,mode=max,ref=${VEGITO_PICTURES_CACHE_IMAGES_BASE_NAME}:server"] : [],
    ENABLE_LOCAL_CACHE ? ["type=local,mode=max,dest=${VEGITO_PICTURES_BUILDX_LOCAL_CACHE_DIR}/server"] : []
  )
}
