VEGITO_DOCKER_BUILDX_BAKE ?= docker buildx bake --progress=plain -f docker-bake.ci.hcl -f docker-bake.hcl
VEGITO_DOCKER_BAKE_RELEASE_MD ?= docker-bake-release-md
VEGITO_DOCKER_BAKE_GRAPHS_DIR ?= docker-graphs
RELEASE_GROUP := $(or $(strip $(LOCAL_DOCKER_BUILDX_RELEASE_IMAGES_GROUPS)),vegito-pictures)
ifneq ($(RELEASE_GROUP),vegito-pictures)
$(error Unsupported release group, expected vegito-pictures)
endif

.PHONY: docker-login docker-buildx-setup images images-ci docker-tags-md-ci plan-ci
docker-login:
	@docker-registry-login
docker-buildx-setup:
	@docker-buildx-setup

images: vegito-pictures-docker-images
images-ci: vegito-pictures-docker-images-ci
docker-tags-md-ci: vegito-docker-buildx-tags-list-ci-md

.PHONY: vegito-pictures-docker-images vegito-pictures-docker-images-ci vegito-docker-buildx-tags-list-ci-md
vegito-pictures-docker-images:
	@$(VEGITO_DOCKER_BUILDX_BAKE) --load vegito-pictures

plan-ci:
	@$(VEGITO_DOCKER_BUILDX_BAKE) --print $(RELEASE_GROUP)-ci

vegito-pictures-docker-images-ci:
	@[[ -n "$$VERSION" && "$$VERSION" != latest ]] || { echo "A release VERSION is required" >&2; exit 2; }
	@$(VEGITO_DOCKER_BUILDX_BAKE) --builder "$$VEGITO_DOCKER_BUILDX_NAME" --print $(RELEASE_GROUP)-ci
	@$(VEGITO_DOCKER_BUILDX_BAKE) --builder "$$VEGITO_DOCKER_BUILDX_NAME" --push $(RELEASE_GROUP)-ci

vegito-docker-buildx-tags-list-ci-md:
	@set -euo pipefail; \
	json=$$(mktemp); trap 'rm -f -- "$$json"' EXIT; \
	$(VEGITO_DOCKER_BUILDX_BAKE) --print $(RELEASE_GROUP)-ci > "$$json"; \
	printf '### 🐳 Docker Release Image Tags (excluding latest)\n\n'; \
	if command -v "$(VEGITO_DOCKER_BAKE_RELEASE_MD)" >/dev/null; then \
	  "$(VEGITO_DOCKER_BAKE_RELEASE_MD)" "$(RELEASE_GROUP)" "$$json" "$(VEGITO_DOCKER_BAKE_GRAPHS_DIR)"; \
	else \
	  jq -er '[.target[].tags[] | select(test("(:|-)latest$$") | not)] | unique[] | "- `" + . + "`"' "$$json"; \
	fi
