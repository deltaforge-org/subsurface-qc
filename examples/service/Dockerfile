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
# The Azure templates (deploy/azure) write the configuration from their
# parameters and mount it, so an image for them needs only the rules: name
# /srv/qc/rules in their rules parameter. service.yaml here is the
# configuration of the image run on its own (docker run, the az commands of
# docs/service.md).
#
# When the configuration says fetch: true, a dataset's fetch program runs inside
# this image: install what it needs as root, copy the rules with
# --chown=65532:65532 so the service may write the datasets' files, then end on
# USER 65532 again.

ARG VERSION
ARG IMAGE=ghcr.io/deltaforge-org/subsurface-qc
FROM ${IMAGE}:${VERSION}

COPY service.yaml /etc/subsurface-qc/service.yaml
COPY rules/ /srv/qc/rules/
