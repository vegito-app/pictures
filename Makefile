SHELL := /bin/bash
.DEFAULT_GOAL := help
export VERSION ?= latest
export USE_REGISTRY_CACHE ?= false
export ENABLE_LOCAL_CACHE ?= false
export VEGITO_DOCKER_BUILDX_NAME ?= vegito-project-builder
export VEGITO_DOCKER_PUBLIC_REPOSITORY := $(or $(strip $(VEGITO_DOCKER_PUBLIC_REPOSITORY)),registry-public.vegito.app/vegito-app)
export VEGITO_DOCKER_CACHE_REPOSITORY := $(or $(strip $(VEGITO_DOCKER_CACHE_REPOSITORY)),registry-cache.vegito.app/vegito-app)
export VEGITO_PICTURES_PUBLIC_IMAGES_BASE_NAME ?= $(VEGITO_DOCKER_PUBLIC_REPOSITORY)/vegito-pictures
export VEGITO_PICTURES_CACHE_IMAGES_BASE_NAME ?= $(VEGITO_DOCKER_CACHE_REPOSITORY)/vegito-pictures
ifneq ($(strip $(VEGITO_DOCKER_HELPER_INSTALL_DIR)),)
export PATH := $(abspath $(VEGITO_DOCKER_HELPER_INSTALL_DIR)):$(PATH)
endif

include docker.mk
include pictures.mk

.PHONY: help test
help:
	@echo "Local: make local | test | images | init | config | pull | check-storage | up | ps | logs | down"
	@echo "Save DB: make backup-db BACKUP_DIR=/existing/directory"
	@echo "CI: docker-login docker-buildx-setup images-ci docker-tags-md-ci"
test:
	@./tests/check.sh
	@./tests/release.sh
