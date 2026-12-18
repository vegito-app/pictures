# Load together with docker-bake.hcl for multi-platform publishing.
group "vegito-pictures-ci" {
  targets = ["vegito-pictures-server-version-ci", "vegito-pictures-server-latest-ci"]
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
