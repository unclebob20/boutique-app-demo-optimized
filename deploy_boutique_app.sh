#!/bin/bash

echo "We are in file: $(realpath "${BASH_SOURCE[0]}")"

#-----------------------#
log()
#-----------------------#
{
lTmp=$1
		time_trace=$(date "+%y-%m-%d %H:%M:%S")
		echo "$time_trace | ${!lTmp} ${@:2} ${reset}" 
}

ENV_NAME=${1}
NODE_COUNT=${2}
NODE_POOL_COUNT=${3}
CLOUD_PROVIDER=${4}

WORK_DIR="${WORKSPACE}/Resources/microservices-demo"
kubecmd="kubectl --kubeconfig=${ENV_NAME}.conf"

#set total replicas
if [[ ${NODE_POOL_COUNT} -gt 0 ]]; then
    TOTAL_NODES_COUNT=$(( ${NODE_POOL_COUNT} * ${NODE_COUNT} ))
else
    TOTAL_NODES_COUNT=${NODE_COUNT}
fi

NODE_CPU_COUNT=$(${kubecmd} get node $(${kubecmd}  get nodes -L aquanode --no-headers | awk '/workload-node/ {print $1}' | head -1) -o json | jq -r '.status.capacity.cpu')
if [[ ${NODE_CPU_COUNT} -lt 8 ]]; then
    NODE_CPU_COUNT=8
fi
REPLICAS_CPU_FACTOR=8
REPLICAS=$(echo "($(echo "$(( ${TOTAL_NODES_COUNT} * ${NODE_CPU_COUNT} ))/${REPLICAS_CPU_FACTOR}" | bc -l) + 0.8) / 1" | bc)

${kubecmd} create namespace test-app

# Create docker registry secret
log info "Attempting to create docker registry secret..."
if automation_reg_pass=$(az keyvault secret show --name "automation-registry" --vault-name "performance-lab-vault" --query "value" -o tsv 2>/dev/null | jq -r '.password' 2>/dev/null); then
    if [[ -n "${automation_reg_pass}" && "${automation_reg_pass}" != "null" ]]; then
        ${kubecmd} -n test-app create secret docker-registry automation --docker-server=automation.azurecr.io --docker-username=automation --docker-password="${automation_reg_pass}" --docker-email=nomail@aquasec.com &>/dev/null
        log info "Docker registry secret created successfully"
    else
        log info "Warning: Failed to retrieve docker registry password, continuing without secret"
    fi
else
    log info "Warning: Azure Key Vault access failed, continuing without docker secret"
fi

log info "Insert total replicas: ${REPLICAS}"
cp ${WORK_DIR}/online-boutique.yaml ${WORK_DIR}/online-boutique_${ENV_NAME}.yaml
sed -i "s/{{replicas}}/${REPLICAS}/g" ${WORK_DIR}/online-boutique_${ENV_NAME}.yaml
${kubecmd} -n test-app apply -f ${WORK_DIR}/online-boutique_${ENV_NAME}.yaml

testapp_ip_external=$(${kubecmd} -n test-app get svc frontend-external | awk '!/NAME/ {print $4}')
while [[ ${testapp_ip_external} =~ "pending" ]]; do
  log info "Waiting for external IP"
  sleep 5
  testapp_ip_external=$(${kubecmd} -n test-app get svc frontend-external | awk '!/NAME/ {print $4}')
done
testapp_ip_internal=$(${kubecmd} -n test-app get svc frontend-external | awk '!/NAME/ {print $3}')
sleep 5

echo "Patching frontend-external service (FW) to restrict access"
${kubecmd} patch svc frontend-external -n test-app  \
   -p '{
    "spec": {
      "loadBalancerSourceRanges": [
        "216.205.119.218/32",
        "85.255.29.250/32",
        "123.253.153.96/32",
        "150.195.207.83/32",
        "185.114.120.104/32",
         "52.209.36.232/32", 
         "18.200.200.1/32"
      ]
    }
  }'

log info "Boutique external ip: ${testapp_ip_external}"
log info "Boutique cluster ip: ${testapp_ip_internal}"