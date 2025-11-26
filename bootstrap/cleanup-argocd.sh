#!/bin/bash
set -e

echo "======================================"
echo "Cleaning up existing ArgoCD installation"
echo "======================================"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if ArgoCD namespace exists
if kubectl get namespace argocd &> /dev/null; then
    echo -e "${YELLOW}Found existing ArgoCD installation. Removing...${NC}"

    # Delete ArgoCD applications first to prevent finalizer issues
    echo -e "${YELLOW}Deleting ArgoCD applications...${NC}"
    kubectl delete applications.argoproj.io --all -n argocd --ignore-not-found=true --timeout=60s || true

    # Remove finalizers from applications if they're stuck
    for app in $(kubectl get applications.argoproj.io -n argocd -o name 2>/dev/null); do
        kubectl patch $app -n argocd -p '{"metadata":{"finalizers":[]}}' --type=merge 2>/dev/null || true
    done

    # Delete the namespace (this will delete most resources)
    echo -e "${YELLOW}Deleting ArgoCD namespace...${NC}"
    kubectl delete namespace argocd --timeout=120s || true

    # Wait for namespace to be fully deleted
    echo -e "${YELLOW}Waiting for namespace deletion...${NC}"
    timeout 120 bash -c 'while kubectl get namespace argocd &> /dev/null; do sleep 2; done' || true
fi

# Clean up cluster-scoped resources that might be left behind
echo -e "${YELLOW}Cleaning up cluster-scoped ArgoCD resources...${NC}"

# ClusterRoles
for resource in $(kubectl get clusterrole -o name | grep argocd); do
    echo -e "${YELLOW}Deleting $resource${NC}"
    kubectl delete $resource --ignore-not-found=true
done

# ClusterRoleBindings
for resource in $(kubectl get clusterrolebinding -o name | grep argocd); do
    echo -e "${YELLOW}Deleting $resource${NC}"
    kubectl delete $resource --ignore-not-found=true
done

# CRDs (Custom Resource Definitions)
echo -e "${YELLOW}Removing ArgoCD CRDs...${NC}"
kubectl delete crd applications.argoproj.io --ignore-not-found=true
kubectl delete crd applicationsets.argoproj.io --ignore-not-found=true
kubectl delete crd appprojects.argoproj.io --ignore-not-found=true

# MutatingWebhookConfigurations
for resource in $(kubectl get mutatingwebhookconfigurations -o name | grep argocd); do
    echo -e "${YELLOW}Deleting $resource${NC}"
    kubectl delete $resource --ignore-not-found=true
done

# ValidatingWebhookConfigurations
for resource in $(kubectl get validatingwebhookconfigurations -o name | grep argocd); do
    echo -e "${YELLOW}Deleting $resource${NC}"
    kubectl delete $resource --ignore-not-found=true
done

echo -e "${GREEN}Cleanup complete!${NC}"
echo -e "${GREEN}You can now run the installation script.${NC}"
