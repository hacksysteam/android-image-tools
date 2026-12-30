TREE ?= out/android
ARCH ?= arm64
OUTPUT ?= out/tools/$(ARCH)
JOBS ?= $(shell nproc)

ALPINE := alpine:3.25
ALPINE_PACKAGES := autoconf automake bash bison build-base cmake file flex git libtool linux-headers \
	libselinux-dev libselinux-static pcre2-dev pcre2-static pkgconf util-linux-dev util-linux-static \
	xz-dev xz-static zlib-dev zlib-static

SCRIPTS := $(wildcard scripts/*.sh)
WORKFLOWS := $(wildcard .github/workflows/*.yml)
SHFMT := shfmt -i 4 -ci -sr
YAMLFMT := yamlfmt -conf .yamlfmt

.PHONY: help build build-android build-linux build-smali format lint

help:
	@echo "make build    build all tools (ARCH=arm64|x86_64, TREE, OUTPUT, JOBS)"
	@echo "make format   format the shell scripts and workflows"
	@echo "make lint     check the shell scripts and workflows"

build: build-android build-linux build-smali

build-android:
	scripts/build-android-tools.sh "$(TREE)" "$(OUTPUT)" "$(JOBS)" "$(ARCH)"

build-linux:
	docker run --rm --platform "linux/$(ARCH:x86_64=amd64)" --volume "$(CURDIR):/work" --workdir /work $(ALPINE) sh -c '\
		apk add --quiet $(ALPINE_PACKAGES) && \
		scripts/build-linux-tools.sh out/linux "$(OUTPUT)" "$(JOBS)" && \
		chown -R $(shell id -u):$(shell id -g) out'

build-smali:
	scripts/build-smali.sh out/smali "$(OUTPUT)"

format:
	$(SHFMT) -w $(SCRIPTS)
	$(YAMLFMT) $(WORKFLOWS)

lint:
	$(SHFMT) -d $(SCRIPTS)
	shellcheck -x -S style $(SCRIPTS)
	$(YAMLFMT) -lint $(WORKFLOWS)
	yamllint -c .yamllint.yaml $(WORKFLOWS)
