// The app's identity may pull images from an Azure Container Registry
// (AcrPull), in the registry's own resource group.

@description('The registry\'s name.')
param registryName string

@description('The principal id of the identity that pulls.')
param principalId string

var acrPullRole = '7f951dda-4ed3-4680-a7ca-43fe172d538d'

resource registry 'Microsoft.ContainerRegistry/registries@2025-04-01' existing = {
  name: registryName
}

resource pulls 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, principalId, acrPullRole)
  scope: registry
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRole)
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}

@description('The registry\'s login server, as the app names it.')
output loginServer string = registry.properties.loginServer
