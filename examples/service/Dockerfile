# A business's QC service: the published image of a release, with the
# service's configuration and the business's rules. In a folder holding
# service.yaml and a rules/ folder:
#
#   docker build --build-arg VERSION=<version> -t acme-qc:<version> .
#
# ghcr.io/deltaforge-org/subsurface-qc:<version> is published with every
# release, signed with cosign (keyless). --build-arg IMAGE=<registry>/<name>
# builds on a copy of it in a registry of your own instead. See docs/service.md
# for the configuration and for running it on Azure.
#
# The Azure templates (deploy/azure) set the settings from their parameters
# as the app's SSQC_ environment variables and run serve with no file, so an
# image for them needs only the rules: name /srv/qc/rules in their rules
# parameter. service.yaml here is the configuration of the image run on its
# own (docker run, the az commands of docs/service.md); an SSQC_ variable
# wins over its key.
#
# The master data is in rules/ with the rules that read it; the service runs no
# script. With `repositories` in the configuration the service brings both from
# GitHub itself, and an image needs neither.

ARG VERSION
ARG IMAGE=ghcr.io/deltaforge-org/subsurface-qc
FROM ${IMAGE}:${VERSION}

COPY service.yaml /etc/subsurface-qc/service.yaml
COPY rules/ /srv/qc/rules/
